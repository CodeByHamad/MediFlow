import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/data/firestore_repository.dart';

class CloudRecord {
  const CloudRecord(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
  String string(String key, [String fallback = '']) =>
      data[key] as String? ?? fallback;
  int integer(String key, [int fallback = 0]) =>
      (data[key] as num?)?.toInt() ?? fallback;
  DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
}

final workspaceProvider = StreamProvider.autoDispose
    .family<List<CloudRecord>, String>((ref, collection) {
      final session = ref.watch(sessionProvider).asData?.value;
      if (session == null || session.demo) {
        return Stream.value([]);
      }
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
        collection,
      );
      if (collection == 'notifications') {
        query = query.where('ownerId', isEqualTo: session.uid);
      } else if (session.role == UserRole.doctor &&
          [
            'queues',
            'queue_entries',
            'doctor_schedules',
          ].contains(collection)) {
        query = query
            .where('doctorId', isEqualTo: session.doctorId)
            .where('hospitalId', isEqualTo: session.hospitalId);
      } else {
        query = query.where('hospitalId', isEqualTo: session.hospitalId);
      }
      return query.snapshots().map(
        (s) => s.docs.map((d) => CloudRecord(d.id, d.data())).toList(),
      );
    });
final availableSlotsProvider = StreamProvider.autoDispose
    .family<List<ServerSlot>, ({String doctorId, String date})>(
      (ref, key) => FirebaseFirestore.instance
          .collection('time_slots')
          .where('doctorId', isEqualTo: key.doctorId)
          .where('date', isEqualTo: key.date)
          .snapshots()
          .map(
            (s) =>
                s.docs.map((d) => ServerSlot(d.id, d.data())).toList()
                  ..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
          ),
    );
final queueSummaryProvider = StreamProvider.autoDispose
    .family<CloudRecord?, String>(
      (ref, id) => FirebaseFirestore.instance
          .doc('queues/$id')
          .snapshots()
          .map((d) => d.exists ? CloudRecord(d.id, d.data()!) : null),
    );
final queueEntryProvider = StreamProvider.autoDispose
    .family<CloudRecord?, String>(
      (ref, id) => FirebaseFirestore.instance
          .doc('queue_entries/$id')
          .snapshots()
          .map((d) => d.exists ? CloudRecord(d.id, d.data()!) : null),
    );
final hospitalDetailsProvider = StreamProvider.autoDispose
    .family<CloudRecord?, String>(
      (ref, id) => FirebaseFirestore.instance
          .doc('hospitals/$id')
          .snapshots()
          .map((d) => d.exists ? CloudRecord(d.id, d.data()!) : null),
    );

final availableTodayProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => FirebaseFirestore.instance
      .collection('time_slots')
      .where('date', isEqualTo: dateKey(pakistanTime(DateTime.now())))
      .where('blocked', isEqualTo: false)
      .where('bookedBy', isNull: true)
      .snapshots()
      .map(
        (s) => s.docs
            .map((d) => ServerSlot(d.id, d.data()))
            .where((s) => s.available)
            .map((s) => s.data['doctorId'] as String)
            .toSet(),
      ),
);
