import '../entities/event_entity.dart';

/// Contract for Smart Calendar event persistence operations.
abstract class EventRepository {
  /// Real-time stream of events belonging to [userId].
  Stream<List<EventEntity>> watchEvents(String userId);

  /// Fetches all events belonging to [userId].
  Future<List<EventEntity>> getEvents(String userId);

  /// Fetches a single event by [eventId] scoped to [userId].
  Future<EventEntity?> getEventById(String userId, String eventId);

  /// Creates a new event and returns the persisted [EventEntity] with its ID.
  Future<EventEntity> createEvent(EventEntity event);

  /// Updates an existing event.
  Future<void> updateEvent(EventEntity event);

  /// Deletes an event by [eventId] scoped to [userId].
  Future<void> deleteEvent(String userId, String eventId);
}
