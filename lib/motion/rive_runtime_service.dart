import 'dart:async';

import 'package:flutter/foundation.dart' hide Factory;
import 'package:rive/rive.dart';

import 'motion_diagnostics.dart';

/// Singleton manager for Rive 0.15 native runtime initialization and asset loading.
///
/// Applies established Usmos fixes:
/// - Initializes once via `RiveNative.init()` inside `Zone.root.run`.
/// - Checks `Factory.rive.isSupported` (never `nativePointerAddress`).
/// - Loads bundled assets via `File.asset(..., riveFactory: Factory.rive)`.
class RiveRuntimeService {
  RiveRuntimeService._();
  static final RiveRuntimeService instance = RiveRuntimeService._();

  Future<bool>? _initFuture;
  bool _initialized = false;
  bool _isSupported = false;

  bool get isInitialized => _initialized;
  bool get isSupported => _isSupported;

  /// Ensures `RiveNative.init()` runs at most once in the root zone.
  Future<bool> ensureInitialized() {
    if (_initFuture != null) return _initFuture!;
    _initFuture = Zone.root.run(() async {
      try {
        final initResult = await RiveNative.init();
        final factorySupported = Factory.rive.isSupported;
        final initOk = initResult is RiveNativeReady;
        final errorDetail = switch (initResult) {
          RiveNativeReady() => null,
          RiveRendererUnavailable(:final reason) => reason,
          RiveNativeInitFailed(:final message) => message,
        };
        _initialized = initOk;
        _isSupported = initOk && factorySupported;
        MotionDiagnostics.instance.recordInit(
          succeeded: initOk,
          factorySupported: factorySupported,
          error: errorDetail,
        );
        return _isSupported;
      } catch (e, st) {
        _initialized = false;
        _isSupported = false;
        MotionDiagnostics.instance.recordInit(
          succeeded: false,
          factorySupported: false,
          error: e.toString(),
        );
        if (kDebugMode) {
          debugPrint('RiveRuntimeService.ensureInitialized failed: $e\n$st');
        }
        return false;
      }
    });
    return _initFuture!;
  }

  /// Loads a Rive asset using `Factory.rive`. Returns null on failure or when
  /// the native renderer is unavailable so callers can show a graceful fallback.
  Future<File?> loadAsset(String assetPath) async {
    final supported = await ensureInitialized();
    if (!supported) return null;
    try {
      return await File.asset(assetPath, riveFactory: Factory.rive);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('RiveRuntimeService.loadAsset($assetPath) failed: $e');
      }
      return null;
    }
  }

  /// Resets cached state for unit tests only.
  @visibleForTesting
  void resetForTesting() {
    _initFuture = null;
    _initialized = false;
    _isSupported = false;
  }
}
