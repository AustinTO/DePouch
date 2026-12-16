import 'package:depouch/motion/depouch_motion_contracts.dart';
import 'package:depouch/motion/depouch_motion_fallbacks.dart';
import 'package:depouch/motion/depouch_motion_view.dart';
import 'package:depouch/motion/motion_diagnostics.dart';
import 'package:depouch/motion/motion_gallery_screen.dart';
import 'package:depouch/motion/rive_runtime_service.dart';
import 'package:depouch/screens/onboarding_screen.dart';
import 'package:depouch/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' show ViewModelInstance;

class _ReadyModel extends Fake implements ViewModelInstance {}

void main() {
  testWidgets('Continue lets the selected pouch finish before changing steps', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: OnboardingScreen(onCompleted: (_) async {})),
    );
    final pouch = tester.widget<DepouchMotionView>(
      find.byType(DepouchMotionView),
    );
    pouch.onViewModelReady!(_ReadyModel());
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.text('Gradual Reduction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('1/4'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('2/4'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(find.text('1/4'), findsOneWidget);
  });

  test('DepouchMotionAsset registry covers all 12 consolidated artboards', () {
    expect(DepouchMotionAsset.values.length, 12);
    final gpuAssets = DepouchMotionAsset.values
        .where((a) => a.usesGpuCanvas)
        .toList();
    expect(gpuAssets.length, 5);
    expect(
      gpuAssets.map((a) => a.artboardName),
      containsAll([
        'PouchDissolution',
        'CravingWave',
        'CopingLab',
        'FreedomIdentity',
        'LaunchSplash',
      ]),
    );
  });

  testWidgets(
    'DepouchMotionView renders fallback cleanly when native unavailable',
    (tester) async {
      RiveRuntimeService.instance.resetForTesting();
      MotionDiagnostics.instance.clearSurfaces();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: DepouchMotionView(
              assetId: DepouchMotionAsset.dailyBudgetRing.id,
              assetPath: DepouchMotionAsset.dailyBudgetRing.assetPath,
              artboardName: DepouchMotionAsset.dailyBudgetRing.artboardName,
              stateMachineName:
                  DepouchMotionAsset.dailyBudgetRing.stateMachineName,
              fallbackBuilder: (_) => const Text('Fallback Active'),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Fallback Active'), findsOneWidget);
    },
  );

  testWidgets('MotionGalleryScreen renders asset selector and diagnostics', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const MotionGalleryScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('UNBOUND Motion Gallery (Dev)'), findsOneWidget);
    expect(find.text('Interactive Bindings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Runtime Diagnostics'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Runtime Diagnostics'), findsOneWidget);
  });

  testWidgets('DepouchMotionView invokes onFallback for splash and rehearsal', (
    tester,
  ) async {
    RiveRuntimeService.instance.resetForTesting();
    MotionDiagnostics.instance.clearSurfaces();

    var splashFallbackCalled = false;
    var rehearsalFallbackCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: DepouchMotionView(
                  assetId: DepouchMotionAsset.launchSplash.id,
                  assetPath: DepouchMotionAsset.launchSplash.assetPath,
                  artboardName: DepouchMotionAsset.launchSplash.artboardName,
                  stateMachineName:
                      DepouchMotionAsset.launchSplash.stateMachineName,
                  onFallback: () => splashFallbackCalled = true,
                  fallbackBuilder: (_) => const Text('Splash Fallback'),
                ),
              ),
              Expanded(
                child: DepouchMotionView(
                  assetId: DepouchMotionAsset.freedomRehearsal.id,
                  assetPath: DepouchMotionAsset.freedomRehearsal.assetPath,
                  artboardName:
                      DepouchMotionAsset.freedomRehearsal.artboardName,
                  stateMachineName:
                      DepouchMotionAsset.freedomRehearsal.stateMachineName,
                  onFallback: () => rehearsalFallbackCalled = true,
                  fallbackBuilder: (_) => const Text('Rehearsal Fallback'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.runAsync(
      () => RiveRuntimeService.instance.ensureInitialized(),
    );
    await tester.pumpAndSettle();
    expect(splashFallbackCalled, isTrue);
    expect(rehearsalFallbackCalled, isTrue);
    expect(find.text('Splash Fallback'), findsOneWidget);
    expect(find.text('Rehearsal Fallback'), findsOneWidget);
  });

  testWidgets('TactileCopingFallback responds to touch across all 4 modes', (
    tester,
  ) async {
    for (final mode in CopingLabToolMode.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 200,
              child: TactileCopingFallback(
                key: ValueKey(mode),
                mode: mode,
                tensionLevel: 0.7,
              ),
            ),
          ),
        ),
      );
      expect(find.text('0%'), findsOneWidget);
      await tester.tap(find.byType(TactileCopingFallback));
      await tester.pump();
      expect(find.text('0%'), findsNothing);
    }
  });
}
