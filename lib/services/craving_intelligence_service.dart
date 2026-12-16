import '../models/coping_models.dart';
import '../models/habit_models.dart';
import '../models/pouch_event.dart';

/// Built-in coping strategy option for Craving SOS and the Personal Playbook (S06.2–S06.3).
class CopingStrategyOption {
  const CopingStrategyOption({
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.instructions,
    required this.defaultDurationSeconds,
    required this.category,
    required this.safeWhileDriving,
  });

  final String id;
  final String name;
  final String shortDescription;
  final String instructions;
  final int defaultDurationSeconds;
  final String category;

  /// Explicitly distinguishes hands-free/non-distracting strategies from
  /// interactive screen exercises that should not be used while driving (S02.7, S06.5).
  final bool safeWhileDriving;
}

/// Aggregated personal playbook entry for a coping strategy (S06.2).
class CopingPlaybookEntry {
  const CopingPlaybookEntry({
    required this.strategyId,
    required this.strategyName,
    this.habitContextId,
    required this.totalSessions,
    required this.knownOutcomes,
    required this.noUseCount,
    required this.usedCount,
    required this.unknownCount,
    required this.averageIntensityReduction,
    required this.averageHelpfulness,
    required this.smoothedSuccessScore,
    required this.hasSufficientEvidence,
    required this.limitationNote,
    required this.lastUsedAtUtc,
  });

  final String strategyId;
  final String strategyName;
  final String? habitContextId;
  final int totalSessions;
  final int knownOutcomes;
  final int noUseCount;
  final int usedCount;
  final int unknownCount;
  final double? averageIntensityReduction;
  final double? averageHelpfulness;

  /// Conservative Laplace/Beta smoothed score: `(noUseCount + 1) / (knownOutcomes + 2)`.
  final double smoothedSuccessScore;
  final bool hasSufficientEvidence;
  final String limitationNote;
  final DateTime? lastUsedAtUtc;
}

/// Ranked coping strategy recommendation with plain-language explanation (S06.3).
class StrategyRecommendation {
  const StrategyRecommendation({
    required this.option,
    required this.score,
    required this.isPersonalized,
    required this.reason,
    this.playbookEntry,
  });

  final CopingStrategyOption option;
  final double score;
  final bool isPersonalized;
  final String reason;
  final CopingPlaybookEntry? playbookEntry;
}

/// Observational evidence level for a Craving Radar time window (S06.4).
enum RadarEvidenceLevel {
  insufficient('Insufficient data'),
  emerging('Emerging pattern'),
  recurring('Recurring pattern');

  const RadarEvidenceLevel(this.label);
  final String label;
}

/// Explicitly separates recorded nicotine use from directly reported cravings (S06.4).
enum RadarSignalSource {
  nicotineUse('Recorded nicotine use'),
  reportedCraving('Directly reported cravings');

  const RadarSignalSource(this.label);
  final String label;
}

/// A recurring 2-hour local time-of-day window detected by Craving Radar (S06.4).
class CravingRadarWindow {
  const CravingRadarWindow({
    required this.windowStartHour,
    required this.windowEndHour,
    required this.windowLabel,
    required this.dayGroup,
    required this.source,
    required this.sampleCount,
    required this.distinctDays,
    required this.evidenceLevel,
    required this.associatedContextIds,
    required this.associatedContextNames,
    required this.explanation,
  });

  final int windowStartHour;
  final int windowEndHour;
  final String windowLabel;

  /// Either `'weekday'` (Mon–Fri) or `'weekend'` (Sat–Sun).
  final String dayGroup;
  final RadarSignalSource source;
  final int sampleCount;
  final int distinctDays;
  final RadarEvidenceLevel evidenceLevel;
  final List<String> associatedContextIds;
  final List<String> associatedContextNames;
  final String explanation;
}

/// Full Craving Radar report separating nicotine-use windows from reported
/// craving windows, without claiming medically calibrated probabilities (S06.4).
class CravingRadarReport {
  const CravingRadarReport({
    required this.usePatterns,
    required this.cravingPatterns,
    required this.weekdayVsWeekendSummary,
    required this.evidenceNote,
  });

  final List<CravingRadarWindow> usePatterns;
  final List<CravingRadarWindow> cravingPatterns;
  final String weekdayVsWeekendSummary;
  final String evidenceNote;

