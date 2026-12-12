import 'dart:math';

import '../models/daily_log.dart';
import '../models/pouch_profile.dart';

/// A biological milestone on the nicotine-pouch recovery timeline.
class RecoveryMilestone {
  const RecoveryMilestone({
    required this.title,
    required this.subtitle,
    required this.duration,
  });

  final String title;
  final String subtitle;
  final Duration duration;

  double progressFor(Duration elapsed) {
    if (duration.inSeconds <= 0) return 1.0;
    return (elapsed.inSeconds / duration.inSeconds).clamp(0.0, 1.0);
  }

  bool isUnlocked(Duration elapsed) => elapsed >= duration;
}

/// Pure deterministic engine for taper budgets, savings, and recovery metrics.
class TaperEngine {
  static const List<RecoveryMilestone> milestones = [
    RecoveryMilestone(
      title: 'Heart Rate & BP Drop',
      subtitle: 'Vasoconstriction eases as acute nicotine spikes clear.',
      duration: Duration(minutes: 20),
    ),
    RecoveryMilestone(
      title: 'Bloodstream Nicotine Clears',
      subtitle: 'Cotinine starts dropping; sleep quality begins rebounding.',
      duration: Duration(hours: 24),
    ),
    RecoveryMilestone(
      title: 'Peak Receptor Reset',
      subtitle: 'Nicotine is out of your system; cravings peak then fade.',
      duration: Duration(hours: 72),
    ),
    RecoveryMilestone(
      title: 'Gum Circulation Rebounds',
      subtitle: 'Oral tissue blood flow recovers, reducing gum irritation.',
      duration: Duration(days: 14),
    ),
    RecoveryMilestone(
      title: 'Dopamine Baseline Stabilizes',
      subtitle: 'Brain fog lifts and natural motivation returns.',
      duration: Duration(days: 30),
    ),
    RecoveryMilestone(
      title: '90-Day Full Freedom',
      subtitle: 'Habit loops are rewired and cardiovascular risk drops.',
      duration: Duration(days: 90),
    ),
  ];

  /// Returns the allowed pouch count for [dayIndex] (0-based from startDate).
  static int dailyBudgetForDay(PouchProfile profile, int dayIndex) {
    if (profile.goalMode == QuitGoalMode.coldTurkey) return 0;
    final totalDays = max(7, profile.taperWeeks * 7);
    if (dayIndex >= totalDays) return 0;
    if (dayIndex <= 0) return max(1, profile.pouchesPerDay - 1);
    final fractionRemaining = 1.0 - (dayIndex / totalDays);
    return max(0, (profile.pouchesPerDay * fractionRemaining).ceil());
  }

  /// Dependence score 1–100 used on the onboarding diagnosis card.
  static int dependenceScore(PouchProfile profile) {
    final mgFactor = (profile.dailyMgBaseline / 120.0).clamp(0.0, 1.0);
    return (25 + (mgFactor * 70)).round().clamp(15, 98);
  }

  /// Total pouches avoided since [profile.startDate] relative to baseline.
  static int pouchesAvoided(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final elapsedDays = max(1, current.difference(profile.startDate).inDays + 1);
    final baselineTotal = elapsedDays * profile.pouchesPerDay;
    final actualUsed = logs.fold<int>(0, (sum, l) => sum + l.pouchesUsed);
    return max(0, baselineTotal - actualUsed);
  }

  /// Money saved in USD based on pouches avoided.
  static double moneySavedUsd(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    if (profile.pouchesPerCan <= 0) return 0.0;
    final avoided = pouchesAvoided(profile, logs, now: now);
    return (avoided / profile.pouchesPerCan) * profile.canPriceUsd;
  }

  /// Milligrams of nicotine avoided.
  static int mgAvoided(
    PouchProfile profile,
    List<DailyLog> logs, {
    DateTime? now,
  }) {
    return pouchesAvoided(profile, logs, now: now) * profile.mgPerPouch;
  }

  /// Consecutive days meeting or beating the daily pouch budget.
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
      final dayIndex = cursor.difference(startDay).inDays;
      final budget = dailyBudgetForDay(profile, dayIndex);
      final used = logMap[DailyLog.keyFor(cursor)]?.pouchesUsed ?? 0;
      if (used <= budget) {
        streak++;
      } else {
        break;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
