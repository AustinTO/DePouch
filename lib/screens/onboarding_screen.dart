import 'package:flutter/material.dart';

import '../models/pouch_profile.dart';
import '../services/taper_engine.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onCompleted,
  });

  final void Function(PouchProfile profile) onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
  int _step = 0;

  int _pouchesPerDay = 8;
  int _mgPerPouch = 6;
  double _canPriceUsd = 6.50;
  int _pouchesPerCan = 15;
  QuitReason _reason = QuitReason.gumHealth;
  QuitGoalMode _goalMode = QuitGoalMode.smartTaper;
  int _taperWeeks = 4;

  PouchProfile get _draft => PouchProfile(
        pouchesPerDay: _pouchesPerDay,
        mgPerPouch: _mgPerPouch,
        canPriceUsd: _canPriceUsd,
        pouchesPerCan: _pouchesPerCan,
        goalMode: _goalMode,
        taperWeeks: _taperWeeks,
        startDate: DateTime.now(),
        primaryReason: _reason,
      );

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_step < 3) {
      setState(() => _step++);
      _pageCtrl.animateToPage(
        _step,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onCompleted(_draft);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: List.generate(4, (i) {
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: i <= _step ? AppTheme.mint : AppTheme.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildHabitStep(),
                  _buildSpendStep(),
                  _buildReasonStep(),
                  _buildDiagnosisStep(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: ElevatedButton(
                onPressed: _next,
                child: Text(
                  _step == 3 ? 'Build My Recovery Plan' : 'Continue',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHabitStep() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Let’s baseline your\npouch habit',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Be honest — this calibrates your taper & recovery clock.',
            style: TextStyle(fontSize: 15, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Pouches per day',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '$_pouchesPerDay',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.mint,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _pouchesPerDay.toDouble(),
                  min: 1,
                  max: 25,
                  divisions: 24,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setState(() => _pouchesPerDay = v.round()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Strength per pouch',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [3, 6, 9, 12].map((mg) {
              final active = _mgPerPouch == mg;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _mgPerPouch = mg),
                  child: Container(
                    margin: EdgeInsets.only(right: mg == 12 ? 0 : 8),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: active ? AppTheme.mintDim : AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active ? AppTheme.mint : AppTheme.border,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${mg}mg',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: active ? AppTheme.mint : AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSpendStep() {
    final yearly = _draft.yearlySpendUsd.round();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What does a can\ncost you?',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Price per can',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '\$${_canPriceUsd.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.mint,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _canPriceUsd,
                  min: 3.0,
                  max: 14.0,
                  divisions: 22,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setState(() => _canPriceUsd = v),
                ),
                const Divider(color: AppTheme.border, height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Pouches per can',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '$_pouchesPerCan',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.mint,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _pouchesPerCan.toDouble(),
                  min: 10,
                  max: 24,
                  divisions: 14,
                  activeColor: AppTheme.mint,
                  onChanged: (v) => setState(() => _pouchesPerCan = v.round()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.mintDim,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.mint),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ANNUAL COST PROJECTION',
                  style: TextStyle(
                    color: AppTheme.mint,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '\$$yearly / year',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Plus ${_draft.dailyMgBaseline} mg of nicotine every single day.',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReasonStep() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What’s your #1 reason\nto quit?',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 20),
          ...QuitReason.values.map((r) {
            final active = r == _reason;
            return GestureDetector(
              onTap: () => setState(() => _reason = r),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: active ? AppTheme.surfaceElevated : AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: active ? AppTheme.mint : AppTheme.border,
                    width: active ? 2 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: active ? AppTheme.mint : AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      r.subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDiagnosisStep() {
    final score = TaperEngine.dependenceScore(_draft);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Nicotine\nReset Blueprint',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.mintDim,
                    border: Border.all(color: AppTheme.mint, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$score',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.mint,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dependence Index',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_draft.dailyMgBaseline} mg/day • Focus: ${_reason.title}',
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
          const SizedBox(height: 20),
          const Text(
            'Choose your quit strategy',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: QuitGoalMode.values.map((m) {
              final active = m == _goalMode;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _goalMode = m),
                  child: Container(
                    margin: EdgeInsets.only(
                      right: m == QuitGoalMode.smartTaper ? 10 : 0,
                    ),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: active ? AppTheme.mintDim : AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active ? AppTheme.mint : AppTheme.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          m.label,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color:
                                active ? AppTheme.mint : AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m == QuitGoalMode.smartTaper
                              ? 'Step down gradually'
                              : 'Zero pouches today',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (_goalMode == QuitGoalMode.smartTaper) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Taper duration',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '$_taperWeeks weeks',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.mint,
                  ),
                ),
              ],
            ),
            Slider(
              value: _taperWeeks.toDouble(),
              min: 2,
              max: 8,
              divisions: 6,
              activeColor: AppTheme.mint,
              onChanged: (v) => setState(() => _taperWeeks = v.round()),
            ),
          ],
        ],
      ),
    );
  }
}
