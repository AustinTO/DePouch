import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:rive/rive.dart';

import 'motion_diagnostics.dart';
import 'rive_runtime_service.dart';

export 'package:rive/rive.dart' show Fit;

/// Callback to synchronize typed ViewModel properties before display and on
/// subsequent state updates. Returns any missing property names for diagnostics.
typedef ViewModelSyncCallback = List<String> Function(
  ViewModelInstance vm,
  bool reducedMotion,
);

/// Shared Rive 0.15 motion surface for DePouch: UNBOUND.
///
/// Implements established Usmos runtime fixes:
/// - `RiveNative.init()` via [RiveRuntimeService] (`Zone.root.run`).
/// - `Factory.rive` + `Factory.rive.isSupported` gating.
/// - Explicit named artboard & state machine selectors.
/// - Synchronizes bindings before marking surface ready.
/// - Selective `DrawOptimization.alwaysDraw` and lifecycle-aware `Ticker`
///   for scripted GPU Canvas scenes.
/// - Generation counter + `mounted` checks against stale async loads.
/// - Controller owns its bound `ViewModelInstance` (no double disposal).
class DepouchMotionView extends StatefulWidget {
  const DepouchMotionView({
    super.key,
    required this.assetId,
    required this.assetPath,
    required this.artboardName,
    required this.stateMachineName,
    required this.fallbackBuilder,
    this.loadingPlaceholder,
    this.onBind,
    this.fit = Fit.layout,
    this.alignment = Alignment.center,
    this.layoutScaleFactor = 1.0,
    this.alwaysDraw = false,
    this.driveTicker = false,
    this.reducedMotion,
    this.hitTestBehavior = RiveHitTestBehavior.opaque,
    this.semantics = RiveSemantics.disabled,
    this.onPointerInteraction,
    this.onViewModelReady,
    this.onFallback,
  });

  final String assetId;
  final String assetPath;
  final String artboardName;
  final String stateMachineName;
  final WidgetBuilder fallbackBuilder;
  final WidgetBuilder? loadingPlaceholder;
  final ViewModelSyncCallback? onBind;
  final Fit fit;
  final Alignment alignment;
  final double layoutScaleFactor;
  final bool alwaysDraw;
  final bool driveTicker;
  final bool? reducedMotion;
  final RiveHitTestBehavior hitTestBehavior;
  final RiveSemantics semantics;
  final VoidCallback? onPointerInteraction;
  final ValueChanged<ViewModelInstance>? onViewModelReady;
  final VoidCallback? onFallback;

  @override
  State<DepouchMotionView> createState() => _DepouchMotionViewState();
}

