import 'dart:io';

import 'package:depouch/data/app_database.dart';
import 'package:depouch/data/depouch_repository.dart';
import 'package:depouch/models/daily_log.dart';
import 'package:depouch/models/daily_record.dart';
import 'package:depouch/models/pouch_event.dart';
import 'package:depouch/models/pouch_profile.dart';
import 'package:depouch/models/product_profile.dart';
import 'package:depouch/models/user_profile.dart';
import 'package:depouch/services/metrics_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<(AppDatabase, DePouchRepository, Directory)> createTempRepo() async {
    final dir = await Directory.systemTemp.createTemp('depouch_s01_test_');
    final dbPath = '${dir.path}/test.db';
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final repo = DePouchRepository(appDb);
    return (appDb, repo, dir);
  }

  group('S01.3 Legacy migration', () {
    test('migrating twice produces identical results and never fabricates timestamps', () async {
      final (appDb, repo, dir) = await createTempRepo();
      addTearDown(() async {
        await appDb.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final legacyProfile = PouchProfile(
        pouchesPerDay: 10,
        mgPerPouch: 6,
        canPriceUsd: 7.50,
        pouchesPerCan: 15,
        goalMode: QuitGoalMode.smartTaper,
        taperWeeks: 4,
        startDate: DateTime(2026, 12, 1),
        primaryReason: QuitReason.gumHealth,
        isPro: true, // Should NOT grant local authority in new UserProfile.
      );
      final legacyLogs = [
        const DailyLog(
          dateKey: '2026-12-01',
          pouchesUsed: 8,
          cravingsResisted: 2,
          triggers: ['Coffee', 'Work'],
        ),
        const DailyLog(
          dateKey: '2026-12-02',
          pouchesUsed: 6,
          cravingsResisted: 1,
          triggers: ['Drive'],
        ),
      ];

      SharedPreferences.setMockInitialValues({
        'depouch_profile_v1': legacyProfile.encode(),
        'depouch_daily_logs_v1': DailyLog.encodeList(legacyLogs),
      });
      final prefs = await SharedPreferences.getInstance();

      final firstRun = await repo.migrateLegacySharedPreferencesIfNeeded(
        prefsOverride: prefs,
      );
      expect(firstRun, isTrue);

      final secondRun = await repo.migrateLegacySharedPreferencesIfNeeded(
        prefsOverride: prefs,
      );
      expect(secondRun, isFalse);

      final profile = await repo.loadUserProfile();
      expect(profile, isNotNull);
      expect(profile!.baselinePouchesPerDay, 10);
      expect(profile.baselineMgPerPouch, 6.0);
      expect(profile.strategy, GoalStrategy.gradualReduction);

      final events = await repo.loadAllPouchEvents();
      expect(events.length, 2);
      for (final e in events) {
        expect(e.isLegacyAggregate, isTrue);
        expect(e.occurredAtUtc, isNull); // No fabricated timestamps!
        expect(e.localHour, isNull);
      }
      expect(events.fold<int>(0, (s, e) => s + e.quantity), 14);

      final sessions = await repo.loadCopingSessions();
      expect(sessions.length, 3);
    });
  });

  group('S01.2 & S01.4 Atomic logging, mixed strengths, snapshots, rapid writes & restart', () {
    test('mixed strengths calculate correctly and product edits do not rewrite history', () async {
      final (appDb, repo, dir) = await createTempRepo();
      final dbPath = '${dir.path}/test.db';
      addTearDown(() async {
        await appDb.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final nowUtc = DateTime.utc(2026, 12, 10, 15, 0);
      final prodA = ProductProfile(
        id: 'prod_a',
        name: 'Mint 6mg',
        mgPerPouch: 6.0,
        pouchesPerCan: 15,
        canPrice: 6.0, // $0.40/pouch
        isDefault: true,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      final prodB = ProductProfile(
        id: 'prod_b',
        name: 'Citrus 1.5mg',
        mgPerPouch: 1.5,
        pouchesPerCan: 20,
        canPrice: 5.0, // $0.25/pouch
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      await repo.saveProduct(prodA);
      await repo.saveProduct(prodB);

      // Rapidly log 5 mixed-strength pouches.
      await Future.wait([
        for (var i = 0; i < 3; i++)
          repo.logPouchEvent(
            PouchEvent(
              id: 'ev_a_$i',
              occurredAtUtc: nowUtc.add(Duration(minutes: i * 10)),
              localDateKey: '2026-12-10',
              localHour: 10,
              localWeekday: 4,
              tzOffsetMinutes: -300,
              mgPerPouch: prodA.mgPerPouch,
              productId: prodA.id,
              productNameSnapshot: prodA.name,
              canPriceSnapshot: prodA.canPrice,
              pouchesPerCanSnapshot: prodA.pouchesPerCan,
              estimatedCost: prodA.estimatedCostPerPouch,
              createdAtUtc: nowUtc,
              updatedAtUtc: nowUtc,
            ),
          ),
        for (var i = 0; i < 2; i++)
          repo.logPouchEvent(
            PouchEvent(
              id: 'ev_b_$i',
              occurredAtUtc: nowUtc.add(Duration(minutes: 40 + i * 10)),
              localDateKey: '2026-12-10',
              localHour: 11,
              localWeekday: 4,
              tzOffsetMinutes: -300,
              mgPerPouch: prodB.mgPerPouch,
              productId: prodB.id,
              productNameSnapshot: prodB.name,
              canPriceSnapshot: prodB.canPrice,
              pouchesPerCanSnapshot: prodB.pouchesPerCan,
              estimatedCost: prodB.estimatedCostPerPouch,
              createdAtUtc: nowUtc,
              updatedAtUtc: nowUtc,
            ),
          ),
      ]);

      // Edit product A price and strength AFTER logging.
      await repo.saveProduct(
        prodA.copyWith(mgPerPouch: 9.0, canPrice: 15.0, updatedAtUtc: nowUtc),
      );

      // Close and reopen DB to verify persistence across restart.
      await appDb.close();
      final reopenedDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final reopenedRepo = DePouchRepository(reopenedDb);
      addTearDown(() async => reopenedDb.close());

      final events = await reopenedRepo.loadPouchEventsForDate('2026-12-10');
      expect(events.length, 5);
      final totalMg = events.fold<double>(0, (s, e) => s + e.totalLabeledMg);
      final totalCost = events.fold<double>(0, (s, e) => s + e.estimatedCost);
      // 3 * 6.0 + 2 * 1.5 = 21.0 mg (unaffected by later edit to 9.0 mg)
      expect(totalMg, closeTo(21.0, 0.001));
      // 3 * 0.40 + 2 * 0.25 = $1.70 (unaffected by later edit to $15/can)
      expect(totalCost, closeTo(1.70, 0.001));

      // Undo one event and verify recalculation.
      await reopenedRepo.deletePouchEvent('ev_a_0');
      final afterUndo = await reopenedRepo.loadPouchEventsForDate('2026-12-10');
      expect(afterUndo.length, 4);
      expect(
        afterUndo.fold<double>(0, (s, e) => s + e.totalLabeledMg),
        closeTo(15.0, 0.001),
      );
    });
  });

  group('S01.5–S01.8 Metrics accuracy, missing days, confirmed zero, DST & monotonicity', () {
    UserProfile makeProfile({
      GoalStrategy strategy = GoalStrategy.gradualReduction,
      int baseline = 10,
      double mg = 6.0,
      DateTime? start,
    }) {
      final nowUtc = DateTime.utc(2026, 12, 1);
      return UserProfile(
        strategy: strategy,
        baselinePouchesPerDay: baseline,
        baselineMgPerPouch: mg,
        baselineCanPrice: 7.50, // $0.50/pouch
        baselinePouchesPerCan: 15,
        currencyCode: 'USD',
        startDate: start ?? DateTime(2026, 12, 1),
        primaryMotivation: QuitMotivation.freedom,
        taperWeeks: 4,
        pace: PlanPace.steady,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
    }

    test('missing days do not inflate savings or streaks; confirmed zero days are recognized', () {
      final profile = makeProfile(start: DateTime(2026, 12, 1));
      // Days 1..4:
      // Dec 1: untracked (missing) -> must NOT award savings or streak
      // Dec 2: confirmedZero -> awards savings & counts toward both streaks
      // Dec 3: confirmedZero -> awards savings & counts toward both streaks
      // Dec 4 (today): partial (in progress, 0 logged so far) -> must NOT award full-day savings
      final records = <String, DailyRecord>{
        '2026-12-02': DailyRecord(
          dateKey: '2026-12-02',
          status: DayTrackingStatus.confirmedZero,
          confirmedAtUtc: DateTime.utc(2026, 12, 2, 23, 0),
          updatedAtUtc: DateTime.utc(2026, 12, 2, 23, 0),
        ),
        '2026-12-03': DailyRecord(
          dateKey: '2026-12-03',
          status: DayTrackingStatus.confirmedZero,
          confirmedAtUtc: DateTime.utc(2026, 12, 3, 23, 0),
          updatedAtUtc: DateTime.utc(2026, 12, 3, 23, 0),
        ),
      };

      final snap = MetricsEngine.computeSnapshot(
        profile: profile,
        events: const [],
        dailyRecords: records,
        revisions: const [],
        persistedTargets: const {},
        nowLocal: DateTime(2026, 12, 4, 10, 0),
      );

      expect(snap.untrackedDaysCount, 1); // Dec 1
      expect(snap.trackedDaysCount, 2); // Dec 2 & Dec 3
      expect(snap.confirmedZeroDaysCount, 2);
      expect(snap.confirmedNicotineFreeStreakDays, 2);
      expect(snap.withinTargetStreakDays, 2);
      expect(snap.confirmedPouchesAvoided, 20); // 2 days * 10, NOT 4 days * 10
      expect(snap.confirmedEstimatedSavings, closeTo(10.0, 0.001));
      expect(snap.timeSinceLastReportedPouch, isNull); // Unknown last use!
    });

    test('taper targets are strictly monotonic with no day-0 discontinuity and support zero/trackingOnly', () {
      for (final pace in PlanPace.values) {
        int? prev;
        for (var day = 0; day <= 35; day++) {
          final target = MetricsEngine.deterministicTargetForDay(
            strategy: GoalStrategy.gradualReduction,
            baselinePouchesPerDay: 12,
            taperWeeks: 4,
            pace: pace,
            dayIndex: day,
          )!;
          if (prev != null) {
            expect(
              target,
              lessThanOrEqualTo(prev),
              reason:
                  'Target rose on day $day for pace $pace ($prev -> $target)',
            );
          }
          prev = target;
        }
        expect(prev, 0);
      }

      expect(
        MetricsEngine.deterministicTargetForDay(
          strategy: GoalStrategy.trackingOnly,
          baselinePouchesPerDay: 10,
          taperWeeks: 4,
          pace: PlanPace.steady,
          dayIndex: 0,
        ),
        isNull,
      );
      expect(
        MetricsEngine.deterministicTargetForDay(
          strategy: GoalStrategy.gradualReduction,
          baselinePouchesPerDay: 0,
          taperWeeks: 4,
          pace: PlanPace.steady,
          dayIndex: 0,
        ),
        0,
      );
    });

    test(
      'calendarDaysBetween is accurate across DST spring-forward and fall-back',
      () {
        // US DST spring-forward: 2026-03-08 (23h day)
        expect(
          MetricsEngine.calendarDaysBetween(
            DateTime(2026, 3, 7),
            DateTime(2026, 3, 9),
          ),
          2,
        );
        // US DST fall-back: 2026-11-01 (25h day)
        expect(
          MetricsEngine.calendarDaysBetween(
            DateTime(2026, 10, 31),
            DateTime(2026, 11, 2),
          ),
          2,
        );
      },
    );
  });

  group('S01.10 Export, validated import and safe failure', () {
    test(
      'export/import round-trips and malformed JSON preserves original data',
      () async {
        final (appDb, repo, dir) = await createTempRepo();
        addTearDown(() async {
          await appDb.close();
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        });

        final nowUtc = DateTime.utc(2026, 12, 10, 12, 0);
        await repo.logPouchEvent(
          PouchEvent(
            id: 'ev_orig',
            occurredAtUtc: nowUtc,
            localDateKey: '2026-12-10',
            localHour: 7,
            localWeekday: 4,
            mgPerPouch: 6.0,
            estimatedCost: 0.45,
            createdAtUtc: nowUtc,
            updatedAtUtc: nowUtc,
          ),
        );

        final exported = await repo.exportToJson();
        expect(exported, contains('"app": "DePouch"'));

        // Malformed JSON must fail safely and preserve ev_orig.
        final badResult = await repo.importFromJson('{"app": "WrongApp"}');
        expect(badResult.success, isFalse);
        final stillThere = await repo.loadAllPouchEvents();
        expect(stillThere.length, 1);
        expect(stillThere.first.id, 'ev_orig');

        // Clear and re-import valid backup.
        await repo.clearAllUserData();
        expect((await repo.loadAllPouchEvents()), isEmpty);

        final goodResult = await repo.importFromJson(exported);
        expect(goodResult.success, isTrue);
        expect(goodResult.eventsImported, 1);
        final restored = await repo.loadAllPouchEvents();
        expect(restored.length, 1);
        expect(restored.first.id, 'ev_orig');
      },
    );
  });
}
