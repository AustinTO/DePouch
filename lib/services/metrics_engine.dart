import 'dart:math';

import '../models/daily_record.dart';
import '../models/plan_models.dart';
import '../models/pouch_event.dart';
import '../models/user_profile.dart';

/// Aggregated metrics for a single local calendar day.
class DaySummary {
  const DaySummary({
    required this.dateKey,
    required this.pouchCount,
    required this.labeledMg,
    required this.actualEstimatedSpend,
    required this.status,
    required this.targetPouches,
    required this.targetMg,
    required this.baselinePouches,
    required this.baselineMg,
    required this.baselineDailySpend,
    required this.hasOtherNicotine,
    required this.isTodayOrFuture,
  });

  final String dateKey;
  final int pouchCount;
  final double labeledMg;
  final double actualEstimatedSpend;
  final DayTrackingStatus status;
  final int? targetPouches;
  final double? targetMg;
  final int baselinePouches;
  final double baselineMg;
  final double baselineDailySpend;
  final bool hasOtherNicotine;
  final bool isTodayOrFuture;

  bool get isConfirmedZero =>
      status == DayTrackingStatus.confirmedZero &&
      pouchCount == 0 &&
      !hasOtherNicotine;

  bool get isWithinTarget {
    if (!status.isConfirmedTracked) return false;
    if (targetPouches == null) return true;
    return pouchCount <= targetPouches!;
  }

  bool get isOverTarget {
    if (targetPouches == null) return false;
    return pouchCount > targetPouches!;
  }

  /// Pouches avoided vs baseline ONLY for completed/confirmed past days
  /// (or explicitly confirmed complete days). Never awards full-day savings
  /// before a day is completed or on untracked days (S01.6).
  int get confirmedPouchesAvoided {
    if (!status.isConfirmedTracked) return 0;
    if (isTodayOrFuture &&
        status != DayTrackingStatus.complete &&
        status != DayTrackingStatus.confirmedZero) {
      return 0;
    }
    return max(0, baselinePouches - pouchCount);
  }

  double get confirmedLabeledMgAvoided {
    if (!status.isConfirmedTracked) return 0.0;
    return max(0.0, baselineMg - labeledMg);
  }

  double get confirmedEstimatedSavings {
    if (!status.isConfirmedTracked) return 0.0;
    return max(0.0, baselineDailySpend - actualEstimatedSpend);
  }
}

/// Overall snapshot of honest progress metrics (S01.6–S01.9).
class ProgressSnapshot {
  const ProgressSnapshot({
    required this.todayKey,
    required this.todayPouches,
    required this.todayLabeledMg,
    required this.todayEstimatedSpend,
    required this.todayTargetPouches,
    required this.todayTargetMg,
    required this.timeOnPlan,
    required this.timeSinceLastReportedPouch,
    required this.withinTargetStreakDays,
    required this.confirmedNicotineFreeStreakDays,
    required this.confirmedPouchesAvoided,
    required this.confirmedLabeledMgAvoided,
    required this.confirmedEstimatedSavings,
    required this.totalActualEstimatedSpend,
    required this.trackedDaysCount,
    required this.confirmedZeroDaysCount,
    required this.untrackedDaysCount,
    required this.averageIntervalMinutes,
  });

  final String todayKey;
  final int todayPouches;
  final double todayLabeledMg;
  final double todayEstimatedSpend;
  final int? todayTargetPouches;
  final double? todayTargetMg;
  final Duration timeOnPlan;

  /// Null when no pouch timestamp is recorded or last use is unknown.
  final Duration? timeSinceLastReportedPouch;

  /// Consecutive confirmed-tracked days meeting target (never inflates from missing days).
  final int withinTargetStreakDays;

  /// Consecutive explicitly confirmed zero-use days with no other nicotine reported.
  final int confirmedNicotineFreeStreakDays;

