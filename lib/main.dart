import 'package:flutter/material.dart';

import 'models/daily_log.dart';
import 'models/pouch_profile.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/paywall_screen.dart';
import 'services/purchase_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DePouchApp());
}

class DePouchApp extends StatefulWidget {
  const DePouchApp({super.key});

  @override
  State<DePouchApp> createState() => _DePouchAppState();
}

class _DePouchAppState extends State<DePouchApp> {
  final StorageService _storage = StorageService();
  final PurchaseService _purchases = PurchaseService();

  bool _loading = true;
  bool _showPaywallAfterOnboarding = false;
  PouchProfile? _profile;
  List<DailyLog> _logs = const [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final profile = await _storage.loadProfile();
    final logs = await _storage.loadLogs();
    await _purchases.initialize(initialIsPro: profile?.isPro ?? false);
    _purchases.isPro.addListener(_syncProFlag);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _logs = logs;
      _loading = false;
    });
  }

  void _syncProFlag() {
    final current = _profile;
    if (current != null && current.isPro != _purchases.isPro.value) {
      final updated = current.copyWith(isPro: _purchases.isPro.value);
      _profile = updated;
      _storage.saveProfile(updated);
    }
  }

  @override
  void dispose() {
    _purchases.isPro.removeListener(_syncProFlag);
    _purchases.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DePouch',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: _buildRoot(),
    );
  }

  Widget _buildRoot() {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.mint),
        ),
      );
    }

    final profile = _profile;
    if (profile == null) {
      return OnboardingScreen(
        onCompleted: (newProfile) async {
          await _storage.saveProfile(newProfile);
          if (!mounted) return;
          setState(() {
            _profile = newProfile;
            _showPaywallAfterOnboarding = true;
          });
        },
      );
    }

    if (_showPaywallAfterOnboarding && !profile.isPro) {
      return PaywallScreen(
        purchaseService: _purchases,
        yearlySpendUsd: profile.yearlySpendUsd,
        onContinueFree: () {
          setState(() => _showPaywallAfterOnboarding = false);
        },
      );
    }

    return HomeScreen(
      profile: profile,
      logs: _logs,
      purchaseService: _purchases,
      onUpdateProfile: (updated) async {
        await _storage.saveProfile(updated);
        if (mounted) setState(() => _profile = updated);
      },
      onUpdateLogs: (updated) async {
        await _storage.saveLogs(updated);
        if (mounted) setState(() => _logs = updated);
      },
      onResetAll: () async {
        await _storage.clearAll();
        if (!mounted) return;
        setState(() {
          _profile = null;
          _logs = const [];
          _showPaywallAfterOnboarding = false;
        });
      },
    );
  }
}
