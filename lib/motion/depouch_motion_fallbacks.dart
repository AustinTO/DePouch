import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'depouch_motion_contracts.dart';

/// Cohesive UNBOUND vector fallbacks when native Rive rendering is unavailable
/// (e.g., widget tests or unsupported GPUs).
class DailyBudgetRingFallback extends StatelessWidget {
  const DailyBudgetRingFallback({
    super.key,
    required this.progressNorm,
    required this.overTargetRatio,
    required this.isConfirmedDay,
    required this.isTrackingOnly,
  });

  final double progressNorm;
  final double overTargetRatio;
  final bool isConfirmedDay;
  final bool isTrackingOnly;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BudgetRingPainter(
        progressNorm: progressNorm,
        overTargetRatio: overTargetRatio,
        isConfirmedDay: isConfirmedDay,
        isTrackingOnly: isTrackingOnly,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _BudgetRingPainter extends CustomPainter {
  const _BudgetRingPainter({
    required this.progressNorm,
    required this.overTargetRatio,
    required this.isConfirmedDay,
    required this.isTrackingOnly,
  });

  final double progressNorm;
  final double overTargetRatio;
  final bool isConfirmedDay;
  final bool isTrackingOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.41;

    final trackPaint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius, trackPaint);

    if (isConfirmedDay) {
      final sealPaint = Paint()
        ..color = AppTheme.cyan.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(center, radius + 7, sealPaint);
    }

    final sweepFraction = isTrackingOnly ? 0.28 : progressNorm.clamp(0.0, 1.0);
    if (sweepFraction > 0) {
      final sweepColor = overTargetRatio > 0
          ? Color.lerp(AppTheme.violet, AppTheme.magenta, overTargetRatio)!
          : AppTheme.cyan;
      final arcPaint = Paint()
        ..color = sweepColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * sweepFraction,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BudgetRingPainter old) =>
      old.progressNorm != progressNorm ||
      old.overTargetRatio != overTargetRatio ||
      old.isConfirmedDay != isConfirmedDay ||
      old.isTrackingOnly != isTrackingOnly;
}

class UnboundStageFallback extends StatelessWidget {
  const UnboundStageFallback({
    super.key,
    required this.title,
    required this.subtitle,
    this.accent = AppTheme.cyan,
    this.icon = Icons.auto_awesome_rounded,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            accent.withValues(alpha: 0.16),
            AppTheme.violet.withValues(alpha: 0.08),
            AppTheme.bg,
          ],
          radius: 0.85,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: accent, size: 30),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Interactive touch fallback for the 4 UNBOUND tactile coping modes
/// (UNRAVEL, DISPERSE, RIPPLE, UNBIND) when native Rive GPU Canvas is unavailable.
class TactileCopingFallback extends StatefulWidget {
  const TactileCopingFallback({
    super.key,
    required this.mode,
    this.tensionLevel = 0.6,
  });

  final CopingLabToolMode mode;
  final double tensionLevel;

  @override
  State<TactileCopingFallback> createState() => _TactileCopingFallbackState();
}

class _TactileCopingFallbackState extends State<TactileCopingFallback> {
  double _releaseProgress = 0.0;
  Offset _touchNorm = const Offset(0.5, 0.5);
  final List<(Offset, double)> _ripples = <(Offset, double)>[];

  void _handleInteraction(Offset localPos, Size size, {bool isTap = false}) {
    if (size.width <= 0 || size.height <= 0) return;
    final norm = Offset(
      (localPos.dx / size.width).clamp(0.0, 1.0),
      (localPos.dy / size.height).clamp(0.0, 1.0),
    );
    setState(() {
      _touchNorm = norm;
      _releaseProgress = (_releaseProgress + (isTap ? 0.14 : 0.045)).clamp(
        0.0,
        1.0,
      );
      if (widget.mode == CopingLabToolMode.ripple) {
        _ripples.add((norm, 0.15));
        if (_ripples.length > 6) _ripples.removeAt(0);
        for (var i = 0; i < _ripples.length - 1; i++) {
          _ripples[i] = (
            _ripples[i].$1,
            (_ripples[i].$2 + 0.18).clamp(0.0, 1.0),
          );
        }
      }
    });
    if (isTap) {
      HapticFeedback.selectionClick();
    }
  }

