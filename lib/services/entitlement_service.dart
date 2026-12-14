import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Centralized access policy (S03.3, S03.6).
class FeatureAccessPolicy {
  static bool canAccess(ProFeature feature, EntitlementSnapshot snapshot) {
    return snapshot.status == EntitlementStatus.active;
  }
}

/// Abstraction over RevenueCat / Store billing so business rules are 100% testable
/// without mocking platform channels.
abstract class BillingGateway {
  Future<void> configure();
  Future<EntitlementSnapshot> fetchCurrentEntitlement({DateTime? nowUtc});
  Future<List<SubscriptionOffer>> fetchOffers();
  Future<EntitlementSnapshot> purchase(SubscriptionOffer offer);
  Future<EntitlementSnapshot> restore();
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

  @override
  Future<List<SubscriptionOffer>> fetchOffers() async {
    if (!_configured) return const [];
    final offerings = await Purchases.getOfferings();
    final current = offerings.current;
    if (current == null) return const [];

    return current.availablePackages.map((pkg) {
      final product = pkg.storeProduct;
      final intro = product.introductoryPrice;
      String? introLabel;
      if (intro != null && intro.price == 0) {
        introLabel =
            '${intro.periodNumberOfUnits}-${intro.periodUnit.name} free trial';
      } else if (intro != null) {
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
        isEligibleForIntroOffer: intro != null,
        revenueCatPackage: pkg,
      );
    }).toList();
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
    final activeEntitlement =
        info.entitlements.active[entitlementId] ??
        (info.entitlements.active.isNotEmpty
            ? info.entitlements.active.values.first
            : null);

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
  bool _isBusy = false;
  String? _lastError;

  EntitlementSnapshot get snapshot => _snapshot;
  List<SubscriptionOffer> get offers => _offers;
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;
  bool get isPro => _snapshot.isPro;

  bool canAccess(ProFeature feature) =>
      FeatureAccessPolicy.canAccess(feature, _snapshot);

  Future<void> initialize({SharedPreferences? prefsOverride}) async {
    _snapshot = EntitlementSnapshot.loading;
    _lastError = null;
    notifyListeners();

    try {
      await _gateway.configure();
      await refreshEntitlement(prefsOverride: prefsOverride);
      await loadOffers();
    } catch (e) {
      await _applyBoundedOfflineFallback(
        prefsOverride: prefsOverride,
        errorMessage: 'Unable to verify subscription status right now.',
      );
    }
  }

  Future<void> refreshEntitlement({SharedPreferences? prefsOverride}) async {
    final now = _clockUtc();
    try {
      final verified = await _gateway.fetchCurrentEntitlement(nowUtc: now);
      _snapshot = verified;
      _lastError = null;
      await _persistBoundedCache(verified, prefsOverride: prefsOverride);
      notifyListeners();
    } catch (_) {
      await _applyBoundedOfflineFallback(
        prefsOverride: prefsOverride,
        errorMessage: 'Offline — subscription status could not be refreshed.',
      );
    }
  }

  Future<void> loadOffers() async {
    try {
      _offers = await _gateway.fetchOffers();
      notifyListeners();
    } catch (e) {
      _offers = const [];
      _lastError =
          'Could not load store products. Check your connection and retry.';
      notifyListeners();
    }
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
      _isBusy = false;
      notifyListeners();
      return verified.isPro;
    } catch (e) {
      _isBusy = false;
      _lastError = _friendlyError(e);
      await refreshEntitlement(prefsOverride: prefsOverride);
      return false;
    }
  }

  Future<bool> restorePurchases({SharedPreferences? prefsOverride}) async {
    _isBusy = true;
    _lastError = null;
    notifyListeners();

    try {
      final verified = await _gateway.restore();
      _snapshot = verified;
      await _persistBoundedCache(verified, prefsOverride: prefsOverride);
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
