import 'package:material_ui/material_ui.dart';

import 'data/app_database.dart';
import 'data/depouch_repository.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/paywall_screen.dart';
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

class _DePouchAppState extends State<DePouchApp> {
  late final AppController _controller;
  late final bool _ownsController;
  bool _showOptionalPaywallAfterOnboarding = false;

  @override
  void initState() {
    super.initState();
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

  @override
  void dispose() {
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
          if (_controller.loading) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppTheme.mint),
              ),
            );
          }

          final profile = _controller.profile;
          if (profile == null) {
            return OnboardingScreen(
              onCompleted: (result) async {
                await _controller.completeOnboarding(
                  profile: result.profile,
                  defaultProductName: result.defaultProductName,
                  selectedRoutineIds: result.selectedRoutineIds,
                );
                if (mounted) {
                  setState(() {
                    _showOptionalPaywallAfterOnboarding =
                        !_controller.entitlements.isPro &&
                        _controller.entitlements.offers.isNotEmpty;
                  });
                }
              },
            );
          }

          if (_showOptionalPaywallAfterOnboarding &&
              !_controller.entitlements.isPro) {
            return PaywallScreen(
              entitlementService: _controller.entitlements,
              yearlyBaselineSpendText:
                  '${profile.currencySymbol}${profile.baselineYearlySpend.round()}',
              onContinueFree: () {
                setState(() => _showOptionalPaywallAfterOnboarding = false);
              },
            );
          }

          return MainShell(controller: _controller);
        },
      ),
    );
  }
}