  bool get hasAnyPatterns =>
      usePatterns.isNotEmpty || cravingPatterns.isNotEmpty;

  /// True only when at least one window has reached emerging or recurring
  /// multi-day evidence (excludes single-event `insufficient` buckets).
  bool get hasEstablishedPatterns =>
      usePatterns.any(
        (w) => w.evidenceLevel != RadarEvidenceLevel.insufficient,
      ) ||
      cravingPatterns.any(
        (w) => w.evidenceLevel != RadarEvidenceLevel.insufficient,
      );
}

/// Personal coping playbook, strategy recommender, and Craving Radar service (S06.2–S06.4, S06.6).
class CravingIntelligenceService {
  static const List<CopingStrategyOption> strategyCatalog = [
    CopingStrategyOption(
      id: 'physiological_sigh',
      name: 'Physiological Sigh Breathing',
      shortDescription: 'Double inhale through the nose, long slow exhale.',
      instructions:
          'Take a deep breath in through your nose, add a short second sip of air at the top, '
          'then exhale slowly through your mouth. Repeat for 5–8 cycles.',
      defaultDurationSeconds: 90,
      category: 'breathing',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'delay_timer',
      name: '5-Minute Delay Timer',
      shortDescription: 'Commit to waiting 5 minutes before deciding.',
      instructions:
          'Start the 5-minute countdown and let the urge peak without acting immediately. '
          'Re-evaluate once the timer completes.',
      defaultDurationSeconds: 300,
      category: 'delay',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'urge_surfing',
      name: 'Urge Surfing',
      shortDescription: 'Notice the craving rise and crest like a wave.',
      instructions:
          'Observe where you feel the urge in your jaw, chest, or hands without fighting it. '
          'Label it as a temporary wave that typically crests within a few minutes.',
      defaultDurationSeconds: 180,
      category: 'mindfulness',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'grounding_54321',
      name: '5-4-3-2-1 Grounding',
      shortDescription: 'Anchor your senses to interrupt autopilot.',
      instructions: 'Name 5 things you see, 4 you can feel, 3 you hear, 2 you smell, and 1 you taste.',
      defaultDurationSeconds: 120,
      category: 'grounding',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'movement_reset',
      name: '2-Minute Movement Reset',
      shortDescription: 'Change posture or walk briskly for 2 minutes.',
      instructions:
          'Stand up, shake out your arms, stretch your shoulders, or walk to another room '
          'for 2 minutes to shift state.',
      defaultDurationSeconds: 120,
      category: 'movement',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'cold_water_mint',
      name: 'Cold Water / Mint Ritual',
      shortDescription: 'Give your mouth a crisp sensory replacement.',
      instructions:
          'Take slow sips of ice-cold water or place a strong sugar-free mint or toothpick '
          'to satisfy the oral cue.',
      defaultDurationSeconds: 90,
      category: 'replacement',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'personal_motivation',
      name: 'Personal Motivation Reminder',
      shortDescription: 'Reconnect with why you started reducing.',
      instructions:
          'Read your personal reason for stepping away from pouches and picture how you want '
          'to feel 30 minutes from now.',
      defaultDurationSeconds: 60,
      category: 'cognitive',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'focus_distraction',
      name: 'Quick Focus Distraction',
      shortDescription: 'Shift attention to a short engaging task.',
      instructions:
          'Spend 2–3 minutes on a quick mental puzzle, message a friend, or tidy one small '
          'surface until the cue fades.',
      defaultDurationSeconds: 150,
      category: 'distraction',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'hands_free_driving_reset',
      name: 'Hands-Free Audio/Mental Reset',
      shortDescription: 'Eyes-on-the-road mental reset for driving or transit.',
      instructions:
          'Keep your eyes on the road and hands on the wheel. Unclench your jaw, drop your '
          'shoulders, take one slow exhale, and focus on audio or a podcast until you park.',
      defaultDurationSeconds: 90,
      category: 'driving_safe',
      safeWhileDriving: true,
    ),
    CopingStrategyOption(
      id: 'tactile_unravel',
      name: 'UNRAVEL',
      shortDescription: 'Loosen intertwined tension fibers by touch.',
      instructions: 'Drag slowly across the tangled fibers to comb and loosen them into calm parallel flow.',
      defaultDurationSeconds: 90,
      category: 'tactile',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'tactile_disperse',
      name: 'DISPERSE',
      shortDescription: 'Separate and settle geometric fragments.',
      instructions: 'Sweep across the clustered shards to release tension and watch them drift and settle.',
      defaultDurationSeconds: 90,
      category: 'tactile',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'tactile_ripple',
      name: 'RIPPLE',
      shortDescription: 'Touch-driven harmonic wave propagation.',
      instructions: 'Tap or glide across the obsidian surface to send calm cyan ripples outward.',
      defaultDurationSeconds: 90,
      category: 'tactile',
      safeWhileDriving: false,
    ),
    CopingStrategyOption(
      id: 'tactile_unbind',
      name: 'UNBIND',
      shortDescription: 'Gradually open a geometric tension cage.',
      instructions: 'Touch and trace the outer facets to unlock and release the inner core.',
      defaultDurationSeconds: 90,
      category: 'tactile',
      safeWhileDriving: false,
    ),
  ];

