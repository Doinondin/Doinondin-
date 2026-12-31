import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _initializeTask;
  static bool _timezoneInitialized = false;

  static Future<void> initialize() {
    return _initializeTask ??= _initialize();
  }

  static Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    if (Platform.isAndroid || Platform.isIOS) {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));
      _timezoneInitialized = true;
    } else {
      timezone.setLocalLocation(timezone.UTC);
      _timezoneInitialized = true;
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
  }

  static Future<void> schedule({
    required String key,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    await initialize();
    if (!_timezoneInitialized) {
      throw StateError('Notification timezone has not been initialized');
    }
    if (!at.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        at,
        'at',
        'Notification time must be in the future',
      );
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      if (granted == false) {
        throw StateError('Notification permission was denied');
      }
      var canScheduleExact =
          await android.canScheduleExactNotifications() ?? false;
      if (!canScheduleExact) {
        canScheduleExact =
            await android.requestExactAlarmsPermission() ?? false;
      }
      if (canScheduleExact) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      }
    }

    await _plugin.zonedSchedule(
      id: _stableId(key),
      title: title,
      body: body,
      scheduledDate: timezone.TZDateTime.from(at, timezone.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'doinondin_reminders',
          'Doinondin reminders',
          channelDescription: 'Scheduled reminders and countdown timer alerts',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: scheduleMode,
      payload: key,
    );
  }

  static Future<void> cancel(String key) async {
    await initialize();
    await _plugin.cancel(id: _stableId(key));
  }

  static int _stableId(String key) {
    var hash = 0x811c9dc5;
    for (final codeUnit in key.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
