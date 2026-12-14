import 'habit_models.dart';

/// Recorded craving/coping SOS session with optional before/after feedback (S06.1).
class CopingSession {
  const CopingSession({
    required this.id,
    required this.startedAtUtc,
    this.completedAtUtc,
    required this.localDateKey,
    required this.localHour,
    required this.localWeekday,
    this.habitContextId,
    this.triggerLabel,
    required this.strategyId,
    required this.strategyName,
    this.durationSeconds = 60,
    this.completed = false,
    this.intensityBefore,
    this.intensityAfter,
    this.helpfulness,
    this.subsequentUse = NicotineOutcome.unknown,
    this.isExperiment = false,
    this.notes,
    required this.createdAtUtc,
  });

  final String id;
  final DateTime startedAtUtc;
  final DateTime? completedAtUtc;
  final String localDateKey;
  final int localHour;
  final int localWeekday;
  final String? habitContextId;
  final String? triggerLabel;
  final String strategyId;
  final String strategyName;
  final int durationSeconds;
  final bool completed;
  final int? intensityBefore; // 1-10
  final int? intensityAfter; // 1-10
  final int? helpfulness; // 1-5
  final NicotineOutcome subsequentUse;
  final bool isExperiment;
  final String? notes;
  final DateTime createdAtUtc;

  Map<String, Object?> toDbMap() => {
    'id': id,
    'started_at_utc': startedAtUtc.toUtc().toIso8601String(),
    'completed_at_utc': completedAtUtc?.toUtc().toIso8601String(),
    'local_date_key': localDateKey,
    'local_hour': localHour,
    'local_weekday': localWeekday,
    'habit_context_id': habitContextId,
    'trigger_label': triggerLabel,
    'strategy_id': strategyId,
    'strategy_name': strategyName,
    'duration_seconds': durationSeconds,
    'completed': completed ? 1 : 0,
    'intensity_before': intensityBefore,
    'intensity_after': intensityAfter,
    'helpfulness': helpfulness,
    'subsequent_use': subsequentUse.name,
    'is_experiment': isExperiment ? 1 : 0,
    'notes': notes,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory CopingSession.fromDbMap(Map<String, Object?> map) {
    return CopingSession(
      id: map['id'] as String,
      startedAtUtc:
          DateTime.tryParse(map['started_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      completedAtUtc: map['completed_at_utc'] != null
          ? DateTime.tryParse(map['completed_at_utc'] as String)
          : null,
      localDateKey: map['local_date_key'] as String,
      localHour: (map['local_hour'] as num?)?.toInt() ?? 0,
      localWeekday: (map['local_weekday'] as num?)?.toInt() ?? 1,
      habitContextId: map['habit_context_id'] as String?,
      triggerLabel: map['trigger_label'] as String?,
      strategyId: map['strategy_id'] as String,
      strategyName: map['strategy_name'] as String,
      durationSeconds: (map['duration_seconds'] as num?)?.toInt() ?? 60,
      completed: (map['completed'] as num?) == 1,
      intensityBefore: (map['intensity_before'] as num?)?.toInt(),
      intensityAfter: (map['intensity_after'] as num?)?.toInt(),
      helpfulness: (map['helpfulness'] as num?)?.toInt(),
      subsequentUse: NicotineOutcome.fromName(map['subsequent_use'] as String?),
      isExperiment: (map['is_experiment'] as num?) == 1,
      notes: map['notes'] as String?,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Optional supportive setback reflection (S06.6).
class SetbackReflection {
  const SetbackReflection({
    required this.id,
    required this.occurredAtUtc,
    required this.localDateKey,
    this.habitContextId,
    this.triggerLabel,
    required this.whatHappened,
    this.intensity,
    this.attemptedCoping,
    this.whatMightHelp,
    this.planManageable,
    required this.createdAtUtc,
  });

  final String id;
  final DateTime occurredAtUtc;
  final String localDateKey;
  final String? habitContextId;
  final String? triggerLabel;
  final String whatHappened;
  final int? intensity; // 1-10
  final String? attemptedCoping;
  final String? whatMightHelp;
  final int? planManageable; // 1-5
  final DateTime createdAtUtc;

  Map<String, Object?> toDbMap() => {
    'id': id,
    'occurred_at_utc': occurredAtUtc.toUtc().toIso8601String(),
    'local_date_key': localDateKey,
    'habit_context_id': habitContextId,
    'trigger_label': triggerLabel,
    'what_happened': whatHappened,
    'intensity': intensity,
    'attempted_coping': attemptedCoping,
    'what_might_help': whatMightHelp,
    'plan_manageable': planManageable,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory SetbackReflection.fromDbMap(Map<String, Object?> map) {
    return SetbackReflection(
      id: map['id'] as String,
      occurredAtUtc:
          DateTime.tryParse(map['occurred_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      localDateKey: map['local_date_key'] as String,
      habitContextId: map['habit_context_id'] as String?,
      triggerLabel: map['trigger_label'] as String?,
      whatHappened: (map['what_happened'] as String?) ?? '',
      intensity: (map['intensity'] as num?)?.toInt(),
      attemptedCoping: map['attempted_coping'] as String?,
      whatMightHelp: map['what_might_help'] as String?,
      planManageable: (map['plan_manageable'] as num?)?.toInt(),
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
