import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

import 'data/app_database.dart';
import 'data/depouch_repository.dart';
import 'motion/depouch_motion_contracts.dart';
import 'motion/depouch_motion_view.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/paywall_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sos_sheet.dart';
import 'services/entitlement_service.dart';
import 'services/notification_service.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DePouchApp());
}

class DePouchApp extends StatefulWidget {
  const DePouchApp({super.key, this.controllerOverride});

  /// Injectable controller for deterministic widget & integration tests.
  final AppController? controllerOverride;

  @override
  State<DePouchApp> createState() => _DePouchAppState();
}

class _DePouchAppState extends State<DePouchApp> with WidgetsBindingObserver {
  late final AppController _controller;
  late final bool _ownsController;
  bool _showOptionalPaywallAfterOnboarding = false;
  bool _repersonalizing = false;
  late bool _showLaunchSplash;
  late bool _splashMounted;
  Timer? _splashTimer;
  ViewModelInstanceTrigger? _splashFinishedTrigger;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showLaunchSplash = widget.controllerOverride == null;
    _splashMounted = _showLaunchSplash;
    if (_showLaunchSplash) {
      // Cold-start safety ceiling in case Rive initialization stalls;
      // Playback has its own watchdog once the Rive surface is ready.
      _splashTimer = Timer(const Duration(milliseconds: 6500), _dismissSplash);
    }
    if (widget.controllerOverride != null) {
      _controller = widget.controllerOverride!;
      _ownsController = false;
    } else {
      final db = AppDatabase();
      final repo = DePouchRepository(db);
      final entitlements = EntitlementService();
      final notifications = NotificationService();
      _controller = AppController(
        repository: repo,
        entitlements: entitlements,
        notifications: notifications,
      );
      _ownsController = true;
      _controller.initialize();
    }
  }

  void _dismissSplash() {
    _splashTimer?.cancel();
    _splashTimer = null;
    if (!mounted || !_showLaunchSplash) return;
    setState(() => _showLaunchSplash = false);
  }

  void _onSplashFinishedTrigger(bool _) {
    _dismissSplash();
  }

  void _onSplashViewModelReady(ViewModelInstance vm) {
    _splashFinishedTrigger?.removeListener(_onSplashFinishedTrigger);
    _splashFinishedTrigger = vm.trigger('finished');
    _splashFinishedTrigger?.addListener(_onSplashFinishedTrigger);
    if (_showLaunchSplash) {
      _splashTimer?.cancel();
      // The script advances by at most 50 ms per frame. Let its finished
      // signal drive the transition even if startup drops frames.
      _splashTimer = Timer(const Duration(seconds: 6), _dismissSplash);
    }
  }

  void _onSplashFallback() {
    if (!mounted || !_showLaunchSplash) return;
    _splashTimer?.cancel();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _splashTimer = Timer(
      Duration(milliseconds: reduced ? 100 : 350),
      _dismissSplash,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.onAppResumed();
      unawaited(_controller.entitlements.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _splashTimer?.cancel();
    _splashFinishedTrigger?.removeListener(_onSplashFinishedTrigger);
    _splashFinishedTrigger = null;
    if (_ownsController) {
      _controller.entitlements.dispose();
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DePouch',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: ListenableBuilder(
        listenable: Listenable.merge([_controller, _controller.entitlements]),
        builder: (context, _) {
          final Widget mainContent;
          if (_controller.loading) {
            mainContent = const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppTheme.mint),
              ),
            );
          } else if (_controller.startupFailed) {
            mainContent = Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'DePouch couldn’t load your saved data.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () {
                            if (!_controller.loading) {
                              unawaited(_controller.initialize());
                            }
                          },
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          } else {
            final profile = _controller.profile;
            if (profile == null || _repersonalizing) {
              mainContent = OnboardingScreen(
                onCompleted: (result) async {
                  await _controller.completeOnboarding(
                    profile: result.profile,
                    defaultProductName: result.defaultProductName,
                    selectedRoutineIds: result.selectedRoutineIds,
                  );
                  if (mounted) {
                    setState(() {
                      _repersonalizing = false;
                      _showOptionalPaywallAfterOnboarding =
                          _controller.entitlements.accessMode !=
                              AccessPolicyMode.subscriptionFirst &&
                          !_controller.entitlements.isPro &&
                          _controller.entitlements.offers.isNotEmpty;
                    });
                  }
                },
              );
            } else if (!FeatureAccessPolicy.canAccessMainExperience(
                  _controller.entitlements.snapshot,
                  mode: _controller.entitlements.accessMode,
                ) &&
                _controller.entitlements.snapshot.status ==
                    EntitlementStatus.loading) {
              mainContent = const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppTheme.mint),
                      SizedBox(height: 14),
                      Text(
                        'Verifying subscription status…',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            } else if (!FeatureAccessPolicy.canAccessMainExperience(
              _controller.entitlements.snapshot,
              mode: _controller.entitlements.accessMode,
            )) {
              mainContent = Builder(
                builder: (gateCtx) => PaywallScreen(
                  entitlementService: _controller.entitlements,
                  yearlyBaselineSpendText:
                      '${profile.currencySymbol}${profile.baselineYearlySpend.round()}',
                  placement: PaywallPlacement.onboarding,
                  isSubscriptionFirstGate: true,
                  previewContexts: _controller.habitContexts,
                  strategyLabel: profile.strategy.label,
                  onContinueFree: () {},
                  onEditPersonalization: () {
                    setState(() => _repersonalizing = true);
                  },
                  onOpenSos: () {
                    showModalBottomSheet<void>(
                      context: gateCtx,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => SosSheet(
                        contexts: _controller.habitContexts,
                        motivationSummary: profile.primaryMotivation.title,
                        onSaveSession: _controller.saveCopingSession,
                      ),
                    );
                  },
                  onOpenPrivacyData: () {
                    Navigator.of(gateCtx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(
                          controller: _controller,
                          onOpenPaywall: () => Navigator.of(gateCtx).pop(),
                        ),
                      ),
                    );
                  },
                ),
              );
            } else if (_showOptionalPaywallAfterOnboarding &&
                !_controller.entitlements.isPro) {
              mainContent = PaywallScreen(
                entitlementService: _controller.entitlements,
                yearlyBaselineSpendText:
                    '${profile.currencySymbol}${profile.baselineYearlySpend.round()}',
                placement: PaywallPlacement.onboarding,
                strategyLabel: profile.strategy.label,
                onContinueFree: () {
                  setState(() => _showOptionalPaywallAfterOnboarding = false);
                },
              );
            } else {
              mainContent = MainShell(controller: _controller);
            }
          }

          if (!_splashMounted) return mainContent;

          // Keep the opaque splash covering the screen until both the splash
          // finishes AND local state has hydrated so the app UI never flashes
          // underneath or before the splash.
          final splashVisible = _showLaunchSplash || _controller.loading;

          return Stack(
            children: [
              // Start onboarding's clock only when the splash begins to fade.
              if (!splashVisible) mainContent,
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !splashVisible,
                  child: AnimatedOpacity(
                    opacity: splashVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOut,
                    onEnd: () {
                      if (!splashVisible && mounted) {
                        setState(() => _splashMounted = false);
                      }
                    },
                    child: GestureDetector(
                      onTap: _dismissSplash,
                      child: Container(
                        color: AppTheme.bg,
                        alignment: Alignment.center,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 380,
                            maxHeight: 380,
                          ),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: DepouchMotionView(
                              assetId: DepouchMotionAsset.launchSplash.id,
                              assetPath:
                                  DepouchMotionAsset.launchSplash.assetPath,
                              artboardName:
                                  DepouchMotionAsset.launchSplash.artboardName,
                              stateMachineName: DepouchMotionAsset
                                  .launchSplash
                                  .stateMachineName,
                              fit: Fit.contain,
                              driveTicker: true,
                              alwaysDraw: true,
                              onViewModelReady: _onSplashViewModelReady,
                              onFallback: _onSplashFallback,
                              loadingPlaceholder: (_) => Image.asset(
                                'assets/rive/launch_splash_frame0.png',
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const ColoredBox(color: AppTheme.bg),
                              ),
                              onBind: (vm, reduced) {
                                final w = MotionBindingWriter(vm);
                                w.setBool('isPaused', false);
                                w.setBool('reducedMotion', reduced);
                                return w.missing;
                              },
                              fallbackBuilder: (_) => const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.grain_rounded,
                                    color: AppTheme.cyan,
                                    size: 48,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'DePouch',
                                    style: TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'UNBOUND',
                                    style: TextStyle(
                                      color: AppTheme.cyan,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 3.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
