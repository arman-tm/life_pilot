import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../domain/entities/task_entity.dart';
import '../../domain/repositories/task_repository.dart';

/// Cloud Firestore implementation of [TaskRepository].
///
/// All queries and writes are strictly scoped by `userId` to match
/// Firestore Security Rules (`tasks/{taskId}`).
class FirestoreTaskRepository implements TaskRepository {
  FirestoreTaskRepository({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  bool get _isFirebaseActive => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (_isFirebaseActive) return FirebaseFirestore.instance;
    return null;
  }

  CollectionReference<Map<String, dynamic>>? get _tasksCollection =>
      _db?.collection('tasks');

  @override
  Stream<List<TaskEntity>> watchTasks(String userId) {
    final collection = _tasksCollection;
    if (collection == null || userId.isEmpty) {
      return Stream.value(const []);
    }

    return collection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => TaskEntity.fromMap(doc.data(), fallbackId: doc.id))
              .toList();
        });
  }

  @override
  Future<List<TaskEntity>> getTasks(String userId) async {
    final collection = _tasksCollection;
    if (collection == null || userId.isEmpty) {
      return const [];
    }

    final snapshot = await collection.where('userId', isEqualTo: userId).get();
    return snapshot.docs
        .map((doc) => TaskEntity.fromMap(doc.data(), fallbackId: doc.id))
        .toList();
  }

  @override
  Future<TaskEntity?> getTaskById(String userId, String taskId) async {
    final collection = _tasksCollection;
    if (collection == null || userId.isEmpty || taskId.isEmpty) {
      return null;
    }

    final doc = await collection.doc(taskId).get();
    if (!doc.exists || doc.data() == null) return null;

    final task = TaskEntity.fromMap(doc.data()!, fallbackId: doc.id);
    if (task.userId != userId) return null;
    return task;
  }

  @override
  Future<TaskEntity> createTask(TaskEntity task) async {
    final collection = _tasksCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final docRef = task.id.isEmpty ? collection.doc() : collection.doc(task.id);
    final now = DateTime.now();
    final created = task.copyWith(
      id: docRef.id,
      createdAt: now,
      updatedAt: now,
      completedAt: task.isCompleted ? (task.completedAt ?? now) : null,
      clearCompletedAt: !task.isCompleted,
    );

    await docRef.set(created.toMap());
    return created;
  }

  @override
  Future<void> updateTask(TaskEntity task) async {
    final collection = _tasksCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final now = DateTime.now();
    final updated = task.copyWith(
      updatedAt: now,
      completedAt: task.isCompleted ? (task.completedAt ?? now) : null,
      clearCompletedAt: !task.isCompleted,
    );

    await collection.doc(task.id).update(updated.toMap());
  }

  @override
  Future<void> deleteTask(String userId, String taskId) async {
    final collection = _tasksCollection;
    if (collection == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    await collection.doc(taskId).delete();
  }
}