  final int confirmedPouchesAvoided;
  final double confirmedLabeledMgAvoided;
  final double confirmedEstimatedSavings;
  final double totalActualEstimatedSpend;
  final int trackedDaysCount;
  final int confirmedZeroDaysCount;
  final int untrackedDaysCount;
  final double? averageIntervalMinutes;
}

/// Sourced educational milestone (S01.9, S07.6).
/// Explicitly separates general nicotine/cessation science from pouch-specific evidence
/// and never claims absorbed dose or guaranteed healing percentages.
class BehavioralMilestone {
  const BehavioralMilestone({
    required this.id,
    required this.title,
    required this.summary,
    required this.evidenceNote,
    required this.sourceLabel,
    required this.sourceUrl,
    required this.requiredConfirmedZeroDays,
  });

  final String id;
  final String title;
  final String summary;
  final String evidenceNote;
  final String sourceLabel;
  final String sourceUrl;
  final int requiredConfirmedZeroDays;
}

/// Deterministic, timezone-safe metrics and taper target engine (S01.6–S01.9).
class MetricsEngine {
  static const List<BehavioralMilestone> educationalMilestones = [
    BehavioralMilestone(
      id: 'first_24h',
      title: 'First Confirmed Nicotine-Free Day',
      summary: 'Nicotine levels in the bloodstream decline substantially within 24–72 hours after stopping nicotine use.',
      evidenceNote: 'General nicotine pharmacology (applies broadly across nicotine products; individual metabolism varies).',
      sourceLabel: 'CDC / Smokefree.gov',
      sourceUrl: 'https://smokefree.gov/challenges-when-quitting/withdrawal/understanding-withdrawal',
      requiredConfirmedZeroDays: 1,
    ),
    BehavioralMilestone(
      id: 'day_3',
      title: '3 Confirmed Nicotine-Free Days',
      summary: 'Early withdrawal symptoms and cue-triggered urges often peak in the first 3–5 days before gradually easing.',
      evidenceNote: 'Based on general nicotine withdrawal guidance; pouch-specific longitudinal data remains limited.',
      sourceLabel: 'NIH / Smokefree.gov',
      sourceUrl: 'https://smokefree.gov/challenges-when-quitting/withdrawal/understanding-withdrawal',
      requiredConfirmedZeroDays: 3,
    ),
    BehavioralMilestone(
      id: 'day_7',
      title: '7 Confirmed Nicotine-Free Days',
      summary: 'Completing a full week across both weekday and weekend routines builds practical confidence for cue-triggered urges.',
      evidenceNote:
          'Behavioral habit milestone based on confirmed self-reported logs.',
      sourceLabel: 'CDC Quit Guide',
      sourceUrl:
          'https://www.cdc.gov/tobacco/campaign/tips/quit-smoking/index.html',
      requiredConfirmedZeroDays: 7,
    ),
    BehavioralMilestone(
      id: 'day_14',
      title: '14 Confirmed Nicotine-Free Days',
      summary: 'Many people report that acute physical withdrawal eases after 2–4 weeks, while situational triggers take continued practice.',
      evidenceNote: 'General cessation timeline; oral comfort improvements vary by individual and dental care.',
      sourceLabel: 'NIH / NCI',
      sourceUrl: 'https://smokefree.gov/challenges-when-quitting/withdrawal/understanding-withdrawal',
      requiredConfirmedZeroDays: 14,
    ),
    BehavioralMilestone(
      id: 'day_30',
      title: '30 Confirmed Nicotine-Free Days',
      summary: 'A full month of confirmed nicotine-free days demonstrates sustained routine change beyond initial willpower.',
      evidenceNote: 'Behavioral consistency milestone; does not constitute medical clearance.',
      sourceLabel: 'CDC / Smokefree.gov',
      sourceUrl:
          'https://www.cdc.gov/tobacco/campaign/tips/quit-smoking/index.html',
      requiredConfirmedZeroDays: 30,
    ),
  ];

