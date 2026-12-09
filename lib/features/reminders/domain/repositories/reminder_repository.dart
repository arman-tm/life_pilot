import '../entities/reminder_entity.dart';

/// Contract for Smart Reminder persistence operations.
abstract class ReminderRepository {
  /// Real-time stream of reminders belonging to [userId].
  Stream<List<ReminderEntity>> watchReminders(String userId);

  /// Fetches all reminders belonging to [userId].
  Future<List<ReminderEntity>> getReminders(String userId);

  /// Fetches a single reminder by [reminderId] scoped to [userId].
  Future<ReminderEntity?> getReminderById(String userId, String reminderId);

  /// Creates a new reminder and returns the persisted [ReminderEntity].
  Future<ReminderEntity> createReminder(ReminderEntity reminder);

  /// Updates an existing reminder.
  Future<void> updateReminder(ReminderEntity reminder);

  /// Deletes a reminder by [reminderId] scoped to [userId].
  Future<void> deleteReminder(String userId, String reminderId);
}
