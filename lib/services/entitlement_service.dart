import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remotely configurable monetization access mode (S03, S03B).
enum AccessPolicyMode {
  /// Personalized onboarding + previews followed by required subscription or eligible trial.
  subscriptionFirst('subscription_first'),

  /// Limited tracking and selected experiences available before upgrading.
  hybrid('hybrid'),

  /// Basic tracking, manual plans, and limited behavioral tools; advanced capabilities gated.
  freemium('freemium');

  const AccessPolicyMode(this.wireName);
  final String wireName;

  static AccessPolicyMode fromWire(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'hybrid' => AccessPolicyMode.hybrid,
      'freemium' => AccessPolicyMode.freemium,
      _ => AccessPolicyMode.subscriptionFirst,
    };
  }
}

/// Contextual RevenueCat placement identifiers (S03B).
enum PaywallPlacement {
  onboarding('onboarding'),
  adaptivePlanning('adaptive_planning'),
  advancedHabits('advanced_habits'),
  copingInsights('coping_insights'),
  settings('settings');

  const PaywallPlacement(this.id);
  final String id;
}

/// Remotely configurable monetization presentation & experiment flags (S03B).
/// Parsed from RevenueCat Offering metadata with safe launch defaults.
class RemoteMonetizationConfig {
  const RemoteMonetizationConfig({
    this.accessMode = AccessPolicyMode.subscriptionFirst,
    this.headlineVariant = 'savings',
    this.showThreePlans = true,
    this.preferHostedPaywall = true,
  });

  final AccessPolicyMode accessMode;
  final String headlineVariant;
  final bool showThreePlans;
  final bool preferHostedPaywall;

  static const RemoteMonetizationConfig defaultLaunch =
      RemoteMonetizationConfig();

  factory RemoteMonetizationConfig.fromMetadata(Map<String, Object?>? meta) {
    if (meta == null || meta.isEmpty) return defaultLaunch;
    final accessMode = AccessPolicyMode.fromWire(
      meta['access_policy']?.toString(),
    );
    final headline = meta['headline_variant']?.toString().trim();
    final showThreeRaw = meta['show_three_plans'];
    final hostedRaw = meta['prefer_hosted_paywall'];
    return RemoteMonetizationConfig(
      accessMode: accessMode,
      headlineVariant: (headline == 'transformation' || headline == 'savings')
          ? headline!
          : 'savings',
      showThreePlans: showThreeRaw is bool
          ? showThreeRaw
          : showThreeRaw?.toString().toLowerCase() != 'false',
      preferHostedPaywall: hostedRaw is bool
          ? hostedRaw
          : hostedRaw?.toString().toLowerCase() != 'false',
    );
  }
}

/// Features gated by DePouch Pro (S03.6).
/// Free features (logging, editing, history, savings, manual targets,
/// basic Habit Atlas, immediate SOS, resources, export, deletion) are NEVER gated.
enum ProFeature {
  adaptivePlans('Adaptive Reduction Plans'),
  personalizedRehearsals('Personalized Freedom Rehearsals'),
  advancedAtlasAndRadar('Craving Radar & Advanced Atlas'),
  copingPlaybookAndExperiments('Personal Coping Playbook & Experiments'),
  advancedReports('Advanced Trends & Interval Reports'),
  intelligentReminders('Anticipatory Routine Reminders');

  const ProFeature(this.displayName);
  final String displayName;
}

/// Observable subscription entitlement lifecycle state (S03.3).
enum EntitlementStatus {
  loading,
  active,
  inactive,
  pending,
  unknown;

  bool get grantsProAccess => this == EntitlementStatus.active;
}

/// Verified product/package metadata retrieved from StoreKit / Play / RevenueCat.
class SubscriptionOffer {
  const SubscriptionOffer({
    required this.productId,
    required this.title,
    required this.localizedPrice,
    required this.billingPeriodLabel,
    this.introductoryOfferLabel,
    this.isEligibleForIntroOffer = false,
    this.revenueCatPackage,
  });

  final String productId;
  final String title;
  final String localizedPrice;
  final String billingPeriodLabel;

  /// Only populated when verified from StoreKit / Play / RevenueCat.
  final String? introductoryOfferLabel;
  final bool isEligibleForIntroOffer;
  final Package? revenueCatPackage;
}