  /// Looks up a built-in strategy option by [id], or null if custom/unknown.
  static CopingStrategyOption? findStrategyById(String id) {
    for (final option in strategyCatalog) {
      if (option.id == id) return option;
    }
    return null;
  }

  /// Builds a personal coping playbook grouped by strategy (and optionally
  /// filtered to [habitContextId]) (S06.2).
  ///
  /// Unknown outcomes are tracked explicitly and NEVER silently treated as failures.
  /// Uses conservative Laplace/Beta smoothing: `(noUse + 1) / (knownOutcomes + 2)`.
  static List<CopingPlaybookEntry> buildPlaybook(
    List<CopingSession> sessions, {
    String? habitContextId,
    int minSampleSize = 3,
  }) {
    final filtered = habitContextId == null
        ? sessions
        : sessions.where((s) => s.habitContextId == habitContextId).toList();

    if (filtered.isEmpty) return const [];

    final grouped = <String, List<CopingSession>>{};
    for (final session in filtered) {
      grouped.putIfAbsent(session.strategyId, () => []).add(session);
    }

    final entries = <CopingPlaybookEntry>[];
    for (final entry in grouped.entries) {
      final strategyId = entry.key;
      final list = entry.value;
      final strategyName =
          findStrategyById(strategyId)?.name ?? list.last.strategyName;

      var noUseCount = 0;
      var usedCount = 0;
      var unknownCount = 0;
      final reductions = <double>[];
      final helpfulRatings = <int>[];
      DateTime? lastUsed;

      for (final s in list) {
        switch (s.subsequentUse) {
          case NicotineOutcome.noUse:
            noUseCount++;
          case NicotineOutcome.used:
            usedCount++;
          case NicotineOutcome.unknown:
            unknownCount++;
        }
        if (s.intensityBefore != null && s.intensityAfter != null) {
          reductions.add((s.intensityBefore! - s.intensityAfter!).toDouble());
        }
        if (s.helpfulness != null) {
          helpfulRatings.add(s.helpfulness!);
        }
        if (lastUsed == null || s.startedAtUtc.isAfter(lastUsed)) {
          lastUsed = s.startedAtUtc;
        }
      }

      final knownOutcomes = noUseCount + usedCount;
      final smoothedScore = (noUseCount + 1.0) / (knownOutcomes + 2.0);
      final hasSufficient = knownOutcomes >= minSampleSize;

      final avgReduction = reductions.isEmpty
          ? null
          : reductions.reduce((a, b) => a + b) / reductions.length;
      final avgHelpful = helpfulRatings.isEmpty
          ? null
          : helpfulRatings.reduce((a, b) => a + b) / helpfulRatings.length;

      final limitationParts = <String>[];
      if (!hasSufficient) {
        limitationParts.add(
          'Small sample ($knownOutcomes known outcome${knownOutcomes == 1 ? '' : 's'}; '
          'at least $minSampleSize needed for personalized ranking).',
        );
      } else {
        limitationParts.add(
          'Based on $knownOutcomes logged outcome${knownOutcomes == 1 ? '' : 's'} from your personal history.',
        );
      }
      if (unknownCount > 0) {
        limitationParts.add(
          '$unknownCount session${unknownCount == 1 ? '' : 's'} with unknown outcome excluded from success rate.',
        );
      }
      limitationParts.add(
        'Personal observational log — not a clinical effectiveness guarantee.',
      );

      entries.add(
        CopingPlaybookEntry(
          strategyId: strategyId,
          strategyName: strategyName,
          habitContextId: habitContextId,
          totalSessions: list.length,
          knownOutcomes: knownOutcomes,
          noUseCount: noUseCount,
          usedCount: usedCount,
          unknownCount: unknownCount,
          averageIntensityReduction: avgReduction,
          averageHelpfulness: avgHelpful,
          smoothedSuccessScore: smoothedScore,
          hasSufficientEvidence: hasSufficient,
          limitationNote: limitationParts.join(' '),
          lastUsedAtUtc: lastUsed,
        ),
      );
    }

    entries.sort((a, b) {
      if (a.hasSufficientEvidence != b.hasSufficientEvidence) {
        return a.hasSufficientEvidence ? -1 : 1;
      }
      final scoreCmp = b.smoothedSuccessScore.compareTo(a.smoothedSuccessScore);
      if (scoreCmp != 0) return scoreCmp;
      final knownCmp = b.knownOutcomes.compareTo(a.knownOutcomes);
      if (knownCmp != 0) return knownCmp;
      return a.strategyId.compareTo(b.strategyId);
    });

    return entries;
  }

