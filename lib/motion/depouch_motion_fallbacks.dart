import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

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
