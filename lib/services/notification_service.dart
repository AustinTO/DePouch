import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/habit_models.dart';
import '../models/user_profile.dart';

/// Descriptor of a scheduled local reminder (testable without platform channels).
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
    this.weekday,
    this.habitContextId,
  });

  final int id;
  final int hour;
  final int minute;
  final String title;
  final String body;
  final int? weekday;
  final String? habitContextId;
}

/// Local notification scheduler with quiet hours, daily frequency caps,
/// discreet wording, and per-routine opt-outs (S02.9, S06.5).
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const int _dailyCheckinId = 1001;
  static const int _weeklyReviewId = 1002;
  static const int _routineBaseId = 2000;

  bool get _isSupportedMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  Future<void> initialize() async {
    if (_initialized || !_isSupportedMobilePlatform) return;
    tz_data.initializeTimeZones();
    _configureLocalTimeZone();
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    try {
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless test environments.
    }
  }

  /// Resolves the device's local timezone into [tz.local] using the system's
  /// current UTC offset and timezone abbreviation so scheduled reminders fire
  /// in local wall-clock time instead of UTC.
  static tz.Location resolveLocalLocation({DateTime? nowLocal}) {
    final now = nowLocal ?? DateTime.now();
    final offsetMs = now.timeZoneOffset.inMilliseconds;
    final tzName = now.timeZoneName.trim().toUpperCase();
    final locations = tz.timeZoneDatabase.locations;

    bool isCanonicalRegion(String name) =>
        name.contains('/') && !name.startsWith('Etc/');

    tz.Location? exactCanonical;
    tz.Location? exactAny;
    tz.Location? offsetCanonical;
    tz.Location? offsetAny;

    for (final entry in locations.entries) {
      final name = entry.key;
      final loc = entry.value;
      final current = loc.currentTimeZone;
      if (current.offset != offsetMs) continue;

      final abbrMatches =
          tzName.isNotEmpty && current.abbreviation.toUpperCase() == tzName;
      final canonical = isCanonicalRegion(name);

      if (abbrMatches && canonical) {
        exactCanonical ??= loc;
        break;
      } else if (abbrMatches) {
        exactAny ??= loc;
      } else if (canonical) {
        offsetCanonical ??= loc;
      } else {
        offsetAny ??= loc;
      }
    }

    return exactCanonical ?? exactAny ?? offsetCanonical ?? offsetAny ?? tz.UTC;
  }

  static void _configureLocalTimeZone() {
    try {
      tz.setLocalLocation(resolveLocalLocation());
    } catch (_) {
      // Fall back to default tz.local if database lookup fails.
    }
  }

  /// Computes the next local [tz.TZDateTime] for [item], honoring [item.weekday]
  /// when scheduling weekly reminders so `dayOfWeekAndTime` fires on the
  /// intended weekday (e.g., Sunday).
  static tz.TZDateTime nextFireTime(
    ScheduledReminder item,
    tz.TZDateTime now,
    tz.Location location,
  ) {
    var next = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      item.hour,
      item.minute,
    );
    if (item.weekday != null) {
      final daysUntil = (item.weekday! - next.weekday + 7) % 7;
      if (daysUntil > 0) {
        next = next.add(Duration(days: daysUntil));
      }
      if (!next.isAfter(now)) {
        next = next.add(const Duration(days: 7));
      }
      return next;
    }
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  /// Explicit opt-in permission request (never called unexpectedly on cold launch).
  Future<bool> requestPermission() async {
    if (!_isSupportedMobilePlatform) return false;
    await initialize();
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final iosGranted = await ios?.requestPermissions(
        alert: true,
        badge: false,
        sound: true,
      );
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final androidGranted = await android?.requestNotificationsPermission();
      return (iosGranted ?? true) && (androidGranted ?? true);
    } catch (_) {
      return false;
    }
  }

  /// Pure planner computing which reminders should be scheduled given
  /// quiet hours, daily cap, discreet copy preference, and routine opt-outs.
  static List<ScheduledReminder> computeSchedule({
    required UserProfile profile,
    required List<HabitContext> contexts,
    required bool includeAnticipatoryProReminders,
  }) {
    if (!profile.notificationsEnabled) return const [];

    final planned = <ScheduledReminder>[];
    final maxDaily = profile.maxDailyNotifications.clamp(0, 6);
    if (maxDaily == 0) return const [];

    // 1. Evening daily check-in (confirm tracked/zero day).
    if (profile.dailyCheckinMin != null && planned.length < maxDaily) {
      final hour = (profile.dailyCheckinMin! ~/ 60) % 24;
      final minute = profile.dailyCheckinMin! % 60;
      if (!isWithinQuietHours(
        hour * 60 + minute,
        profile.quietHoursStartMin,
        profile.quietHoursEndMin,
      )) {
        planned.add(
          ScheduledReminder(
            id: _dailyCheckinId,
            hour: hour,
            minute: minute,
            title: profile.discreetNotifications
                ? 'DePouch Check-In'
                : 'Confirm today’s pouch log',
            body: profile.discreetNotifications
                ? 'Take 10 seconds to wrap up your daily log.'
                : 'Mark today complete or confirm a nicotine-free day.',
          ),
        );
      }
    }

    // 2. Weekly review (Sunday evening or check-in hour).
    final weeklyMin = profile.dailyCheckinMin ?? (19 * 60);
    if (planned.length < maxDaily &&
        !isWithinQuietHours(
          weeklyMin,
          profile.quietHoursStartMin,
          profile.quietHoursEndMin,
        )) {
      planned.add(
        ScheduledReminder(
          id: _weeklyReviewId,
          hour: (weeklyMin ~/ 60) % 24,
          minute: weeklyMin % 60,
          weekday: DateTime.sunday,
          title: profile.discreetNotifications
              ? 'Weekly Progress Review'
              : 'Review your DePouch week',
          body: profile.discreetNotifications
              ? 'Your weekly summary and next step are ready.'
              : 'Check your 7-day trend and adjust your target if needed.',
        ),
      );
    }

    // 3. Optional anticipatory routine reminders (Pro, S06.5).
    // Never schedule interactive prompts for driving/commute routines!
    if (includeAnticipatoryProReminders) {
      var routineIdx = 0;
      for (final ctx in contexts) {
        if (planned.length >= maxDaily) break;
        if (!ctx.isActive || ctx.notificationsOptedOut) continue;
        if (ctx.typicalHours.isEmpty) continue;
        // Skip driving/commute to avoid distracting prompts while driving.
        final lower = ctx.name.toLowerCase();
        if (lower.contains('driv') || lower.contains('commut')) continue;

        final targetHour = ctx.typicalHours.first;
        // Schedule 15 minutes ahead of the typical routine hour.
        final reminderTotalMin = ((targetHour * 60) - 15 + 1440) % 1440;
        if (isWithinQuietHours(
          reminderTotalMin,
          profile.quietHoursStartMin,
          profile.quietHoursEndMin,
        )) {
          continue;
        }

        planned.add(
          ScheduledReminder(
            id: _routineBaseId + routineIdx++,
            hour: reminderTotalMin ~/ 60,
            minute: reminderTotalMin % 60,
            habitContextId: ctx.id,
            title: profile.discreetNotifications
                ? 'Heads up for your next routine'
                : 'Upcoming routine: ${ctx.name}',
            body: profile.discreetNotifications
                ? 'Your replacement plan is ready if you need it.'
                : 'Have your ${ctx.practiceObjective ?? 'replacement ritual'} ready before ${ctx.name}.',
          ),
        );
      }
    }

    return planned;
  }

  /// Checks whether [minuteOfDay] (0..1439) falls inside [quietStartMin]..[quietEndMin],
  /// supporting overnight quiet windows (e.g. 22:00 -> 08:00).
  static bool isWithinQuietHours(
    int minuteOfDay,
    int quietStartMin,
    int quietEndMin,
  ) {
    if (quietStartMin == quietEndMin) return false;
    if (quietStartMin < quietEndMin) {
      return minuteOfDay >= quietStartMin && minuteOfDay < quietEndMin;
    }
    // Overnight wrap (e.g., 22:00..08:00).
    return minuteOfDay >= quietStartMin || minuteOfDay < quietEndMin;
  }

  Future<void> syncReminders({
    required UserProfile profile,
    required List<HabitContext> contexts,
    required bool includeAnticipatoryProReminders,
  }) async {
    if (!_isSupportedMobilePlatform) return;
    await initialize();
    try {
      await _plugin.cancelAll();
      final schedule = computeSchedule(
        profile: profile,
        contexts: contexts,
        includeAnticipatoryProReminders: includeAnticipatoryProReminders,
      );
      if (schedule.isEmpty) return;

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'depouch_reminders',
          'DePouch Reminders',
          channelDescription:
              'Opt-in check-ins and routine preparation reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      );

      final now = tz.TZDateTime.now(tz.local);
      for (final item in schedule) {
        final next = nextFireTime(item, now, tz.local);
        await _plugin.zonedSchedule(
          item.id,
          item.title,
          item.body,
          next,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: item.weekday != null
              ? DateTimeComponents.dayOfWeekAndTime
              : DateTimeComponents.time,
        );
      }
    } catch (_) {
      // Never crash app flow if OS notification service is unavailable.
    }
  }

  Future<void> cancelAll() async {
    if (!_isSupportedMobilePlatform) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}
