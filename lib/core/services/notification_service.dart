import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'environment.dart';

abstract final class NotificationService {
  static StreamSubscription<String>? _refresh;
  static Future<String> _deviceId() async {
    final preferences = await SharedPreferences.getInstance();
    var id = preferences.getString('mediflow.deviceId');
    if (id == null) {
      id = FirebaseFirestore.instance.collection('installation_ids').doc().id;
      await preferences.setString('mediflow.deviceId', id);
    }
    return id;
  }

  static Future<void> enable() async {
    if (!Environment.pushAvailable) {
      throw StateError(
        'Push delivery requires a configured Firebase project. Emulator updates are available in the in-app notification center.',
      );
    }
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (![
      AuthorizationStatus.authorized,
      AuthorizationStatus.provisional,
    ].contains(permission.authorizationStatus)) {
      throw StateError('Notification permission was not granted.');
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    if (uid == null) {
      return;
    }
    final device = await _deviceId();
    Future<void> save(String token) => FirebaseFirestore.instance
        .doc('users/$uid/devices/$device')
        .set({'token': token, 'updatedAt': FieldValue.serverTimestamp()});
    // Standard Admin SDK multicast delivery uses registration tokens.
    // Keep token mode until the platform and server FID migration is verified.
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await save(token);
    }
    await _refresh?.cancel();
    // ignore: deprecated_member_use
    _refresh = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      unawaited(save(token).catchError((Object _) {}));
    });
  }

  static Future<void> unregister() async {
    await _refresh?.cancel();
    _refresh = null;
    if (!Environment.pushAvailable) {
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final device = await _deviceId();
      await FirebaseFirestore.instance
          .doc('users/$uid/devices/$device')
          .delete()
          .timeout(const Duration(seconds: 5));
    }
  }
}
