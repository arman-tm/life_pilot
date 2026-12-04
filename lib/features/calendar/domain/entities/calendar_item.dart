import '../../../tasks/domain/entities/task_entity.dart';
import 'event_entity.dart';

/// Distinguishes native calendar events from linked task deadlines.
enum CalendarItemType { event, taskDeadline }

/// Unified calendar agenda item combining [EventEntity] and deadline-bearing
/// [TaskEntity] without duplicating tasks into the events collection.
class CalendarItem {
  const CalendarItem._({
    required this.type,
    required this.sortTime,
    this.event,
    this.task,
  });

  factory CalendarItem.fromEvent(EventEntity event) {
    return CalendarItem._(
      type: CalendarItemType.event,
      sortTime: event.startAt.toLocal(),
      event: event,
    );
  }

  factory CalendarItem.fromTask(TaskEntity task) {
    final due = task.dueDate!.toLocal();
    int hour = 23;
    int minute = 59;
    if (task.dueTime != null && task.dueTime!.contains(':')) {
      final parts = task.dueTime!.split(':');
      final parsedH = int.tryParse(parts[0]);
      final parsedM = int.tryParse(parts[1]);
      if (parsedH != null && parsedM != null) {
        hour = parsedH;
        minute = parsedM;
      }
    }
    final sortTime = DateTime(due.year, due.month, due.day, hour, minute);
    return CalendarItem._(
      type: CalendarItemType.taskDeadline,
      sortTime: sortTime,
      task: task,
    );
  }

  final CalendarItemType type;
  final DateTime sortTime;
  final EventEntity? event;
  final TaskEntity? task;

  bool get isEvent => type == CalendarItemType.event;
  bool get isTask => type == CalendarItemType.taskDeadline;

  String get id => isEvent ? event!.id : task!.id;
  String get title => isEvent ? event!.title : task!.title;

  bool occursOn(DateTime day) {
    if (isEvent) return event!.occursOn(day);
    final due = task!.dueDate!.toLocal();
    return due.year == day.year && due.month == day.month && due.day == day.day;
  }
}