  /// Recommends coping strategies ranked by personal evidence when available,
  /// or sensible non-personalized defaults during cold-start (S06.3).
  ///
  /// When [drivingSafeOnly] is true, strictly excludes interactive exercises
  /// that require screen attention while driving.
  static List<StrategyRecommendation> recommendStrategies({
    required List<CopingSession> sessions,
    String? habitContextId,
    bool drivingSafeOnly = false,
    List<String> preferredStrategyIds = const [],
    int minSampleSize = 3,
  }) {
    final candidateOptions = drivingSafeOnly
        ? strategyCatalog.where((o) => o.safeWhileDriving).toList()
        : List<CopingStrategyOption>.from(strategyCatalog);

    final contextPlaybook = habitContextId != null
        ? buildPlaybook(
            sessions,
            habitContextId: habitContextId,
            minSampleSize: minSampleSize,
          )
        : const <CopingPlaybookEntry>[];
    final overallPlaybook = buildPlaybook(
      sessions,
      minSampleSize: minSampleSize,
    );

    final contextById = {for (final e in contextPlaybook) e.strategyId: e};
    final overallById = {for (final e in overallPlaybook) e.strategyId: e};

    // Include custom strategies from sessions when not restricted to driving-safe.
    if (!drivingSafeOnly) {
      final knownCatalogIds = candidateOptions.map((o) => o.id).toSet();
      for (final entry in overallPlaybook) {
        if (!knownCatalogIds.contains(entry.strategyId)) {
          candidateOptions.add(
            CopingStrategyOption(
              id: entry.strategyId,
              name: entry.strategyName,
              shortDescription: 'Your custom coping strategy.',
              instructions: 'Use your personalized strategy as practiced.',
              defaultDurationSeconds: 120,
              category: 'custom',
              safeWhileDriving: false,
            ),
          );
          knownCatalogIds.add(entry.strategyId);
        }
      }
    }

    final preferredSet = preferredStrategyIds.toSet();
    final recommendations = <StrategyRecommendation>[];

    for (var idx = 0; idx < candidateOptions.length; idx++) {
      final option = candidateOptions[idx];
      final ctxEntry = contextById[option.id];
      final allEntry = overallById[option.id];

      final preferredBoost = preferredSet.contains(option.id) ? 0.04 : 0.0;

      if (ctxEntry != null && ctxEntry.hasSufficientEvidence) {
        final reductionBonus =
            ((ctxEntry.averageIntensityReduction ?? 0.0).clamp(0.0, 5.0)) *
            0.01;
        recommendations.add(
          StrategyRecommendation(
            option: option,
            score:
                ctxEntry.smoothedSuccessScore + reductionBonus + preferredBoost,
            isPersonalized: true,
            playbookEntry: ctxEntry,
            reason:
                'In this routine, you stayed nicotine-free in ${ctxEntry.noUseCount} of '
                '${ctxEntry.knownOutcomes} logged sessions.',
          ),
        );
      } else if (allEntry != null && allEntry.hasSufficientEvidence) {
        final reductionBonus =
            ((allEntry.averageIntensityReduction ?? 0.0).clamp(0.0, 5.0)) *
            0.01;
        recommendations.add(
          StrategyRecommendation(
            option: option,
            score:
                (allEntry.smoothedSuccessScore * 0.95) +
                reductionBonus +
                preferredBoost,
            isPersonalized: true,
            playbookEntry: allEntry,
            reason:
                'Across your history, you stayed nicotine-free in ${allEntry.noUseCount} of '
                '${allEntry.knownOutcomes} logged sessions.',
          ),
        );
      } else {
        // Cold-start deterministic default ordering.
        final baseDefaultScore = 0.45 - (idx * 0.01) + preferredBoost;
        final reason = drivingSafeOnly
            ? 'Hands-free, eyes-on-the-road reset safe to use while driving.'
            : (preferredSet.contains(option.id)
                  ? 'Selected as a preferred strategy for this routine.'
                  : 'Suggested starter option while your personal playbook gathers more outcomes.');
        recommendations.add(
          StrategyRecommendation(
            option: option,
            score: baseDefaultScore,
            isPersonalized: false,
            playbookEntry: ctxEntry ?? allEntry,
            reason: reason,
          ),
        );
      }
    }

    recommendations.sort((a, b) {
      if (a.isPersonalized != b.isPersonalized) {
        return a.isPersonalized ? -1 : 1;
      }
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.option.id.compareTo(b.option.id);
    });

    return recommendations;
  }

