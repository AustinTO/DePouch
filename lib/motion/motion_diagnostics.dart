import 'package:flutter/foundation.dart';

/// Diagnostic snapshot for a single mounted Rive motion surface.
class MotionSurfaceDiagnostic {
  const MotionSurfaceDiagnostic({
    required this.assetId,
    required this.artboardName,
    required this.stateMachineName,
    this.loaded = false,
    this.usingFallback = false,
    this.fallbackReason,
    this.missingBindings = const [],
    this.attemptedFrames = 0,
    this.advanceFrames = 0,
    this.pointerEvents = 0,
    this.lastEventLabel,
    this.updatedAtUtc,
  });

  final String assetId;
  final String artboardName;
  final String stateMachineName;
  final bool loaded;
  final bool usingFallback;
  final String? fallbackReason;
  final List<String> missingBindings;
  final int attemptedFrames;
  final int advanceFrames;
  final int pointerEvents;
  final String? lastEventLabel;
  final DateTime? updatedAtUtc;

  MotionSurfaceDiagnostic copyWith({
    bool? loaded,
    bool? usingFallback,
    String? fallbackReason,
    List<String>? missingBindings,
    int? attemptedFrames,
    int? advanceFrames,
    int? pointerEvents,
    String? lastEventLabel,
    DateTime? updatedAtUtc,
  }) {
    return MotionSurfaceDiagnostic(
      assetId: assetId,
      artboardName: artboardName,
      stateMachineName: stateMachineName,
      loaded: loaded ?? this.loaded,
      usingFallback: usingFallback ?? this.usingFallback,
      fallbackReason: fallbackReason ?? this.fallbackReason,
      missingBindings: missingBindings ?? this.missingBindings,
      attemptedFrames: attemptedFrames ?? this.attemptedFrames,
      advanceFrames: advanceFrames ?? this.advanceFrames,
      pointerEvents: pointerEvents ?? this.pointerEvents,
      lastEventLabel: lastEventLabel ?? this.lastEventLabel,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }
}

/// Central diagnostics store for Rive 0.15 native initialization, renderer
/// availability, asset loading, binding validation, and frame advancement.
class MotionDiagnostics extends ChangeNotifier {
  MotionDiagnostics._();
  static final MotionDiagnostics instance = MotionDiagnostics._();

  bool _initAttempted = false;
  bool _initSucceeded = false;
  bool _factorySupported = false;
  String? _initError;
  int _activeControllers = 0;

  final Map<String, MotionSurfaceDiagnostic> _surfaces = {};

  bool get initAttempted => _initAttempted;
  bool get initSucceeded => _initSucceeded;
  bool get factorySupported => _factorySupported;
  String? get initError => _initError;
  int get activeControllers => _activeControllers;
  Map<String, MotionSurfaceDiagnostic> get surfaces =>
      Map.unmodifiable(_surfaces);

  void recordInit({
    required bool succeeded,
    required bool factorySupported,
    String? error,
  }) {
    _initAttempted = true;
    _initSucceeded = succeeded;
    _factorySupported = factorySupported;
    _initError = error;
    notifyListeners();
  }

  void incrementControllers() {
    _activeControllers++;
    notifyListeners();
  }

  void decrementControllers() {
    if (_activeControllers > 0) {
      _activeControllers--;
      notifyListeners();
    }
  }

  void recordSurface(String key, MotionSurfaceDiagnostic diagnostic) {
    _surfaces[key] = diagnostic;
    notifyListeners();
  }

  void recordRepaintRequest(String key) {
    final current = _surfaces[key];
    if (current == null) return;
    _surfaces[key] = current.copyWith(
      attemptedFrames: current.attemptedFrames + 1,
      updatedAtUtc: DateTime.now().toUtc(),
    );
  }

  void recordFrameAdvance(String key) {
    final current = _surfaces[key];
    if (current == null) return;
    _surfaces[key] = current.copyWith(
      advanceFrames: current.advanceFrames + 1,
      updatedAtUtc: DateTime.now().toUtc(),
    );
    // Avoid spamming listeners on every 60fps tick; gallery polls or reads on demand.
  }

  void recordPointerEvent(String key, String label) {
    final current = _surfaces[key];
    if (current == null) return;
    _surfaces[key] = current.copyWith(
      pointerEvents: current.pointerEvents + 1,
      lastEventLabel: label,
      updatedAtUtc: DateTime.now().toUtc(),
    );
    notifyListeners();
  }

  void clearSurfaces() {
    _surfaces.clear();
    notifyListeners();
  }
}
