import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/habit_models.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_view.dart';
import '../theme/app_theme.dart';

/// Interactive native Flutter constellation visualization for the Habit Atlas (S05.4).
/// Uses standard Flutter CustomPainter + GestureDetector/Layout — no Rive dependency.
class HabitAtlasCanvas extends StatelessWidget {
  const HabitAtlasCanvas({
    super.key,
    required this.contexts,
    required this.selectedId,
    required this.onSelect,
  });

  final List<HabitContext> contexts;
  final String? selectedId;
  final ValueChanged<HabitContext> onSelect;

  static Color colorForState(HabitProgressionState state) {
    return switch (state) {
      HabitProgressionState.discovering => AppTheme.textSecondary,
      HabitProgressionState.identified => AppTheme.amber,
      HabitProgressionState.practicing => AppTheme.sky,
      HabitProgressionState.buildingConfidence => const Color(0xFF7BE8B8),
      HabitProgressionState.reclaimed => AppTheme.mint,
      HabitProgressionState.maintaining => AppTheme.mint,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (contexts.isEmpty) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Text(
          'Add routines to map your Habit Atlas.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    // Match the 8-node Rive HabitAtlas contract; remaining routines appear in the list view.
    final visible = contexts.take(8).toList();
    final overflowCount = contexts.length > 8 ? contexts.length - 8 : 0;

    return Container(
      height: 290,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final center = Offset(w / 2, h / 2);
          final outerRx = (w * 0.37).clamp(70.0, 180.0);
          final outerRy = (h * 0.35).clamp(60.0, 105.0);
          final innerRx = outerRx * 0.56;
          final innerRy = outerRy * 0.56;

          final positions = <Offset>[];
          for (var i = 0; i < visible.length; i++) {
            final isInner = visible.length > 6 && i.isOdd;
            final ringCount = visible.length > 6
                ? (isInner ? visible.length ~/ 2 : (visible.length + 1) ~/ 2)
                : visible.length;
            final ringIdx = visible.length > 6 ? i ~/ 2 : i;
            final angle =
                (2 * pi * ringIdx / max(1, ringCount)) -
                pi / 2 +
                (isInner ? pi / max(1, ringCount) : 0);
            final rx = isInner ? innerRx : outerRx;
            final ry = isInner ? innerRy : outerRy;
            positions.add(
              Offset(center.dx + cos(angle) * rx, center.dy + sin(angle) * ry),
            );
          }

          return Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: DepouchMotionView(
                    assetId: DepouchMotionAsset.habitAtlas.id,
                    assetPath: DepouchMotionAsset.habitAtlas.assetPath,
                    artboardName: DepouchMotionAsset.habitAtlas.artboardName,
                    stateMachineName:
                        DepouchMotionAsset.habitAtlas.stateMachineName,
                    fit: Fit.layout,
                    onBind: (vm, reduced) {
                      final writer = MotionBindingWriter(vm);
                      final selIdx = visible.indexWhere(
                        (c) => c.id == selectedId,
                      );
                      writer.setNumber(
                        'visibleCount',
                        visible.length.toDouble(),
                      );
                      writer.setNumber('selectedIndex', selIdx.toDouble());
                      writer.setBool('showBuiltInLabels', false);
                      writer.setBool('isPaused', false);
                      writer.setBool('reducedMotion', reduced);
                      return writer.missing;
                    },
                    fallbackBuilder: (_) => const SizedBox.expand(),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AtlasLinksPainter(
                      center: center,
                      positions: positions,
                      contexts: visible,
                      selectedId: selectedId,
                    ),
                  ),
                ),
              ),
              // Center core node ("You")
              Positioned(
                left: center.dx - 24,
                top: center.dy - 24,
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.surfaceElevated,
                    border: Border.all(
                      color: AppTheme.mint.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                  ),
                  child: const Text(
                    'YOU',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.mint,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < visible.length; i++)
                _buildNode(visible[i], positions[i], wideViewport: w > 520),
              if (overflowCount > 0)
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Text(
                      '+$overflowCount in list',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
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

  Widget _buildNode(HabitContext ctx, Offset pos, {bool wideViewport = false}) {
    final color = colorForState(ctx.progressionState);
    final isSelected = ctx.id == selectedId;
    final shortName = ctx.name.split('/').first.trim();
    final maxWidth = wideViewport ? 132.0 : 96.0;
    final label = !wideViewport && shortName.length > 16
        ? '${shortName.substring(0, 15)}…'
        : shortName;

    return Positioned(
      left: pos.dx - (maxWidth / 2),
      top: pos.dy - 22,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '${ctx.name}, status ${ctx.progressionState.label}',
        child: GestureDetector(
          onTap: () => onSelect(ctx),
          child: SizedBox(
            width: maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: isSelected ? 26 : 20,
                  height: isSelected ? 26 : 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: isSelected ? 0.95 : 0.25),
                    border: Border.all(
                      color: isSelected ? Colors.white : color,
                      width: isSelected ? 2.2 : 1.6,
                    ),
                  ),
                  child: ctx.everReclaimed
                      ? Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: isSelected ? Colors.black : color,
                        )
                      : null,
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.surfaceElevated
                        : AppTheme.bg.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isSelected
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AtlasLinksPainter extends CustomPainter {
  _AtlasLinksPainter({
    required this.center,
    required this.positions,
    required this.contexts,
    required this.selectedId,
  });

  final Offset center;
  final List<Offset> positions;
  final List<HabitContext> contexts;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final ringPaint = Paint()
      ..color = AppTheme.border.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, min(size.width, size.height) * 0.22, ringPaint);
    canvas.drawCircle(center, min(size.width, size.height) * 0.39, ringPaint);

    for (var i = 0; i < positions.length; i++) {
      final ctx = contexts[i];
      final color = HabitAtlasCanvas.colorForState(ctx.progressionState);
      final isSelected = ctx.id == selectedId;
      final linePaint = Paint()
        ..color = color.withValues(alpha: isSelected ? 0.85 : 0.28)
        ..strokeWidth = isSelected ? 2.0 : 1.1;
      canvas.drawLine(center, positions[i], linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AtlasLinksPainter oldDelegate) {
    if (oldDelegate.selectedId != selectedId ||
        oldDelegate.center != center ||
        oldDelegate.contexts.length != contexts.length) {
      return true;
    }
    for (var i = 0; i < contexts.length; i++) {
      if (oldDelegate.contexts[i].id != contexts[i].id ||
          oldDelegate.contexts[i].progressionState !=
              contexts[i].progressionState) {
        return true;
      }
    }
    return false;
  }
}