  /// Detects recurring local 2-hour time-of-day and weekday/weekend patterns,
  /// explicitly separating recorded nicotine use from directly reported cravings (S06.4).
  ///
  /// Never claims medically calibrated probabilities.
  static CravingRadarReport buildCravingRadar({
    required List<PouchEvent> events,
    required List<CopingSession> sessions,
    required List<HabitContext> contexts,
  }) {
    final contextNames = {for (final c in contexts) c.id: c.name};

    final useBuckets = <_RadarBucketKey, _RadarBucketAccum>{};
    var weekdayUseCount = 0;
    var weekendUseCount = 0;

    for (final e in events) {
      if (e.isLegacyAggregate ||
          e.localHour == null ||
          e.localWeekday == null) {
        continue;
      }
      final startHour = (e.localHour!.clamp(0, 23) ~/ 2) * 2;
      final isWeekend = e.localWeekday! >= 6;
      final dayGroup = isWeekend ? 'weekend' : 'weekday';
      if (isWeekend) {
        weekendUseCount += e.quantity;
      } else {
        weekdayUseCount += e.quantity;
      }

      final key = _RadarBucketKey(startHour: startHour, dayGroup: dayGroup);
      final acc = useBuckets.putIfAbsent(key, _RadarBucketAccum.new);
      acc.sampleCount += e.quantity;
      acc.distinctDays.add(e.localDateKey);
      if (e.triggerContextId != null && e.triggerContextId!.isNotEmpty) {
        acc.contextIds.add(e.triggerContextId!);
      }
    }

    final cravingBuckets = <_RadarBucketKey, _RadarBucketAccum>{};
    var weekdayCravingCount = 0;
    var weekendCravingCount = 0;

    for (final s in sessions) {
      final startHour = (s.localHour.clamp(0, 23) ~/ 2) * 2;
      final isWeekend = s.localWeekday >= 6;
      final dayGroup = isWeekend ? 'weekend' : 'weekday';
      if (isWeekend) {
        weekendCravingCount++;
      } else {
        weekdayCravingCount++;
      }

      final key = _RadarBucketKey(startHour: startHour, dayGroup: dayGroup);
      final acc = cravingBuckets.putIfAbsent(key, _RadarBucketAccum.new);
      acc.sampleCount++;
      acc.distinctDays.add(s.localDateKey);
      if (s.habitContextId != null && s.habitContextId!.isNotEmpty) {
        acc.contextIds.add(s.habitContextId!);
      }
    }

    final useWindows = _materializeWindows(
      buckets: useBuckets,
      source: RadarSignalSource.nicotineUse,
      contextNames: contextNames,
    );
    final cravingWindows = _materializeWindows(
      buckets: cravingBuckets,
      source: RadarSignalSource.reportedCraving,
      contextNames: contextNames,
    );

    final weekdayVsWeekendSummary = _buildWeekdayWeekendSummary(
      weekdayUse: weekdayUseCount,
      weekendUse: weekendUseCount,
      weekdayCravings: weekdayCravingCount,
      weekendCravings: weekendCravingCount,
    );

    final evidenceNote = (useWindows.isEmpty && cravingWindows.isEmpty)
        ? 'Log timestamped pouches or craving sessions across multiple days to surface recurring time windows.'
        : 'Windows summarize recurring local time patterns from your logs (separated by recorded use vs. reported cravings) and are not medically calibrated probabilities.';

    return CravingRadarReport(
      usePatterns: useWindows,
      cravingPatterns: cravingWindows,
      weekdayVsWeekendSummary: weekdayVsWeekendSummary,
      evidenceNote: evidenceNote,
    );
  }