  /// Descriptive habit intensity summary (replaces arbitrary clinical dependence scores — S01.9).
  static String descriptiveHabitSummary(UserProfile profile) {
    final count = profile.baselinePouchesPerDay;
    final mg = profile.baselineDailyLabeledMg;
    if (count == 0) {
      return 'Zero-pouch baseline • Tracking & maintenance focus';
    }
    final mgFormatted = mg == mg.roundToDouble()
        ? '${mg.toInt()} mg'
        : '${mg.toStringAsFixed(1)} mg';
    return '$count pouches/day • $mgFormatted labeled/day baseline';
  }

  /// Calendar day difference immune to DST 23h/25h transitions (S01.7).
  static int calendarDaysBetween(DateTime startLocal, DateTime endLocal) {
    final startUtcDate = DateTime.utc(
      startLocal.year,
      startLocal.month,
      startLocal.day,
    );
    final endUtcDate = DateTime.utc(
      endLocal.year,
      endLocal.month,
      endLocal.day,
    );
    return endUtcDate.difference(startUtcDate).inDays;
  }

  /// Adds [days] to a local calendar date safely across DST boundaries.
  static DateTime addCalendarDays(DateTime localDate, int days) {
    return DateTime(localDate.year, localDate.month, localDate.day + days);
  }

  /// Recommended taper duration (in weeks, clamped 2..16) for a given
  /// reduction pace and baseline daily pouch count.
  static int recommendedTaperWeeks({
    required PlanPace pace,
    required int baselinePouchesPerDay,
  }) {
    final base = switch (pace) {
      PlanPace.gentle =>
        baselinePouchesPerDay >= 15
            ? 12
            : (baselinePouchesPerDay >= 8 ? 10 : 8),
      PlanPace.steady =>
        baselinePouchesPerDay >= 15 ? 8 : (baselinePouchesPerDay >= 8 ? 6 : 4),
      PlanPace.ambitious =>
        baselinePouchesPerDay >= 15 ? 5 : (baselinePouchesPerDay >= 8 ? 4 : 3),
    };
    return base.clamp(2, 16);
  }

  /// Monotonic, deterministic daily pouch target (S01.8).
  /// Fixes the legacy day-0 discontinuity where day 0 could be lower than day 1.
  /// Returns null for [GoalStrategy.trackingOnly].
  static int? deterministicTargetForDay({
    required GoalStrategy strategy,
    required int baselinePouchesPerDay,
    required int taperWeeks,
    required PlanPace pace,
    required int dayIndex,
  }) {
    if (strategy == GoalStrategy.trackingOnly) return null;
    if (strategy == GoalStrategy.immediateCessation ||
        strategy == GoalStrategy.postQuitMaintenance) {
      return 0;
    }
    final safeBaseline = max(0, baselinePouchesPerDay);
    if (safeBaseline == 0) return 0;

    final clampedDay = max(0, dayIndex);
    final effectiveWeeks = max(1, taperWeeks);
    final totalDays = effectiveWeeks * 7;
    if (clampedDay >= totalDays) return 0;

    // Gentle pace holds slightly higher early; ambitious steps down sooner.
    final exponent = switch (pace) {
      PlanPace.gentle => 0.85,
      PlanPace.steady => 1.0,
      PlanPace.ambitious => 1.2,
    };

    final progress = clampedDay / totalDays;
    final remainingFraction = pow(1.0 - progress, exponent).toDouble();
    final target = (safeBaseline * remainingFraction).ceil();
    return target.clamp(0, safeBaseline);
  }