class _DepouchMotionViewState extends State<DepouchMotionView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  File? _file;
  RiveWidgetController? _controller;
  Ticker? _ticker;
  int _loadGeneration = 0;
  bool _surfaceReady = false;
  bool _usingFallback = false;
  bool _appResumed = true;
  VoidCallback? _advanceListener;

  String get _diagKey => '${widget.assetId}:${widget.artboardName}';

  bool _effectiveReducedMotion(BuildContext context) {
    return widget.reducedMotion ?? MediaQuery.disableAnimationsOf(context);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
    _loadAsset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
    _syncBindings();
  }

  @override
  void didUpdateWidget(covariant DepouchMotionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath ||
        oldWidget.artboardName != widget.artboardName ||
        oldWidget.stateMachineName != widget.stateMachineName) {
      _loadAsset();
      return;
    }
    if (oldWidget.driveTicker != widget.driveTicker ||
        oldWidget.reducedMotion != widget.reducedMotion) {
      _syncTickerState();
    }
    _syncBindings();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (_appResumed == resumed) return;
    _appResumed = resumed;
    _syncTickerState();
    if (resumed && _controller != null) {
      _controller!.scheduleRepaint();
    }
  }

  Future<void> _loadAsset() async {
    final generation = ++_loadGeneration;
    _disposeController();

    if (mounted) {
      setState(() {
        _surfaceReady = false;
        _usingFallback = false;
      });
    }

    final file = await RiveRuntimeService.instance.loadAsset(widget.assetPath);
    if (!mounted || generation != _loadGeneration) {
      file?.dispose();
      return;
    }

    if (file == null) {
      _activateFallback(
        RiveRuntimeService.instance.isSupported
            ? 'Asset missing or failed to load: ${widget.assetPath}'
            : 'Native Rive renderer unavailable',
      );
      return;
    }

    try {
      final controller = RiveWidgetController(
        file,
        artboardSelector: ArtboardSelector.byName(widget.artboardName),
        stateMachineSelector: StateMachineSelector.byName(
          widget.stateMachineName,
        ),
        main: DataBind.auto(),
      );

      if (!mounted || generation != _loadGeneration) {
        controller.dispose();
        file.dispose();
        return;
      }

      _file = file;
      _controller = controller;
      _advanceListener = () {
        MotionDiagnostics.instance.recordFrameAdvance(_diagKey);
      };
      controller.stateMachine.addAdvanceRequestListener(_advanceListener!);
      MotionDiagnostics.instance.incrementControllers();

      final missing = _applyBindings(controller);
      final vm = controller.viewModelInstance;
      if (vm != null) {
        widget.onViewModelReady?.call(vm);
      }
      controller.scheduleRepaint();

      MotionDiagnostics.instance.recordSurface(
        _diagKey,
        MotionSurfaceDiagnostic(
          assetId: widget.assetId,
          artboardName: widget.artboardName,
          stateMachineName: widget.stateMachineName,
          loaded: true,
          usingFallback: false,
          missingBindings: missing,
          updatedAtUtc: DateTime.now().toUtc(),
        ),
      );

      setState(() {
        _surfaceReady = true;
        _usingFallback = false;
      });
      _syncTickerState();
    } catch (e) {
      file.dispose();
      if (kDebugMode) {
        debugPrint(
          'DepouchMotionView(${widget.assetId}) controller init error: $e',
        );
      }
      _activateFallback('Controller error: $e');
    }
  }

  void _activateFallback(String reason) {
    MotionDiagnostics.instance.recordSurface(
      _diagKey,
      MotionSurfaceDiagnostic(
        assetId: widget.assetId,
        artboardName: widget.artboardName,
        stateMachineName: widget.stateMachineName,
        loaded: false,
        usingFallback: true,
        fallbackReason: reason,
        updatedAtUtc: DateTime.now().toUtc(),
      ),
    );
    if (mounted) {
      setState(() {
        _surfaceReady = false;
        _usingFallback = true;
      });
    }
    _syncTickerState();
    widget.onFallback?.call();
  }

  List<String> _applyBindings(RiveWidgetController controller) {
    final vm = controller.viewModelInstance;
    final reduced = _effectiveReducedMotion(context);
    if (vm == null) {
      return widget.onBind != null ? const ['<viewModelInstance null>'] : [];
    }
    if (widget.onBind != null) {
      return widget.onBind!(vm, reduced);
    }
    final rmProp = vm.boolean('reducedMotion');
    if (rmProp != null) {
      rmProp.value = reduced;
    }
    return const [];
  }

  void _syncBindings() {
    final controller = _controller;
    if (controller == null || !_surfaceReady) return;
    _applyBindings(controller);
    controller.scheduleRepaint();
  }

  void _syncTickerState() {
    final ticker = _ticker;
    if (ticker == null) return;
    final tickerEnabled = mounted
        ? TickerMode.valuesOf(context).enabled
        : false;
    final reducedMotion = mounted ? _effectiveReducedMotion(context) : true;
    final shouldRun =
        _surfaceReady &&
        !_usingFallback &&
        widget.driveTicker &&
        _appResumed &&
        tickerEnabled &&
        !reducedMotion;
    if (shouldRun && !ticker.isActive) {
      ticker.start();
    } else if (!shouldRun && ticker.isActive) {
      ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final controller = _controller;
    if (controller == null || !_surfaceReady) return;
    // RiveWidget/RiveWidgetController advances the stateMachine on render;
    // only request a repaint here to avoid duplicate stateMachine advancement.
    controller.scheduleRepaint();
    MotionDiagnostics.instance.recordRepaintRequest(_diagKey);
  }

  void _disposeController() {
    _ticker?.stop();
    _surfaceReady = false;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      if (_advanceListener != null) {
        controller.stateMachine.removeAdvanceRequestListener(_advanceListener!);
        _advanceListener = null;
      }
      controller.dispose();
      MotionDiagnostics.instance.decrementControllers();
    }
    _file?.dispose();
    _file = null;
  }

  @override
  void dispose() {
    _loadGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    _ticker?.dispose();
    _ticker = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_usingFallback) {
      return widget.fallbackBuilder(context);
    }
    if (!_surfaceReady || _controller == null) {
      return (widget.loadingPlaceholder ?? widget.fallbackBuilder)(context);
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        MotionDiagnostics.instance.recordPointerEvent(_diagKey, 'pointerDown');
        widget.onPointerInteraction?.call();
      },
      child: RiveWidget(
        controller: _controller!,
        fit: widget.fit,
        alignment: widget.alignment,
        layoutScaleFactor: widget.layoutScaleFactor,
        hitTestBehavior: widget.hitTestBehavior,
        semantics: widget.semantics,
        drawOptimization:
            (widget.alwaysDraw && !_effectiveReducedMotion(context))
            ? DrawOptimization.alwaysDraw
            : DrawOptimization.drawWhenChanged,
      ),
    );
  }
}