/// Immutable snapshot of verified entitlement state.
class EntitlementSnapshot {
  const EntitlementSnapshot({
    required this.status,
    this.activeProductId,
    this.expiresAtUtc,
    this.lastVerifiedAtUtc,
    this.inGracePeriod = false,
    this.billingIssueDetected = false,
    this.willRenew = false,
    this.source = 'uninitialized',
  });

  final EntitlementStatus status;
  final String? activeProductId;
  final DateTime? expiresAtUtc;
  final DateTime? lastVerifiedAtUtc;
  final bool inGracePeriod;
  final bool billingIssueDetected;
  final bool willRenew;
  final String source;

  bool get isPro => status.grantsProAccess;

  static const loading = EntitlementSnapshot(
    status: EntitlementStatus.loading,
    source: 'loading',
  );

  static const inactive = EntitlementSnapshot(
    status: EntitlementStatus.inactive,
    source: 'inactive',
  );
}

/// Centralized access policy (S03, S03.3, S03.6, S03B).
/// Essential craving support (SOS), educational resources, restoration, privacy,
/// export/deletion, and previously recorded user data are NEVER gated.
class FeatureAccessPolicy {
  static bool canAccessMainExperience(
    EntitlementSnapshot snapshot, {
    AccessPolicyMode mode = AccessPolicyMode.subscriptionFirst,
  }) {
    if (mode != AccessPolicyMode.subscriptionFirst) return true;
    return snapshot.isPro;
  }

  static bool canAccess(
    ProFeature feature,
    EntitlementSnapshot snapshot, {
    AccessPolicyMode mode = AccessPolicyMode.subscriptionFirst,
  }) {
    return snapshot.status == EntitlementStatus.active;
  }
}

/// Abstraction over RevenueCat / Store billing so business rules are 100% testable
/// without mocking platform channels.
abstract class BillingGateway {
  Future<void> configure();
  Future<EntitlementSnapshot> fetchCurrentEntitlement({DateTime? nowUtc});
  Future<List<SubscriptionOffer>> fetchOffers({String? placementId});
  Future<RemoteMonetizationConfig> fetchRemoteConfig({String? placementId});
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer);
  Future<EntitlementSnapshot> restore();
  Future<bool> presentHostedPaywall({String? placementId}) async => false;
  Future<bool> presentCustomerCenter() async => false;
}

/// RevenueCat (`purchases_flutter`) gateway configured via app-specific
/// `--dart-define` public SDK keys (S03.2, S03.8).
/// Never sends behavioral, craving, or routine data to RevenueCat.
class RevenueCatBillingGateway implements BillingGateway {
  RevenueCatBillingGateway({
    this.iosApiKey = const String.fromEnvironment(
      'REVENUECAT_IOS_KEY',
      defaultValue: 'appl_nfWLToBjLDbzixuRrsiUdncEFbY',
    ),
    this.androidApiKey = const String.fromEnvironment(
      'REVENUECAT_ANDROID_KEY',
      defaultValue: 'goog_CdOdRVjhcLgKmuxlhNEBbZklxYc',
    ),
    this.entitlementId = 'pro',
  });

  final String iosApiKey;
  final String androidApiKey;
  final String entitlementId;
  bool _configured = false;

  bool get hasConfiguredKey {
    if (kIsWeb) return false;
    if (Platform.isIOS || Platform.isMacOS) return iosApiKey.isNotEmpty;
    if (Platform.isAndroid) return androidApiKey.isNotEmpty;
    return false;
  }

  @override
  Future<void> configure() async {
    if (_configured || !hasConfiguredKey) return;
    final key = (Platform.isIOS || Platform.isMacOS)
        ? iosApiKey
        : androidApiKey;
    final config = PurchasesConfiguration(key);
    await Purchases.configure(config);
    _configured = true;
  }

  @override
  Future<EntitlementSnapshot> fetchCurrentEntitlement({
    DateTime? nowUtc,
  }) async {
    if (!_configured) {
      return const EntitlementSnapshot(
        status: EntitlementStatus.inactive,
        source: 'unconfigured_store',
      );
    }
    final info = await Purchases.getCustomerInfo();
    return mapCustomerInfo(info, nowUtc: nowUtc);
  }

  Future<Offering?> _resolveOffering({String? placementId}) async {
    if (!_configured) return null;
    if (placementId != null && placementId.isNotEmpty) {
      try {
        final placed = await Purchases.getCurrentOfferingForPlacement(
          placementId,
        );
        if (placed != null) return placed;
      } catch (_) {
        // Fall through to default current offering.
      }
    }
    final offerings = await Purchases.getOfferings();
    return offerings.current;
  }

