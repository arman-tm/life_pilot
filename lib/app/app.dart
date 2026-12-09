import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/reminders/presentation/controllers/reminder_controller.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';

/// Root application widget.
class LifePilotApp extends ConsumerStatefulWidget {
  const LifePilotApp({super.key});

  @override
  ConsumerState<LifePilotApp> createState() => _LifePilotAppState();
}

class _LifePilotAppState extends ConsumerState<LifePilotApp> {
  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  Future<void> _initNotifications() async {
    try {
      final notificationService = ref.read(notificationServiceProvider);
      await notificationService.initialize(
        onNotificationTap: (payload) {
          if (payload != null && payload.isNotEmpty) {
            ref.read(routerProvider).push('/reminders/$payload');
          }
        },
      );
    } catch (e) {
      debugPrint('Notification initialization skipped: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'LifePilot AI',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
