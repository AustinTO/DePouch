import '../models/coping_models.dart';
import '../models/daily_record.dart';
import '../models/habit_models.dart';
import '../models/plan_models.dart';
import '../models/pouch_event.dart';
import '../models/product_profile.dart';
import '../models/user_profile.dart';
import 'habit_atlas_service.dart';
import 'metrics_engine.dart';

/// Strongly-typed deterministic demo dataset for QA and marketing screenshots (S07.7).
/// Strictly segregated from production user data and contains no premium bypass.
class DemoDataset {
  const DemoDataset({
    required this.referenceLocal,
    required this.profile,
    required this.products,
    required this.events,
    required this.dailyRecords,
    required this.planRevisions,
    required this.dailyTargets,
    required this.habitContexts,
    required this.routineExperiences,
    required this.rehearsals,
    required this.copingSessions,
    required this.setbackReflections,
  });

  final DateTime referenceLocal;
  final UserProfile profile;
  final List<ProductProfile> products;
  final List<PouchEvent> events;
  final Map<String, DailyRecord> dailyRecords;
  final List<PlanRevision> planRevisions;
  final Map<String, DailyTarget> dailyTargets;
  final List<HabitContext> habitContexts;
  final List<RoutineExperience> routineExperiences;
  final List<RehearsalItem> rehearsals;
  final List<CopingSession> copingSessions;
  final List<SetbackReflection> setbackReflections;
}

/// Builds deterministic, coherent demo data for QA and App Store screenshots (S07.7).
class DemoFixtures {
  static final DateTime defaultReferenceLocal = DateTime(2026, 6, 15, 14, 30);