  @override
  Future<RemoteMonetizationConfig> fetchRemoteConfig({
    String? placementId,
  }) async {
    if (!_configured) return RemoteMonetizationConfig.defaultLaunch;
    try {
      final offering = await _resolveOffering(placementId: placementId);
      return RemoteMonetizationConfig.fromMetadata(offering?.metadata);
    } catch (_) {
      return RemoteMonetizationConfig.defaultLaunch;
    }
  }

  @override
  Future<List<SubscriptionOffer>> fetchOffers({String? placementId}) async {
    if (!_configured) return const [];
    final current = await _resolveOffering(placementId: placementId);
    if (current == null) return const [];

    Map<String, IntroEligibility> introEligibility = const {};
    if (Platform.isIOS || Platform.isMacOS) {
      try {
        final ids = current.availablePackages
            .map((p) => p.storeProduct.identifier)
            .toList();
        if (ids.isNotEmpty) {
          introEligibility =
              await Purchases.checkTrialOrIntroductoryPriceEligibility(ids);
        }
      } catch (_) {
        // Keep conservative eligibility from StoreProduct.introductoryPrice.
      }
    }

    return current.availablePackages.map((pkg) {
      final product = pkg.storeProduct;
      final intro = product.introductoryPrice;
      final eligibility = introEligibility[product.identifier]?.status;
      final verifiedEligible =
          intro != null &&
          (eligibility == null ||
              eligibility ==
                  IntroEligibilityStatus.introEligibilityStatusEligible);

      String? introLabel;
      if (verifiedEligible && intro.price == 0) {
        introLabel = intro.periodUnit == PeriodUnit.unknown
            ? 'Free trial'
            : '${intro.periodNumberOfUnits}-${intro.periodUnit.name} free trial';
      } else if (verifiedEligible) {
        introLabel = '${intro.priceString} introductory offer';
      }

      final periodLabel = switch (pkg.packageType) {
        PackageType.annual => 'year',
        PackageType.monthly => 'month',
        PackageType.weekly => 'week',
        PackageType.lifetime => 'lifetime',
        _ => product.subscriptionPeriod ?? 'period',
      };

      return SubscriptionOffer(
        productId: product.identifier,
        title: product.title.isNotEmpty ? product.title : pkg.identifier,
        localizedPrice: product.priceString,
        billingPeriodLabel: periodLabel,
        introductoryOfferLabel: introLabel,
        isEligibleForIntroOffer: verifiedEligible,
        revenueCatPackage: pkg,
      );
    }).toList();
  }

