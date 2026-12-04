import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../features/reminders/domain/entities/reminder_entity.dart';

/// Contract for local notification scheduling, cancellation, and permissions.
abstract class NotificationService {
  Future<void> initialize({void Function(String? payload)? onNotificationTap});
  Future<bool> requestPermissions();
  Future<void> scheduleReminder(ReminderEntity reminder);
  Future<void> cancelReminder(int notificationId);
  Future<void> cancelAll();
}

/// Production implementation powered by `flutter_local_notifications` and `timezone`.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const _channelId = 'lifepilot_reminders_channel';
  static const _channelName = 'LifePilot Smart Reminders';
  static const _channelDesc =
      'Notifikasi pengingat terjadwal untuk tugas dan agenda LifePilot AI.';

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (_initialized) return;

    tz.initializeTimeZones();
    try {
      final timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (e) {
      debugPrint('Timezone lookup fallback to local/UTC: $e');
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap?.call(response.payload);
      },
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
        ),
      );
    }

    _initialized = true;
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_initialized) {
      await initialize();
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin == null) return true;

    final notifGranted =
        await androidPlugin.requestNotificationsPermission() ?? true;

    try {
      await androidPlugin.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Exact alarm permission check skipped: $e');
    }

    return notifGranted;
  }

  @override
  Future<void> scheduleReminder(ReminderEntity reminder) async {
    if (!_initialized) {
      await initialize();
    }

    // Always cancel first to prevent duplicate notifications on reschedule.
    await cancelReminder(reminder.notificationId);

    if (!reminder.isActive || reminder.isCompleted) {
      return;
    }

    final now = tz.TZDateTime.now(tz.local);
    var target = tz.TZDateTime.from(reminder.scheduledAt.toLocal(), tz.local);

    if (target.isBefore(now)) {
      if (reminder.repeatType == ReminderRepeatType.never) {
        return;
      }
      target = _nextOccurrenceAfter(
        target,
        now,
        reminder.repeatType,
        reminder.customIntervalDays,
      );
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (androidPlugin != null) {
      try {
        final canExact =
            await androidPlugin.canScheduleExactNotifications() ?? false;
        if (canExact) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      } catch (_) {
        scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      }
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: _mapPriority(reminder.priority),
      ),
    );

    final matchComponents = switch (reminder.repeatType) {
      ReminderRepeatType.never => null,
      ReminderRepeatType.daily => DateTimeComponents.time,
      ReminderRepeatType.weekly => DateTimeComponents.dayOfWeekAndTime,
      ReminderRepeatType.monthly => DateTimeComponents.dayOfMonthAndTime,
      ReminderRepeatType.custom => null,
    };

    await _plugin.zonedSchedule(
      reminder.notificationId,
      reminder.title,
      reminder.description?.isNotEmpty == true
          ? reminder.description
          : 'Pengingat LifePilot AI (${reminder.category})',
      target,
      details,
      androidScheduleMode: scheduleMode,
      matchDateTimeComponents: matchComponents,
      payload: reminder.id,
    );
  }

  tz.TZDateTime _nextOccurrenceAfter(
    tz.TZDateTime initial,
    tz.TZDateTime now,
    ReminderRepeatType repeatType,
    int customDays,
  ) {
    var candidate = initial;
    while (candidate.isBefore(now)) {
      candidate = switch (repeatType) {
        ReminderRepeatType.daily => candidate.add(const Duration(days: 1)),
        ReminderRepeatType.weekly => candidate.add(const Duration(days: 7)),
        ReminderRepeatType.monthly => tz.TZDateTime(
          tz.local,
          candidate.year,
          candidate.month + 1,
          candidate.day,
          candidate.hour,
          candidate.minute,
        ),
        ReminderRepeatType.custom => candidate.add(Duration(days: customDays)),
        ReminderRepeatType.never => candidate,
      };
    }
    return candidate;
  }

  Priority _mapPriority(ReminderPriority priority) {
    return switch (priority) {
      ReminderPriority.low => Priority.low,
      ReminderPriority.medium => Priority.defaultPriority,
      ReminderPriority.high => Priority.high,
      ReminderPriority.urgent => Priority.max,
    };
  }

  @override
  Future<void> cancelReminder(int notificationId) async {
    if (notificationId <= 0) return;
    await _plugin.cancel(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
