import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/reminder_repository.dart';

/// Cloud Firestore implementation of [ReminderRepository].
///
/// All queries and writes are strictly scoped by `userId` to match
/// Firestore Security Rules (`reminders/{reminderId}`).
class FirestoreReminderRepository implements ReminderRepository {
  FirestoreReminderRepository({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  bool get _isFirebaseActive => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (_isFirebaseActive) return FirebaseFirestore.instance;
    return null;
  }

  CollectionReference<Map<String, dynamic>>? get _remindersCollection =>
      _db?.collection('reminders');

  @override
  Stream<List<ReminderEntity>> watchReminders(String userId) {
    final collection = _remindersCollection;
    if (collection == null || userId.isEmpty) {
      return Stream.value(const []);
    }

    return collection.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs
          .map((doc) => ReminderEntity.fromMap(doc.data(), fallbackId: doc.id))
          .toList();
    });
  }

  @override
  Future<List<ReminderEntity>> getReminders(String userId) async {
    final collection = _remindersCollection;
    if (collection == null || userId.isEmpty) {
      return const [];
    }

    final snapshot = await collection.where('userId', isEqualTo: userId).get();
    return snapshot.docs
        .map((doc) => ReminderEntity.fromMap(doc.data(), fallbackId: doc.id))
        .toList();
  }

  @override
  Future<ReminderEntity?> getReminderById(
    String userId,
    String reminderId,
  ) async {
    final collection = _remindersCollection;
    if (collection == null || userId.isEmpty || reminderId.isEmpty) {
      return null;
    }

    final doc = await collection.doc(reminderId).get();
    if (!doc.exists || doc.data() == null) return null;

    final reminder = ReminderEntity.fromMap(doc.data()!, fallbackId: doc.id);
    if (reminder.userId != userId) return null;
    return reminder;
  }

  @override
  Future<ReminderEntity> createReminder(ReminderEntity reminder) async {
    final collection = _remindersCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final docRef = reminder.id.isEmpty
        ? collection.doc()
        : collection.doc(reminder.id);
    final now = DateTime.now();
    final notifId = reminder.notificationId > 0
        ? reminder.notificationId
        : ReminderEntity.deterministicNotificationId(docRef.id);

    final created = reminder.copyWith(
      id: docRef.id,
      notificationId: notifId,
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(created.toMap());
    return created;
  }

  @override
  Future<void> updateReminder(ReminderEntity reminder) async {
    final collection = _remindersCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final updated = reminder.copyWith(updatedAt: DateTime.now());
    await collection.doc(reminder.id).update(updated.toMap());
  }

  @override
  Future<void> deleteReminder(String userId, String reminderId) async {
    final collection = _remindersCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    await collection.doc(reminderId).delete();
  }
}