  /// Generates a monotonic schedule of [DailyTarget]s starting at [startDate].
  static List<DailyTarget> generateSchedule({
    required PlanRevision revision,
    required DateTime startDate,
    int horizonDays = 90,
    DateTime? nowUtc,
  }) {
    final ts = nowUtc ?? DateTime.now().toUtc();
    final results = <DailyTarget>[];
    int? previousTarget;

    for (var i = 0; i < horizonDays; i++) {
      final date = addCalendarDays(startDate, i);
      final raw = deterministicTargetForDay(
        strategy: revision.strategy,
        baselinePouchesPerDay: revision.baselinePouchesPerDay,
        taperWeeks: revision.taperWeeks,
        pace: revision.pace,
        dayIndex: i,
      );
      if (raw == null) continue;
      // Enforce strict non-increasing monotonicity.
      final monotonic = previousTarget == null ? raw : min(previousTarget, raw);
      previousTarget = monotonic;

      final targetMg = revision.baselineMgPerPouch > 0
          ? monotonic * revision.baselineMgPerPouch
          : null;

      results.add(
        DailyTarget(
          dateKey: PouchEvent.dateKeyFor(date),
          planRevisionId: revision.id,
          targetPouches: monotonic,
          targetMg: targetMg,
          minIntervalMinutes: revision.minIntervalMinutes,
          isManualOverride: false,
          updatedAtUtc: ts,
        ),
      );
    }
    return results;
  }

  /// Resolves the active [PlanRevision] for a given calendar [dateKey].
  static PlanRevision? revisionForDate(
    List<PlanRevision> revisions,
    String dateKey,
  ) {
    PlanRevision? match;
    for (final rev in revisions) {
      if (rev.effectiveDateKey.compareTo(dateKey) <= 0) {
        match = rev;
      }
    }
    return match ?? (revisions.isNotEmpty ? revisions.first : null);
  }

  /// Builds accurate day-by-day summaries from [startDate] through [nowLocal].
  static List<DaySummary> buildDaySummaries({
    required UserProfile profile,
    required List<PouchEvent> events,
    required Map<String, DailyRecord> dailyRecords,
    required List<PlanRevision> revisions,
    required Map<String, DailyTarget> persistedTargets,
    DateTime? nowLocal,
  }) {
    final now = nowLocal ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final startDate = DateTime(
      profile.startDate.year,
      profile.startDate.month,
      profile.startDate.day,
    );
    final todayKey = PouchEvent.dateKeyFor(todayDate);

    // Group events by localDateKey.
    final eventsByDay = <String, List<PouchEvent>>{};
    for (final e in events) {
      eventsByDay.putIfAbsent(e.localDateKey, () => []).add(e);
    }

    final totalDays = max(0, calendarDaysBetween(startDate, todayDate));
    final summaries = <DaySummary>[];

    for (var offset = 0; offset <= totalDays; offset++) {
      final date = addCalendarDays(startDate, offset);
      final key = PouchEvent.dateKeyFor(date);
      final dayEvents = eventsByDay[key] ?? const [];
      final record = dailyRecords[key];

      final pouchCount = dayEvents.fold<int>(0, (sum, e) => sum + e.quantity);
      final labeledMg = dayEvents.fold<double>(
        0.0,
        (sum, e) => sum + e.totalLabeledMg,
      );
      final actualSpend = dayEvents.fold<double>(
        0.0,
        (sum, e) => sum + e.estimatedCost,
      );
      final hasOtherNicotine = dayEvents.any(
        (e) => (e.otherNicotineType ?? '').isNotEmpty,
      );

      // Determine explicit tracking status.
      var status =
          record?.status ??
          (dayEvents.isNotEmpty
              ? DayTrackingStatus.partial
              : DayTrackingStatus.untracked);
      if (status == DayTrackingStatus.confirmedZero &&
          (pouchCount > 0 || hasOtherNicotine)) {
        status = DayTrackingStatus.complete;
      }

      // Resolve historical baseline & target for this specific date.
      final rev = revisionForDate(revisions, key);
      final basePouches =
          rev?.baselinePouchesPerDay ?? profile.baselinePouchesPerDay;
      final baseMgPerPouch =
          rev?.baselineMgPerPouch ?? profile.baselineMgPerPouch;
      final baseMg = basePouches * baseMgPerPouch;
      final baseSpend = basePouches * profile.baselineCostPerPouch;

      final persistedTarget = persistedTargets[key];
      int? targetPouches = persistedTarget?.targetPouches;
      double? targetMg = persistedTarget?.targetMg;

      if (targetPouches == null) {
        final revStart = rev != null
            ? PouchEvent.parseDateKey(rev.effectiveDateKey)
            : startDate;
        final revDayIdx = max(0, calendarDaysBetween(revStart, date));
        targetPouches = deterministicTargetForDay(
          strategy: rev?.strategy ?? profile.strategy,
          baselinePouchesPerDay: basePouches,
          taperWeeks: rev?.taperWeeks ?? profile.taperWeeks,
          pace: rev?.pace ?? profile.pace,
          dayIndex: revDayIdx,
        );
        if (targetPouches != null) {
          targetMg = targetPouches * baseMgPerPouch;
        }
      }

      summaries.add(
        DaySummary(
          dateKey: key,
          pouchCount: pouchCount,
          labeledMg: labeledMg,
          actualEstimatedSpend: actualSpend,
          status: status,
          targetPouches: targetPouches,
          targetMg: targetMg,
          baselinePouches: basePouches,
          baselineMg: baseMg,
          baselineDailySpend: baseSpend,
          hasOtherNicotine: hasOtherNicotine,
          isTodayOrFuture: key.compareTo(todayKey) >= 0,
        ),
      );
    }

    return summaries;
  }

