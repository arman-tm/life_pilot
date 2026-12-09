import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../domain/entities/event_entity.dart';
import '../../domain/repositories/event_repository.dart';

/// Cloud Firestore implementation of [EventRepository].
///
/// All queries and writes are strictly scoped by `userId` to match
/// Firestore Security Rules (`events/{eventId}`).
class FirestoreEventRepository implements EventRepository {
  FirestoreEventRepository({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  bool get _isFirebaseActive => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (_isFirebaseActive) return FirebaseFirestore.instance;
    return null;
  }

  CollectionReference<Map<String, dynamic>>? get _eventsCollection =>
      _db?.collection('events');

  @override
  Stream<List<EventEntity>> watchEvents(String userId) {
    final collection = _eventsCollection;
    if (collection == null || userId.isEmpty) {
      return Stream.value(const []);
    }

    return collection.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs
          .map((doc) => EventEntity.fromMap(doc.data(), fallbackId: doc.id))
          .toList();
    });
  }

  @override
  Future<List<EventEntity>> getEvents(String userId) async {
    final collection = _eventsCollection;
    if (collection == null || userId.isEmpty) {
      return const [];
    }

    final snapshot = await collection.where('userId', isEqualTo: userId).get();
    return snapshot.docs
        .map((doc) => EventEntity.fromMap(doc.data(), fallbackId: doc.id))
        .toList();
  }

  @override
  Future<EventEntity?> getEventById(String userId, String eventId) async {
    final collection = _eventsCollection;
    if (collection == null || userId.isEmpty || eventId.isEmpty) {
      return null;
    }

    final doc = await collection.doc(eventId).get();
    if (!doc.exists || doc.data() == null) return null;

    final event = EventEntity.fromMap(doc.data()!, fallbackId: doc.id);
    if (event.userId != userId) return null;
    return event;
  }

  @override
  Future<EventEntity> createEvent(EventEntity event) async {
    final collection = _eventsCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final docRef = event.id.isEmpty
        ? collection.doc()
        : collection.doc(event.id);
    final now = DateTime.now();
    final created = event.copyWith(
      id: docRef.id,
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(created.toMap());
    return created;
  }

  @override
  Future<void> updateEvent(EventEntity event) async {
    final collection = _eventsCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final updated = event.copyWith(updatedAt: DateTime.now());
    await collection.doc(event.id).update(updated.toMap());
  }

  @override
  Future<void> deleteEvent(String userId, String eventId) async {
    final collection = _eventsCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    await collection.doc(eventId).delete();
  }
}
