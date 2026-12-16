import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges DePouch state & quick-logging actions with the companion Apple Watch
/// app via `WCSession` (`WatchSyncBridge.swift`).
class WatchSyncService {
  WatchSyncService._();
  static final WatchSyncService instance = WatchSyncService._();

  static const MethodChannel _channel = MethodChannel('com.puphr.depouch/watch');

  bool _attached = false;
  Future<void> Function({
    String? triggerContextId,
    String? triggerLabel,
    DateTime? occurredAtLocal,
  })?
  _onLogPouch;
  Future<void> Function()? _onUndoLastPouch;
  Future<void> Function()? _onRequestSync;

  bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Registers handlers for actions initiated from the Apple Watch.
  void attach({
    required Future<void> Function({
      String? triggerContextId,
      String? triggerLabel,
      DateTime? occurredAtLocal,
    })
    onLogPouch,
    required Future<void> Function() onUndoLastPouch,
    required Future<void> Function() onRequestSync,
  }) {
    _onLogPouch = onLogPouch;
    _onUndoLastPouch = onUndoLastPouch;
    _onRequestSync = onRequestSync;
    if (_attached || !_isIos) return;
    _attached = true;

    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'logPouch':
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
          final tsMs = (args['timestampMs'] as num?)?.toInt();
          final occurredLocal = tsMs != null
              ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal()
              : null;
          await _onLogPouch?.call(
            triggerContextId: args['cueId'] as String?,
            triggerLabel: args['cueLabel'] as String?,
            occurredAtLocal: occurredLocal,
          );
          return true;
        case 'undoLastPouch':
          await _onUndoLastPouch?.call();
          return true;
        case 'requestSync':
          await _onRequestSync?.call();
          return true;
        default:
          return null;
      }
    });
  }

  /// Pushes the latest daily snapshot & quick cues to the companion Watch app.
  Future<void> syncState(Map<String, dynamic> payload) async {
    if (!_isIos) return;
    try {
      await _channel.invokeMethod<void>('syncState', payload);
    } on MissingPluginException {
      // Safe no-op in tests or environments without the iOS Watch bridge.
    } on PlatformException catch (e) {
      if (kDebugMode) {
        debugPrint('WatchSyncService.syncState failed: $e');
      }
    }
  }
}
