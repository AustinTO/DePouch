import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/habit_models.dart';
import '../motion/depouch_motion_contracts.dart';
import '../motion/depouch_motion_view.dart';
import '../theme/app_theme.dart';
import 'habit_association_visuals.dart';

/// Unified Living Habit Atlas visualization (S05.4, S08B).
///
/// Binds real user routines (up to 12 nodes, zero placeholder nodes) directly
/// into the Rive `HabitAtlas` ViewModel (`nodes` list, normalized positions,
/// progression states, reclamation status, and active selection) so Rive draws
/// the animated YOU geodesic core, state-colored organic fiber links, geodesic
/// hex node shells, and selection reticle at the exact coordinates of each
/// synchronized habit motif capsule.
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

  static const int maxAtlasNodes = 12;

  static Color colorForState(HabitProgressionState state) {
    return switch (state) {
      HabitProgressionState.discovering => AppTheme.textSecondary,
      HabitProgressionState.identified => AppTheme.amber,
      HabitProgressionState.practicing => AppTheme.magenta,
      HabitProgressionState.buildingConfidence => const Color(0xFF7BE8B8),
      HabitProgressionState.reclaimed => AppTheme.cyan,
      HabitProgressionState.maintaining => AppTheme.cyan,
    };
  }

  /// Computes deterministic normalized `(xNorm, yNorm)` positions in
  /// `[0.13..0.87] × [0.16..0.84]` shared identically by both Rive and Flutter.
  static List<Offset> computeNormalizedPositions(int count) {
    if (count <= 0) return const [];
    final result = <Offset>[];
    final useTwoRings = count > 6;
    final outerCount = useTwoRings ? ((count + 1) ~/ 2) : count;
    final innerCount = useTwoRings ? (count ~/ 2) : 0;

    for (var i = 0; i < count; i++) {
      final isInner = useTwoRings && i.isOdd;
      final ringCount = isInner ? innerCount : outerCount;
      final ringIdx = useTwoRings ? i ~/ 2 : i;
      final angle =
          (2 * pi * ringIdx / max(1, ringCount)) -
          pi / 2 +
          (isInner ? pi / max(1, ringCount) : 0.0);
      final rx = isInner ? 0.21 : 0.36;
      final ry = isInner ? 0.20 : 0.34;
      final xNorm = (0.5 + cos(angle) * rx).clamp(0.13, 0.87);
      final yNorm = (0.5 + sin(angle) * ry).clamp(0.16, 0.84);
      result.add(Offset(xNorm, yNorm));
    }
    return result;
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

    final visible = contexts.take(maxAtlasNodes).toList();
    final overflowCount = contexts.length > maxAtlasNodes
        ? contexts.length - maxAtlasNodes
        : 0;
    final normPositions = computeNormalizedPositions(visible.length);

    return Container(
      height: visible.length > 8 ? 340 : 304,
      decoration: BoxDecoration(
        color: AppTheme.bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final center = Offset(w / 2, h / 2);
          final positions = [
            for (final n in normPositions) Offset(n.dx * w, n.dy * h),
          ];

          return Stack(
            children: [
              // 1. Live Rive HabitAtlas — renders YOU geodesic core, fiber links,
              //    state-colored geodesic node shells, and selection reticle at
              //    the exact normalized coordinates of every routine.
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

                      final nodesList = vm.list('nodes');
                      if (nodesList != null) {
                        final bindCount = min(nodesList.length, visible.length);
                        for (var i = 0; i < bindCount; i++) {
                          final item = nodesList.instanceAt(i);
                          final ctx = visible[i];
                          final norm = normPositions[i];
                          item.number('slotIndex')?.value = i.toDouble();
                          item.number('xNorm')?.value = norm.dx;
                          item.number('yNorm')?.value = norm.dy;
                          item.enumerator('progressionState')?.value =
                              ctx.progressionState.name;
                          item.boolean('everReclaimed')?.value =
                              ctx.everReclaimed;
                          item.number('importance')?.value = ctx.isCustom
                              ? 3.0
                              : 3.5;
                          item.string('label')?.value = ctx.name;
                        }
                      }
                      return writer.missing;
                    },
                    fallbackBuilder: (_) => _FallbackAtlasBackdrop(
                      center: center,
                      positions: positions,
                      contexts: visible,
                      selectedId: selectedId,
                    ),
                  ),
                ),
              ),
              // 2. Crisp center YOU label centered inside the Rive geodesic core
              Positioned(
                left: center.dx - 22,
                top: center.dy - 9,
                child: const IgnorePointer(
                  child: SizedBox(
                    width: 44,
                    child: Text(
                      'YOU',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
              // 3. Synchronized habit motif capsules seated directly inside each
              //    Rive geodesic node shell (44x44 accessible tap targets)
              for (var i = 0; i < visible.length; i++)
                _buildSynchronizedNode(
                  visible[i],
                  positions[i],
                  wideViewport: w > 520,
                  dense: visible.length > 8,
                ),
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
                      color: AppTheme.surfaceElevated.withValues(alpha: 0.92),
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

  Widget _buildSynchronizedNode(
    HabitContext ctx,
    Offset pos, {
    required bool wideViewport,
    required bool dense,
  }) {
    final color = colorForState(ctx.progressionState);
    final isSelected = ctx.id == selectedId;
    final shortName = ctx.name.split('/').first.trim();
    final maxWidth = wideViewport ? 124.0 : (dense ? 82.0 : 94.0);
    final label = wideViewport
        ? shortName
        : switch (shortName) {
            'Morning Coffee' => 'Coffee',
            'Bedtime Wind-Down' => 'Bedtime',
            'High Stress' => 'Stress',
            _ => shortName,
          };
    final avatarSize = isSelected ? 34.0 : (dense ? 26.0 : 28.0);
    final halfAvatar = avatarSize / 2;

    return Positioned(
      left: pos.dx - (maxWidth / 2),
      top: pos.dy - halfAvatar,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '${ctx.name}, status ${ctx.progressionState.label}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(ctx),
          child: SizedBox(
            width: maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Circular motif aperture seated inside the Rive geodesic hex
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: avatarSize,
                  height: avatarSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.surfaceElevated,
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.textPrimary
                          : color.withValues(alpha: 0.85),
                      width: isSelected ? 2.0 : 1.4,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.45),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          HabitAssetResolver.assetPathFor(ctx),
                          width: avatarSize - 3,
                          height: avatarSize - 3,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            HabitAssetResolver.fallbackIconFor(ctx),
                            size: avatarSize * 0.56,
                            color: color,
                          ),
                        ),
                      ),
                      if (ctx.everReclaimed)
                        Positioned(
                          right: -3,
                          bottom: -3,
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.cyan,
                              border: Border.all(
                                color: AppTheme.bg,
                                width: 1.4,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 8.5,
                              color: Colors.black,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.surfaceElevated.withValues(alpha: 0.96)
                        : AppTheme.bg.withValues(alpha: 0.84),
                    borderRadius: BorderRadius.circular(6),
                    border: isSelected
                        ? Border.all(color: color.withValues(alpha: 0.7))
                        : null,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: dense ? 9.5 : 10.0,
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

/// Native Flutter fallback backdrop rendered ONLY when Rive is unavailable.
class _FallbackAtlasBackdrop extends StatelessWidget {
  const _FallbackAtlasBackdrop({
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
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _AtlasLinksPainter(
        center: center,
        positions: positions,
        contexts: contexts,
        selectedId: selectedId,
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
    final minDim = min(size.width, size.height);
    canvas.drawCircle(center, minDim * 0.22, ringPaint);
    canvas.drawCircle(center, minDim * 0.40, ringPaint);

    for (var i = 0; i < positions.length; i++) {
      final ctx = contexts[i];
      final color = HabitAtlasCanvas.colorForState(ctx.progressionState);
      final isSelected = ctx.id == selectedId;
      final linePaint = Paint()
        ..color = color.withValues(alpha: isSelected ? 0.85 : 0.35)
        ..strokeWidth = isSelected ? 2.2 : 1.2;
      canvas.drawLine(center, positions[i], linePaint);
    }

    // Center YOU ring in fallback mode
    final coreFill = Paint()..color = AppTheme.surfaceElevated;
    final coreStroke = Paint()
      ..color = AppTheme.cyan.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, 22, coreFill);
    canvas.drawCircle(center, 22, coreStroke);
  }

  @override
  bool shouldRepaint(covariant _AtlasLinksPainter oldDelegate) =>
      oldDelegate.selectedId != selectedId ||
      oldDelegate.contexts != contexts ||
      oldDelegate.positions != positions;
}
