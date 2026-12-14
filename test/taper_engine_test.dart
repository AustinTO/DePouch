import 'package:depouch/models/daily_log.dart';
import 'package:depouch/models/pouch_profile.dart';
import 'package:depouch/services/taper_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseProfile = PouchProfile(
    pouchesPerDay: 10,
    mgPerPouch: 6,
    canPriceUsd: 7.50,
    pouchesPerCan: 15,
    goalMode: QuitGoalMode.smartTaper,
    taperWeeks: 4,
    startDate: DateTime(2026, 12, 1),
    primaryReason: QuitReason.gumHealth,
  );

  test('smart taper budget steps down monotonically to zero', () {
    expect(TaperEngine.dailyBudgetForDay(baseProfile, 0), 10);
    expect(TaperEngine.dailyBudgetForDay(baseProfile, 14), 5);
    expect(TaperEngine.dailyBudgetForDay(baseProfile, 28), 0);
  });

  test('cold turkey budget is always zero', () {
    final cold = baseProfile.copyWith(goalMode: QuitGoalMode.coldTurkey);
    expect(TaperEngine.dailyBudgetForDay(cold, 0), 0);
    expect(TaperEngine.dailyBudgetForDay(cold, 5), 0);
  });

  test('money saved and pouches avoided calculate accurately', () {
    final now = DateTime(2026, 12, 3); // 3 days inclusive = 30 baseline pouches
    final logs = [
      const DailyLog(dateKey: '2026-12-01', pouchesUsed: 5),
      const DailyLog(dateKey: '2026-12-02', pouchesUsed: 5),
      const DailyLog(dateKey: '2026-12-03', pouchesUsed: 5),
    ];
    expect(TaperEngine.pouchesAvoided(baseProfile, logs, now: now), 15);
    expect(
      TaperEngine.moneySavedUsd(baseProfile, logs, now: now),
      closeTo(7.50, 0.01),
    );
    expect(TaperEngine.currentStreakDays(baseProfile, logs, now: now), 3);
  });
}
