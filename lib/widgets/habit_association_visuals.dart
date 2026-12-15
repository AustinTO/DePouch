import 'package:material_ui/material_ui.dart';

import '../models/habit_models.dart';
import '../models/pouch_event.dart';
import '../services/habit_atlas_service.dart';
import '../theme/app_theme.dart';
import 'habit_atlas_canvas.dart';

/// Resolves bundled UNBOUND routine PNG assets (`S12.1`) with a safe fallback
/// for custom routines.
class HabitAssetResolver {
  static const String customAssetPath = 'assets/habits/routine_custom.png';

  static const Set<String> _bundledIds = {
    HabitAtlasService.morningCoffeeId,
    HabitAtlasService.commuteDrivingId,
    HabitAtlasService.deepWorkId,
    HabitAtlasService.studyingId,
    HabitAtlasService.gamingId,
    HabitAtlasService.afterMealsId,
    HabitAtlasService.socializingId,
    HabitAtlasService.highStressId,
    HabitAtlasService.boredomScrollingId,
    HabitAtlasService.wakingUpId,
    HabitAtlasService.workBreaksId,
    HabitAtlasService.bedtimeWindDownId,
  };

  static String assetPathFor(HabitContext context) {
    if (_bundledIds.contains(context.id)) {
      return 'assets/habits/${context.id}.png';
    }
    return customAssetPath;
  }

  static IconData fallbackIconFor(HabitContext context) {
    switch (context.iconKey) {
      case 'coffee':
        return Icons.coffee_rounded;
      case 'car':
        return Icons.directions_car_rounded;
      case 'laptop':
        return Icons.laptop_mac_rounded;
      case 'book':
        return Icons.menu_book_rounded;
      case 'gamepad':
        return Icons.sports_esports_rounded;
      case 'utensils':
        return Icons.restaurant_rounded;
      case 'users':
        return Icons.groups_rounded;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'phone':
        return Icons.smartphone_rounded;
      case 'sun':
        return Icons.wb_sunny_rounded;
      case 'clock':
        return Icons.schedule_rounded;
      case 'moon':
        return Icons.nightlight_round;
      default:
        return Icons.auto_awesome_rounded;
    }
  }
}

/// Displays a routine's bundled PNG artwork with a progression-colored ring
/// and resilient icon fallback.
class RoutineAvatar extends StatelessWidget {
  const RoutineAvatar({
    super.key,
    required this.routine,
    this.size = 42,
    this.showReclaimedBadge = true,
  });

  final HabitContext routine;
  final double size;
  final bool showReclaimedBadge;

  @override
  Widget build(BuildContext context) {
    final stateColor = HabitAtlasCanvas.colorForState(routine.progressionState);
    final radius = size * 0.28;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: stateColor.withValues(alpha: 0.75),
                width: 1.5,
              ),
              color: AppTheme.surfaceElevated,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius - 1),
              child: Image.asset(
                HabitAssetResolver.assetPathFor(routine),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  HabitAssetResolver.fallbackIconFor(routine),
                  size: size * 0.52,
                  color: stateColor,
                ),
              ),
            ),
          ),
          if (showReclaimedBadge && routine.everReclaimed)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: AppTheme.mint,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.bg, width: 1.5),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 10,
                  color: Color(0xFF050505),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Visual 6-stage progression indicator from Discovering -> Maintaining (S12.3).
class RoutineProgressionStepper extends StatelessWidget {
  const RoutineProgressionStepper({super.key, required this.state});

  final HabitProgressionState state;

  static const List<HabitProgressionState> _ordered = [
    HabitProgressionState.discovering,
    HabitProgressionState.identified,
    HabitProgressionState.practicing,
    HabitProgressionState.buildingConfidence,
    HabitProgressionState.reclaimed,
    HabitProgressionState.maintaining,
  ];