  String get _hint => switch (widget.mode) {
    CopingLabToolMode.unravel => 'Drag across fibers to smooth & unravel',
    CopingLabToolMode.disperse => 'Sweep across shards to disperse tension',
    CopingLabToolMode.ripple => 'Tap or glide to send calm ripples',
    CopingLabToolMode.unbind => 'Trace or tap to open the tension cage',
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) =>
              _handleInteraction(d.localPosition, size, isTap: true),
          onPanUpdate: (d) => _handleInteraction(d.localPosition, size),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TactileFallbackPainter(
                      mode: widget.mode,
                      progress: _releaseProgress,
                      touchNorm: _touchNorm,
                      tension: widget.tensionLevel,
                      ripples: List.of(_ripples),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          _hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(_releaseProgress * 100).round()}%',
                        style: const TextStyle(
                          color: AppTheme.cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TactileFallbackPainter extends CustomPainter {
  const _TactileFallbackPainter({
    required this.mode,
    required this.progress,
    required this.touchNorm,
    required this.tension,
    required this.ripples,
  });

  final CopingLabToolMode mode;
  final double progress;
  final Offset touchNorm;
  final double tension;
  final List<(Offset, double)> ripples;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final touch = Offset(touchNorm.dx * size.width, touchNorm.dy * size.height);

    switch (mode) {
      case CopingLabToolMode.unravel:
        final calm = progress;
        for (var i = 0; i < 7; i++) {
          final yBase = size.height * (0.2 + i * 0.1);
          final paint = Paint()
            ..color = Color.lerp(
              AppTheme.magenta,
              AppTheme.cyan,
              calm,
            )!.withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0;
          final path = Path()..moveTo(16, yBase);
          final amp = (1 - calm) * (12 + tension * 14);
          for (var s = 1; s <= 12; s++) {
            final x = 16 + (size.width - 32) * (s / 12);
            final wave = math.sin(s * 0.9 + i * 0.8 + touchNorm.dx * 3.1) * amp;
            path.lineTo(x, yBase + wave);
          }
          canvas.drawPath(path, paint);
        }
        break;
      case CopingLabToolMode.disperse:
        final spread = 0.25 + progress * 0.75;
        for (var i = 0; i < 16; i++) {
          final angle = (2 * math.pi * i / 16) + progress * 0.8;
          final dist = (18 + (i % 4) * 14) * spread * (size.height * 0.011);
          final pos = Offset(
            center.dx + math.cos(angle) * dist + (touchNorm.dx - 0.5) * 24,
            center.dy + math.sin(angle) * dist + (touchNorm.dy - 0.5) * 24,
          );
          final paint = Paint()
            ..color = (i.isEven ? AppTheme.cyan : AppTheme.violet).withValues(
              alpha: 0.75 - progress * 0.25,
            );
          canvas.drawCircle(pos, 5.5 - progress * 2.0, paint);
        }
        break;
      case CopingLabToolMode.ripple:
        final active = ripples.isEmpty ? [(touchNorm, 0.35)] : ripples;
        for (final (origin, radiusNorm) in active) {
          final o = Offset(origin.dx * size.width, origin.dy * size.height);
          final r = radiusNorm * math.min(size.width, size.height) * 0.55;
          final paint = Paint()
            ..color = AppTheme.cyan.withValues(
              alpha: (1 - radiusNorm).clamp(0.15, 0.8),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2;
          canvas.drawCircle(o, r, paint);
          canvas.drawCircle(o, r * 0.55, paint..strokeWidth = 1.2);
        }
        break;
      case CopingLabToolMode.unbind:
        final open = progress;
        final corePaint = Paint()
          ..color = AppTheme.cyan.withValues(alpha: 0.25 + open * 0.6);
        canvas.drawCircle(center, 14 + open * 14, corePaint);
        for (var i = 0; i < 8; i++) {
          final a = 2 * math.pi * i / 8;
          final r = 34 + open * 34;
          final p1 = Offset(
            center.dx + math.cos(a - 0.25) * r,
            center.dy + math.sin(a - 0.25) * r,
          );
          final p2 = Offset(
            center.dx + math.cos(a + 0.25) * r,
            center.dy + math.sin(a + 0.25) * r,
          );
          final segPaint = Paint()
            ..color = Color.lerp(AppTheme.magenta, AppTheme.mint, open)!
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(p1, p2, segPaint);
        }
        break;
    }

    final haloPaint = Paint()
      ..color = AppTheme.cyan.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(touch, 18, haloPaint);
  }

  @override
  bool shouldRepaint(covariant _TactileFallbackPainter old) =>
      old.mode != mode ||
      old.progress != progress ||
      old.touchNorm != touchNorm ||
      old.ripples.length != ripples.length;
}
