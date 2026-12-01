import '../entities/task_entity.dart';

/// Contract for Smart Task Management persistence operations.
abstract class TaskRepository {
  /// Real-time stream of tasks belonging to [userId].
  Stream<List<TaskEntity>> watchTasks(String userId);

  /// Fetches all tasks belonging to [userId].
  Future<List<TaskEntity>> getTasks(String userId);

  /// Fetches a single task by [taskId] scoped to [userId].
  Future<TaskEntity?> getTaskById(String userId, String taskId);

  /// Creates a new task and returns the persisted [TaskEntity] with its ID.
  Future<TaskEntity> createTask(TaskEntity task);

  /// Updates an existing task.
  Future<void> updateTask(TaskEntity task);

  /// Deletes a task by [taskId] scoped to [userId].
  Future<void> deleteTask(String userId, String taskId);
}
