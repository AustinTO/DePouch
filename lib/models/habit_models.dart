import 'dart:convert';

/// Evidence-based progression state for a routine in the Habit Atlas (S05.3).
enum HabitProgressionState {
  discovering('Discovering', 'Not enough logged experiences yet'),
  identified('Identified', 'Recognized as a recurring cue'),
  practicing('Practicing', 'Actively testing nicotine-free strategies'),
  buildingConfidence(
    'Building Confidence',
    'Multiple confirmed nicotine-free experiences logged',
  ),
  reclaimed(
    'Reclaimed',
    'Repeated confirmed nicotine-free experiences across separate days',
  ),
  maintaining('Maintaining', 'Sustained confidence across recent exposures');

  const HabitProgressionState(this.label, this.description);
  final String label;
  final String description;

  static HabitProgressionState fromName(String? name) {
    return HabitProgressionState.values.firstWhere(
      (e) => e.name == name,
      orElse: () => HabitProgressionState.discovering,
    );
  }
}

/// Explicit nicotine outcome for a routine experience or rehearsal.
enum NicotineOutcome {
  noUse('Nicotine-free'),
  used('Used pouch'),
  unknown('Unknown');

  const NicotineOutcome(this.label);
  final String label;

  static NicotineOutcome fromName(String? name) {
    return NicotineOutcome.values.firstWhere(
      (e) => e.name == name,
      orElse: () => NicotineOutcome.unknown,
    );
  }
}

