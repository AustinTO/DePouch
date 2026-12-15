import 'package:material_ui/material_ui.dart';

import '../services/entitlement_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'habits_tab.dart';
import 'paywall_screen.dart';
import 'plan_tab.dart';
import 'progress_tab.dart';
import 'settings_screen.dart';
import 'sos_sheet.dart';
import 'today_tab.dart';

/// 4-tab primary navigation shell: Today, Plan, Habits, Progress (S02.1).
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  void _openSos({
    String? strategyId,
    String? contextId,
    bool isExperiment = false,
  }) {
    final motivation =
        widget.controller.profile?.primaryMotivation.title ?? 'Your freedom';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SosSheet(
        contexts: widget.controller.habitContexts,
        motivationSummary: motivation,
        recommendedStrategyId: strategyId,
        initialContextId: contextId,
        isExperiment: isExperiment,
        onSaveSession: widget.controller.saveCopingSession,
      ),
    );
  }

  Future<void> _openPaywall([ProFeature? feature]) async {
    final placement = switch (feature) {
      ProFeature.adaptivePlans => PaywallPlacement.adaptivePlanning,
      ProFeature.personalizedRehearsals ||
      ProFeature.advancedAtlasAndRadar => PaywallPlacement.advancedHabits,
      ProFeature.copingPlaybookAndExperiments ||
      ProFeature.advancedReports => PaywallPlacement.copingInsights,
      ProFeature.intelligentReminders || null => PaywallPlacement.settings,
    };
    final handledHosted = await widget.controller.entitlements
        .tryPresentHostedPaywall(placement: placement);
    if (handledHosted || !mounted) return;

    final profile = widget.controller.profile;
    final spendText = profile != null
        ? '${profile.currencySymbol}${profile.baselineYearlySpend.round()}'
        : '\$0';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaywallScreen(
          entitlementService: widget.controller.entitlements,
          yearlyBaselineSpendText: spendText,
          highlightedFeature: feature,
          placement: placement,
          strategyLabel: profile?.strategy.label,
          routineCount: widget.controller.habitContexts.length,
          onContinueFree: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          controller: widget.controller,
          onOpenPaywall: () => _openPaywall(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller,
        widget.controller.entitlements,
      ]),
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: IndexedStack(
              index: _tab,
              children: [
                TickerMode(
                  enabled: _tab == 0,
                  child: TodayTab(
                    controller: widget.controller,
                    onOpenSos: () => _openSos(),
                    onOpenPaywall: _openPaywall,
                    onOpenSettings: _openSettings,
                    onJumpToTab: (idx) => setState(() => _tab = idx),
                  ),
                ),
                TickerMode(
                  enabled: _tab == 1,
                  child: PlanTab(
                    controller: widget.controller,
                    onOpenPaywall: _openPaywall,
                  ),
                ),
                TickerMode(
                  enabled: _tab == 2,
                  child: HabitsTab(
                    controller: widget.controller,
                    onOpenPaywall: _openPaywall,
                    onLaunchExperimentSos: (strat, ctx, exp) => _openSos(
                      strategyId: strat,
                      contextId: ctx,
                      isExperiment: exp,
                    ),
                  ),
                ),
                TickerMode(
                  enabled: _tab == 3,
                  child: ProgressTab(controller: widget.controller),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: AppTheme.surface,
            indicatorColor: AppTheme.mintDim,
            selectedIndex: _tab,
            onDestinationSelected: (i) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              setState(() => _tab = i);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.today_rounded),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_rounded),
                label: 'Plan',
              ),
              NavigationDestination(
                icon: Icon(Icons.hub_outlined),
                selectedIcon: Icon(Icons.hub_rounded),
                label: 'Habits',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_rounded),
                label: 'Progress',
              ),
            ],
          ),
        );
      },
    );
  }
}