  @override
  Future<bool> presentHostedPaywall({String? placementId}) async {
    if (!_configured || !(Platform.isIOS || Platform.isAndroid)) {
      return false;
    }
    try {
      final offering = await _resolveOffering(placementId: placementId);
      await RevenueCatUI.presentPaywall(
        offering: offering,
        displayCloseButton: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> presentCustomerCenter() async {
    if (!_configured || !(Platform.isIOS || Platform.isAndroid)) {
      return false;
    }
    try {
      await RevenueCatUI.presentCustomerCenter();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer) async {
    if (!_configured || offer.revenueCatPackage == null) {
      throw StateError('Store products are not currently available.');
    }
    final result = await Purchases.purchase(
      PurchaseParams.package(offer.revenueCatPackage!),
    );
    return mapCustomerInfo(result.customerInfo);
  }

  @override
  Future<EntitlementSnapshot> restore() async {
    if (!_configured) {
      return const EntitlementSnapshot(
        status: EntitlementStatus.inactive,
        source: 'unconfigured_store',
      );
    }
    final info = await Purchases.restorePurchases();
    return mapCustomerInfo(info);
  }

  EntitlementSnapshot mapCustomerInfo(CustomerInfo info, {DateTime? nowUtc}) {
    final now = nowUtc ?? DateTime.now().toUtc();
    // Require exact `pro` entitlement — never fall back to arbitrary entitlements.
    final activeEntitlement = info.entitlements.active[entitlementId];

    if (activeEntitlement != null && activeEntitlement.isActive) {
      final expires = activeEntitlement.expirationDate != null
          ? DateTime.tryParse(activeEntitlement.expirationDate!)?.toUtc()
          : null;
      final billingIssue = activeEntitlement.billingIssueDetectedAt != null;
      return EntitlementSnapshot(
        status: EntitlementStatus.active,
        activeProductId: activeEntitlement.productIdentifier,
        expiresAtUtc: expires,
        lastVerifiedAtUtc: now,
        inGracePeriod: billingIssue,
        billingIssueDetected: billingIssue,
        willRenew: activeEntitlement.willRenew,
        source: 'revenuecat_verified',
      );
    }

    return EntitlementSnapshot(
      status: EntitlementStatus.inactive,
      lastVerifiedAtUtc: now,
      source: 'revenuecat_verified',
    );
  }
}

/// Verified entitlement controller with bounded offline cache (S03.2–S03.3).
/// Never uses a permanent local boolean to grant indefinite Pro access.
class EntitlementService extends ChangeNotifier {
  EntitlementService({
    BillingGateway? gateway,
    this.offlineGraceDuration = const Duration(hours: 72),
    DateTime Function()? clockUtc,
  }) : _gateway = gateway ?? RevenueCatBillingGateway(),
       _clockUtc = clockUtc ?? (() => DateTime.now().toUtc());

  /// Existing registered ASC products (preserved per S03.1) + proposed monthly.
  static const String annualProductId = 'com.puphr.depouch.pro.annual';
  static const String weeklyProductId = 'com.puphr.depouch.pro.weekly';
  static const String monthlyProductId = 'com.puphr.depouch.pro.monthly';

  static const String _cacheVerifiedAtKey = 'depouch_ent_verified_at_v2';
  static const String _cacheExpiresAtKey = 'depouch_ent_expires_at_v2';
  static const String _cacheProductIdKey = 'depouch_ent_product_id_v2';

  final BillingGateway _gateway;
  final Duration offlineGraceDuration;
  final DateTime Function() _clockUtc;

  EntitlementSnapshot _snapshot = EntitlementSnapshot.loading;
  List<SubscriptionOffer> _offers = const [];
  RemoteMonetizationConfig _remoteConfig =
      RemoteMonetizationConfig.defaultLaunch;
  bool _isBusy = false;
  String? _lastError;
  Timer? _expirationTimer;
  DateTime? _lastForegroundRefreshUtc;

  EntitlementSnapshot get snapshot => _snapshot;
  List<SubscriptionOffer> get offers => _offers;
  RemoteMonetizationConfig get remoteConfig => _remoteConfig;
  AccessPolicyMode get accessMode => _remoteConfig.accessMode;
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;
  bool get isPro => _snapshot.isPro;

  bool get canAccessMainExperience =>
      FeatureAccessPolicy.canAccessMainExperience(
        _snapshot,
        mode: _remoteConfig.accessMode,
      );

  bool canAccess(ProFeature feature) => FeatureAccessPolicy.canAccess(
    feature,
    _snapshot,
    mode: _remoteConfig.accessMode,
  );

  @override
  void dispose() {
    _expirationTimer?.cancel();
    _expirationTimer = null;
    super.dispose();
  }

  Future<void> initialize({SharedPreferences? prefsOverride}) async {
    _snapshot = EntitlementSnapshot.loading;
    _lastError = null;
    notifyListeners();

    // Hydrate bounded offline cache first if still fresh so returning Pro users
    // are recognized immediately even before network verification finishes.
    await _hydrateCachedEntitlementIfFresh(prefsOverride: prefsOverride);

    try {
      await _gateway.configure().timeout(const Duration(seconds: 5));
      await refreshEntitlement(prefsOverride: prefsOverride)
          .timeout(const Duration(seconds: 6));
    } catch (e) {
      await _applyBoundedOfflineFallback(
        prefsOverride: prefsOverride,
        errorMessage: 'Unable to verify subscription status right now.',
      );
    }

    // Load offers independently so a slow/failed catalog fetch never
    // downgrades an already-verified entitlement snapshot.
    try {
      await loadOffers().timeout(const Duration(seconds: 6));
    } catch (_) {
      // loadOffers records its own user-facing error if needed.
    }
  }

  Future<void> _hydrateCachedEntitlementIfFresh({
    SharedPreferences? prefsOverride,
  }) async {
    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      final verifiedRaw = prefs.getString(_cacheVerifiedAtKey);
      if (verifiedRaw == null) return;
      final verifiedAt = DateTime.tryParse(verifiedRaw)?.toUtc();
      if (verifiedAt == null) return;
      final now = _clockUtc();
      if (now.isBefore(verifiedAt) ||
          now.difference(verifiedAt) > offlineGraceDuration) {
        return;
      }
      final expiresRaw = prefs.getString(_cacheExpiresAtKey);
      final expiresAt = expiresRaw != null
          ? DateTime.tryParse(expiresRaw)?.toUtc()
          : null;
      if (expiresAt != null && !expiresAt.isAfter(now)) return;
      _snapshot = EntitlementSnapshot(
        status: EntitlementStatus.active,
        activeProductId: prefs.getString(_cacheProductIdKey),
        expiresAtUtc: expiresAt,
        lastVerifiedAtUtc: verifiedAt,
        source: 'bounded_offline_cache',
      );
      _scheduleExpirationTimer();
      notifyListeners();
    } catch (_) {
      // Ignore cache read failures; live verification will proceed.
    }
  }

  /// Refreshes entitlement & remote config when returning to the foreground.
  Future<void> onAppResumed({SharedPreferences? prefsOverride}) async {
    final now = _clockUtc();
    if (_lastForegroundRefreshUtc != null &&
        now.difference(_lastForegroundRefreshUtc!) <
            const Duration(seconds: 5)) {
      return;
    }
    _lastForegroundRefreshUtc = now;
    await refreshEntitlement(prefsOverride: prefsOverride);
    await loadOffers();
  }

  void _scheduleExpirationTimer() {
    _expirationTimer?.cancel();
    _expirationTimer = null;
    final expiresAt = _snapshot.expiresAtUtc;
    if (!_snapshot.isPro || expiresAt == null) return;
    final now = _clockUtc();
    final remaining = expiresAt.difference(now) + const Duration(seconds: 2);
    if (remaining <= Duration.zero) {
      unawaited(refreshEntitlement());
      return;
    }
    final clamped = remaining > const Duration(days: 1)
        ? const Duration(days: 1)
        : remaining;
    _expirationTimer = Timer(clamped, () {
      unawaited(refreshEntitlement());
    });
  }

  Future<void> refreshEntitlement({
    SharedPreferences? prefsOverride,
    bool clearError = true,
  }) async {
    final now = _clockUtc();
    try {
      await _gateway.configure();
      final verified = await _gateway.fetchCurrentEntitlement(nowUtc: now);
      _snapshot = verified;
      if (clearError) {
        _lastError = null;
      }
      await _persistBoundedCache(verified, prefsOverride: prefsOverride);
      _scheduleExpirationTimer();
      notifyListeners();
    } catch (_) {
      await _applyBoundedOfflineFallback(
        prefsOverride: prefsOverride,
        errorMessage: clearError
            ? 'Offline — subscription status could not be refreshed.'
            : (_lastError ??
                  'Offline — subscription status could not be refreshed.'),
      );
    }
  }

  Future<void> loadOffers({PaywallPlacement? placement}) async {
    try {
      await _gateway.configure();
      _remoteConfig = await _gateway.fetchRemoteConfig(
        placementId: placement?.id,
      );
      _offers = await _gateway.fetchOffers(placementId: placement?.id);
      if (_offers.isNotEmpty) {
        _lastError = null;
      }
      notifyListeners();
    } catch (e) {
      _offers = const [];
      _lastError =
          'Could not load store products. Check your connection and retry.';
      notifyListeners();
    }
  }

  Future<bool> tryPresentHostedPaywall({
    PaywallPlacement? placement,
    SharedPreferences? prefsOverride,
  }) async {
    if (!_remoteConfig.preferHostedPaywall) return false;
    final shown = await _gateway.presentHostedPaywall(
      placementId: placement?.id,
    );
    if (shown) {
      await refreshEntitlement(prefsOverride: prefsOverride);
    }
    return shown;
  }

  Future<bool> presentCustomerCenter({SharedPreferences? prefsOverride}) async {
    final shown = await _gateway.presentCustomerCenter();
    if (shown) {
      await refreshEntitlement(prefsOverride: prefsOverride);
    }
    return shown;
  }

  Future<bool> purchaseOffer(
    SubscriptionOffer offer, {
    SharedPreferences? prefsOverride,
  }) async {
    _isBusy = true;
    _lastError = null;
    _snapshot = EntitlementSnapshot(
      status: EntitlementStatus.pending,
      activeProductId: _snapshot.activeProductId,
      expiresAtUtc: _snapshot.expiresAtUtc,
      lastVerifiedAtUtc: _snapshot.lastVerifiedAtUtc,
      source: 'purchase_pending',
    );
    notifyListeners();

    try {
      final verified = await _gateway.purchase(offer);
      _snapshot = verified;
      await _persistBoundedCache(verified, prefsOverride: prefsOverride);
      _scheduleExpirationTimer();
      _isBusy = false;
      notifyListeners();
      return verified.isPro;
    } catch (e) {
      _isBusy = false;
      _lastError = _friendlyError(e);
      await refreshEntitlement(prefsOverride: prefsOverride, clearError: false);
      return false;
    }
  }

  Future<bool> restorePurchases({SharedPreferences? prefsOverride}) async {
    _isBusy = true;
    _lastError = null;
    notifyListeners();

    try {
      await _gateway.configure();
      final verified = await _gateway.restore();
      _snapshot = verified;
      await _persistBoundedCache(verified, prefsOverride: prefsOverride);
      _scheduleExpirationTimer();
      _isBusy = false;
      if (!verified.isPro) {
        _lastError =
            'No active DePouch Pro subscription was found for this account.';
      }
      notifyListeners();
      return verified.isPro;
    } catch (e) {
      _isBusy = false;
      _lastError = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> _persistBoundedCache(
    EntitlementSnapshot verified, {
    SharedPreferences? prefsOverride,
  }) async {
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    if (verified.status == EntitlementStatus.active &&
        verified.lastVerifiedAtUtc != null) {
      await prefs.setString(
        _cacheVerifiedAtKey,
        verified.lastVerifiedAtUtc!.toIso8601String(),
      );
      if (verified.expiresAtUtc != null) {
        await prefs.setString(
          _cacheExpiresAtKey,
          verified.expiresAtUtc!.toIso8601String(),
        );
      } else {
        await prefs.remove(_cacheExpiresAtKey);
      }
      if (verified.activeProductId != null) {
        await prefs.setString(_cacheProductIdKey, verified.activeProductId!);
      }
    } else if (verified.status == EntitlementStatus.inactive) {
      // Explicit server/store inactive (expiry, refund, revocation) clears cache immediately.
      await prefs.remove(_cacheVerifiedAtKey);
      await prefs.remove(_cacheExpiresAtKey);
      await prefs.remove(_cacheProductIdKey);
    }
  }

  /// Grants offline access ONLY if a verified active entitlement was confirmed
  /// within [offlineGraceDuration] AND has not passed its expiration timestamp.
  Future<void> _applyBoundedOfflineFallback({
    SharedPreferences? prefsOverride,
    required String errorMessage,
  }) async {
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    final now = _clockUtc();
    final verifiedRaw = prefs.getString(_cacheVerifiedAtKey);
    final expiresRaw = prefs.getString(_cacheExpiresAtKey);
    final productId = prefs.getString(_cacheProductIdKey);

    final verifiedAt = verifiedRaw != null
        ? DateTime.tryParse(verifiedRaw)?.toUtc()
        : null;
    final expiresAt = expiresRaw != null
        ? DateTime.tryParse(expiresRaw)?.toUtc()
        : null;

    final withinOfflineWindow =
        verifiedAt != null &&
        !now.isBefore(verifiedAt) &&
        now.difference(verifiedAt) <= offlineGraceDuration;
    final notExpired = expiresAt == null || now.isBefore(expiresAt);

    if (withinOfflineWindow && notExpired) {
      _snapshot = EntitlementSnapshot(
        status: EntitlementStatus.active,
        activeProductId: productId,
        expiresAtUtc: expiresAt,
        lastVerifiedAtUtc: verifiedAt,
        source: 'bounded_offline_cache',
      );
    } else if (expiresAt != null && !now.isBefore(expiresAt)) {
      _snapshot = EntitlementSnapshot(
        status: EntitlementStatus.inactive,
        expiresAtUtc: expiresAt,
        lastVerifiedAtUtc: verifiedAt,
        source: 'offline_expired',
      );
    } else {
      _snapshot = EntitlementSnapshot(
        status: EntitlementStatus.unknown,
        lastVerifiedAtUtc: verifiedAt,
        source: 'offline_unverified',
      );
    }
    _lastError = errorMessage;
    notifyListeners();
  }

  String _friendlyError(Object error) {
    final raw = error.toString();
    if (raw.toLowerCase().contains('cancel')) {
      return 'Purchase was cancelled.';
    }
    return 'Purchase could not be completed. Please try again.';
  }
}