  @override
  Widget build(BuildContext context) {
    final currentIdx = _ordered.indexOf(state);
    final activeColor = HabitAtlasCanvas.colorForState(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < _ordered.length; i++) ...[
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= currentIdx
                        ? activeColor.withValues(
                            alpha: i == currentIdx ? 1.0 : 0.45,
                          )
                        : AppTheme.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (i < _ordered.length - 1) const SizedBox(width: 4),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Stage ${currentIdx + 1} of ${_ordered.length}: ${state.label}',
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

/// Segmented horizontal ratio bar comparing nicotine-free vs. pouch-used
/// experiences for a routine (S12.2).
class ExperienceRatioBar extends StatelessWidget {
  const ExperienceRatioBar({
    super.key,
    required this.noUseCount,
    required this.usedCount,
    required this.unknownCount,
    this.height = 8,
  });

  final int noUseCount;
  final int usedCount;
  final int unknownCount;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = noUseCount + usedCount + unknownCount;
    if (total == 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.border.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (noUseCount > 0)
              Expanded(
                flex: noUseCount,
                child: Container(color: AppTheme.mint),
              ),
            if (usedCount > 0)
              Expanded(
                flex: usedCount,
                child: Container(color: AppTheme.coral),
              ),
            if (unknownCount > 0)
              Expanded(
                flex: unknownCount,
                child: Container(color: AppTheme.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

/// Visualizes habit association strength, nicotine-free vs. used ratios, and
/// craving intensity across routines without fabricating cold-start data (S12.2).
class HabitAssociationBreakdownCard extends StatelessWidget {
  const HabitAssociationBreakdownCard({
    super.key,
    required this.contexts,
    required this.evidenceByContext,
    required this.pouchEvents,
    this.selectedContextId,
    this.onSelectContext,
  });

  final List<HabitContext> contexts;
  final Map<String, HabitEvidenceSummary> evidenceByContext;
  final List<PouchEvent> pouchEvents;
  final String? selectedContextId;
  final ValueChanged<HabitContext>? onSelectContext;

  @override
  Widget build(BuildContext context) {
    final totalTaggedPouches = pouchEvents
        .where((e) => e.triggerContextId != null)
        .length;

    final entries =
        contexts
            .map((ctx) {
              final ev = evidenceByContext[ctx.id];
              final taggedCount = pouchEvents
                  .where((e) => e.triggerContextId == ctx.id)
                  .length;
              return _AssociationRowData(
                context: ctx,
                evidence: ev,
                taggedPouchCount: taggedCount,
              );
            })
            .where((row) {
              final exp = row.evidence?.totalExperiences ?? 0;
              return exp > 0 || row.taggedPouchCount > 0;
            })
            .toList()
          ..sort((a, b) {
            final aScore =
                (a.evidence?.totalExperiences ?? 0) + a.taggedPouchCount;
            final bScore =
                (b.evidence?.totalExperiences ?? 0) + b.taggedPouchCount;
            return bScore.compareTo(aScore);
          });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Habit Association Breakdown',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                if (entries.isNotEmpty)
                  Text(
                    '${entries.length} active',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Cyan = nicotine-free • Magenta = pouch used • Slate = unknown',
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: const Text(
                  'Log routine experiences or tag pouch triggers to see your association breakdown. No demo insights are fabricated.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                    height: 1.35,
                  ),
                ),
              )
            else
              for (var i = 0; i < entries.take(5).length; i++) ...[
                _AssociationRow(
                  data: entries[i],
                  totalTaggedPouches: totalTaggedPouches,
                  isSelected: entries[i].context.id == selectedContextId,
                  onTap: onSelectContext == null
                      ? null
                      : () => onSelectContext!(entries[i].context),
                ),
                if (i < entries.take(5).length - 1) const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _AssociationRowData {
  const _AssociationRowData({
    required this.context,
    required this.evidence,
    required this.taggedPouchCount,
  });

  final HabitContext context;
  final HabitEvidenceSummary? evidence;
  final int taggedPouchCount;
}

class _AssociationRow extends StatelessWidget {
  const _AssociationRow({
    required this.data,
    required this.totalTaggedPouches,
    required this.isSelected,
    this.onTap,
  });

  final _AssociationRowData data;
  final int totalTaggedPouches;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ev = data.evidence;
    final noUse = ev?.noUseCount ?? 0;
    final used = ev?.usedCount ?? 0;
    final unknown = ev?.unknownCount ?? 0;
    final craving = ev?.averageCravingIntensity;
    final triggerShare = totalTaggedPouches > 0 && data.taggedPouchCount > 0
        ? ((data.taggedPouchCount / totalTaggedPouches) * 100).round()
        : null;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.cyanDim.withValues(alpha: 0.14)
              : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.cyan : AppTheme.border,
          ),
        ),
        child: Row(
          children: [
            RoutineAvatar(routine: data.context, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          data.context.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (craving != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.amberDim,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Urge ${craving.toStringAsFixed(1)}/10',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.amber,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ExperienceRatioBar(
                    noUseCount: noUse,
                    usedCount: used,
                    unknownCount: unknown,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '$noUse free',
                      '$used used',
                      if (triggerShare != null) '$triggerShare% of tagged uses',
                    ].join(' • '),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