  /// Produces a complete 14-day coherent dataset ending at [referenceLocal].
  static DemoDataset buildCoherentDataset({DateTime? referenceLocal}) {
    final ref = referenceLocal ?? defaultReferenceLocal;
    final todayDate = DateTime(ref.year, ref.month, ref.day);
    final startDate = MetricsEngine.addCalendarDays(todayDate, -13);
    final startUtc = startDate.toUtc();
    final refUtc = ref.toUtc();

    final products = [
      ProductProfile(
        id: 'demo_prod_6mg_mint',
        name: 'Cool Mint 6 mg',
        brand: 'DemoBrand',
        mgPerPouch: 6.0,
        pouchesPerCan: 15,
        canPrice: 6.75,
        currencyCode: 'USD',
        flavor: 'Mint',
        isDefault: false,
        createdAtUtc: startUtc,
        updatedAtUtc: startUtc,
      ),
      ProductProfile(
        id: 'demo_prod_3mg_citrus',
        name: 'Citrus 3 mg',
        brand: 'DemoBrand',
        mgPerPouch: 3.0,
        pouchesPerCan: 15,
        canPrice: 6.00,
        currencyCode: 'USD',
        flavor: 'Citrus',
        isDefault: true,
        createdAtUtc: startUtc,
        updatedAtUtc: refUtc,
      ),
    ];

    final targetQuitDate = MetricsEngine.addCalendarDays(startDate, 42);
    final profile = UserProfile(
      strategy: GoalStrategy.strengthReduction,
      baselinePouchesPerDay: 8,
      baselineMgPerPouch: 6.0,
      baselineCanPrice: 6.75,
      baselinePouchesPerCan: 15,
      currencyCode: 'USD',
      startDate: startDate,
      primaryMotivation: QuitMotivation.freedom,
      motivations: const [
        QuitMotivation.freedom,
        QuitMotivation.oralComfort,
        QuitMotivation.saveMoney,
      ],
      pace: PlanPace.steady,
      taperWeeks: 6,
      targetDateKey: PouchEvent.dateKeyFor(targetQuitDate),
      defaultProductId: products[1].id,
      notificationsEnabled: true,
      dailyCheckinMin: 20 * 60,
      maxDailyNotifications: 3,
      discreetNotifications: true,
      onboardingCompleted: true,
      createdAtUtc: startUtc,
      updatedAtUtc: refUtc,
    );

    final initialRevision = PlanRevision(
      id: 'demo_rev_initial',
      effectiveDateKey: PouchEvent.dateKeyFor(startDate),
      strategy: profile.strategy,
      baselinePouchesPerDay: profile.baselinePouchesPerDay,
      baselineMgPerPouch: profile.baselineMgPerPouch,
      targetDateKey: profile.targetDateKey,
      taperWeeks: profile.taperWeeks,
      pace: profile.pace,
      minIntervalMinutes: 90,
      strengthStepDownEnabled: true,
      rationale: 'Initial 6-week steady reduction plan.',
      source: 'onboarding',
      createdAtUtc: startUtc,
    );

    final schedule = MetricsEngine.generateSchedule(
      revision: initialRevision,
      startDate: startDate,
      horizonDays: 60,
      nowUtc: startUtc,
    );
    final dailyTargets = {for (final t in schedule) t.dateKey: t};

    // 14-day realistic mixed-strength schedule:
    // Day 0..13 where:
    // - Day 4 is untracked (to verify missing-day honesty)
    // - Day 11 & Day 12 are confirmedZero
    // - Day 13 (today) is partial (in progress, 2 pouches logged before 14:30)
    // - Other days are complete with gradual mixed-strength step-down.
    const dayCounts = <int>[7, 7, 6, 6, 0, 6, 5, 5, 5, 4, 3, 0, 0, 2];
    const hourSlots = <int>[8, 10, 13, 15, 17, 19, 21];
    const slotContexts = <String>[
      HabitAtlasService.morningCoffeeId,
      HabitAtlasService.deepWorkId,
      HabitAtlasService.afterMealsId,
      HabitAtlasService.workBreaksId,
      HabitAtlasService.commuteDrivingId,
      HabitAtlasService.afterMealsId,
      HabitAtlasService.boredomScrollingId,
    ];
    const slotLabels = <String>[
      'Morning Coffee',
      'Deep Work',
      'After Meals',
      'Work Breaks',
      'Commute / Driving',
      'After Meals',
      'Boredom / Scrolling',
    ];

    final events = <PouchEvent>[];
    final dailyRecords = <String, DailyRecord>{};
    DateTime? lastPouchUtc;

    for (var dayOffset = 0; dayOffset < 14; dayOffset++) {
      final date = MetricsEngine.addCalendarDays(startDate, dayOffset);
      final key = PouchEvent.dateKeyFor(date);
      final count = dayCounts[dayOffset];

      if (dayOffset == 4) {
        // Explicit untracked day.
        dailyRecords[key] = DailyRecord(
          dateKey: key,
          status: DayTrackingStatus.untracked,
          updatedAtUtc: date.toUtc(),
        );
        continue;
      }

      if (dayOffset == 11 || dayOffset == 12) {
        // Explicit confirmed zero-use days.
        final confirmUtc = DateTime(
          date.year,
          date.month,
          date.day,
          21,
          30,
        ).toUtc();
        dailyRecords[key] = DailyRecord(
          dateKey: key,
          status: DayTrackingStatus.confirmedZero,
          confirmedAtUtc: confirmUtc,
          sleepRating: 4,
          moodRating: 4,
          oralComfortRating: 5,
          concentrationRating: 4,
          notes: 'Confirmed nicotine-free day.',
          updatedAtUtc: confirmUtc,
        );
        continue;
      }

      for (var i = 0; i < count; i++) {
        final hour = hourSlots[i % hourSlots.length];
        final minute = (i * 11 + dayOffset * 3) % 50;
        final localTs = DateTime(date.year, date.month, date.day, hour, minute);
        final utcTs = localTs.toUtc();
        lastPouchUtc = utcTs;

        // Mix 6 mg early in the 14-day window and transition to 3 mg later.
        final useLowerStrength = dayOffset >= 7 || i.isOdd;
        final product = useLowerStrength ? products[1] : products[0];

        events.add(
          PouchEvent(
            id: 'demo_evt_d${dayOffset}_$i',
            occurredAtUtc: utcTs,
            localDateKey: key,
            localHour: hour,
            localWeekday: localTs.weekday,
            tzOffsetMinutes: localTs.timeZoneOffset.inMinutes,
            mgPerPouch: product.mgPerPouch,
            quantity: 1,
            productId: product.id,
            productNameSnapshot: product.name,
            canPriceSnapshot: product.canPrice,
            pouchesPerCanSnapshot: product.pouchesPerCan,
            estimatedCost: product.estimatedCostPerPouch,
            currencyCode: product.currencyCode,
            triggerContextId: slotContexts[i % slotContexts.length],
            triggerLabel: slotLabels[i % slotLabels.length],
            createdAtUtc: utcTs,
            updatedAtUtc: utcTs,
          ),
        );
      }

      final isToday = dayOffset == 13;
      final recordUtc = isToday
          ? refUtc
          : DateTime(date.year, date.month, date.day, 22, 0).toUtc();
      dailyRecords[key] = DailyRecord(
        dateKey: key,
        status: isToday
            ? DayTrackingStatus.partial
            : DayTrackingStatus.complete,
        confirmedAtUtc: isToday ? null : recordUtc,
        sleepRating: isToday ? null : 4,
        moodRating: isToday ? null : (dayOffset >= 8 ? 4 : 3),
        oralComfortRating: isToday ? null : 4,
        concentrationRating: isToday ? null : 4,
        updatedAtUtc: recordUtc,
      );
    }

    final updatedProfile = profile.copyWith(lastKnownPouchAtUtc: lastPouchUtc);

    // Seed 12 default routines and build realistic routine experiences.
    final seededContexts = HabitAtlasService.seedDefaultRoutines(
      nowUtc: startUtc,
    );
    final routineExperiences = <RoutineExperience>[];

    // Morning Coffee: 6 confirmed no-use across 6 distinct days -> Reclaimed.
    for (var d = 6; d <= 11; d++) {
      final date = MetricsEngine.addCalendarDays(startDate, d);
      final ts = DateTime(date.year, date.month, date.day, 8, 15).toUtc();
      routineExperiences.add(
        RoutineExperience(
          id: 'demo_exp_coffee_$d',
          habitContextId: HabitAtlasService.morningCoffeeId,
          occurredAtUtc: ts,
          localDateKey: PouchEvent.dateKeyFor(date),
          nicotineOutcome: NicotineOutcome.noUse,
          cravingIntensity: d < 9 ? 5 : 3,
          difficulty: d < 9 ? 3 : 2,
          copingStrategy: 'cold_water_mint',
          notes: 'Paired coffee with cold water and mint.',
          source: d == 7 ? 'rehearsal' : 'checkin',
          createdAtUtc: ts,
        ),
      );
    }

    // Deep Work: 3 confirmed no-use + 1 used -> Building Confidence.
    for (final entry in <(int, NicotineOutcome, int)>[
      (5, NicotineOutcome.used, 4),
      (8, NicotineOutcome.noUse, 3),
      (10, NicotineOutcome.noUse, 2),
      (12, NicotineOutcome.noUse, 2),
    ]) {
      final date = MetricsEngine.addCalendarDays(startDate, entry.$1);
      final ts = DateTime(date.year, date.month, date.day, 10, 30).toUtc();
      routineExperiences.add(
        RoutineExperience(
          id: 'demo_exp_work_${entry.$1}',
          habitContextId: HabitAtlasService.deepWorkId,
          occurredAtUtc: ts,
          localDateKey: PouchEvent.dateKeyFor(date),
          nicotineOutcome: entry.$2,
          cravingIntensity: entry.$2 == NicotineOutcome.used ? 7 : 4,
          difficulty: entry.$3,
          copingStrategy: 'delay_timer',
          source: 'checkin',
          createdAtUtc: ts,
        ),
      );
    }

    // Commute / Driving: 1 no-use + 1 used -> Practicing.
    for (final entry in <(int, NicotineOutcome, int)>[
      (7, NicotineOutcome.used, 4),
      (11, NicotineOutcome.noUse, 3),
    ]) {
      final date = MetricsEngine.addCalendarDays(startDate, entry.$1);
      final ts = DateTime(date.year, date.month, date.day, 17, 45).toUtc();
      routineExperiences.add(
        RoutineExperience(
          id: 'demo_exp_commute_${entry.$1}',
          habitContextId: HabitAtlasService.commuteDrivingId,
          occurredAtUtc: ts,
          localDateKey: PouchEvent.dateKeyFor(date),
          nicotineOutcome: entry.$2,
          cravingIntensity: 6,
          difficulty: entry.$3,
          copingStrategy: 'hands_free_driving_reset',
          source: 'checkin',
          createdAtUtc: ts,
        ),
      );
    }

    final habitContexts = seededContexts
        .map(
          (ctx) => HabitAtlasService.applyProgressionToContext(
            ctx,
            routineExperiences,
            nowUtc: refUtc,
          ),
        )
        .toList();

    // Freedom Rehearsals: 1 completed earlier, 1 suggested for today.
    final completedRehearsalDate = MetricsEngine.addCalendarDays(startDate, 7);
    final completedRehearsalUtc = DateTime(
      completedRehearsalDate.year,
      completedRehearsalDate.month,
      completedRehearsalDate.day,
      8,
      30,
    ).toUtc();
    final completedRehearsal = RehearsalItem(
      id: 'demo_reh_completed_1',
      templateId: 'reh_coffee_v1',
      habitContextId: HabitAtlasService.morningCoffeeId,
      title: 'First 15 Minutes of Coffee Nicotine-Free',
      description: 'Keep your pouch can in another room while brewing and sipping the first half of your coffee.',
      replacementRitual: 'Drink a full glass of cold water alongside your mug and hold the warm cup with both hands.',
      scheduledDateKey: PouchEvent.dateKeyFor(completedRehearsalDate),
      status: RehearsalStatus.completed,
      outcomeNicotine: NicotineOutcome.noUse,
      cravingIntensity: 5,
      difficulty: 3,
      whatHelped: 'Cold water and keeping the can in the hallway.',
      createdAtUtc: completedRehearsalUtc,
      updatedAtUtc: completedRehearsalUtc,
      completedAtUtc: completedRehearsalUtc,
    );

    final suggestedToday = HabitAtlasService.suggestNextRehearsal(
      contexts: habitContexts,
      experiences: routineExperiences,
      history: [completedRehearsal],
      todayKey: PouchEvent.dateKeyFor(todayDate),
      nowUtc: refUtc,
    );

    final rehearsals = [completedRehearsal, ?suggestedToday];

    // Coping sessions across strategies & recurring hours (for Playbook + Craving Radar).
    final copingSessions = <CopingSession>[];
    final sessionSpecs =
        <(int, int, String, String, String, int, int, int, NicotineOutcome)>[
          (
            2,
            15,
            HabitAtlasService.workBreaksId,
            'physiological_sigh',
            'Physiological Sigh Breathing',
            8,
            4,
            4,
            NicotineOutcome.noUse,
          ),
          (
            5,
            15,
            HabitAtlasService.workBreaksId,
            'physiological_sigh',
            'Physiological Sigh Breathing',
            7,
            3,
            5,
            NicotineOutcome.noUse,
          ),
          (
            8,
            15,
            HabitAtlasService.highStressId,
            'physiological_sigh',
            'Physiological Sigh Breathing',
            8,
            4,
            5,
            NicotineOutcome.noUse,
          ),
          (
            10,
            15,
            HabitAtlasService.workBreaksId,
            'physiological_sigh',
            'Physiological Sigh Breathing',
            6,
            3,
            4,
            NicotineOutcome.noUse,
          ),
          (
            3,
            10,
            HabitAtlasService.deepWorkId,
            'delay_timer',
            '5-Minute Delay Timer',
            7,
            4,
            4,
            NicotineOutcome.noUse,
          ),
          (
            6,
            10,
            HabitAtlasService.deepWorkId,
            'delay_timer',
            '5-Minute Delay Timer',
            8,
            6,
            3,
            NicotineOutcome.used,
          ),
          (
            9,
            10,
            HabitAtlasService.deepWorkId,
            'delay_timer',
            '5-Minute Delay Timer',
            6,
            3,
            4,
            NicotineOutcome.noUse,
          ),
          (
            11,
            10,
            HabitAtlasService.deepWorkId,
            'delay_timer',
            '5-Minute Delay Timer',
            5,
            2,
            5,
            NicotineOutcome.noUse,
          ),
          (
            7,
            17,
            HabitAtlasService.commuteDrivingId,
            'hands_free_driving_reset',
            'Hands-Free Audio/Mental Reset',
            6,
            3,
            4,
            NicotineOutcome.noUse,
          ),
          (
            12,
            20,
            HabitAtlasService.boredomScrollingId,
            'cold_water_mint',
            'Cold Water / Mint Ritual',
            5,
            3,
            4,
            NicotineOutcome.unknown,
          ),
        ];

    for (var i = 0; i < sessionSpecs.length; i++) {
      final spec = sessionSpecs[i];
      final date = MetricsEngine.addCalendarDays(startDate, spec.$1);
      final localTs = DateTime(date.year, date.month, date.day, spec.$2, 10);
      final utcTs = localTs.toUtc();
      copingSessions.add(
        CopingSession(
          id: 'demo_coping_$i',
          startedAtUtc: utcTs,
          completedAtUtc: utcTs.add(const Duration(seconds: 90)),
          localDateKey: PouchEvent.dateKeyFor(date),
          localHour: spec.$2,
          localWeekday: localTs.weekday,
          habitContextId: spec.$3,
          strategyId: spec.$4,
          strategyName: spec.$5,
          durationSeconds: 90,
          completed: true,
          intensityBefore: spec.$6,
          intensityAfter: spec.$7,
          helpfulness: spec.$8,
          subsequentUse: spec.$9,
          createdAtUtc: utcTs,
        ),
      );
    }

    // One supportive setback reflection.
    final setbackDate = MetricsEngine.addCalendarDays(startDate, 6);
    final setbackUtc = DateTime(
      setbackDate.year,
      setbackDate.month,
      setbackDate.day,
      18,
      20,
    ).toUtc();
    final setbackReflections = [
      SetbackReflection(
        id: 'demo_setback_1',
        occurredAtUtc: setbackUtc,
        localDateKey: PouchEvent.dateKeyFor(setbackDate),
        habitContextId: HabitAtlasService.highStressId,
        triggerLabel: 'High Stress',
        whatHappened:
            'Back-to-back afternoon meetings triggered an automatic reach.',
        intensity: 8,
        attemptedCoping: 'delay_timer',
        whatMightHelp:
            'Keep the can out of desk drawers during afternoon blocks.',
        planManageable: 4,
        createdAtUtc: setbackUtc,
      ),
    ];

    return DemoDataset(
      referenceLocal: ref,
      profile: updatedProfile,
      products: products,
      events: events,
      dailyRecords: dailyRecords,
      planRevisions: [initialRevision],
      dailyTargets: dailyTargets,
      habitContexts: habitContexts,
      routineExperiences: routineExperiences,
      rehearsals: rehearsals,
      copingSessions: copingSessions,
      setbackReflections: setbackReflections,
    );
  }
}
