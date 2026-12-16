import 'package:depouch/data/app_database.dart';
import 'package:depouch/data/depouch_repository.dart';
import 'package:depouch/models/daily_record.dart';
import 'package:depouch/models/habit_models.dart';
import 'package:depouch/models/plan_models.dart';
import 'package:depouch/models/pouch_event.dart';
import 'package:depouch/models/user_profile.dart';
import 'package:depouch/screens/sos_sheet.dart';
import 'package:depouch/services/adaptive_planner_service.dart';
import 'package:depouch/services/craving_intelligence_service.dart';
import 'package:depouch/services/entitlement_service.dart';
import 'package:depouch/services/habit_atlas_service.dart';
import 'package:depouch/services/metrics_engine.dart';
import 'package:depouch/services/notification_service.dart';
import 'package:depouch/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _FlakyBillingGateway implements BillingGateway {
  int configureCalls = 0;
  bool failConfigure = false;
  bool failOffers = false;
  bool failPurchase = false;
  EntitlementSnapshot current = EntitlementSnapshot.inactive;

  @override
  Future<void> configure() async {
    configureCalls++;
    if (failConfigure) throw StateError('offline');
  }

  @override
  Future<EntitlementSnapshot> fetchCurrentEntitlement({
    DateTime? nowUtc,
  }) async {
    if (failConfigure) throw StateError('unconfigured');
    return current;
  }

  @override
  Future<List<SubscriptionOffer>> fetchOffers({String? placementId}) async {
    if (failOffers) throw StateError('catalog unavailable');
    return const [
      SubscriptionOffer(
        productId: EntitlementService.annualProductId,
        title: 'DePouch Pro Annual',
        localizedPrice: '\$24.99',
        billingPeriodLabel: 'year',
      ),
    ];
  }

  @override
  Future<RemoteMonetizationConfig> fetchRemoteConfig({
    String? placementId,
  }) async {
    if (failOffers) throw StateError('catalog unavailable');
    return RemoteMonetizationConfig.defaultLaunch;
  }

  @override
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer) async {
    if (failPurchase) throw StateError('Store purchase failed');
    return EntitlementSnapshot(
      status: EntitlementStatus.active,
      activeProductId: offer.productId,
      lastVerifiedAtUtc: DateTime.now().toUtc(),
      source: 'test',
    );
  }

  @override
  Future<EntitlementSnapshot> restore() async => current;

  @override
  Future<bool> presentCustomerCenter() async => false;

  @override
  Future<bool> presentHostedPaywall({String? placementId}) async => false;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    tz_data.initializeTimeZones();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotificationService scheduling fixes', () {
    test(
      'nextFireTime schedules weekly reminders on the requested weekday',
      () {
        final loc = tz.getLocation('America/New_York');
        // Wednesday, 2026-12-16 10:00
        final wednesday = tz.TZDateTime(loc, 2026, 12, 16, 10, 0);
        const sundayReview = ScheduledReminder(
          id: 1002,
          hour: 19,
          minute: 0,
          weekday: DateTime.sunday,
          title: 'Weekly Review',
          body: 'Review week',
        );

        final next = NotificationService.nextFireTime(
          sundayReview,
          wednesday,
          loc,
        );
        expect(next.weekday, DateTime.sunday);
        expect(next.year, 2026);
        expect(next.month, 12);
        expect(next.day, 20);
        expect(next.hour, 19);
      },
    );

    test('daily and weekly reminders keep local time across DST', () {
      final loc = tz.getLocation('America/New_York');
      for (final date in [(3, 7), (10, 31)]) {
        for (final weekday in [null, DateTime.sunday]) {
          final next = NotificationService.nextFireTime(
            ScheduledReminder(
              id: 1,
              hour: 19,
              minute: 15,
              weekday: weekday,
              title: 'Review',
              body: 'Review',
            ),
            tz.TZDateTime(loc, 2026, date.$1, date.$2, 20),
            loc,
          );
          expect(next.weekday, DateTime.sunday);
          expect(next.hour, 19);
          expect(next.minute, 15);
        }
      }
    });

    test('computeSchedule enforces maxDailyNotifications cap including weekly review', () {
      final now = DateTime.utc(2026, 12, 16);
      final profile = UserProfile(
        strategy: GoalStrategy.gradualReduction,
        baselinePouchesPerDay: 8,
        baselineMgPerPouch: 6,
        baselineCanPrice: 6.5,
        baselinePouchesPerCan: 15,
        currencyCode: 'USD',
        startDate: now,
        primaryMotivation: QuitMotivation.freedom,
        notificationsEnabled: true,
        dailyCheckinMin: 20 * 60,
        maxDailyNotifications: 1,
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final planned = NotificationService.computeSchedule(
        profile: profile,
        contexts: const [],
        includeAnticipatoryProReminders: false,
      );
      expect(planned.length, 1);
    });
  });

  group('EntitlementService reliability fixes', () {
    test(
      'purchaseOffer retains friendly error after post-failure refresh',
      () async {
        final gateway = _FlakyBillingGateway()..failPurchase = true;
        final service = EntitlementService(gateway: gateway);
        await service.initialize();

        final ok = await service.purchaseOffer(service.offers.first);
        expect(ok, isFalse);
        expect(service.lastError, isNotNull);
        expect(service.lastError, contains('could not be completed'));
      },
    );

    test('initialize isolates offer-fetch failure from verified active entitlement', () async {
      final nowUtc = DateTime.utc(2026, 12, 16, 12);
      final gateway = _FlakyBillingGateway()
        ..failOffers = true
        ..current = EntitlementSnapshot(
          status: EntitlementStatus.active,
          activeProductId: EntitlementService.annualProductId,
          lastVerifiedAtUtc: nowUtc,
          source: 'test_verified',
        );
      final service = EntitlementService(
        gateway: gateway,
        clockUtc: () => nowUtc,
      );
      await service.initialize();

      expect(service.isPro, isTrue);
      expect(service.snapshot.status, EntitlementStatus.active);
    });

    test(
      'refreshEntitlement retries configure after an offline cold launch',
      () async {
        final gateway = _FlakyBillingGateway()..failConfigure = true;
        final service = EntitlementService(gateway: gateway);
        await service.initialize();
        expect(service.snapshot.status, EntitlementStatus.unknown);

        // Network recovers.
        gateway.failConfigure = false;
        gateway.current = EntitlementSnapshot(
          status: EntitlementStatus.active,
          activeProductId: EntitlementService.annualProductId,
          lastVerifiedAtUtc: DateTime.now().toUtc(),
          source: 'recovered',
        );
        await service.refreshEntitlement();
        expect(service.isPro, isTrue);
        expect(gateway.configureCalls, greaterThanOrEqualTo(2));
      },
    );
  });

  group('Repository & AppController state integrity fixes', () {
    test(
      'switching to Tracking Only clears stale future daily targets',
      () async {
        final db = AppDatabase(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final repo = DePouchRepository(db);
        final now = DateTime(2026, 12, 16, 10);
        final controller = AppController(
          repository: repo,
          entitlements: EntitlementService(gateway: _FlakyBillingGateway()),
          notifications: NotificationService(),
          clockLocal: () => now,
        );
        await controller.initialize();

        final profile = UserProfile(
          strategy: GoalStrategy.gradualReduction,
          baselinePouchesPerDay: 10,
          baselineMgPerPouch: 6,
          baselineCanPrice: 6.5,
          baselinePouchesPerCan: 15,
          currencyCode: 'USD',
          startDate: now,
          primaryMotivation: QuitMotivation.freedom,
          createdAtUtc: now.toUtc(),
          updatedAtUtc: now.toUtc(),
        );
        await controller.completeOnboarding(
          profile: profile,
          defaultProductName: 'Mint 6mg',
          selectedRoutineIds: const [HabitAtlasService.morningCoffeeId],
        );
        expect(controller.progressSnapshot!.todayTargetPouches, isNotNull);

        await controller.updatePlanManually(
          strategy: GoalStrategy.trackingOnly,
          pace: PlanPace.steady,
          taperWeeks: 6,
        );
        expect(controller.dailyTargets[controller.todayKey], isNull);
        expect(controller.progressSnapshot!.todayTargetPouches, isNull);
        await db.close();
      },
    );

    test(
      'undoing the only pouch reverts partial day back to untracked',
      () async {
        final db = AppDatabase(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final repo = DePouchRepository(db);
        final now = DateTime(2026, 12, 16, 10);
        final controller = AppController(
          repository: repo,
          entitlements: EntitlementService(gateway: _FlakyBillingGateway()),
          notifications: NotificationService(),
          clockLocal: () => now,
        );
        await controller.initialize();

        await controller.completeOnboarding(
          profile: UserProfile(
            strategy: GoalStrategy.gradualReduction,
            baselinePouchesPerDay: 8,
            baselineMgPerPouch: 6,
            baselineCanPrice: 6.5,
            baselinePouchesPerCan: 15,
            currencyCode: 'USD',
            startDate: now,
            primaryMotivation: QuitMotivation.freedom,
            createdAtUtc: now.toUtc(),
            updatedAtUtc: now.toUtc(),
          ),
          defaultProductName: 'Mint 6mg',
          selectedRoutineIds: const [],
        );

        await controller.logQuickPouch();
        expect(
          controller.dailyRecords[controller.todayKey]?.status,
          DayTrackingStatus.partial,
        );

        await controller.undoLastPouch();
        expect(
          controller.dailyRecords[controller.todayKey]?.status,
          DayTrackingStatus.untracked,
        );
        await db.close();
      },
    );

    test(
      'rejecting an adaptive proposal prevents immediate re-generation',
      () async {
        final db = AppDatabase(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final repo = DePouchRepository(db);
        final now = DateTime(2026, 12, 16, 10);
        final startDate = DateTime(2026, 12, 10, 8);
        final controller = AppController(
          repository: repo,
          entitlements: EntitlementService(gateway: _FlakyBillingGateway()),
          notifications: NotificationService(),
          clockLocal: () => now,
        );
        await controller.initialize();

        await controller.completeOnboarding(
          profile: UserProfile(
            strategy: GoalStrategy.gradualReduction,
            baselinePouchesPerDay: 4,
            baselineMgPerPouch: 6,
            baselineCanPrice: 6.5,
            baselinePouchesPerCan: 15,
            currencyCode: 'USD',
            startDate: startDate,
            primaryMotivation: QuitMotivation.freedom,
            createdAtUtc: startDate.toUtc(),
            updatedAtUtc: startDate.toUtc(),
          ),
          defaultProductName: 'Mint 6mg',
          selectedRoutineIds: const [HabitAtlasService.highStressId],
        );

        // Confirm 5 over-target days to trigger proposals.
        for (var d = 0; d < 5; d++) {
          final day = MetricsEngine.addCalendarDays(startDate, d);
          for (var p = 0; p < 6; p++) {
            await controller.logQuickPouch(
              occurredAtLocal: DateTime(day.year, day.month, day.day, 9 + p),
            );
          }
          await controller.setDayStatus(
            PouchEvent.dateKeyFor(day),
            DayTrackingStatus.complete,
          );
        }

        final initialProposals = controller.activeProposals;
        expect(initialProposals, isNotEmpty);
        final dismissed = initialProposals.first;

        await controller.rejectProposal(dismissed, reason: 'Keep current');
        expect(
          controller.activeProposals.any((p) => p.type == dismissed.type),
          isFalse,
        );
        await db.close();
      },
    );
  });

  group('SOS / Radar / Metrics alignment fixes', () {
    test(
      'all CravingIntelligenceService catalog IDs exist in SosSheet exercises',
      () {
        final sosIds = SosSheet.exercises.map((e) => e.id).toSet();
        for (final opt in CravingIntelligenceService.strategyCatalog) {
          expect(
            sosIds.contains(opt.id),
            isTrue,
            reason: 'Missing ${opt.id} in SosSheet.exercises',
          );
        }
      },
    );

    test('CravingRadar hasEstablishedPatterns excludes single-event insufficient buckets', () {
      final now = DateTime(2026, 12, 16, 9);
      final singleEvent = PouchEvent(
        id: 'ev_1',
        occurredAtUtc: now.toUtc(),
        localDateKey: PouchEvent.dateKeyFor(now),
        localHour: 9,
        localWeekday: now.weekday,
        mgPerPouch: 6,
        estimatedCost: 0.43,
        createdAtUtc: now.toUtc(),
        updatedAtUtc: now.toUtc(),
      );
      final report = CravingIntelligenceService.buildCravingRadar(
        events: [singleEvent],
        sessions: const [],
        contexts: const [],
      );
      expect(report.hasAnyPatterns, isTrue);
      expect(report.hasEstablishedPatterns, isFalse);
    });

    test('AdaptivePlannerService uses human-readable routine names in evidenceSummary', () {
      final now = DateTime(2026, 12, 16, 10);
      final contexts = HabitAtlasService.seedDefaultRoutines(
        nowUtc: now.toUtc(),
      );
      final profile = UserProfile(
        strategy: GoalStrategy.gradualReduction,
        baselinePouchesPerDay: 8,
        baselineMgPerPouch: 6,
        baselineCanPrice: 6.5,
        baselinePouchesPerCan: 15,
        currencyCode: 'USD',
        startDate: now.subtract(const Duration(days: 6)),
        primaryMotivation: QuitMotivation.freedom,
        createdAtUtc: now.toUtc(),
        updatedAtUtc: now.toUtc(),
      );
      final summaries = List.generate(5, (i) {
        final d = MetricsEngine.addCalendarDays(now, -(4 - i));
        return DaySummary(
          dateKey: PouchEvent.dateKeyFor(d),
          pouchCount: 5,
          labeledMg: 30,
          actualEstimatedSpend: 2,
          status: DayTrackingStatus.complete,
          targetPouches: 6,
          targetMg: 36,
          baselinePouches: 8,
          baselineMg: 48,
          baselineDailySpend: 3.5,
          hasOtherNicotine: false,
          isTodayOrFuture: i == 4,
        );
      });
      final experiences = [
        RoutineExperience(
          id: 'e1',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: now.toUtc().subtract(const Duration(days: 2)),
          localDateKey: PouchEvent.dateKeyFor(
            now.subtract(const Duration(days: 2)),
          ),
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 5,
          createdAtUtc: now.toUtc(),
        ),
        RoutineExperience(
          id: 'e2',
          habitContextId: HabitAtlasService.highStressId,
          occurredAtUtc: now.toUtc().subtract(const Duration(days: 1)),
          localDateKey: PouchEvent.dateKeyFor(
            now.subtract(const Duration(days: 1)),
          ),
          nicotineOutcome: NicotineOutcome.used,
          difficulty: 4,
          createdAtUtc: now.toUtc(),
        ),
      ];

      final proposals = AdaptivePlannerService.evaluateRecommendations(
        profile: profile,
        summaries: summaries,
        copingSessions: const [],
        experiences: experiences,
        setbacks: const [],
        revisions: const [],
        contexts: contexts,
        nowLocal: now,
      );
      final practice = proposals.firstWhere(
        (p) => p.type == ProposalType.practiceEasierRoutine,
      );
      expect(practice.evidenceSummary, contains('High Stress'));
      expect(practice.evidenceSummary, isNot(contains('routine_high_stress')));
    });

    test('MetricsEngine averageIntervalMinutes only averages last 14 days', () {
      final now = DateTime(2026, 12, 16, 15, 0);
      final oldDay = now.subtract(const Duration(days: 25));
      final profile = UserProfile(
        strategy: GoalStrategy.gradualReduction,
        baselinePouchesPerDay: 8,
        baselineMgPerPouch: 6,
        baselineCanPrice: 6.5,
        baselinePouchesPerCan: 15,
        currencyCode: 'USD',
        startDate: oldDay,
        primaryMotivation: QuitMotivation.freedom,
        createdAtUtc: oldDay.toUtc(),
        updatedAtUtc: oldDay.toUtc(),
      );

      final events = [
        // Old events 30 min apart (should be excluded)
        PouchEvent(
          id: 'old1',
          occurredAtUtc: oldDay.toUtc(),
          localDateKey: PouchEvent.dateKeyFor(oldDay),
          mgPerPouch: 6,
          estimatedCost: 0.43,
          createdAtUtc: oldDay.toUtc(),
          updatedAtUtc: oldDay.toUtc(),
        ),
        PouchEvent(
          id: 'old2',
          occurredAtUtc: oldDay.add(const Duration(minutes: 30)).toUtc(),
          localDateKey: PouchEvent.dateKeyFor(oldDay),
          mgPerPouch: 6,
          estimatedCost: 0.43,
          createdAtUtc: oldDay.toUtc(),
          updatedAtUtc: oldDay.toUtc(),
        ),
        // Recent events 180 min apart (should be averaged)
        PouchEvent(
          id: 'rec1',
          occurredAtUtc: now.subtract(const Duration(hours: 4)).toUtc(),
          localDateKey: PouchEvent.dateKeyFor(now),
          mgPerPouch: 6,
          estimatedCost: 0.43,
          createdAtUtc: now.toUtc(),
          updatedAtUtc: now.toUtc(),
        ),
        PouchEvent(
          id: 'rec2',
          occurredAtUtc: now.subtract(const Duration(hours: 1)).toUtc(),
          localDateKey: PouchEvent.dateKeyFor(now),
          mgPerPouch: 6,
          estimatedCost: 0.43,
          createdAtUtc: now.toUtc(),
          updatedAtUtc: now.toUtc(),
        ),
      ];

      final snap = MetricsEngine.computeSnapshot(
        profile: profile,
        events: events,
        dailyRecords: const {},
        revisions: const [],
        persistedTargets: const {},
        nowLocal: now,
      );
      expect(snap.averageIntervalMinutes, closeTo(180.0, 0.1));
    });
  });
}
