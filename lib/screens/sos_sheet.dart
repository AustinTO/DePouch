import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// 60-second physiological sigh + urge-surfing rescue modal.
class SosSheet extends StatefulWidget {
  const SosSheet({super.key, required this.onCravingBeaten});

  final void Function(String trigger) onCravingBeaten;

  @override
  State<SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends State<SosSheet>
    with SingleTickerProviderStateMixin {
  static const List<String> _triggers = [
    'Stress',
    'After Meal',
    'Driving',
    'Work Focus',
    'Social',
    'Boredom',
  ];

  late final AnimationController _breathCtrl;
  Timer? _timer;
  int _secondsLeft = 60;
  String _selectedTrigger = 'Stress';

  @override
  void initState() {
    super.initState();
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
        if (_secondsLeft % 8 == 0) {
          HapticFeedback.lightImpact();
        }
      } else {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breathCtrl.dispose();
    super.dispose();
  }

  String _phaseLabel(double t) {
    if (t < 0.25) return 'Inhale deeply';
    if (t < 0.38) return 'Quick top-off inhale';
    return 'Long slow exhale...';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Craving SOS — Ride the 60s Wave',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Acute nicotine urges peak and drop in under 3 minutes.',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 22),
            AnimatedBuilder(
              animation: _breathCtrl,
              builder: (context, _) {
                final t = _breathCtrl.value;
                final scale = t < 0.38
                    ? 0.72 + (t / 0.38) * 0.28
                    : 1.0 - ((t - 0.38) / 0.62) * 0.28;
                return Column(
                  children: [
                    Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.mintDim,
                          border: Border.all(color: AppTheme.mint, width: 2.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '00:${_secondsLeft.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.mint,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _phaseLabel(t),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'What triggered this urge?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _triggers.map((trig) {
                final active = trig == _selectedTrigger;
                return ChoiceChip(
                  label: Text(trig),
                  selected: active,
                  selectedColor: AppTheme.mintDim,
                  backgroundColor: AppTheme.bg,
                  side: BorderSide(
                    color: active ? AppTheme.mint : AppTheme.border,
                  ),
                  labelStyle: TextStyle(
                    color: active ? AppTheme.mint : AppTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _selectedTrigger = trig),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                widget.onCravingBeaten(_selectedTrigger);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('I Beat This Craving (+1)'),
            ),
          ],
        ),
      ),
    );
  }
}
