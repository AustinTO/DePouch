import 'dart:io';

import 'package:depouch/models/habit_models.dart';
import 'package:depouch/models/pouch_event.dart';
import 'package:depouch/services/habit_atlas_service.dart';
import 'package:depouch/theme/app_theme.dart';
import 'package:depouch/widgets/habit_association_visuals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('S12.1 HabitAssetResolver resolves all 12 seeded routines + custom', () {
    final now = DateTime.utc(2026, 12, 15);
    final seeded = HabitAtlasService.seedDefaultRoutines(nowUtc: now);
    expect(seeded.length, 12);

    for (final ctx in seeded) {
      final path = HabitAssetResolver.assetPathFor(ctx);
      expect(path, 'assets/habits/${ctx.id}.png');
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }

    final custom = HabitContext(
      id: 'routine_custom_123',
      name: 'Evening Walk',
      iconKey: 'star',
      category: 'custom',
      isCustom: true,
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    expect(
      HabitAssetResolver.assetPathFor(custom),
      HabitAssetResolver.customAssetPath,
    );
    expect(File(HabitAssetResolver.customAssetPath).existsSync(), isTrue);
  });

  testWidgets(
    'S12.2 HabitAssociationBreakdownCard handles cold-start honestly',
    (tester) async {
      final now = DateTime.utc(2026, 12, 15);
      final seeded = HabitAtlasService.seedDefaultRoutines(nowUtc: now);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: HabitAssociationBreakdownCard(
              contexts: seeded,
              evidenceByContext: const {},
              pouchEvents: const [],
            ),
          ),
        ),
      );

      expect(find.text('Habit Association Breakdown'), findsOneWidget);
      expect(
        find.textContaining('No demo insights are fabricated.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'S12.2/S12.3 Populated breakdown & RoutineAvatar render cleanly on phone & iPad',
    (tester) async {
      final now = DateTime.utc(2026, 12, 15);
      final seeded = HabitAtlasService.seedDefaultRoutines(nowUtc: now);
      final coffee = seeded.firstWhere(
        (c) => c.id == HabitAtlasService.morningCoffeeId,
      );
      final stress = seeded.firstWhere(
        (c) => c.id == HabitAtlasService.highStressId,
      );

      final evidence = {
        coffee.id: const HabitEvidenceSummary(
          habitContextId: HabitAtlasService.morningCoffeeId,
          state: HabitProgressionState.buildingConfidence,
          everReclaimed: false,
          reclaimedAtUtc: null,
          totalExperiences: 4,
          noUseCount: 3,
          usedCount: 1,
          unknownCount: 0,
          distinctNoUseDays: 3,
          recentSlipCount: 1,
          averageDifficulty: 3.0,
          averageCravingIntensity: 6.5,
          basisExplanation: '3 nicotine-free, 1 used.',
        ),
        stress.id: const HabitEvidenceSummary(
          habitContextId: HabitAtlasService.highStressId,
          state: HabitProgressionState.practicing,
          everReclaimed: false,
          reclaimedAtUtc: null,
          totalExperiences: 2,
          noUseCount: 1,
          usedCount: 1,
          unknownCount: 0,
          distinctNoUseDays: 1,
          recentSlipCount: 1,
          averageDifficulty: 4.0,
          averageCravingIntensity: 8.0,
          basisExplanation: '1 nicotine-free, 1 used.',
        ),
      };

      final pouches = [
        PouchEvent(
          id: 'p1',
          occurredAtUtc: now,
          localDateKey: '2026-12-15',
          mgPerPouch: 6.0,
          estimatedCost: 0.43,
          triggerContextId: coffee.id,
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
        PouchEvent(
          id: 'p2',
          occurredAtUtc: now,
          localDateKey: '2026-12-15',
          mgPerPouch: 6.0,
          estimatedCost: 0.43,
          triggerContextId: stress.id,
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      ];

      for (final size in [const Size(360, 680), const Size(840, 1100)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    RoutineProgressionStepper(
                      state: HabitProgressionState.buildingConfidence,
                    ),
                    HabitAssociationBreakdownCard(
                      contexts: seeded,
                      evidenceByContext: evidence,
                      pouchEvents: pouches,
                      selectedContextId: coffee.id,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Morning Coffee'), findsOneWidget);
        expect(find.text('Urge 6.5/10'), findsOneWidget);
        expect(
          find.text('3 free • 1 used • 50% of tagged uses'),
          findsOneWidget,
        );
        expect(find.text('Stage 4 of 6: Building Confidence'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    },
  );
}
