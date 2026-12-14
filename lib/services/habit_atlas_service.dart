import 'dart:math';

import '../models/habit_models.dart';

/// Configurable evidence thresholds for Habit Atlas progression states (S05.3).
class AtlasProgressionThresholds {
  const AtlasProgressionThresholds({
    this.minExperiencesForPracticing = 1,
    this.minNoUseForBuilding = 2,
    this.minDistinctNoUseDaysForReclaimed = 4,
    this.minTotalNoUseForReclaimed = 5,
    this.minRecentNoUseForMaintaining = 8,
    this.recentWindowCount = 10,
    this.recentDipSlipThreshold = 2,
  });

  final int minExperiencesForPracticing;
  final int minNoUseForBuilding;
  final int minDistinctNoUseDaysForReclaimed;
  final int minTotalNoUseForReclaimed;
  final int minRecentNoUseForMaintaining;
  final int recentWindowCount;
  final int recentDipSlipThreshold;
}

/// Transparent evidence breakdown for a single [HabitContext] (S05.2–S05.3).
class HabitEvidenceSummary {
  const HabitEvidenceSummary({
    required this.habitContextId,
    required this.state,
    required this.everReclaimed,
    required this.reclaimedAtUtc,
    required this.totalExperiences,
    required this.noUseCount,
    required this.usedCount,
    required this.unknownCount,
    required this.distinctNoUseDays,
    required this.recentSlipCount,
    required this.averageDifficulty,
    required this.averageCravingIntensity,
    required this.basisExplanation,
  });

  final String habitContextId;
  final HabitProgressionState state;

  /// Preserved even if recent slips cause current confidence to dip.
  final bool everReclaimed;
  final DateTime? reclaimedAtUtc;
  final int totalExperiences;
  final int noUseCount;
  final int usedCount;
  final int unknownCount;
  final int distinctNoUseDays;
  final int recentSlipCount;
  final double? averageDifficulty;
  final double? averageCravingIntensity;

  /// Human-readable basis of the progression status (never claims clinical extinction).
  final String basisExplanation;
}

/// Versioned Freedom Rehearsal template for practical nicotine-free routine
/// experiences and replacement rituals (S05.5).
class RehearsalTemplate {
  const RehearsalTemplate({
    required this.id,
    required this.version,
    required this.habitContextId,
    required this.category,
    required this.title,
    required this.description,
    required this.replacementRitual,
    required this.difficultyLevel,
    this.drivingSafe = true,
  });

  final String id;
  final int version;
  final String habitContextId;
  final String category;
  final String title;
  final String description;
  final String replacementRitual;
  final int difficultyLevel; // 1-5
  final bool drivingSafe;
}

/// Habit Atlas & Freedom Rehearsals domain service (S05.1–S05.3, S05.5–S05.7).
class HabitAtlasService {
  static const String morningCoffeeId = 'routine_morning_coffee';
  static const String commuteDrivingId = 'routine_commute_driving';
  static const String deepWorkId = 'routine_deep_work';
  static const String studyingId = 'routine_studying';
  static const String gamingId = 'routine_gaming';
  static const String afterMealsId = 'routine_after_meals';
  static const String socializingId = 'routine_socializing';
  static const String highStressId = 'routine_high_stress';
  static const String boredomScrollingId = 'routine_boredom_scrolling';
  static const String wakingUpId = 'routine_waking_up';
  static const String workBreaksId = 'routine_work_breaks';
  static const String bedtimeWindDownId = 'routine_bedtime_wind_down';

