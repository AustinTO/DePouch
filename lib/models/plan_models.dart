import 'dart:convert';

import 'user_profile.dart';

/// Immutable historical revision of a user's reduction or cessation plan.
class PlanRevision {
  const PlanRevision({
    required this.id,
    required this.effectiveDateKey,
    required this.strategy,
    required this.baselinePouchesPerDay,
    required this.baselineMgPerPouch,
    this.targetDateKey,
    required this.taperWeeks,
    required this.pace,
    this.minIntervalMinutes,
    this.strengthStepDownEnabled = false,
    required this.rationale,
    required this.source,
    required this.createdAtUtc,
  });

  final String id;
  final String effectiveDateKey;
  final GoalStrategy strategy;
  final int baselinePouchesPerDay;
  final double baselineMgPerPouch;
  final String? targetDateKey;
  final int taperWeeks;
  final PlanPace pace;
  final int? minIntervalMinutes;
  final bool strengthStepDownEnabled;
  final String rationale;
  final String
  source; // 'onboarding', 'manual', 'adaptive_accepted', 'migration'
  final DateTime createdAtUtc;

  Map<String, Object?> toDbMap() => {
    'id': id,
    'effective_date_key': effectiveDateKey,
    'goal_mode': strategy.name,
    'baseline_pouches_per_day': baselinePouchesPerDay,
    'baseline_mg_per_pouch': baselineMgPerPouch,
    'target_date_key': targetDateKey,
    'taper_weeks': taperWeeks,
    'pace': pace.name,
    'min_interval_minutes': minIntervalMinutes,
    'strength_step_down_enabled': strengthStepDownEnabled ? 1 : 0,
    'rationale': rationale,
    'source': source,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory PlanRevision.fromDbMap(Map<String, Object?> map) {
    return PlanRevision(
      id: map['id'] as String,
      effectiveDateKey: map['effective_date_key'] as String,
      strategy: GoalStrategy.fromName(map['goal_mode'] as String?),
      baselinePouchesPerDay: (map['baseline_pouches_per_day'] as num).toInt(),
      baselineMgPerPouch: (map['baseline_mg_per_pouch'] as num).toDouble(),
      targetDateKey: map['target_date_key'] as String?,
      taperWeeks: (map['taper_weeks'] as num).toInt(),
      pace: PlanPace.fromName(map['pace'] as String?),
      minIntervalMinutes: (map['min_interval_minutes'] as num?)?.toInt(),
      strengthStepDownEnabled: (map['strength_step_down_enabled'] as num?) == 1,
      rationale: (map['rationale'] as String?) ?? '',
      source: (map['source'] as String?) ?? 'manual',
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Persisted daily target for a specific calendar date so historical
/// adherence never mutates retroactively when future targets change.
class DailyTarget {
  const DailyTarget({
    required this.dateKey,
    required this.planRevisionId,
    required this.targetPouches,
    this.targetMg,
    this.minIntervalMinutes,
    this.isManualOverride = false,
    required this.updatedAtUtc,
  });

  final String dateKey;
  final String planRevisionId;
  final int targetPouches;
  final double? targetMg;
  final int? minIntervalMinutes;
  final bool isManualOverride;
  final DateTime updatedAtUtc;

  Map<String, Object?> toDbMap() => {
    'date_key': dateKey,
    'plan_revision_id': planRevisionId,
    'target_pouches': targetPouches,
    'target_mg': targetMg,
    'min_interval_minutes': minIntervalMinutes,
    'is_manual_override': isManualOverride ? 1 : 0,
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory DailyTarget.fromDbMap(Map<String, Object?> map) {
    return DailyTarget(
      dateKey: map['date_key'] as String,
      planRevisionId: map['plan_revision_id'] as String,
      targetPouches: (map['target_pouches'] as num).toInt(),
      targetMg: (map['target_mg'] as num?)?.toDouble(),
      minIntervalMinutes: (map['min_interval_minutes'] as num?)?.toInt(),
      isManualOverride: (map['is_manual_override'] as num?) == 1,
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

enum ProposalType {
  maintainTarget('Hold current target longer'),
  extendGoalDate('Extend target date'),
  reviewStrategy('Review reduction strategy'),
  practiceEasierRoutine('Practice an easier routine first'),
  transitionMaintenance('Transition to post-quit maintenance');

  const ProposalType(this.label);
  final String label;

  static ProposalType fromName(String? name) {
    return ProposalType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => ProposalType.maintainTarget,
    );
  }
}

enum ProposalStatus {
  pending,
  accepted,
  rejected;

  static ProposalStatus fromName(String? name) {
    return ProposalStatus.values.firstWhere(
      (e) => e.name == name,
      orElse: () => ProposalStatus.pending,
    );
  }
}

/// Explainable adaptive plan proposal requiring explicit user approval (S04.3).
class PlanProposal {
  const PlanProposal({
    required this.id,
    required this.createdAtUtc,
    required this.type,
    required this.title,
    required this.explanation,
    required this.evidenceSummary,
    this.payload = const {},
    this.status = ProposalStatus.pending,
    this.decisionReason,
    this.decidedAtUtc,
  });

  final String id;
  final DateTime createdAtUtc;
  final ProposalType type;
  final String title;
  final String explanation;
  final String evidenceSummary;
  final Map<String, dynamic> payload;
  final ProposalStatus status;
  final String? decisionReason;
  final DateTime? decidedAtUtc;

  PlanProposal copyWith({
    ProposalStatus? status,
    String? decisionReason,
    DateTime? decidedAtUtc,
  }) {
    return PlanProposal(
      id: id,
      createdAtUtc: createdAtUtc,
      type: type,
      title: title,
      explanation: explanation,
      evidenceSummary: evidenceSummary,
      payload: payload,
      status: status ?? this.status,
      decisionReason: decisionReason ?? this.decisionReason,
      decidedAtUtc: decidedAtUtc ?? this.decidedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'proposal_type': type.name,
    'title': title,
    'explanation': explanation,
    'evidence_summary': evidenceSummary,
    'payload_json': jsonEncode(payload),
    'status': status.name,
    'decision_reason': decisionReason,
    'decided_at_utc': decidedAtUtc?.toUtc().toIso8601String(),
  };

  factory PlanProposal.fromDbMap(Map<String, Object?> map) {
    final payloadRaw = map['payload_json'] as String?;
    return PlanProposal(
      id: map['id'] as String,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      type: ProposalType.fromName(map['proposal_type'] as String?),
      title: map['title'] as String,
      explanation: map['explanation'] as String,
      evidenceSummary: (map['evidence_summary'] as String?) ?? '',
      payload: payloadRaw != null && payloadRaw.isNotEmpty
          ? (jsonDecode(payloadRaw) as Map<String, dynamic>)
          : const {},
      status: ProposalStatus.fromName(map['status'] as String?),
      decisionReason: map['decision_reason'] as String?,
      decidedAtUtc: map['decided_at_utc'] != null
          ? DateTime.tryParse(map['decided_at_utc'] as String)
          : null,
    );
  }
}
