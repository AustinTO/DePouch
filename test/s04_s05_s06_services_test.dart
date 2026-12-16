import 'package:depouch/models/coping_models.dart';
import 'package:depouch/models/daily_record.dart';
import 'package:depouch/models/habit_models.dart';
import 'package:depouch/models/plan_models.dart';
import 'package:depouch/models/pouch_event.dart';
import 'package:depouch/models/user_profile.dart';
import 'package:depouch/services/adaptive_planner_service.dart';
import 'package:depouch/services/craving_intelligence_service.dart';
import 'package:depouch/services/demo_fixtures.dart';
import 'package:depouch/services/habit_atlas_service.dart';
import 'package:depouch/services/metrics_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseNowLocal = DateTime(2026, 6, 15, 14, 0);
  final baseNowUtc = baseNowLocal.toUtc();
  final baseStartDate = DateTime(2026, 6, 1);

  UserProfile makeProfile({
    GoalStrategy strategy = GoalStrategy.gradualReduction,
    int baselinePouches = 10,
    PlanPace pace = PlanPace.steady,
    int taperWeeks = 6,
  }) {
    return UserProfile(
      strategy: strategy,
      baselinePouchesPerDay: baselinePouches,
      baselineMgPerPouch: 6.0,
      baselineCanPrice: 6.0,
      baselinePouchesPerCan: 15,
      currencyCode: 'USD',
      startDate: baseStartDate,
      primaryMotivation: QuitMotivation.freedom,
      pace: pace,
      taperWeeks: taperWeeks,
      targetDateKey: PouchEvent.dateKeyFor(
        MetricsEngine.addCalendarDays(baseStartDate, taperWeeks * 7),
      ),
      createdAtUtc: baseStartDate.toUtc(),
      updatedAtUtc: baseNowUtc,
    );
  }

  DaySummary makeDaySummary({
    required DateTime date,
    required int pouchCount,
    required DayTrackingStatus status,
    int? targetPouches = 6,
    int baselinePouches = 10,
    bool hasOtherNicotine = false,
    bool isTodayOrFuture = false,
  }) {
    return DaySummary(
      dateKey: PouchEvent.dateKeyFor(date),
      pouchCount: pouchCount,
      labeledMg: pouchCount * 6.0,
      actualEstimatedSpend: pouchCount * 0.4,
      status: status,
      targetPouches: targetPouches,
      targetMg: targetPouches != null ? targetPouches * 6.0 : null,
      baselinePouches: baselinePouches,
      baselineMg: baselinePouches * 6.0,
      baselineDailySpend: baselinePouches * 0.4,
      hasOtherNicotine: hasOtherNicotine,
      isTodayOrFuture: isTodayOrFuture,
    );
  }

  group('S04 AdaptivePlannerService', () {
    test('enforces minimum confirmed days threshold (missing data yields no proposals)', () {
      final profile = makeProfile();
      // Only 3 confirmed tracked days in the last 7 days (< 4 threshold).
      final summaries = List.generate(7, (i) {
        final date = MetricsEngine.addCalendarDays(baseNowLocal, -(6 - i));
        final isConfirmed = i < 3;
        return makeDaySummary(
          date: date,
          pouchCount: isConfirmed ? 9 : 0,
          status: isConfirmed
              ? DayTrackingStatus.complete
              : DayTrackingStatus.untracked,
          targetPouches: 6,
          isTodayOrFuture: i == 6,
        );
      });

      final readiness = AdaptivePlannerService.checkEvidenceReadiness(
        summaries: summaries,
        nowLocal: baseNowLocal,
      );
      expect(readiness.hasSufficientEvidence, isFalse);
      expect(readiness.confirmedDaysInWindow, 3);

      final proposals = AdaptivePlannerService.evaluateRecommendations(
        profile: profile,
        summaries: summaries,
        copingSessions: const [],
        experiences: const [],
        setbacks: const [],
        revisions: const [],
        nowLocal: baseNowLocal,
      );
      expect(proposals, isEmpty);
    });

    test(
      'proposes extendGoalDate and maintainTarget on repeated over-target days',
      () {
        final profile = makeProfile(
          pace: PlanPace.ambitious,
          baselinePouches: 10,
        );
        final summaries = List.generate(7, (i) {
          final date = MetricsEngine.addCalendarDays(baseNowLocal, -(6 - i));
          final over = i < 4;
          return makeDaySummary(
            date: date,
            pouchCount: over ? 8 : 6,
            status: DayTrackingStatus.complete,
            targetPouches: 6,
            isTodayOrFuture: i == 6,
          );
        });

        final proposals = AdaptivePlannerService.evaluateRecommendations(
          profile: profile,
          summaries: summaries,
          copingSessions: const [],
          experiences: const [],
          setbacks: const [],
          revisions: const [],
          nowLocal: baseNowLocal,
        );

        expect(
          proposals.any((p) => p.type == ProposalType.extendGoalDate),
          isTrue,
        );
        expect(
          proposals.any((p) => p.type == ProposalType.maintainTarget),
          isTrue,
        );

        final extendProposal = proposals.firstWhere(
          (p) => p.type == ProposalType.extendGoalDate,
        );
        final (
          updatedProfile,
          newRev,
          futureTargets,
        ) = AdaptivePlannerService.applyAcceptedProposal(
          extendProposal,
          profile,
          const [],
          baseNowLocal,
        );

        expect(updatedProfile.taperWeeks, greaterThan(profile.taperWeeks));
        expect(updatedProfile.pace, PlanPace.steady);
        expect(newRev.source, 'adaptive_accepted');
        expect(newRev.effectiveDateKey, PouchEvent.dateKeyFor(baseNowLocal));

        // Historical targets before today must never be emitted or modified.
        final todayKey = PouchEvent.dateKeyFor(baseNowLocal);
        expect(futureTargets, isNotEmpty);
        expect(
          futureTargets.every((t) => t.dateKey.compareTo(todayKey) >= 0),
          isTrue,
        );
        // Targets must never exceed baseline.
        expect(
          futureTargets.every(
            (t) => t.targetPouches <= profile.baselinePouchesPerDay,
          ),
          isTrue,
        );
      },
    );

    test('applyAcceptedProposal for maintainTarget holds target for 7 days and stays <= baseline', () {
      final profile = makeProfile(baselinePouches: 10);
      final proposal = PlanProposal(
        id: 'prop_hold',
        createdAtUtc: baseNowUtc,
        type: ProposalType.maintainTarget,
        title: 'Hold Current Target (6/day) for 7 Days',
        explanation: 'Hold steady to stabilize.',
        evidenceSummary: 'Strained adherence',
        payload: const {'holdDays': 7, 'holdTargetPouches': 6},
      );

      final (
        _,
        revision,
        targets,
      ) = AdaptivePlannerService.applyAcceptedProposal(
        proposal,
        profile,
        const [],
        baseNowLocal,
        horizonDays: 30,
      );

      expect(revision.effectiveDateKey, PouchEvent.dateKeyFor(baseNowLocal));
      expect(targets.length, 30);
      for (var i = 0; i < 7; i++) {
        expect(targets[i].targetPouches, 6);
      }
      // Monotonically non-increasing and never above baseline.
      for (var i = 1; i < targets.length; i++) {
        expect(
          targets[i].targetPouches,
          lessThanOrEqualTo(targets[i - 1].targetPouches),
        );
        expect(
          targets[i].targetPouches,
          lessThanOrEqualTo(profile.baselinePouchesPerDay),
        );
      }
    });

    test('proposes reviewStrategy when setback manageability <= 2', () {
      final profile = makeProfile(strategy: GoalStrategy.immediateCessation);
      final summaries = List.generate(5, (i) {
        final date = MetricsEngine.addCalendarDays(baseNowLocal, -(4 - i));
        return makeDaySummary(
          date: date,
          pouchCount: 2,
          status: DayTrackingStatus.complete,
          targetPouches: 0,
          isTodayOrFuture: i == 4,
        );
      });
      final setbacks = [
        SetbackReflection(
          id: 'sb_1',
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 1)),
          localDateKey: PouchEvent.dateKeyFor(
            MetricsEngine.addCalendarDays(baseNowLocal, -1),
          ),
          whatHappened: 'Rough workday',
          planManageable: 2,
          createdAtUtc: baseNowUtc,
        ),
      ];

      final proposals = AdaptivePlannerService.evaluateRecommendations(
        profile: profile,
        summaries: summaries,
        copingSessions: const [],
        experiences: const [],
        setbacks: setbacks,
        revisions: const [],
        nowLocal: baseNowLocal,
      );

      final review = proposals.firstWhere(
        (p) => p.type == ProposalType.reviewStrategy,
      );
      expect(
        review.payload['suggestedStrategy'],
        GoalStrategy.gradualReduction.name,
      );
      expect(review.payload['includesSupportResourceNote'], isTrue);

      final (
        updatedProfile,
        _,
        _,
      ) = AdaptivePlannerService.applyAcceptedProposal(
        review,
        profile,
        const [],
        baseNowLocal,
      );
      expect(updatedProfile.strategy, GoalStrategy.gradualReduction);
      expect(updatedProfile.pace, PlanPace.gentle);
    });

    test('proposes practiceEasierRoutine when high-difficulty routine has repeated slips', () {
      final profile = makeProfile();
      final summaries = List.generate(5, (i) {
        final date = MetricsEngine.addCalendarDays(baseNowLocal, -(4 - i));
        return makeDaySummary(
          date: date,
          pouchCount: 5,
          status: DayTrackingStatus.complete,
          targetPouches: 6,
          isTodayOrFuture: i == 4,
        );
      });

      final experiences = [
        RoutineExperience(
          id: 'e1',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 3)),
          localDateKey: PouchEvent.dateKeyFor(
            MetricsEngine.addCalendarDays(baseNowLocal, -3),
          ),
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 5,
          createdAtUtc: baseNowUtc,
        ),
        RoutineExperience(
          id: 'e2',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 1)),
          localDateKey: PouchEvent.dateKeyFor(
            MetricsEngine.addCalendarDays(baseNowLocal, -1),
          ),
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 4,
          createdAtUtc: baseNowUtc,
        ),
      ];

      final proposals = AdaptivePlannerService.evaluateRecommendations(
        profile: profile,
        summaries: summaries,
        copingSessions: const [],
        experiences: experiences,
        setbacks: const [],
        revisions: const [],
        nowLocal: baseNowLocal,
      );

      final practice = proposals.firstWhere(
        (p) => p.type == ProposalType.practiceEasierRoutine,
      );
      expect(
        practice.payload['strugglingHabitContextId'],
        HabitAtlasService.highStressId,
      );
    });

    test('proposes transitionMaintenance after >= 7 consecutive confirmed zero-use days', () {
      final profile = makeProfile(strategy: GoalStrategy.gradualReduction);
      final summaries = List.generate(7, (i) {
        final date = MetricsEngine.addCalendarDays(baseNowLocal, -(6 - i));
        return makeDaySummary(
          date: date,
          pouchCount: 0,
          status: DayTrackingStatus.confirmedZero,
          targetPouches: 1,
          isTodayOrFuture: i == 6,
        );
      });

      final proposals = AdaptivePlannerService.evaluateRecommendations(
        profile: profile,
        summaries: summaries,
        copingSessions: const [],
        experiences: const [],
        setbacks: const [],
        revisions: const [],
        nowLocal: baseNowLocal,
      );

      final maint = proposals.firstWhere(
        (p) => p.type == ProposalType.transitionMaintenance,
      );
      expect(maint.payload['consecutiveZeroDays'], 7);

      final (
        updatedProfile,
        rev,
        targets,
      ) = AdaptivePlannerService.applyAcceptedProposal(
        maint,
        profile,
        const [],
        baseNowLocal,
        horizonDays: 14,
      );
      expect(updatedProfile.strategy, GoalStrategy.postQuitMaintenance);
      expect(rev.strategy, GoalStrategy.postQuitMaintenance);
      expect(targets.every((t) => t.targetPouches == 0), isTrue);
    });
  });

  group('S05 HabitAtlasService', () {
    test('seeds all 12 editable routine templates', () {
      final routines = HabitAtlasService.seedDefaultRoutines(
        nowUtc: baseNowUtc,
      );
      expect(routines.length, 12);
      final names = routines.map((r) => r.name).toSet();
      expect(
        names,
        containsAll([
          'Morning Coffee',
          'Commute / Driving',
          'Deep Work',
          'Studying',
          'Gaming',
          'After Meals',
          'Socializing',
          'High Stress',
          'Boredom / Scrolling',
          'Waking Up',
          'Work Breaks',
          'Bedtime Wind-Down',
        ]),
      );
    });

    test('progression states respect thresholds, ignore unknown as success, and preserve everReclaimed on dip', () {
      final coffee = HabitAtlasService.seedDefaultRoutines(nowUtc: baseNowUtc)
          .firstWhere((r) => r.id == HabitAtlasService.morningCoffeeId);

      // 1. Unknown reports alone never count as successes.
      final unknownOnly = List.generate(
        6,
        (i) => RoutineExperience(
          id: 'u_$i',
          habitContextId: coffee.id,
          occurredAtUtc: baseNowUtc.subtract(Duration(days: 6 - i)),
          localDateKey: PouchEvent.dateKeyFor(
            MetricsEngine.addCalendarDays(baseNowLocal, -(6 - i)),
          ),
          nicotineOutcome: NicotineOutcome.unknown,
          createdAtUtc: baseNowUtc,
        ),
      );
      final unknownSummary = HabitAtlasService.evaluateProgression(
        coffee,
        unknownOnly,
      );
      expect(unknownSummary.noUseCount, 0);
      expect(unknownSummary.unknownCount, 6);
      expect(unknownSummary.everReclaimed, isFalse);
      expect(unknownSummary.state, HabitProgressionState.identified);

      // 2. Five no-use experiences on only 2 distinct days -> buildingConfidence, NOT reclaimed.
      final clusteredNoUse = List.generate(
        5,
        (i) => RoutineExperience(
          id: 'c_$i',
          habitContextId: coffee.id,
          occurredAtUtc: baseNowUtc.subtract(Duration(hours: 48 - i * 4)),
          localDateKey: i < 3 ? '2026-06-13' : '2026-06-14',
          nicotineOutcome: NicotineOutcome.noUse,
          createdAtUtc: baseNowUtc,
        ),
      );
      final clusteredSummary = HabitAtlasService.evaluateProgression(
        coffee,
        clusteredNoUse,
      );
      expect(clusteredSummary.noUseCount, 5);
      expect(clusteredSummary.distinctNoUseDays, 2);
      expect(clusteredSummary.state, HabitProgressionState.buildingConfidence);
      expect(clusteredSummary.everReclaimed, isFalse);

      // 3. Five no-use across 4 distinct days -> reclaimed & everReclaimed == true.
      final reclaimedExps = List.generate(5, (i) {
        final dayOffset = i < 4 ? i : 3;
        final date = MetricsEngine.addCalendarDays(
          baseNowLocal,
          -(10 - dayOffset),
        );
        return RoutineExperience(
          id: 'r_$i',
          habitContextId: coffee.id,
          occurredAtUtc: DateTime(
            date.year,
            date.month,
            date.day,
            8 + (i % 2),
          ).toUtc(),
          localDateKey: PouchEvent.dateKeyFor(date),
          nicotineOutcome: NicotineOutcome.noUse,
          createdAtUtc: baseNowUtc,
        );
      });
      final reclaimedSummary = HabitAtlasService.evaluateProgression(
        coffee,
        reclaimedExps,
      );
      expect(reclaimedSummary.state, HabitProgressionState.reclaimed);
      expect(reclaimedSummary.everReclaimed, isTrue);

      // 4. Subsequent recent slips dip current state back to buildingConfidence,
      //    while preserving everReclaimed == true!
      final withRecentSlips = [
        ...reclaimedExps,
        RoutineExperience(
          id: 'slip_1',
          habitContextId: coffee.id,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 2)),
          localDateKey: '2026-06-13',
          nicotineOutcome: NicotineOutcome.used,
          createdAtUtc: baseNowUtc,
        ),
        RoutineExperience(
          id: 'slip_2',
          habitContextId: coffee.id,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 1)),
          localDateKey: '2026-06-14',
          nicotineOutcome: NicotineOutcome.used,
          createdAtUtc: baseNowUtc,
        ),
      ];
      final dippedSummary = HabitAtlasService.evaluateProgression(
        coffee,
        withRecentSlips,
      );
      expect(dippedSummary.state, HabitProgressionState.buildingConfidence);
      expect(dippedSummary.everReclaimed, isTrue);

      // 5. 8+ recent no-use with 0 recent slips -> maintaining.
      final maintainingExps = List.generate(9, (i) {
        final date = MetricsEngine.addCalendarDays(baseNowLocal, -(9 - i));
        return RoutineExperience(
          id: 'm_$i',
          habitContextId: coffee.id,
          occurredAtUtc: DateTime(
            date.year,
            date.month,
            date.day,
            8,
            0,
          ).toUtc(),
          localDateKey: PouchEvent.dateKeyFor(date),
          nicotineOutcome: NicotineOutcome.noUse,
          createdAtUtc: baseNowUtc,
        );
      });
      final maintainingSummary = HabitAtlasService.evaluateProgression(
        coffee,
        maintainingExps,
      );
      expect(maintainingSummary.state, HabitProgressionState.maintaining);
      expect(maintainingSummary.everReclaimed, isTrue);
    });

    test('suggestNextRehearsal avoids hardest trigger with repeated slips and avoids duplicating today', () {
      final routines = HabitAtlasService.seedDefaultRoutines(
        nowUtc: baseNowUtc,
      );
      final subset = routines
          .where(
            (r) =>
                r.id == HabitAtlasService.highStressId ||
                r.id == HabitAtlasService.deepWorkId ||
                r.id == HabitAtlasService.workBreaksId,
          )
          .toList();

      // High Stress has repeated slips + difficulty 5.
      final experiences = [
        RoutineExperience(
          id: 'hs_1',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 2)),
          localDateKey: '2026-06-13',
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 5,
          createdAtUtc: baseNowUtc,
        ),
        RoutineExperience(
          id: 'hs_2',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: baseNowUtc.subtract(const Duration(days: 1)),
          localDateKey: '2026-06-14',
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 5,
          createdAtUtc: baseNowUtc,
        ),
      ];

      final todayKey = PouchEvent.dateKeyFor(baseNowLocal);
      final firstSuggestion = HabitAtlasService.suggestNextRehearsal(
        contexts: subset,
        experiences: experiences,
        history: const [],
        todayKey: todayKey,
        nowUtc: baseNowUtc,
      );

      expect(firstSuggestion, isNotNull);
      expect(
        firstSuggestion!.habitContextId,
        isNot(HabitAtlasService.highStressId),
      );

      // Once that routine has an active rehearsal today, next suggestion picks a different routine.
      final secondSuggestion = HabitAtlasService.suggestNextRehearsal(
        contexts: subset,
        experiences: experiences,
        history: [firstSuggestion.copyWith(status: RehearsalStatus.accepted)],
        todayKey: todayKey,
        nowUtc: baseNowUtc,
      );
      expect(secondSuggestion, isNotNull);
      expect(
        secondSuggestion!.habitContextId,
        isNot(firstSuggestion.habitContextId),
      );
    });

    test('recordRehearsalOutcome keeps skipped rehearsal unknown without fabricating experience', () {
      final reh = RehearsalItem(
        id: 'reh_1',
        templateId: 'reh_deep_work_v1',
        habitContextId: HabitAtlasService.deepWorkId,
        title: 'Focus Sprint',
        description: 'Desc',
        replacementRitual: 'Cold water',
        scheduledDateKey: '2026-06-15',
        createdAtUtc: baseNowUtc,
        updatedAtUtc: baseNowUtc,
      );

      final (skipped, skippedExp) = HabitAtlasService.recordRehearsalOutcome(
        rehearsal: reh,
        status: RehearsalStatus.skipped,
        outcome:
            NicotineOutcome.noUse, // must still remain unknown when skipped
        nowUtc: baseNowUtc,
      );
      expect(skipped.status, RehearsalStatus.skipped);
      expect(skipped.outcomeNicotine, NicotineOutcome.unknown);
      expect(skippedExp, isNull);
    });
  });

  group('S06 CravingIntelligenceService', () {
    test('catalog marks hands-free driving reset safeWhileDriving and interactive exercises false', () {
      final catalog = CravingIntelligenceService.strategyCatalog;
      expect(catalog.length, 13);

      final drivingSafe = catalog.where((c) => c.safeWhileDriving).toList();
      expect(drivingSafe, isNotEmpty);
      expect(
        drivingSafe.any((c) => c.id == 'hands_free_driving_reset'),
        isTrue,
      );

      final interactiveIds = [
        'physiological_sigh',
        'delay_timer',
        'grounding_54321',
        'movement_reset',
        'focus_distraction',
        'tactile_unravel',
      ];
      for (final id in interactiveIds) {
        final opt = CravingIntelligenceService.findStrategyById(id);
        expect(opt, isNotNull);
        expect(opt!.safeWhileDriving, isFalse);
      }
    });

    test('buildPlaybook computes smoothed score and never treats unknown outcomes as failure', () {
      final sessions = [
        // 3 noUse + 2 unknown -> knownOutcomes = 3, smoothed = (3+1)/(3+2) = 0.8
        for (var i = 0; i < 3; i++)
          CopingSession(
            id: 's_ok_$i',
            startedAtUtc: baseNowUtc.subtract(Duration(days: 5 - i)),
            localDateKey: '2026-06-1${i + 1}',
            localHour: 10,
            localWeekday: 2,
            habitContextId: HabitAtlasService.deepWorkId,
            strategyId: 'physiological_sigh',
            strategyName: 'Physiological Sigh Breathing',
            completed: true,
            intensityBefore: 8,
            intensityAfter: 4,
            helpfulness: 5,
            subsequentUse: NicotineOutcome.noUse,
            createdAtUtc: baseNowUtc,
          ),
        for (var i = 0; i < 2; i++)
          CopingSession(
            id: 's_unk_$i',
            startedAtUtc: baseNowUtc.subtract(Duration(days: 2 - i)),
            localDateKey: '2026-06-1${i + 4}',
            localHour: 10,
            localWeekday: 3,
            habitContextId: HabitAtlasService.deepWorkId,
            strategyId: 'physiological_sigh',
            strategyName: 'Physiological Sigh Breathing',
            completed: true,
            subsequentUse: NicotineOutcome.unknown,
            createdAtUtc: baseNowUtc,
          ),
      ];

      final playbook = CravingIntelligenceService.buildPlaybook(
        sessions,
        habitContextId: HabitAtlasService.deepWorkId,
        minSampleSize: 3,
      );

      expect(playbook.length, 1);
      final entry = playbook.first;
      expect(entry.totalSessions, 5);
      expect(entry.knownOutcomes, 3);
      expect(entry.noUseCount, 3);
      expect(entry.usedCount, 0);
      expect(entry.unknownCount, 2);
      expect(entry.hasSufficientEvidence, isTrue);
      expect(entry.smoothedSuccessScore, closeTo(4.0 / 5.0, 0.0001));
      expect(entry.averageIntensityReduction, closeTo(4.0, 0.0001));
      expect(entry.limitationNote, contains('not a clinical'));
      expect(entry.limitationNote, contains('unknown'));
    });

    test('recommendStrategies supports cold-start, contextual personalization, and drivingSafeOnly', () {
      // Cold-start.
      final coldStart = CravingIntelligenceService.recommendStrategies(
        sessions: const [],
      );
      expect(coldStart, isNotEmpty);
      expect(coldStart.every((r) => !r.isPersonalized), isTrue);

      // Driving-safe filter.
      final drivingOnly = CravingIntelligenceService.recommendStrategies(
        sessions: const [],
        drivingSafeOnly: true,
      );
      expect(drivingOnly, isNotEmpty);
      expect(drivingOnly.every((r) => r.option.safeWhileDriving), isTrue);

      // Personalized ranking based on context history.
      final sessions = [
        for (var i = 0; i < 4; i++)
          CopingSession(
            id: 'mint_$i',
            startedAtUtc: baseNowUtc.subtract(Duration(days: 4 - i)),
            localDateKey: '2026-06-1${i + 1}',
            localHour: 8,
            localWeekday: 1,
            habitContextId: HabitAtlasService.morningCoffeeId,
            strategyId: 'cold_water_mint',
            strategyName: 'Cold Water / Mint Ritual',
            completed: true,
            subsequentUse: NicotineOutcome.noUse,
            createdAtUtc: baseNowUtc,
          ),
        for (var i = 0; i < 4; i++)
          CopingSession(
            id: 'delay_$i',
            startedAtUtc: baseNowUtc.subtract(Duration(days: 4 - i)),
            localDateKey: '2026-06-1${i + 1}',
            localHour: 8,
            localWeekday: 1,
            habitContextId: HabitAtlasService.morningCoffeeId,
            strategyId: 'delay_timer',
            strategyName: '5-Minute Delay Timer',
            completed: true,
            subsequentUse: NicotineOutcome.used,
            createdAtUtc: baseNowUtc,
          ),
      ];

      final ranked = CravingIntelligenceService.recommendStrategies(
        sessions: sessions,
        habitContextId: HabitAtlasService.morningCoffeeId,
      );
      expect(ranked.first.option.id, 'cold_water_mint');
      expect(ranked.first.isPersonalized, isTrue);
      expect(ranked.first.reason, contains('4 of 4'));
    });

    test('buildCravingRadar separates recorded nicotine use from reported cravings and weekday vs weekend', () {
      final contexts = HabitAtlasService.seedDefaultRoutines(
        nowUtc: baseNowUtc,
      );

      // 4 weekday morning pouch events across 4 distinct days (08:00-10:00 -> recurring).
      final events = [
        for (var d = 1; d <= 4; d++)
          PouchEvent(
            id: 'ev_wk_$d',
            occurredAtUtc: DateTime(2026, 6, d, 8, 30).toUtc(),
            localDateKey: '2026-06-0$d',
            localHour: 8,
            localWeekday: d, // Mon..Thu
            mgPerPouch: 6.0,
            estimatedCost: 0.4,
            triggerContextId: HabitAtlasService.morningCoffeeId,
            createdAtUtc: baseNowUtc,
            updatedAtUtc: baseNowUtc,
          ),
        // Legacy aggregate with null localHour must be ignored.
        PouchEvent(
          id: 'ev_legacy',
          occurredAtUtc: null,
          localDateKey: '2026-06-05',
          localHour: null,
          localWeekday: null,
          mgPerPouch: 6.0,
          quantity: 5,
          estimatedCost: 2.0,
          isLegacyAggregate: true,
          createdAtUtc: baseNowUtc,
          updatedAtUtc: baseNowUtc,
        ),
      ];

      // 2 weekend evening reported cravings across 2 distinct days (20:00-22:00 -> emerging).
      final sessions = [
        CopingSession(
          id: 'cr_sat',
          startedAtUtc: DateTime(2026, 6, 6, 20, 15).toUtc(),
          localDateKey: '2026-06-06',
          localHour: 20,
          localWeekday: 6, // Saturday
          habitContextId: HabitAtlasService.gamingId,
          strategyId: 'urge_surfing',
          strategyName: 'Urge Surfing',
          createdAtUtc: baseNowUtc,
        ),
        CopingSession(
          id: 'cr_sun',
          startedAtUtc: DateTime(2026, 6, 7, 21, 0).toUtc(),
          localDateKey: '2026-06-07',
          localHour: 21,
          localWeekday: 7, // Sunday
          habitContextId: HabitAtlasService.gamingId,
          strategyId: 'urge_surfing',
          strategyName: 'Urge Surfing',
          createdAtUtc: baseNowUtc,
        ),
      ];

      final report = CravingIntelligenceService.buildCravingRadar(
        events: events,
        sessions: sessions,
        contexts: contexts,
      );

      expect(report.usePatterns.length, 1);
      final useWin = report.usePatterns.first;
      expect(useWin.source, RadarSignalSource.nicotineUse);
      expect(useWin.dayGroup, 'weekday');
      expect(useWin.windowLabel, '08:00–10:00');
      expect(useWin.sampleCount, 4);
      expect(useWin.distinctDays, 4);
      expect(useWin.evidenceLevel, RadarEvidenceLevel.recurring);
      expect(useWin.associatedContextNames, contains('Morning Coffee'));

      expect(report.cravingPatterns.length, 1);
      final cravingWin = report.cravingPatterns.first;
      expect(cravingWin.source, RadarSignalSource.reportedCraving);
      expect(cravingWin.dayGroup, 'weekend');
      expect(cravingWin.windowLabel, '20:00–22:00');
      expect(cravingWin.sampleCount, 2);
      expect(cravingWin.distinctDays, 2);
      expect(cravingWin.evidenceLevel, RadarEvidenceLevel.emerging);
      expect(cravingWin.associatedContextNames, contains('Gaming'));

      expect(report.evidenceNote, contains('not medically calibrated'));
    });
  });

  group('S07.7 DemoFixtures', () {
    test('produces deterministic, coherent 14-day dataset integrating all services', () {
      final ref = DateTime(2026, 6, 15, 14, 30);
      final ds1 = DemoFixtures.buildCoherentDataset(referenceLocal: ref);
      final ds2 = DemoFixtures.buildCoherentDataset(referenceLocal: ref);

      expect(ds1.events.length, ds2.events.length);
      expect(ds1.events.first.id, ds2.events.first.id);
      expect(ds1.products.length, 2);
      expect(ds1.habitContexts.length, 12);
      expect(ds1.dailyRecords.length, 14);
      expect(ds1.setbackReflections, isNotEmpty);
      expect(ds1.rehearsals.length, 2);

      // Verify mixed strengths (6 mg and 3 mg).
      final strengths = ds1.events.map((e) => e.mgPerPouch).toSet();
      expect(strengths, containsAll([3.0, 6.0]));

      // Verify explicit confirmedZero, partial, complete, and untracked records exist.
      final statuses = ds1.dailyRecords.values.map((r) => r.status).toSet();
      expect(
        statuses,
        containsAll([
          DayTrackingStatus.confirmedZero,
          DayTrackingStatus.partial,
          DayTrackingStatus.complete,
          DayTrackingStatus.untracked,
        ]),
      );

      // Verify clean integration with MetricsEngine, Playbook, and Radar.
      final snapshot = MetricsEngine.computeSnapshot(
        profile: ds1.profile,
        events: ds1.events,
        dailyRecords: ds1.dailyRecords,
        revisions: ds1.planRevisions,
        persistedTargets: ds1.dailyTargets,
        nowLocal: ref,
      );
      expect(snapshot.confirmedZeroDaysCount, 2);
      expect(snapshot.untrackedDaysCount, 1);

      final playbook = CravingIntelligenceService.buildPlaybook(
        ds1.copingSessions,
      );
      expect(playbook.any((e) => e.hasSufficientEvidence), isTrue);

      final radar = CravingIntelligenceService.buildCravingRadar(
        events: ds1.events,
        sessions: ds1.copingSessions,
        contexts: ds1.habitContexts,
      );
      expect(radar.usePatterns, isNotEmpty);
      expect(radar.cravingPatterns, isNotEmpty);
    });
  });
}