  /// Seeds the 12 editable routine templates (S05.1).
  static List<HabitContext> seedDefaultRoutines({DateTime? nowUtc}) {
    final ts = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    return [
      HabitContext(
        id: morningCoffeeId,
        name: 'Morning Coffee',
        iconKey: 'coffee',
        category: 'morning',
        importance: 4,
        typicalHours: const [7, 8, 9],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective: 'Enjoy your first cup without reaching for a pouch.',
        preferredStrategies: const ['cold_water_mint', 'delay_timer'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: commuteDrivingId,
        name: 'Commute / Driving',
        iconKey: 'car',
        category: 'transit',
        importance: 4,
        typicalHours: const [8, 9, 17, 18],
        typicalWeekdays: const [1, 2, 3, 4, 5],
        practiceObjective: 'Keep pouches out of arm’s reach and use hands-free cues while driving.',
        preferredStrategies: const ['hands_free_driving_reset'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: deepWorkId,
        name: 'Deep Work',
        iconKey: 'laptop',
        category: 'focus',
        importance: 4,
        typicalHours: const [10, 11, 14, 15],
        typicalWeekdays: const [1, 2, 3, 4, 5],
        practiceObjective: 'Start a 25-minute focus block nicotine-free.',
        preferredStrategies: const ['delay_timer', 'cold_water_mint'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: studyingId,
        name: 'Studying',
        iconKey: 'book',
        category: 'focus',
        importance: 3,
        typicalHours: const [14, 15, 19, 20],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective:
            'Pair study sessions with cold water or sugar-free gum.',
        preferredStrategies: const ['cold_water_mint', 'physiological_sigh'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: gamingId,
        name: 'Gaming',
        iconKey: 'gamepad',
        category: 'leisure',
        importance: 3,
        typicalHours: const [20, 21, 22],
        typicalWeekdays: const [5, 6, 7],
        practiceObjective:
            'Play one full match or session without a pouch on the desk.',
        preferredStrategies: const ['cold_water_mint', 'focus_distraction'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: afterMealsId,
        name: 'After Meals',
        iconKey: 'utensils',
        category: 'daily',
        importance: 4,
        typicalHours: const [12, 13, 18, 19],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective:
            'Replace the post-meal pouch with a mint or brief walk.',
        preferredStrategies: const ['cold_water_mint', 'movement_reset'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: socializingId,
        name: 'Socializing',
        iconKey: 'people',
        category: 'social',
        importance: 4,
        typicalHours: const [18, 19, 20, 21, 22],
        typicalWeekdays: const [5, 6],
        practiceObjective: 'Keep a drink or mint handy during social hangouts.',
        preferredStrategies: const ['personal_motivation', 'delay_timer'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: highStressId,
        name: 'High Stress',
        iconKey: 'bolt',
        category: 'emotional',
        importance: 5,
        typicalHours: const [11, 15, 16],
        typicalWeekdays: const [1, 2, 3, 4, 5],
        practiceObjective: 'Pause for 90 seconds of breathing before deciding.',
        preferredStrategies: const ['physiological_sigh', 'urge_surfing'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: boredomScrollingId,
        name: 'Boredom / Scrolling',
        iconKey: 'phone',
        category: 'leisure',
        importance: 3,
        typicalHours: const [16, 20, 21],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective: 'Stand up or switch tasks for 2 minutes when bored.',
        preferredStrategies: const ['movement_reset', 'focus_distraction'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: wakingUpId,
        name: 'Waking Up',
        iconKey: 'sunrise',
        category: 'morning',
        importance: 4,
        typicalHours: const [6, 7, 8],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective:
            'Delay the first pouch by at least 20 minutes after waking.',
        preferredStrategies: const ['delay_timer', 'cold_water_mint'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: workBreaksId,
        name: 'Work Breaks',
        iconKey: 'pause',
        category: 'focus',
        importance: 3,
        typicalHours: const [10, 15],
        typicalWeekdays: const [1, 2, 3, 4, 5],
        practiceObjective:
            'Take a 2-minute stretch or hydration break instead.',
        preferredStrategies: const ['movement_reset', 'grounding_54321'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
      HabitContext(
        id: bedtimeWindDownId,
        name: 'Bedtime Wind-Down',
        iconKey: 'moon',
        category: 'evening',
        importance: 3,
        typicalHours: const [21, 22, 23],
        typicalWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        practiceObjective: 'Keep the final hour before sleep nicotine-free.',
        preferredStrategies: const ['physiological_sigh', 'urge_surfing'],
        createdAtUtc: ts,
        updatedAtUtc: ts,
      ),
    ];
  }

  /// Versioned catalog of practical nicotine-free routine experiences and
  /// replacement rituals (S05.5).
  static const List<RehearsalTemplate> rehearsalTemplates = [
    RehearsalTemplate(
      id: 'reh_coffee_v1',
      version: 1,
      habitContextId: morningCoffeeId,
      category: 'morning',
      title: 'First 15 Minutes of Coffee Nicotine-Free',
      description: 'Keep your pouch can in another room while brewing and sipping the first half of your coffee.',
      replacementRitual: 'Drink a full glass of cold water alongside your mug and hold the warm cup with both hands.',
      difficultyLevel: 3,
    ),
    RehearsalTemplate(
      id: 'reh_coffee_mint_v1',
      version: 1,
      habitContextId: morningCoffeeId,
      category: 'morning',
      title: 'Coffee + Cinnamon Toothpick or Mint',
      description: 'Finish your morning coffee using a flavored toothpick or strong mint to occupy oral cues.',
      replacementRitual: 'Pair the last half of your coffee with a sugar-free mint or cinnamon toothpick.',
      difficultyLevel: 2,
    ),
    RehearsalTemplate(
      id: 'reh_commute_v1',
      version: 1,
      habitContextId: commuteDrivingId,
      category: 'transit',
      title: 'Hands-Free Commute Without a Can in Reach',
      description: 'Place pouches in the glovebox or bag before starting the engine so autopilot reaching is interrupted.',
      replacementRitual: 'Queue a podcast or playlist before driving and keep sugar-free gum or mints in the cupholder.',
      difficultyLevel: 3,
      drivingSafe: true,
    ),
    RehearsalTemplate(
      id: 'reh_deep_work_v1',
      version: 1,
      habitContextId: deepWorkId,
      category: 'focus',
      title: '25-Minute Nicotine-Free Focus Sprint',
      description: 'Start your next work block without a pouch; delay any urge until the sprint finishes.',
      replacementRitual: 'Keep ice water on your desk and take three slow exhales before opening your main task.',
      difficultyLevel: 2,
    ),
    RehearsalTemplate(
      id: 'reh_studying_v1',
      version: 1,
      habitContextId: studyingId,
      category: 'focus',
      title: 'One Study Chapter Without Nicotine',
      description: 'Complete a single reading or problem set before deciding whether you still want a pouch.',
      replacementRitual:
          'Chew crisp mint gum and stand up to stretch between sections.',
      difficultyLevel: 2,
    ),
    RehearsalTemplate(
      id: 'reh_gaming_v1',
      version: 1,
      habitContextId: gamingId,
      category: 'leisure',
      title: 'First Match Can-Free',
      description: 'Move your can away from the desk before launching your game and play the first round nicotine-free.',
      replacementRitual: 'Keep a cold sparkling drink or mints within reach during loading screens.',
      difficultyLevel: 3,
    ),
    RehearsalTemplate(
      id: 'reh_after_meals_v1',
      version: 1,
      habitContextId: afterMealsId,
      category: 'daily',
      title: '10-Minute Post-Meal Reset',
      description: 'Break the automatic meal-to-pouch link by changing your environment right after eating.',
      replacementRitual: 'Brush your teeth, pop a strong mint, or take a 5-minute walk immediately after clearing your plate.',
      difficultyLevel: 2,
    ),
    RehearsalTemplate(
      id: 'reh_socializing_v1',
      version: 1,
      habitContextId: socializingId,
      category: 'social',
      title: 'First 30 Minutes Socializing Nicotine-Free',
      description: 'Arrive with a simple replacement ready so the first wave of social cues passes smoothly.',
      replacementRitual: 'Hold a cold beverage or keep mints in your pocket for the first half hour.',
      difficultyLevel: 4,
    ),
    RehearsalTemplate(
      id: 'reh_high_stress_v1',
      version: 1,
      habitContextId: highStressId,
      category: 'emotional',
      title: '90-Second Stress Pause',
      description: 'When tension spikes, insert a brief physiological reset before reaching for nicotine.',
      replacementRitual: 'Do 3 physiological sighs (double inhale through nose, long slow exhale) and relax your shoulders.',
      difficultyLevel: 4,
    ),
    RehearsalTemplate(
      id: 'reh_boredom_v1',
      version: 1,
      habitContextId: boredomScrollingId,
      category: 'leisure',
      title: 'Interrupt the Autopilot Scroll',
      description: 'When boredom triggers a reach for a pouch, step away from your screen for 2 minutes.',
      replacementRitual: 'Stand up, get a glass of cold water, and do a 2-minute physical reset.',
      difficultyLevel: 1,
    ),
    RehearsalTemplate(
      id: 'reh_waking_up_v1',
      version: 1,
      habitContextId: wakingUpId,
      category: 'morning',
      title: '20-Minute Morning Delay',
      description: 'Complete your first morning routine step before having any nicotine.',
      replacementRitual: 'Drink cold water, brush your teeth, and get natural daylight for 2 minutes first.',
      difficultyLevel: 3,
    ),
    RehearsalTemplate(
      id: 'reh_work_breaks_v1',
      version: 1,
      habitContextId: workBreaksId,
      category: 'focus',
      title: 'Fresh-Air Break Instead of a Pouch',
      description: 'Use one work break today purely for physical recovery rather than nicotine.',
      replacementRitual: 'Walk to a window or step outside for 3 minutes and notice 5 things around you.',
      difficultyLevel: 1,
    ),
    RehearsalTemplate(
      id: 'reh_bedtime_v1',
      version: 1,
      habitContextId: bedtimeWindDownId,
      category: 'evening',
      title: 'Nicotine-Free Final Hour Before Sleep',
      description: 'Put your can away 60 minutes before bed to support a calmer wind-down.',
      replacementRitual: 'Sip herbal tea or water and try 2 minutes of slow breathing or urge surfing.',
      difficultyLevel: 2,
    ),
  ];

  /// Evaluates evidence-based progression for a [HabitContext] (S05.2–S05.3).
  ///
  /// Missing or [NicotineOutcome.unknown] reports NEVER count as nicotine-free
  /// successes. Historical `everReclaimed` achievement is preserved even if
  /// recent slips cause current confidence to dip.
  static HabitEvidenceSummary evaluateProgression(
    HabitContext context,
    List<RoutineExperience> experiences, {
    AtlasProgressionThresholds thresholds = const AtlasProgressionThresholds(),
  }) {
    final matching =
        experiences.where((e) => e.habitContextId == context.id).toList()
          ..sort((a, b) => a.occurredAtUtc.compareTo(b.occurredAtUtc));

    var noUseCount = 0;
    var usedCount = 0;
    var unknownCount = 0;
    final distinctNoUseDates = <String>{};
    DateTime? reachedReclaimedUtc = context.reclaimedAtUtc;

    final known = <RoutineExperience>[];
    final difficulties = <int>[];
    final intensities = <int>[];

    for (final exp in matching) {
      if (exp.difficulty != null) difficulties.add(exp.difficulty!);
      if (exp.cravingIntensity != null) intensities.add(exp.cravingIntensity!);

      switch (exp.nicotineOutcome) {
        case NicotineOutcome.noUse:
          noUseCount++;
          distinctNoUseDates.add(exp.localDateKey);
          known.add(exp);
          if (reachedReclaimedUtc == null &&
              noUseCount >= thresholds.minTotalNoUseForReclaimed &&
              distinctNoUseDates.length >=
                  thresholds.minDistinctNoUseDaysForReclaimed) {
            reachedReclaimedUtc = exp.occurredAtUtc;
          }
        case NicotineOutcome.used:
          usedCount++;
          known.add(exp);
        case NicotineOutcome.unknown:
          unknownCount++;
      }
    }

    final distinctNoUseDays = distinctNoUseDates.length;
    final knownCount = known.length;
    final avgDifficulty = difficulties.isEmpty
        ? null
        : difficulties.reduce((a, b) => a + b) / difficulties.length;
    final avgCravingIntensity = intensities.isEmpty
        ? null
        : intensities.reduce((a, b) => a + b) / intensities.length;

    // Inspect recent known experiences (never treating unknown as success or failure).
    final recentSliceForSlips = known.length <= 5
        ? known
        : known.sublist(known.length - 5);
    final recentSlipCount = recentSliceForSlips
        .where((e) => e.nicotineOutcome == NicotineOutcome.used)
        .length;

    final recentWindow = known.length <= thresholds.recentWindowCount
        ? known
        : known.sublist(known.length - thresholds.recentWindowCount);
    final recentWindowNoUse = recentWindow
        .where((e) => e.nicotineOutcome == NicotineOutcome.noUse)
        .length;

    final meetsReclaimedThreshold =
        noUseCount >= thresholds.minTotalNoUseForReclaimed &&
        distinctNoUseDays >= thresholds.minDistinctNoUseDaysForReclaimed;
    final everReclaimed = context.everReclaimed || meetsReclaimedThreshold;

    HabitProgressionState computedState;
    String explanation;

    if (knownCount == 0) {
      if (everReclaimed) {
        computedState = HabitProgressionState.buildingConfidence;
        explanation = 'Previously reclaimed; log confirmed nicotine-free experiences to refresh current confidence.';
      } else if (unknownCount > 0 ||
          context.progressionState == HabitProgressionState.identified) {
        computedState = HabitProgressionState.identified;
        explanation = unknownCount > 0
            ? 'Recognized routine with $unknownCount unconfirmed report${unknownCount == 1 ? '' : 's'}. Unknown reports are not counted as nicotine-free successes.'
            : 'Recognized as a recurring cue. Log your first confirmed experience to begin practicing.';
      } else {
        computedState = HabitProgressionState.discovering;
        explanation = 'No confirmed experiences logged yet. Record how this routine goes to build evidence.';
      }
    } else if (meetsReclaimedThreshold) {
      if (recentSlipCount >= thresholds.recentDipSlipThreshold) {
        computedState = HabitProgressionState.buildingConfidence;
        explanation =
            'Previously reclaimed ($noUseCount confirmed nicotine-free across $distinctNoUseDays days), '
            'with $recentSlipCount recent slips. Historical achievement is preserved while you rebuild steady confidence.';
      } else if (noUseCount >= thresholds.minRecentNoUseForMaintaining &&
          recentWindowNoUse >= thresholds.minRecentNoUseForMaintaining &&
          recentSlipCount == 0) {
        computedState = HabitProgressionState.maintaining;
        explanation =
            'Sustained confidence: $noUseCount confirmed nicotine-free experiences across '
            '$distinctNoUseDays separate days with $recentWindowNoUse nicotine-free in recent logs. '
            'Reflects recorded practice rather than permanent clinical extinction.';
      } else {
        computedState = HabitProgressionState.reclaimed;
        explanation =
            'Reclaimed based on $noUseCount confirmed nicotine-free experiences across '
            '$distinctNoUseDays separate days (requires ${thresholds.minTotalNoUseForReclaimed} '
            'across ${thresholds.minDistinctNoUseDaysForReclaimed} days). Reflects consistent personal practice, not clinical extinction.';
      }
    } else if (noUseCount >= thresholds.minNoUseForBuilding) {
      computedState = HabitProgressionState.buildingConfidence;
      final remainingTotal = max(
        0,
        thresholds.minTotalNoUseForReclaimed - noUseCount,
      );
      final remainingDays = max(
        0,
        thresholds.minDistinctNoUseDaysForReclaimed - distinctNoUseDays,
      );
      explanation =
          'Building confidence with $noUseCount confirmed nicotine-free experiences across '
          '$distinctNoUseDays day${distinctNoUseDays == 1 ? '' : 's'}. '
          'Needs $remainingTotal more nicotine-free log${remainingTotal == 1 ? '' : 's'} '
          'and $remainingDays more distinct day${remainingDays == 1 ? '' : 's'} to reach Reclaimed.';
    } else if (knownCount >= thresholds.minExperiencesForPracticing) {
      computedState = HabitProgressionState.practicing;
      explanation =
          'Actively practicing ($noUseCount nicotine-free, $usedCount used). '
          'Reach ${thresholds.minNoUseForBuilding} confirmed nicotine-free experiences to advance to Building Confidence.';
    } else {
      computedState = HabitProgressionState.identified;
      explanation =
          'Identified routine with $knownCount confirmed log. Keep practicing to build evidence.';
    }

    if (unknownCount > 0 && knownCount > 0) {
      explanation =
          '$explanation ($unknownCount unknown report${unknownCount == 1 ? '' : 's'} excluded from success counts.)';
    }

    return HabitEvidenceSummary(
      habitContextId: context.id,
      state: computedState,
      everReclaimed: everReclaimed,
      reclaimedAtUtc: everReclaimed ? reachedReclaimedUtc : null,
      totalExperiences: matching.length,
      noUseCount: noUseCount,
      usedCount: usedCount,
      unknownCount: unknownCount,
      distinctNoUseDays: distinctNoUseDays,
      recentSlipCount: recentSlipCount,
      averageDifficulty: avgDifficulty,
      averageCravingIntensity: avgCravingIntensity,
      basisExplanation: explanation,
    );
  }

  /// Returns an updated [HabitContext] with progression state and preserved
  /// `everReclaimed` status derived from [experiences].
  static HabitContext applyProgressionToContext(
    HabitContext context,
    List<RoutineExperience> experiences, {
    AtlasProgressionThresholds thresholds = const AtlasProgressionThresholds(),
    DateTime? nowUtc,
  }) {
    final summary = evaluateProgression(
      context,
      experiences,
      thresholds: thresholds,
    );
    return context.copyWith(
      progressionState: summary.state,
      everReclaimed: summary.everReclaimed,
      reclaimedAtUtc: summary.reclaimedAtUtc,
      updatedAtUtc: (nowUtc ?? DateTime.now().toUtc()).toUtc(),
    );
  }

  /// Selects an achievable next [RehearsalItem] for [todayKey] (S05.5–S05.6).
  ///
  /// - Avoids duplicating active (`suggested`/`accepted`) or `completed` rehearsals on [todayKey].
  /// - Avoids repeatedly recommending the hardest trigger when it has repeated recent slips.
  /// - Deterministic given identical inputs.
  static RehearsalItem? suggestNextRehearsal({
    required List<HabitContext> contexts,
    required List<RoutineExperience> experiences,
    required List<RehearsalItem> history,
    required String todayKey,
    DateTime? nowUtc,
  }) {
    final activeContexts = contexts.where((c) => c.isActive).toList();
    if (activeContexts.isEmpty) return null;

    // Exclude contexts that already have a suggested, accepted, or completed rehearsal today.
    final busyTodayIds = history
        .where(
          (r) =>
              r.scheduledDateKey == todayKey &&
              (r.status == RehearsalStatus.suggested ||
                  r.status == RehearsalStatus.accepted ||
                  r.status == RehearsalStatus.completed),
        )
        .map((r) => r.habitContextId)
        .toSet();

    final candidates = activeContexts
        .where((c) => !busyTodayIds.contains(c.id))
        .toList();
    if (candidates.isEmpty) return null;

    final recentlySkippedContextIds =
        history.where((r) => r.status == RehearsalStatus.skipped).toList()
          ..sort((a, b) => b.updatedAtUtc.compareTo(a.updatedAtUtc));
    final lastSkippedContextId = recentlySkippedContextIds.isNotEmpty
        ? recentlySkippedContextIds.first.habitContextId
        : null;

    final scored = <_ScoredContext>[];
    for (final ctx in candidates) {
      final evidence = evaluateProgression(ctx, experiences);
      final avgDiff = evidence.averageDifficulty ?? 2.5;
      var score = 100.0;

      // Prefer achievable routines in early/mid stages over already maintaining ones.
      score += switch (evidence.state) {
        HabitProgressionState.practicing => 20.0,
        HabitProgressionState.buildingConfidence => 18.0,
        HabitProgressionState.identified => 15.0,
        HabitProgressionState.discovering => 10.0,
        HabitProgressionState.reclaimed => -15.0,
        HabitProgressionState.maintaining => -30.0,
      };

      // Avoid repeatedly recommending the hardest trigger with repeated recent slips.
      final isHardTriggerWithSlips =
          (avgDiff >= 4.0 || ctx.importance >= 5) &&
          evidence.recentSlipCount >= 2;
      if (isHardTriggerWithSlips) {
        score -= 60.0;
      } else if (evidence.recentSlipCount >= 2) {
        score -= 25.0;
      }

      // Mild preference for achievable difficulty (lower difficulty = easier momentum win).
      score -= (avgDiff - 2.0) * 6.0;

      // Avoid immediately repeating the most recently skipped routine when alternatives exist.
      if (ctx.id == lastSkippedContextId) {
        score -= 12.0;
      }

      // Mild bonus if this context has never been rehearsed yet.
      final priorRehearsalsForCtx = history
          .where((r) => r.habitContextId == ctx.id)
          .length;
      if (priorRehearsalsForCtx == 0) {
        score += 5.0;
      }

      scored.add(_ScoredContext(context: ctx, score: score));
    }

    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      return a.context.id.compareTo(b.context.id);
    });

    final chosen = scored.first.context;
    final template = _selectTemplateForContext(chosen, history);
    final ts = (nowUtc ?? DateTime.now().toUtc()).toUtc();

    return RehearsalItem(
      id: 'reh_${chosen.id}_${todayKey}_${history.length + 1}',
      templateId: template.id,
      habitContextId: chosen.id,
      title: template.title,
      description: template.description,
      replacementRitual: template.replacementRitual,
      scheduledDateKey: todayKey,
      status: RehearsalStatus.suggested,
      outcomeNicotine: NicotineOutcome.unknown,
      createdAtUtc: ts,
      updatedAtUtc: ts,
    );
  }

  /// Records optional completion feedback for a rehearsal and produces a
  /// corresponding [RoutineExperience] to feed back into Atlas & Planner (S05.7).
  ///
  /// A skipped or unanswered rehearsal keeps [NicotineOutcome.unknown] and
  /// never fabricates a success or failure.
  static (RehearsalItem, RoutineExperience?) recordRehearsalOutcome({
    required RehearsalItem rehearsal,
    required RehearsalStatus status,
    NicotineOutcome outcome = NicotineOutcome.unknown,
    int? cravingIntensity,
    int? difficulty,
    String? whatHelped,
    DateTime? nowUtc,
  }) {
    final ts = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final effectiveOutcome = status == RehearsalStatus.completed
        ? outcome
        : NicotineOutcome.unknown;

    final updatedRehearsal = rehearsal.copyWith(
      status: status,
      outcomeNicotine: effectiveOutcome,
      cravingIntensity: cravingIntensity,
      difficulty: difficulty,
      whatHelped: whatHelped,
      updatedAtUtc: ts,
      completedAtUtc: status == RehearsalStatus.completed
          ? ts
          : rehearsal.completedAtUtc,
    );

    if (status != RehearsalStatus.completed) {
      return (updatedRehearsal, null);
    }

    final experience = RoutineExperience(
      id: 'exp_from_${rehearsal.id}',
      habitContextId: rehearsal.habitContextId,
      occurredAtUtc: ts,
      localDateKey: rehearsal.scheduledDateKey,
      nicotineOutcome: effectiveOutcome,
      cravingIntensity: cravingIntensity,
      difficulty: difficulty,
      copingStrategy: whatHelped,
      notes: 'Freedom Rehearsal: ${rehearsal.title}',
      source: 'rehearsal',
      createdAtUtc: ts,
    );

    return (updatedRehearsal, experience);
  }

  static RehearsalTemplate _selectTemplateForContext(
    HabitContext context,
    List<RehearsalItem> history,
  ) {
    final exactMatches = rehearsalTemplates
        .where((t) => t.habitContextId == context.id)
        .toList();
    final pool = exactMatches.isNotEmpty
        ? exactMatches
        : rehearsalTemplates
              .where((t) => t.category == context.category)
              .toList();

    if (pool.isEmpty) {
      return RehearsalTemplate(
        id: 'reh_custom_${context.id}_v1',
        version: 1,
        habitContextId: context.id,
        category: context.category,
        title: '${context.name}: 10-Minute Nicotine-Free Trial',
        description:
            context.practiceObjective ??
            'Navigate ${context.name} for 10 minutes without reaching for a pouch.',
        replacementRitual: 'Drink cold water, take three slow exhales, or use a sugar-free mint.',
        difficultyLevel: 2,
      );
    }

    final usedTemplateCounts = <String, int>{};
    for (final item in history) {
      usedTemplateCounts[item.templateId] =
          (usedTemplateCounts[item.templateId] ?? 0) + 1;
    }

    final sortedPool = List<RehearsalTemplate>.from(pool)
      ..sort((a, b) {
        final countCmp = (usedTemplateCounts[a.id] ?? 0).compareTo(
          usedTemplateCounts[b.id] ?? 0,
        );
        if (countCmp != 0) return countCmp;
        final diffCmp = a.difficultyLevel.compareTo(b.difficultyLevel);
        if (diffCmp != 0) return diffCmp;
        return a.id.compareTo(b.id);
      });
    return sortedPool.first;
  }
}

class _ScoredContext {
  const _ScoredContext({required this.context, required this.score});

  final HabitContext context;
  final double score;
}