  static List<CravingRadarWindow> _materializeWindows({
    required Map<_RadarBucketKey, _RadarBucketAccum> buckets,
    required RadarSignalSource source,
    required Map<String, String> contextNames,
  }) {
    final windows = <CravingRadarWindow>[];
    for (final entry in buckets.entries) {
      final key = entry.key;
      final acc = entry.value;
      final distinctDays = acc.distinctDays.length;
      final level = _evidenceLevelFor(
        sampleCount: acc.sampleCount,
        distinctDays: distinctDays,
      );

      final startStr = '${key.startHour.toString().padLeft(2, '0')}:00';
      final endHour = key.startHour + 2;
      final endStr = '${endHour.toString().padLeft(2, '0')}:00';
      final label = '$startStr–$endStr';

      final sortedContextIds = acc.contextIds.toList()..sort();
      final resolvedNames = sortedContextIds
          .map((id) => contextNames[id] ?? id)
          .toList();

      final sourcePhrase = source == RadarSignalSource.nicotineUse
          ? 'recorded pouch use'
          : 'reported craving session';
      final dayPhrase = key.dayGroup == 'weekend' ? 'weekends' : 'weekdays';

      windows.add(
        CravingRadarWindow(
          windowStartHour: key.startHour,
          windowEndHour: endHour,
          windowLabel: label,
          dayGroup: key.dayGroup,
          source: source,
          sampleCount: acc.sampleCount,
          distinctDays: distinctDays,
          evidenceLevel: level,
          associatedContextIds: sortedContextIds,
          associatedContextNames: resolvedNames,
          explanation:
              '${acc.sampleCount} $sourcePhrase${acc.sampleCount == 1 ? '' : 's'} '
              'across $distinctDays $dayPhrase between $label (${level.label}).',
        ),
      );
    }

    windows.sort((a, b) {
      final levelCmp = b.evidenceLevel.index.compareTo(a.evidenceLevel.index);
      if (levelCmp != 0) return levelCmp;
      final countCmp = b.sampleCount.compareTo(a.sampleCount);
      if (countCmp != 0) return countCmp;
      final dayCmp = a.dayGroup.compareTo(b.dayGroup);
      if (dayCmp != 0) return dayCmp;
      return a.windowStartHour.compareTo(b.windowStartHour);
    });

    return windows;
  }

  static RadarEvidenceLevel _evidenceLevelFor({
    required int sampleCount,
    required int distinctDays,
  }) {
    if (sampleCount >= 4 && distinctDays >= 3) {
      return RadarEvidenceLevel.recurring;
    }
    if (sampleCount >= 2 && distinctDays >= 2) {
      return RadarEvidenceLevel.emerging;
    }
    return RadarEvidenceLevel.insufficient;
  }

  static String _buildWeekdayWeekendSummary({
    required int weekdayUse,
    required int weekendUse,
    required int weekdayCravings,
    required int weekendCravings,
  }) {
    if (weekdayUse == 0 &&
        weekendUse == 0 &&
        weekdayCravings == 0 &&
        weekendCravings == 0) {
      return 'Not enough timestamped weekday or weekend logs yet to compare patterns.';
    }
    return 'Recorded use: $weekdayUse weekday vs. $weekendUse weekend. '
        'Reported cravings: $weekdayCravings weekday vs. $weekendCravings weekend.';
  }
}

class _RadarBucketKey {
  const _RadarBucketKey({required this.startHour, required this.dayGroup});

  final int startHour;
  final String dayGroup;

  @override
  bool operator ==(Object other) =>
      other is _RadarBucketKey &&
      other.startHour == startHour &&
      other.dayGroup == dayGroup;

  @override
  int get hashCode => Object.hash(startHour, dayGroup);
}

class _RadarBucketAccum {
  int sampleCount = 0;
  final Set<String> distinctDays = <String>{};
  final Set<String> contextIds = <String>{};
}