  /// Computes the complete [ProgressSnapshot] strictly honoring S01.6–S01.8.
  static ProgressSnapshot computeSnapshot({
    required UserProfile profile,
    required List<PouchEvent> events,
    required Map<String, DailyRecord> dailyRecords,
    required List<PlanRevision> revisions,
    required Map<String, DailyTarget> persistedTargets,
    DateTime? nowLocal,
  }) {
    final now = nowLocal ?? DateTime.now();
    final todayKey = PouchEvent.dateKeyFor(now);
    final summaries = buildDaySummaries(
      profile: profile,
      events: events,
      dailyRecords: dailyRecords,
      revisions: revisions,
      persistedTargets: persistedTargets,
      nowLocal: now,
    );

    final todaySummary =
        summaries.isNotEmpty && summaries.last.dateKey == todayKey
        ? summaries.last
        : DaySummary(
            dateKey: todayKey,
            pouchCount: 0,
            labeledMg: 0,
            actualEstimatedSpend: 0,
            status: DayTrackingStatus.untracked,
            targetPouches: deterministicTargetForDay(
              strategy: profile.strategy,
              baselinePouchesPerDay: profile.baselinePouchesPerDay,
              taperWeeks: profile.taperWeeks,
              pace: profile.pace,
              dayIndex: 0,
            ),
            targetMg: null,
            baselinePouches: profile.baselinePouchesPerDay,
            baselineMg: profile.baselineDailyLabeledMg,
            baselineDailySpend: profile.baselineDailySpend,
            hasOtherNicotine: false,
            isTodayOrFuture: true,
          );

    // Cumulative savings & avoided ONLY from confirmed-tracked completed days.
    var pouchesAvoided = 0;
    var mgAvoided = 0.0;
    var estimatedSavings = 0.0;
    var trackedDays = 0;
    var confirmedZeroDays = 0;
    var untrackedDays = 0;

    for (final s in summaries) {
      if (s.status.isConfirmedTracked) {
        trackedDays++;
        pouchesAvoided += s.confirmedPouchesAvoided;
        mgAvoided += s.confirmedLabeledMgAvoided;
        estimatedSavings += s.confirmedEstimatedSavings;
        if (s.isConfirmedZero) confirmedZeroDays++;
      } else if (s.status == DayTrackingStatus.untracked &&
          !s.isTodayOrFuture) {
        untrackedDays++;
      }
    }

    final totalActualSpend = events.fold<double>(
      0.0,
      (sum, e) => sum + e.estimatedCost,
    );

    // Within-target streak: walk backwards from today (if confirmed) or yesterday.
    var withinTargetStreak = 0;
    var zeroStreak = 0;

    // For today: include today if explicitly confirmed; if today is still in progress
    // (untracked/partial), start counting streaks from yesterday so we neither
    // break nor inflate the streak mid-day.
    final startIdx = summaries.length - 1;
    var cursor = startIdx;
    if (cursor >= 0 &&
        summaries[cursor].isTodayOrFuture &&
        !summaries[cursor].status.isConfirmedTracked) {
      cursor--;
    }

    for (var i = cursor; i >= 0; i--) {
      if (summaries[i].isWithinTarget) {
        withinTargetStreak++;
      } else {
        break;
      }
    }

    for (var i = cursor; i >= 0; i--) {
      if (summaries[i].isConfirmedZero) {
        zeroStreak++;
      } else {
        break;
      }
    }

    // Time since last reported pouch (null if unknown).
    DateTime? latestEventUtc;
    for (final e in events) {
      if (e.occurredAtUtc != null) {
        if (latestEventUtc == null ||
            e.occurredAtUtc!.isAfter(latestEventUtc)) {
          latestEventUtc = e.occurredAtUtc;
        }
      }
    }
    latestEventUtc ??= profile.lastKnownPouchAtUtc;
    Duration? timeSinceLast;
    if (latestEventUtc != null) {
      final diff = now.toUtc().difference(latestEventUtc.toUtc());
      timeSinceLast = diff.isNegative ? Duration.zero : diff;
    }

    // Average interval between consecutive timestamped pouch events (last 14 days).
    final intervalCutoffUtc = now.toUtc().subtract(const Duration(days: 14));
    final timestamped =
        events
            .where(
              (e) =>
                  e.occurredAtUtc != null &&
                  !e.isLegacyAggregate &&
                  !e.occurredAtUtc!.isBefore(intervalCutoffUtc),
            )
            .map((e) => e.occurredAtUtc!)
            .toList()
          ..sort();
    double? avgIntervalMin;
    if (timestamped.length >= 2) {
      var totalMin = 0.0;
      var intervals = 0;
      for (var i = 1; i < timestamped.length; i++) {
        final diffMin = timestamped[i]
            .difference(timestamped[i - 1])
            .inMinutes
            .toDouble();
        // Exclude overnight sleep gaps (> 12 hours) from waking interval average.
        if (diffMin >= 1 && diffMin <= 720) {
          totalMin += diffMin;
          intervals++;
        }
      }
      if (intervals > 0) {
        avgIntervalMin = totalMin / intervals;
      }
    }

    final rawTimeOnPlan = now.difference(profile.startDate);

    return ProgressSnapshot(
      todayKey: todayKey,
      todayPouches: todaySummary.pouchCount,
      todayLabeledMg: todaySummary.labeledMg,
      todayEstimatedSpend: todaySummary.actualEstimatedSpend,
      todayTargetPouches: todaySummary.targetPouches,
      todayTargetMg: todaySummary.targetMg,
      timeOnPlan: rawTimeOnPlan.isNegative ? Duration.zero : rawTimeOnPlan,
      timeSinceLastReportedPouch: timeSinceLast,
      withinTargetStreakDays: withinTargetStreak,
      confirmedNicotineFreeStreakDays: zeroStreak,
      confirmedPouchesAvoided: pouchesAvoided,
      confirmedLabeledMgAvoided: mgAvoided,
      confirmedEstimatedSavings: estimatedSavings,
      totalActualEstimatedSpend: totalActualSpend,
      trackedDaysCount: trackedDays,
      confirmedZeroDaysCount: confirmedZeroDays,
      untrackedDaysCount: untrackedDays,
      averageIntervalMinutes: avgIntervalMin,
    );
  }
}
