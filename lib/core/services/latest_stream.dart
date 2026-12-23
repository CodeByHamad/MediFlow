import 'dart:async';

/// Times out initial loading while retaining the live stream for reconnection.
Stream<T> initialDataTimeout<T>(Stream<T> source, Duration duration) {
  late StreamController<T> controller;
  StreamSubscription<T>? subscription;
  Timer? timer;
  controller = StreamController<T>(
    onListen: () {
      timer = Timer(
        duration,
        () => controller.addError(
          TimeoutException(
            'Could not load your account. Check your connection and retry.',
            duration,
          ),
        ),
      );
      subscription = source.listen(
        (value) {
          timer?.cancel();
          controller.add(value);
        },
        onError: (Object error, StackTrace stack) {
          timer?.cancel();
          controller.addError(error, stack);
        },
        onDone: () {
          timer?.cancel();
          controller.close();
        },
      );
    },
    onCancel: () async {
      timer?.cancel();
      await subscription?.cancel();
    },
  );
  return controller.stream;
}

/// Follows the latest source and ignores delayed events from an old account.
Stream<T> latestStream<T>(Stream<Stream<T>> sources) {
  late StreamController<T> controller;
  StreamSubscription<Stream<T>>? outer;
  StreamSubscription<T>? inner;
  var revision = 0;
  var closed = false;
  var outerDone = false;
  void finish() {
    if (outerDone && inner == null && !closed) controller.close();
  }

  controller = StreamController<T>(
    onListen: () {
      outer = sources.listen(
        (stream) {
          final current = ++revision;
          unawaited(inner?.cancel());
          inner = stream.listen(
            (value) {
              if (!closed && current == revision) controller.add(value);
            },
            onError: (Object error, StackTrace stack) {
              if (!closed && current == revision) {
                controller.addError(error, stack);
              }
            },
            onDone: () {
              if (current == revision) {
                inner = null;
                finish();
              }
            },
          );
        },
        onError: controller.addError,
        onDone: () {
          outerDone = true;
          finish();
        },
      );
    },
    onCancel: () async {
      closed = true;
      revision++;
      await outer?.cancel();
      await inner?.cancel();
    },
  );
  return controller.stream;
}
