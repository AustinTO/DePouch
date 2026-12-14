import 'dart:math';

import '../models/daily_log.dart';
import '../models/pouch_profile.dart';
import '../models/user_profile.dart';
import 'metrics_engine.dart';

/// Backward-compatible taper helper delegating to [MetricsEngine].
/// Fixes the legacy day-0 discontinuity and removes arbitrary clinical scores.
class TaperEngine {
  /// Returns the allowed pouch count for [dayIndex] (0-based from startDate).
  /// Guaranteed monotonic (non-increasing) from day 0.
  static int dailyBudgetForDay(PouchProfile profile, int dayIndex) {
    final strategy = profile.goalMode == QuitGoalMode.coldTurkey
        ? GoalStrategy.immediateCessation
        : GoalStrategy.gradualReduction;
    return MetricsEngine.deterministicTargetForDay(
          strategy: strategy,
          baselinePouchesPerDay: profile.pouchesPerDay,
          taperWeeks: profile.taperWeeks,
          pace: PlanPace.steady,
          dayIndex: dayIndex,
        ) ??
        0;
  }

  /// Legacy helper for pouches avoided on explicitly logged days only.
  static int pouchesAvoided(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    if (logs.isEmpty) return 0;
    var avoided = 0;
    for (final log in logs) {
      avoided += max(0, profile.pouchesPerDay - log.pouchesUsed);
    }
    return avoided;
  }

  static double moneySavedUsd(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    if (profile.pouchesPerCan <= 0) return 0.0;
    final avoided = pouchesAvoided(profile, logs, now: now);
    return (avoided / profile.pouchesPerCan) * profile.canPriceUsd;
  }

  static int mgAvoided(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    return pouchesAvoided(profile, logs, now: now) * profile.mgPerPouch;
  }

  static int currentStreakDays(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final startDay = DateTime(
      profile.startDate.year,
      profile.startDate.month,
      profile.startDate.day,
    );
    final today = DateTime(current.year, current.month, current.day);
    final logMap = {for (final l in logs) l.dateKey: l};

    var streak = 0;
    var cursor = today;
    while (!cursor.isBefore(startDay)) {
      final key = DailyLog.keyFor(cursor);
      final log = logMap[key];
      if (log == null) break; // Never infer abstinence from missing data.
      final dayIndex = MetricsEngine.calendarDaysBetween(startDay, cursor);
      final budget = dailyBudgetForDay(profile, dayIndex);
      if (log.pouchesUsed <= budget) {
        streak++;
      } else {
        break;
      }
      cursor = MetricsEngine.addCalendarDays(cursor, -1);
    }
    return streak;
  }
}
