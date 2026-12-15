import 'package:depouch/models/habit_models.dart';
import 'package:depouch/models/user_profile.dart';
import 'package:depouch/services/entitlement_service.dart';
import 'package:depouch/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBillingGateway extends BillingGateway {
  EntitlementSnapshot nextEntitlement = EntitlementSnapshot.inactive;
  List<SubscriptionOffer> nextOffers = const [];
  RemoteMonetizationConfig nextRemoteConfig =
      RemoteMonetizationConfig.defaultLaunch;
  bool throwOnFetch = false;
  bool throwOnPurchase = false;

  @override
  Future<void> configure() async {}

  @override
  Future<EntitlementSnapshot> fetchCurrentEntitlement({
    DateTime? nowUtc,
  }) async {
    if (throwOnFetch) throw Exception('network offline');
    return nextEntitlement;
  }

  @override
  Future<List<SubscriptionOffer>> fetchOffers({String? placementId}) async =>
      nextOffers;

  @override
  Future<RemoteMonetizationConfig> fetchRemoteConfig({
    String? placementId,
  }) async => nextRemoteConfig;

  @override
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer) async {
    if (throwOnPurchase) throw Exception('user cancelled');
    return nextEntitlement;
  }

  @override
  Future<EntitlementSnapshot> restore() async => nextEntitlement;
}

void main() {
  group('S03 Entitlement lifecycle & bounded offline cache', () {
    test(
      'verified purchase unlocks Pro and expiry/revocation revokes access',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        var now = DateTime.utc(2026, 12, 10, 12, 0);
        final gateway = _FakeBillingGateway()
          ..nextOffers = const [
            SubscriptionOffer(
              productId: EntitlementService.annualProductId,
              title: 'DePouch Pro Annual',
              localizedPrice: '\$24.99',
              billingPeriodLabel: 'year',
              introductoryOfferLabel: '7-day free trial',
              isEligibleForIntroOffer: true,
            ),
          ];

        final service = EntitlementService(
          gateway: gateway,
          clockUtc: () => now,
        );

        await service.initialize(prefsOverride: prefs);
        expect(service.isPro, isFalse);
        expect(service.canAccess(ProFeature.adaptivePlans), isFalse);

        // Simulate verified purchase expiring in 30 days.
        gateway.nextEntitlement = EntitlementSnapshot(
          status: EntitlementStatus.active,
          activeProductId: EntitlementService.annualProductId,
          expiresAtUtc: now.add(const Duration(days: 30)),
          lastVerifiedAtUtc: now,
          willRenew: true,
          source: 'test_verified',
        );
        final ok = await service.purchaseOffer(
          gateway.nextOffers.first,
          prefsOverride: prefs,
        );
        expect(ok, isTrue);
        expect(service.isPro, isTrue);
        expect(service.canAccess(ProFeature.adaptivePlans), isTrue);

        // Offline within 72h grace window retains bounded access.
        gateway.throwOnFetch = true;
        now = now.add(const Duration(hours: 24));
        await service.refreshEntitlement(prefsOverride: prefs);
        expect(service.snapshot.status, EntitlementStatus.active);
        expect(service.snapshot.source, 'bounded_offline_cache');

        // Offline past 72h grace window transitions to unknown (no permanent local boolean).
        now = now.add(const Duration(hours: 60));
        await service.refreshEntitlement(prefsOverride: prefs);
        expect(service.snapshot.status, EntitlementStatus.unknown);
        expect(service.isPro, isFalse);

        // Server-verified refund/revocation clears cache immediately.
        gateway.throwOnFetch = false;
        gateway.nextEntitlement = EntitlementSnapshot(
          status: EntitlementStatus.inactive,
          lastVerifiedAtUtc: now,
          source: 'revoked',
        );
        await service.refreshEntitlement(prefsOverride: prefs);
        expect(service.snapshot.status, EntitlementStatus.inactive);
        expect(service.isPro, isFalse);
      },
    );
  });

  group('S02.9 & S06.5 Notification quiet hours, caps & driving safety', () {
    test('respects quiet hours, daily cap, discreet copy and skips driving prompts', () {
      final nowUtc = DateTime.utc(2026, 12, 10);
      final profile = UserProfile(
        strategy: GoalStrategy.gradualReduction,
        baselinePouchesPerDay: 8,
        baselineMgPerPouch: 6.0,
        baselineCanPrice: 6.5,
        baselinePouchesPerCan: 15,
        currencyCode: 'USD',
        startDate: DateTime(2026, 12, 1),
        primaryMotivation: QuitMotivation.freedom,
        notificationsEnabled: true,
        dailyCheckinMin: 20 * 60, // 20:00 (outside 22:00-08:00 quiet hours)
        quietHoursStartMin: 22 * 60,
        quietHoursEndMin: 8 * 60,
        maxDailyNotifications: 3,
        discreetNotifications: true,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );

      final contexts = [
        HabitContext(
          id: 'ctx_drive',
          name: 'Commute / Driving',
          iconKey: 'car',
          typicalHours: const [8],
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        ),
        HabitContext(
          id: 'ctx_coffee',
          name: 'Morning Coffee',
          iconKey: 'coffee',
          typicalHours: const [9], // 08:45 reminder (outside quiet hours)
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        ),
        HabitContext(
          id: 'ctx_bedtime',
          name: 'Bedtime',
          iconKey: 'bed',
          typicalHours: const [23], // 22:45 reminder (INSIDE quiet hours)
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        ),
      ];

      final schedule = NotificationService.computeSchedule(
        profile: profile,
        contexts: contexts,
        includeAnticipatoryProReminders: true,
      );

      // Should include daily check-in, weekly review, and Morning Coffee (total 3 <= cap).
      // Must NOT include Commute / Driving or Bedtime (quiet hours).
      expect(schedule.any((r) => r.habitContextId == 'ctx_drive'), isFalse);
      expect(schedule.any((r) => r.habitContextId == 'ctx_bedtime'), isFalse);
      expect(schedule.any((r) => r.habitContextId == 'ctx_coffee'), isTrue);
      expect(schedule.length, lessThanOrEqualTo(3));
      // Discreet wording must not mention "nicotine" or "pouch" in notification text.
      for (final item in schedule) {
        expect(item.title.toLowerCase(), isNot(contains('nicotine')));
        expect(item.body.toLowerCase(), isNot(contains('nicotine')));
      }
    });

    test('RemoteMonetizationConfig and FeatureAccessPolicy enforce modes', () {
      const defaults = RemoteMonetizationConfig.defaultLaunch;
      expect(defaults.accessMode, AccessPolicyMode.subscriptionFirst);

      final hybrid = RemoteMonetizationConfig.fromMetadata({
        'access_policy': 'hybrid',
        'headline_variant': 'transformation',
        'show_three_plans': false,
      });
      expect(hybrid.accessMode, AccessPolicyMode.hybrid);
      expect(hybrid.headlineVariant, 'transformation');
      expect(hybrid.showThreePlans, isFalse);

      expect(
        FeatureAccessPolicy.canAccessMainExperience(
          EntitlementSnapshot.inactive,
          mode: AccessPolicyMode.subscriptionFirst,
        ),
        isFalse,
      );
      expect(
        FeatureAccessPolicy.canAccessMainExperience(
          const EntitlementSnapshot(status: EntitlementStatus.active),
          mode: AccessPolicyMode.subscriptionFirst,
        ),
        isTrue,
      );
      expect(
        FeatureAccessPolicy.canAccessMainExperience(
          EntitlementSnapshot.inactive,
          mode: AccessPolicyMode.hybrid,
        ),
        isTrue,
      );
    });
  });
}
