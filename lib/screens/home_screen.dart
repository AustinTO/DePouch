import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/daily_log.dart';
import '../models/pouch_profile.dart';
import '../services/purchase_service.dart';
import '../services/taper_engine.dart';
import '../theme/app_theme.dart';
import 'paywall_screen.dart';
import 'sos_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.logs,
    required this.purchaseService,
    required this.onUpdateProfile,
    required this.onUpdateLogs,
    required this.onResetAll,
  });

  final PouchProfile profile;
  final List<DailyLog> logs;
  final PurchaseService purchaseService;
  final void Function(PouchProfile) onUpdateProfile;
  final void Function(List<DailyLog>) onUpdateLogs;
  final VoidCallback onResetAll;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  DailyLog get _todayLog {
    final key = DailyLog.keyFor(_now);
    return widget.logs.firstWhere(
      (l) => l.dateKey == key,
      orElse: () => DailyLog(dateKey: key),
    );
  }

  void _mutateToday(DailyLog Function(DailyLog current) transform) {
    final key = DailyLog.keyFor(_now);
    final updated = List<DailyLog>.from(widget.logs);
    final idx = updated.indexWhere((l) => l.dateKey == key);
    if (idx >= 0) {
      updated[idx] = transform(updated[idx]);
    } else {
      updated.add(transform(DailyLog(dateKey: key)));
    }
    widget.onUpdateLogs(updated);
  }

  void _openSos() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SosSheet(
        onCravingBeaten: (trigger) {
          _mutateToday(
            (c) => c.copyWith(
              cravingsResisted: c.cravingsResisted + 1,
              triggers: [...c.triggers, trigger],
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Craving defeated ($trigger)! Stay locked in.'),
              backgroundColor: AppTheme.surfaceElevated,
            ),
          );
        },
      ),
    );
  }

  void _openPaywall() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaywallScreen(
          purchaseService: widget.purchaseService,
          yearlySpendUsd: widget.profile.yearlySpendUsd,
          onContinueFree: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            _buildTodayTab(),
            _buildRecoveryTab(),
            _buildSettingsTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppTheme.surface,
        indicatorColor: AppTheme.mintDim,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline_rounded),
            label: 'Recovery',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            label: 'Plan',
          ),
        ],
      ),
    );
  }

  Widget _buildTodayTab() {
    final dayIndex =
        _now.difference(widget.profile.startDate).inDays.clamp(0, 9999);
    final budget = TaperEngine.dailyBudgetForDay(widget.profile, dayIndex);
    final today = _todayLog;
    final remaining = (budget - today.pouchesUsed).clamp(0, 99);
    final saved = TaperEngine.moneySavedUsd(
      widget.profile,
      widget.logs,
      now: _now,
    );
    final avoided = TaperEngine.pouchesAvoided(
      widget.profile,
      widget.logs,
      now: _now,
    );
    final streak = TaperEngine.currentStreakDays(
      widget.profile,
      widget.logs,
      now: _now,
    );
    final elapsed = _now.difference(widget.profile.startDate);
    final days = elapsed.inDays;
    final hours = elapsed.inHours % 24;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DePouch',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  '${days}d ${hours}h on plan • ${widget.profile.goalMode.label}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
            ValueListenableBuilder<bool>(
              valueListenable: widget.purchaseService.isPro,
              builder: (context, isPro, child) {
                if (isPro) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.mintDim,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'PRO',
                      style: TextStyle(
                        color: AppTheme.mint,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  );
                }
                return TextButton(
                  onPressed: _openPaywall,
                  child: const Text(
                    'Upgrade',
                    style: TextStyle(
                      color: AppTheme.mint,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              Text(
                widget.profile.goalMode == QuitGoalMode.coldTurkey
                    ? 'COLD TURKEY TARGET: 0'
                    : 'TODAY’S POUCH BUDGET',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${today.pouchesUsed} / $budget',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: today.pouchesUsed <= budget
                      ? AppTheme.mint
                      : AppTheme.coral,
                ),
              ),
              Text(
                today.pouchesUsed <= budget
                    ? '$remaining pouches remaining today'
                    : '${today.pouchesUsed - budget} over today’s budget',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _mutateToday(
                          (c) => c.copyWith(pouchesUsed: c.pouchesUsed + 1),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        side: const BorderSide(color: AppTheme.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Log Pouch'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openSos,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.coral,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 50),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 20),
                      label: const Text('Craving SOS'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _MetricCard(
              label: 'Saved',
              value: '\$${saved.toStringAsFixed(0)}',
              color: AppTheme.mint,
            ),
            const SizedBox(width: 10),
            _MetricCard(
              label: 'Avoided',
              value: '$avoided',
              color: AppTheme.textPrimary,
            ),
            const SizedBox(width: 10),
            _MetricCard(
              label: 'Streak',
              value: '${streak}d',
              color: AppTheme.amber,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.shield_rounded, color: AppTheme.mint, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cravings Resisted Today: ${today.cravingsResisted}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Your #1 Why: ${widget.profile.primaryReason.title}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRecoveryTab() {
    final elapsed = _now.difference(widget.profile.startDate);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Biological Recovery',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'How your gums, heart rate, and dopamine receptors heal.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        ...TaperEngine.milestones.map((m) {
          final pct = m.progressFor(elapsed);
          final done = m.isUnlocked(elapsed);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: done ? AppTheme.mint : AppTheme.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        m.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      done ? 'UNLOCKED' : '${(pct * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: done ? AppTheme.mint : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  m.subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 6,
                    backgroundColor: AppTheme.bg,
                    color: AppTheme.mint,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Your Plan',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        ListTile(
          tileColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.border),
          ),
          title: const Text('DePouch Pro Subscription'),
          subtitle: const Text('Manage or restore your plan'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _openPaywall,
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.border),
          ),
          title: const Text('Switch Strategy'),
          subtitle: Text('Currently: ${widget.profile.goalMode.label}'),
          trailing: Switch(
            value: widget.profile.goalMode == QuitGoalMode.smartTaper,
            activeThumbColor: AppTheme.mint,
            onChanged: (isTaper) {
              widget.onUpdateProfile(
                widget.profile.copyWith(
                  goalMode: isTaper
                      ? QuitGoalMode.smartTaper
                      : QuitGoalMode.coldTurkey,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.border),
          ),
          title: const Text(
            'Reset Onboarding & Logs',
            style: TextStyle(color: AppTheme.coral),
          ),
          subtitle: const Text('Start fresh from day 0'),
          onTap: widget.onResetAll,
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
