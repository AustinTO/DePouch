import 'package:material_ui/material_ui.dart';

import '../models/coping_models.dart';
import '../models/habit_models.dart';
import '../models/pouch_event.dart';
import '../theme/app_theme.dart';

/// Supportive, non-punitive optional setback reflection sheet (S06.6).
class SetbackSheet extends StatefulWidget {
  const SetbackSheet({super.key, required this.contexts, required this.onSave});

  final List<HabitContext> contexts;
  final Future<void> Function(SetbackReflection reflection) onSave;

  @override
  State<SetbackSheet> createState() => _SetbackSheetState();
}

class _SetbackSheetState extends State<SetbackSheet> {
  String? _selectedContextId;
  int _intensity = 6;
  int _planManageable = 3;
  final _whatHappenedCtrl = TextEditingController();
  final _attemptedCtrl = TextEditingController();
  final _nextTimeCtrl = TextEditingController();

  @override
  void dispose() {
    _whatHappenedCtrl.dispose();
    _attemptedCtrl.dispose();
    _nextTimeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom + media.viewPadding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Setback Reflection',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'A slip does not erase your previous progress. Capture what happened so your plan and rehearsals can adapt.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            const Text(
              'Routine / Trigger (optional)',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ctx in widget.contexts.take(10))
                  ChoiceChip(
                    label: Text(ctx.name),
                    selected: _selectedContextId == ctx.id,
                    onSelected: (sel) => setState(
                      () => _selectedContextId = sel ? ctx.id : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Craving intensity',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Text(
                  '$_intensity / 10',
                  style: const TextStyle(
                    color: AppTheme.amber,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              value: _intensity.toDouble(),
              min: 1,
              max: 10,
              divisions: 9,
              activeColor: AppTheme.amber,
              onChanged: (v) => setState(() => _intensity = v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Does your current plan feel manageable?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Text(
                  '$_planManageable / 5',
                  style: const TextStyle(
                    color: AppTheme.mint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              value: _planManageable.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              activeColor: AppTheme.mint,
              onChanged: (v) => setState(() => _planManageable = v.round()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _whatHappenedCtrl,
              decoration: const InputDecoration(
                labelText: 'What happened? (optional)',
                hintText: 'e.g. Back-to-back stressful meetings',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _attemptedCtrl,
              decoration: const InputDecoration(
                labelText: 'What did you try first? (optional)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nextTimeCtrl,
              decoration: const InputDecoration(
                labelText: 'What might help next time? (optional)',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                final nowLocal = DateTime.now();
                final nowUtc = nowLocal.toUtc();
                final match = widget.contexts
                    .where((c) => c.id == _selectedContextId)
                    .toList();
                final reflection = SetbackReflection(
                  id: 'setback_${nowUtc.microsecondsSinceEpoch}',
                  occurredAtUtc: nowUtc,
                  localDateKey: PouchEvent.dateKeyFor(nowLocal),
                  habitContextId: _selectedContextId,
                  triggerLabel: match.isNotEmpty ? match.first.name : null,
                  whatHappened: _whatHappenedCtrl.text.trim(),
                  intensity: _intensity,
                  attemptedCoping: _attemptedCtrl.text.trim().isEmpty
                      ? null
                      : _attemptedCtrl.text.trim(),
                  whatMightHelp: _nextTimeCtrl.text.trim().isEmpty
                      ? null
                      : _nextTimeCtrl.text.trim(),
                  planManageable: _planManageable,
                  createdAtUtc: nowUtc,
                );
                await widget.onSave(reflection);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Save Reflection'),
            ),
          ],
        ),
      ),
    );
  }
}