/// A recurring real-world situation tracked in the Habit Atlas (S05.1).
class HabitContext {
  const HabitContext({
    required this.id,
    required this.name,
    required this.iconKey,
    this.category = 'daily',
    this.isCustom = false,
    this.isActive = true,
    this.importance = 3,
    this.typicalHours = const [],
    this.typicalWeekdays = const [],
    this.practiceObjective,
    this.preferredStrategies = const [],
    this.notificationsOptedOut = false,
    this.progressionState = HabitProgressionState.discovering,
    this.everReclaimed = false,
    this.reclaimedAtUtc,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final String iconKey;
  final String category;
  final bool isCustom;
  final bool isActive;
  final int importance; // 1-5
  final List<int> typicalHours;
  final List<int> typicalWeekdays;
  final String? practiceObjective;
  final List<String> preferredStrategies;
  final bool notificationsOptedOut;
  final HabitProgressionState progressionState;

  /// Preserves historical achievement even if recent confidence dips (S05.3).
  final bool everReclaimed;
  final DateTime? reclaimedAtUtc;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  HabitContext copyWith({
    String? name,
    String? iconKey,
    String? category,
    bool? isActive,
    int? importance,
    List<int>? typicalHours,
    List<int>? typicalWeekdays,
    String? practiceObjective,
    List<String>? preferredStrategies,
    bool? notificationsOptedOut,
    HabitProgressionState? progressionState,
    bool? everReclaimed,
    DateTime? reclaimedAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return HabitContext(
      id: id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      category: category ?? this.category,
      isCustom: isCustom,
      isActive: isActive ?? this.isActive,
      importance: importance ?? this.importance,
      typicalHours: typicalHours ?? this.typicalHours,
      typicalWeekdays: typicalWeekdays ?? this.typicalWeekdays,
      practiceObjective: practiceObjective ?? this.practiceObjective,
      preferredStrategies: preferredStrategies ?? this.preferredStrategies,
      notificationsOptedOut:
          notificationsOptedOut ?? this.notificationsOptedOut,
      progressionState: progressionState ?? this.progressionState,
      everReclaimed: everReclaimed ?? this.everReclaimed,
      reclaimedAtUtc: reclaimedAtUtc ?? this.reclaimedAtUtc,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'name': name,
    'icon_key': iconKey,
    'category': category,
    'is_custom': isCustom ? 1 : 0,
    'is_active': isActive ? 1 : 0,
    'importance': importance,
    'typical_hours_json': jsonEncode(typicalHours),
    'typical_weekdays_json': jsonEncode(typicalWeekdays),
    'practice_objective': practiceObjective,
    'preferred_strategies_json': jsonEncode(preferredStrategies),
    'notifications_opted_out': notificationsOptedOut ? 1 : 0,
    'progression_state': progressionState.name,
    'ever_reclaimed': everReclaimed ? 1 : 0,
    'reclaimed_at_utc': reclaimedAtUtc?.toUtc().toIso8601String(),
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory HabitContext.fromDbMap(Map<String, Object?> map) {
    List<int> decodeInts(Object? raw) {
      if (raw is! String || raw.isEmpty) return const [];
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList();
    }

    List<String> decodeStrings(Object? raw) {
      if (raw is! String || raw.isEmpty) return const [];
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => e.toString())
          .toList();
    }

    return HabitContext(
      id: map['id'] as String,
      name: map['name'] as String,
      iconKey: (map['icon_key'] as String?) ?? 'circle',
      category: (map['category'] as String?) ?? 'daily',
      isCustom: (map['is_custom'] as num?) == 1,
      isActive: (map['is_active'] as num?) != 0,
      importance: (map['importance'] as num?)?.toInt() ?? 3,
      typicalHours: decodeInts(map['typical_hours_json']),
      typicalWeekdays: decodeInts(map['typical_weekdays_json']),
      practiceObjective: map['practice_objective'] as String?,
      preferredStrategies: decodeStrings(map['preferred_strategies_json']),
      notificationsOptedOut: (map['notifications_opted_out'] as num?) == 1,
      progressionState: HabitProgressionState.fromName(
        map['progression_state'] as String?,
      ),
      everReclaimed: (map['ever_reclaimed'] as num?) == 1,
      reclaimedAtUtc: map['reclaimed_at_utc'] != null
          ? DateTime.tryParse(map['reclaimed_at_utc'] as String)
          : null,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// An explicit routine exposure experience (distinct from raw pouch logs).
class RoutineExperience {
  const RoutineExperience({
    required this.id,
    required this.habitContextId,
    required this.occurredAtUtc,
    required this.localDateKey,
    required this.nicotineOutcome,
    this.cravingIntensity,
    this.difficulty,
    this.copingStrategy,
    this.notes,
    this.source = 'manual',
    required this.createdAtUtc,
  });

  final String id;
  final String habitContextId;
  final DateTime occurredAtUtc;
  final String localDateKey;
  final NicotineOutcome nicotineOutcome;
  final int? cravingIntensity; // 1-10
  final int? difficulty; // 1-5
  final String? copingStrategy;
  final String? notes;
  final String source; // 'rehearsal', 'checkin', 'sos', 'manual'
  final DateTime createdAtUtc;

  Map<String, Object?> toDbMap() => {
    'id': id,
    'habit_context_id': habitContextId,
    'occurred_at_utc': occurredAtUtc.toUtc().toIso8601String(),
    'local_date_key': localDateKey,
    'nicotine_outcome': nicotineOutcome.name,
    'craving_intensity': cravingIntensity,
    'difficulty': difficulty,
    'coping_strategy': copingStrategy,
    'notes': notes,
    'source': source,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory RoutineExperience.fromDbMap(Map<String, Object?> map) {
    return RoutineExperience(
      id: map['id'] as String,
      habitContextId: map['habit_context_id'] as String,
      occurredAtUtc:
          DateTime.tryParse(map['occurred_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      localDateKey: map['local_date_key'] as String,
      nicotineOutcome: NicotineOutcome.fromName(
        map['nicotine_outcome'] as String?,
      ),
      cravingIntensity: (map['craving_intensity'] as num?)?.toInt(),
      difficulty: (map['difficulty'] as num?)?.toInt(),
      copingStrategy: map['coping_strategy'] as String?,
      notes: map['notes'] as String?,
      source: (map['source'] as String?) ?? 'manual',
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

enum RehearsalStatus {
  suggested,
  accepted,
  postponed,
  skipped,
  completed;

  static RehearsalStatus fromName(String? name) {
    return RehearsalStatus.values.firstWhere(
      (e) => e.name == name,
      orElse: () => RehearsalStatus.suggested,
    );
  }
}

/// Freedom Rehearsal item scheduled or completed for a specific routine (S05.5-S05.8).
class RehearsalItem {
  const RehearsalItem({
    required this.id,
    required this.templateId,
    required this.habitContextId,
    required this.title,
    required this.description,
    required this.replacementRitual,
    required this.scheduledDateKey,
    this.status = RehearsalStatus.suggested,
    this.outcomeNicotine = NicotineOutcome.unknown,
    this.cravingIntensity,
    this.difficulty,
    this.whatHelped,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.completedAtUtc,
  });

  final String id;
  final String templateId;
  final String habitContextId;
  final String title;
  final String description;
  final String replacementRitual;
  final String scheduledDateKey;
  final RehearsalStatus status;
  final NicotineOutcome outcomeNicotine;
  final int? cravingIntensity;
  final int? difficulty;
  final String? whatHelped;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final DateTime? completedAtUtc;

  RehearsalItem copyWith({
    String? title,
    String? description,
    String? replacementRitual,
    String? scheduledDateKey,
    RehearsalStatus? status,
    NicotineOutcome? outcomeNicotine,
    int? cravingIntensity,
    int? difficulty,
    String? whatHelped,
    DateTime? updatedAtUtc,
    DateTime? completedAtUtc,
  }) {
    return RehearsalItem(
      id: id,
      templateId: templateId,
      habitContextId: habitContextId,
      title: title ?? this.title,
      description: description ?? this.description,
      replacementRitual: replacementRitual ?? this.replacementRitual,
      scheduledDateKey: scheduledDateKey ?? this.scheduledDateKey,
      status: status ?? this.status,
      outcomeNicotine: outcomeNicotine ?? this.outcomeNicotine,
      cravingIntensity: cravingIntensity ?? this.cravingIntensity,
      difficulty: difficulty ?? this.difficulty,
      whatHelped: whatHelped ?? this.whatHelped,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      completedAtUtc: completedAtUtc ?? this.completedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'template_id': templateId,
    'habit_context_id': habitContextId,
    'title': title,
    'description': description,
    'replacement_ritual': replacementRitual,
    'scheduled_date_key': scheduledDateKey,
    'status': status.name,
    'outcome_nicotine': outcomeNicotine.name,
    'craving_intensity': cravingIntensity,
    'difficulty': difficulty,
    'what_helped': whatHelped,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
    'completed_at_utc': completedAtUtc?.toUtc().toIso8601String(),
  };

  factory RehearsalItem.fromDbMap(Map<String, Object?> map) {
    return RehearsalItem(
      id: map['id'] as String,
      templateId: map['template_id'] as String,
      habitContextId: map['habit_context_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      replacementRitual: (map['replacement_ritual'] as String?) ?? '',
      scheduledDateKey: map['scheduled_date_key'] as String,
      status: RehearsalStatus.fromName(map['status'] as String?),
      outcomeNicotine: NicotineOutcome.fromName(
        map['outcome_nicotine'] as String?,
      ),
      cravingIntensity: (map['craving_intensity'] as num?)?.toInt(),
      difficulty: (map['difficulty'] as num?)?.toInt(),
      whatHelped: map['what_helped'] as String?,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      completedAtUtc: map['completed_at_utc'] != null
          ? DateTime.tryParse(map['completed_at_utc'] as String)
          : null,
    );
  }
}
