import 'dart:async';
import 'dart:io';

import 'package:depouch/data/app_database.dart';
import 'package:depouch/data/depouch_repository.dart';
import 'package:depouch/main.dart';
import 'package:depouch/models/user_profile.dart';
import 'package:depouch/services/demo_fixtures.dart';
import 'package:depouch/services/entitlement_service.dart';
import 'package:depouch/services/notification_service.dart';
import 'package:depouch/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestGateway extends BillingGateway {
  _TestGateway({
    this.isPro = false,
    this.accessMode = AccessPolicyMode.freemium,
  });
  final bool isPro;
  final AccessPolicyMode accessMode;

  @override
  Future<void> configure() async {}

  @override
  Future<EntitlementSnapshot> fetchCurrentEntitlement({
    DateTime? nowUtc,
  }) async {
    return isPro
        ? EntitlementSnapshot(
            status: EntitlementStatus.active,
            activeProductId: EntitlementService.annualProductId,
            lastVerifiedAtUtc: nowUtc ?? DateTime.now().toUtc(),
            source: 'test_pro',
          )
        : EntitlementSnapshot.inactive;
  }

  @override
  Future<List<SubscriptionOffer>> fetchOffers({String? placementId}) async =>
      const [
        SubscriptionOffer(
          productId: EntitlementService.annualProductId,
          title: 'DePouch Pro Annual',
          localizedPrice: '\$29.99',
          billingPeriodLabel: 'year',
        ),
      ];

  @override
  Future<RemoteMonetizationConfig> fetchRemoteConfig({
    String? placementId,
  }) async => RemoteMonetizationConfig(accessMode: accessMode);

  @override
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer) async =>
      fetchCurrentEntitlement();

  @override
  Future<EntitlementSnapshot> restore() async => fetchCurrentEntitlement();
}

class _TransientReadFailure extends DePouchRepository {
  _TransientReadFailure(super.db);

  bool fail = true;

