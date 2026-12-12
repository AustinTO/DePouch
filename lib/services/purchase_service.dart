import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// StoreKit 2 / Google Play Billing manager for DePouch Pro subscriptions.
class PurchaseService {
  static const String weeklyProductId = 'com.puphr.depouch.pro.weekly';
  static const String annualProductId = 'com.puphr.depouch.pro.annual';
  static const Set<String> _productIds = {weeklyProductId, annualProductId};

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  final ValueNotifier<bool> isPro = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isBusy = ValueNotifier<bool>(false);
  final ValueNotifier<List<ProductDetails>> products =
      ValueNotifier<List<ProductDetails>>([]);
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  Future<void> initialize({required bool initialIsPro}) async {
    isPro.value = initialIsPro;
    bool available = false;
    try {
      available = await _iap.isAvailable().timeout(
            const Duration(seconds: 2),
            onTimeout: () => false,
          );
    } catch (_) {
      available = false;
    }
    if (!available) return;

    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object err) {
        lastError.value = err.toString();
        isBusy.value = false;
      },
    );

    final response = await _iap.queryProductDetails(_productIds);
    products.value = response.productDetails;
  }

  Future<void> buyProduct(ProductDetails product) async {
    lastError.value = null;
    isBusy.value = true;
    try {
      final param = PurchaseParam(productDetails: product);
      await _iap.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      lastError.value = e.toString();
      isBusy.value = false;
    }
  }

  Future<void> restorePurchases() async {
    lastError.value = null;
    isBusy.value = true;
    try {
      await _iap.restorePurchases();
    } catch (e) {
      lastError.value = e.toString();
      isBusy.value = false;
    }
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> updates) async {
    for (final purchase in updates) {
      if (purchase.status == PurchaseStatus.pending) {
        isBusy.value = true;
      } else {
        isBusy.value = false;
        if (purchase.status == PurchaseStatus.error) {
          lastError.value = purchase.error?.message ?? 'Purchase failed';
        } else if (purchase.status == PurchaseStatus.purchased ||
            purchase.status == PurchaseStatus.restored) {
          isPro.value = true;
        }
        if (purchase.pendingCompletePurchase) {
          await _iap.completePurchase(purchase);
        }
      }
    }
  }

  void dispose() {
    _sub?.cancel();
    isPro.dispose();
    isBusy.dispose();
    products.dispose();
    lastError.dispose();
  }
}