  @override
  Future<UserProfile?> loadUserProfile() async {
    if (fail) {
      fail = false;
      throw StateError('Storage unavailable');
    }
    return super.loadUserProfile();
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<(AppController, AppDatabase, Directory)> buildTestController({
    bool failFirstRead = false,
    bool isPro = false,
    AccessPolicyMode accessMode = AccessPolicyMode.freemium,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final dir = Directory.systemTemp.createTempSync('depouch_widget_test_');
    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: '${dir.path}/widget.db',
    );
    final repo = failFirstRead
        ? _TransientReadFailure(db)
        : DePouchRepository(db);
    final entitlements = EntitlementService(
      gateway: _TestGateway(isPro: isPro, accessMode: accessMode),
    );
    final notifications = NotificationService();
    final controller = AppController(
      repository: repo,
      entitlements: entitlements,
      notifications: notifications,
    );
    await controller.initialize();
    return (controller, db, dir);
  }

  testWidgets('failed startup read blocks onboarding until retry', (
    tester,
  ) async {
    final setup = await tester.runAsync(
      () => buildTestController(failFirstRead: true),
    );
    final (controller, db, dir) = setup!;
    addTearDown(() async {
      controller.entitlements.dispose();
      controller.dispose();
      await tester.runAsync(() => db.close());
      dir.deleteSync(recursive: true);
    });
    await tester.pumpWidget(DePouchApp(controllerOverride: controller));
    expect(find.text('Continue'), findsNothing);
    await tester.runAsync(() async {
      final ready = Completer<void>();
      void onLoaded() {
        if (!controller.loading && !ready.isCompleted) ready.complete();
      }

      controller.addListener(onLoaded);
      await tester.tap(find.text('Try again'));
      await ready.future.timeout(const Duration(seconds: 5));
      controller.removeListener(onLoaded);
    });
    await tester.pumpAndSettle();
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets(
    'S02/S08 end-to-end: onboarding -> 1-tap log -> undo -> 4 tabs -> SOS -> Settings',
    (tester) async {
      final setup = await tester.runAsync(
        () => buildTestController(isPro: false),
      );
      final (controller, db, dir) = setup!;
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        controller.entitlements.dispose();
        controller.dispose();
        await tester.runAsync(() => db.close());
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      await tester.pumpWidget(DePouchApp(controllerOverride: controller));
      await tester.pumpAndSettle();

      // Step 1: Strategy
      expect(find.text('Quit the habit,\nnot just the pouch.'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 2: Baseline
      expect(find.text('Your current baseline'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3: Routines & motivation
      expect(find.text('Your strongest cues'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 4: Summary -> Start My Plan
      expect(find.text('Your personalized UNBOUND plan'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Start My Plan'));
        for (var i = 0; i < 40 && controller.profile == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      // Optional paywall appears because test gateway returned an offer; tap Continue Free.
      if (find.text('Continue Free').evaluate().isNotEmpty) {
        await tester.tap(find.text('Continue Free'));
        await tester.pumpAndSettle();
      }

      // Now on MainShell -> 4 primary tabs
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('Habits'), findsOneWidget);
      expect(find.text('Progress'), findsOneWidget);

      // 1-tap default pouch log
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('log_default_pouch_btn')));
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
      expect(controller.events.length, 1);

      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Log Pouch'), findsOneWidget);

      // Immediate Undo
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('undo_pouch_btn')));
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
      expect(controller.events.length, 0);

      // Open free Craving SOS & toggle driving-safe mode
      await tester.ensureVisible(find.byKey(const Key('open_sos_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_sos_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Craving SOS'), findsAtLeastNWidgets(1));
      await tester.tap(find.text('Driving safe'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Driving-safe mode'), findsOneWidget);
      await tester.tap(find.byTooltip('Close SOS'));
      await tester.pumpAndSettle();

      // Navigate across all 4 primary tabs
      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('14-Day Target Schedule'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('14-Day Target Schedule'), findsOneWidget);

      await tester.tap(find.text('Habits'));
      await tester.pumpAndSettle();
      expect(find.text('Habit Atlas'), findsOneWidget);

      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      expect(find.text('Progress & History'), findsOneWidget);

      // Return to Today & open Settings
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Settings'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Delete All Local Data'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Export JSON Backup (Free)'), findsOneWidget);
      expect(find.text('Delete All Local Data'), findsOneWidget);
    },
  );

  testWidgets(
    'S07/S08 accessibility: large text scale and tablet layout render cleanly',
    (tester) async {
      final setup = await tester.runAsync(
        () => buildTestController(isPro: true),
      );
      final (controller, db, dir) = setup!;
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        controller.entitlements.dispose();
        controller.dispose();
        await tester.runAsync(() => db.close());
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final demo = DemoFixtures.buildCoherentDataset();
      await tester.runAsync(
        () => controller.completeOnboarding(
          profile: demo.profile,
          defaultProductName: 'Mint 6mg',
          selectedRoutineIds: const [],
        ),
      );

      // Verify large text (1.5x) on compact phone without overflow exceptions.
      tester.view.physicalSize = const Size(360, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: DePouchApp(controllerOverride: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verify tablet layout (840x1100) across tabs without exceptions.
      tester.view.physicalSize = const Size(840, 1100);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Habits'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'S03 subscription-first gate preserves Craving SOS and My Data & Privacy',
    (tester) async {
      final setup = await tester.runAsync(
        () => buildTestController(
          isPro: false,
          accessMode: AccessPolicyMode.subscriptionFirst,
        ),
      );
      final (controller, db, dir) = setup!;
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        controller.entitlements.dispose();
        controller.dispose();
        await tester.runAsync(() => db.close());
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final demo = DemoFixtures.buildCoherentDataset();
      await tester.runAsync(
        () => controller.completeOnboarding(
          profile: demo.profile,
          defaultProductName: 'Mint 6mg',
          selectedRoutineIds: const [],
        ),
      );

      await tester.pumpWidget(DePouchApp(controllerOverride: controller));
      await tester.pumpAndSettle();

      expect(find.text('Craving SOS'), findsOneWidget);
      expect(find.text('My Data & Privacy'), findsOneWidget);
      expect(find.text('Continue Free'), findsNothing);

      // Verify Craving SOS can be opened without paywall obstruction.
      await tester.tap(find.text('Craving SOS'));
      await tester.pumpAndSettle();
      expect(find.text('Physiological Sigh'), findsWidgets);
      expect(find.text('Start Timer'), findsOneWidget);
    },
  );
}
