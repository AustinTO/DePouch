import 'dart:math';

import '../models/coping_models.dart';
import '../models/habit_models.dart';
import '../models/plan_models.dart';
import '../models/pouch_event.dart';
import '../models/user_profile.dart';
import 'metrics_engine.dart';

/// Credible, non-commercial cessation support reference (S04.3).
class CessationSupportResource {
  const CessationSupportResource({
    required this.name,
    required this.description,
    required this.url,
  });

  final String name;
  final String description;
  final String url;
}

/// Summary of whether recent tracking evidence meets thresholds for
/// adaptive plan recommendations (S04.2, S04.5).
class EvidenceReadiness {
  const EvidenceReadiness({
    required this.confirmedDaysInWindow,
    required this.requiredConfirmedDays,
    required this.windowDays,
    required this.hasSufficientEvidence,
    required this.guidance,
  });

  final int confirmedDaysInWindow;
  final int requiredConfirmedDays;
  final int windowDays;
  final bool hasSufficientEvidence;
  final String guidance;
}

/// Deterministic, user-controlled adaptive reduction planning service (S04.1–S04.5).
///
/// Guardrails:
/// - Never mutates a user's plan automatically; proposals require explicit approval.
/// - Never prescribes nicotine strengths or raises daily exposure targets above baseline.
/// - Never claims clinical validation.
/// - Enforces explicit missing-data rules and minimum evidence thresholds.
class AdaptivePlannerService {
  static const int defaultRecentWindowDays = 7;
  static const int defaultMinConfirmedDays = 4;
  static const int maintenanceRequiredZeroDays = 7;

  static const List<CessationSupportResource> professionalSupportResources = [
    CessationSupportResource(
      name: 'Smokefree.gov (NCI / NIH)',
      description: 'Free, evidence-based quit guides, text programs, and withdrawal resources.',
      url: 'https://smokefree.gov',
    ),
    CessationSupportResource(
      name: 'CDC Quitline (1-800-QUIT-NOW)',
      description: 'Free confidential coaching from trained cessation specialists in the US.',
      url: 'https://www.cdc.gov/tobacco/campaign/tips/quit-smoking/index.html',
    ),
    CessationSupportResource(
      name: 'Healthcare Provider Consultation',
      description: 'Discuss personalized cessation options or medical questions with a licensed clinician.',
      url: 'https://www.cdc.gov/tobacco/about/how-to-quit.html',
    ),
  ];

  /// Evaluates whether recent confirmed tracking data meets the minimum
  /// evidence threshold before proposing material schedule changes.
  static EvidenceReadiness checkEvidenceReadiness({
    required List<DaySummary> summaries,
    DateTime? nowLocal,
    int windowDays = defaultRecentWindowDays,
    int minConfirmedDays = defaultMinConfirmedDays,
  }) {
    final recent = _recentWindowSummaries(
      summaries: summaries,
      nowLocal: nowLocal ?? DateTime.now(),
      windowDays: windowDays,
    );
    final confirmedCount = recent
        .where((s) => s.status.isConfirmedTracked)
        .length;
    final sufficient = confirmedCount >= minConfirmedDays;
    final guidance = sufficient
        ? '$confirmedCount of the last $windowDays days are confirmed tracked — enough recent evidence to evaluate plan adjustments.'
        : 'Only $confirmedCount of the last $windowDays days are confirmed tracked (at least $minConfirmedDays needed for adaptive proposals). You can still adjust your schedule manually anytime.';

    return EvidenceReadiness(
      confirmedDaysInWindow: confirmedCount,
      requiredConfirmedDays: minConfirmedDays,
      windowDays: windowDays,
      hasSufficientEvidence: sufficient,
      guidance: guidance,
    );
  }

  /// Generates deterministic, explainable [PlanProposal]s without mutating
  /// the current plan. Returns an empty list when recent confirmed evidence
  /// is below the minimum threshold.
  static List<PlanProposal> evaluateRecommendations({
    required UserProfile profile,
    required List<DaySummary> summaries,
    required List<CopingSession> copingSessions,
    required List<RoutineExperience> experiences,
    required List<SetbackReflection> setbacks,
    required List<PlanRevision> revisions,
    List<HabitContext> contexts = const [],
    DateTime? nowLocal,
  }) {
    final now = nowLocal ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayKey = PouchEvent.dateKeyFor(todayDate);
    final nowUtc = now.toUtc();

    final readiness = checkEvidenceReadiness(
      summaries: summaries,
      nowLocal: todayDate,
    );
    if (!readiness.hasSufficientEvidence) {
      return const [];
    }

    final proposals = <PlanProposal>[];

    // 1. Check transition to post-quit maintenance (>= 7 consecutive confirmed zero-use days).
    final consecutiveZeroDays = _consecutiveConfirmedZeroDays(summaries);
    if (consecutiveZeroDays >= maintenanceRequiredZeroDays &&
        profile.strategy != GoalStrategy.postQuitMaintenance &&
        profile.strategy != GoalStrategy.trackingOnly) {
      proposals.add(
        PlanProposal(
          id: 'proposal_${ProposalType.transitionMaintenance.name}_$todayKey',
          createdAtUtc: nowUtc,
          type: ProposalType.transitionMaintenance,
          title: 'Transition to Post-Quit Maintenance',
          explanation:
              'You have logged $consecutiveZeroDays consecutive confirmed nicotine-free days. '
              'Switching to Post-Quit Maintenance keeps your daily target at zero while focusing '
              'on protecting your routines and handling occasional urges.',
          evidenceSummary:
              '$consecutiveZeroDays consecutive confirmed zero-use days with no other nicotine reported.',
          payload: {
            'strategy': GoalStrategy.postQuitMaintenance.name,
            'consecutiveZeroDays': consecutiveZeroDays,
          },
        ),
      );
    }

    final recentSummaries = _recentWindowSummaries(
      summaries: summaries,
      nowLocal: todayDate,
      windowDays: defaultRecentWindowDays,
    );
    final confirmedRecent = recentSummaries
        .where((s) => s.status.isConfirmedTracked)
        .toList();
    final overTargetDays = confirmedRecent
        .where((s) => s.isOverTarget)
        .toList();

    final recentStartKey = PouchEvent.dateKeyFor(
      MetricsEngine.addCalendarDays(todayDate, -13),
    );
    final recentCoping = copingSessions
        .where((s) => s.localDateKey.compareTo(recentStartKey) >= 0)
        .toList();
    final recentExperiences = experiences
        .where((e) => e.localDateKey.compareTo(recentStartKey) >= 0)
        .toList();
    final recentSetbacks = setbacks
        .where((s) => s.localDateKey.compareTo(recentStartKey) >= 0)
        .toList();

    final isReductionStrategy =
        profile.strategy == GoalStrategy.gradualReduction ||
        profile.strategy == GoalStrategy.strengthReduction ||
        profile.strategy == GoalStrategy.targetDateQuit;

    final currentTarget = _resolveCurrentTarget(
      profile: profile,
      revisions: revisions,
      todayDate: todayDate,
      summaries: summaries,
    );

    // 2. Extend goal date when repeated over-target days suggest pace is too fast.
    final bool repeatedOverTarget =
        overTargetDays.length >= 3 ||
        (overTargetDays.length >= 2 &&
            overTargetDays.length * 2 >= confirmedRecent.length);

    if (isReductionStrategy && repeatedOverTarget) {
      final softerPace = _softerPace(profile.pace);
      final addWeeks = 2;
      final newTaperWeeks = profile.taperWeeks + addWeeks;
      final avgOverBy =
          overTargetDays.fold<double>(
            0.0,
            (sum, d) => sum + max(0, d.pouchCount - (d.targetPouches ?? 0)),
          ) /
          overTargetDays.length;

      proposals.add(
        PlanProposal(
          id: 'proposal_${ProposalType.extendGoalDate.name}_$todayKey',
          createdAtUtc: nowUtc,
          type: ProposalType.extendGoalDate,
          title: 'Extend Target Date by $addWeeks Weeks',
          explanation:
              'You went over your daily target on ${overTargetDays.length} of your last '
              '${confirmedRecent.length} confirmed days (by an average of ${avgOverBy.toStringAsFixed(1)} pouches). '
              'Extending your schedule gives you more breathing room without raising your target above baseline.',
          evidenceSummary:
              '${overTargetDays.length}/${confirmedRecent.length} recent confirmed days exceeded target.',
          payload: {
            'addWeeks': addWeeks,
            'newTaperWeeks': newTaperWeeks,
            'suggestedPace': softerPace.name,
            'currentTargetPouches': currentTarget,
            'overTargetDays': overTargetDays.length,
            'confirmedDays': confirmedRecent.length,
          },
        ),
      );
    }

    // 3. Maintain current target longer when adherence is strained or cravings/difficulty are high.
    final intensities = recentCoping
        .where((s) => s.intensityBefore != null)
        .map((s) => s.intensityBefore!)
        .toList();
    final avgCravingIntensity = intensities.isEmpty
        ? null
        : intensities.reduce((a, b) => a + b) / intensities.length;

    final difficulties = recentExperiences
        .where((e) => e.difficulty != null)
        .map((e) => e.difficulty!)
        .toList();
    final avgDifficulty = difficulties.isEmpty
        ? null
        : difficulties.reduce((a, b) => a + b) / difficulties.length;

    final highCravingStrain =
        avgCravingIntensity != null &&
        avgCravingIntensity >= 7.0 &&
        intensities.length >= 2;
    final highDifficultyStrain =
        avgDifficulty != null &&
        avgDifficulty >= 4.0 &&
        difficulties.length >= 2;
    final mildAdherenceStrain = overTargetDays.isNotEmpty;

    if (isReductionStrategy &&
        (mildAdherenceStrain || highCravingStrain || highDifficultyStrain) &&
        consecutiveZeroDays < maintenanceRequiredZeroDays) {
      final holdTarget = (currentTarget ?? profile.baselinePouchesPerDay).clamp(
        0,
        profile.baselinePouchesPerDay,
      );
      final reasons = <String>[];
      if (mildAdherenceStrain) {
        reasons.add(
          '${overTargetDays.length} over-target day${overTargetDays.length == 1 ? '' : 's'} in the past week',
        );
      }
      if (highCravingStrain) {
        reasons.add(
          'elevated craving intensity (avg ${avgCravingIntensity.toStringAsFixed(1)}/10)',
        );
      }
      if (highDifficultyStrain) {
        reasons.add(
          'high routine difficulty (avg ${avgDifficulty.toStringAsFixed(1)}/5)',
        );
      }

      proposals.add(
        PlanProposal(
          id: 'proposal_${ProposalType.maintainTarget.name}_$todayKey',
          createdAtUtc: nowUtc,
          type: ProposalType.maintainTarget,
          title: 'Hold Current Target ($holdTarget/day) for 7 Days',
          explanation:
              'Recent logs show ${reasons.join(' and ')}. Holding your daily target at $holdTarget '
              'for 7 days lets your routines stabilize before the next step down. '
              'Your target will never be raised above your baseline.',
          evidenceSummary:
              'Confirmed days: ${confirmedRecent.length}; ${reasons.join('; ')}.',
          payload: {
            'holdDays': 7,
            'holdTargetPouches': holdTarget,
            if (avgCravingIntensity != null)
              'avgCravingIntensity': double.parse(
                avgCravingIntensity.toStringAsFixed(2),
              ),
            if (avgDifficulty != null)
              'avgDifficulty': double.parse(avgDifficulty.toStringAsFixed(2)),
          },
        ),
      );
    }

    // 4. Review strategy when setbacks indicate low manageability (<= 2) or repeated over-target.
    final lowManageabilitySetbacks = recentSetbacks
        .where((s) => s.planManageable != null && s.planManageable! <= 2)
        .toList();
    final severeOverTarget = overTargetDays.length >= 4;

    if (lowManageabilitySetbacks.isNotEmpty ||
        (severeOverTarget && recentSetbacks.isNotEmpty)) {
      final suggestedStrategy = _suggestAlternativeStrategy(profile.strategy);
      final suggestedPace = PlanPace.gentle;
      final basisParts = <String>[];
      if (lowManageabilitySetbacks.isNotEmpty) {
        basisParts.add(
          '${lowManageabilitySetbacks.length} recent setback reflection${lowManageabilitySetbacks.length == 1 ? '' : 's'} rated plan manageability at 2/5 or lower',
        );
      }
      if (severeOverTarget) {
        basisParts.add(
          '${overTargetDays.length} of ${confirmedRecent.length} recent confirmed days were over target',
        );
      }

      proposals.add(
        PlanProposal(
          id: 'proposal_${ProposalType.reviewStrategy.name}_$todayKey',
          createdAtUtc: nowUtc,
          type: ProposalType.reviewStrategy,
          title: 'Review Your Reduction Strategy',
          explanation:
              'Your recent check-ins suggest the current plan feels tough to sustain (${basisParts.join('; ')}). '
              'Consider shifting to ${suggestedStrategy.label} at a gentle pace while keeping all of your history intact. '
              'If you want extra support, free resources like Smokefree.gov or a healthcare provider can also help.',
          evidenceSummary: basisParts.join('; '),
          payload: {
            'suggestedStrategy': suggestedStrategy.name,
            'suggestedPace': suggestedPace.name,
            'lowManageabilitySetbacks': lowManageabilitySetbacks.length,
            'overTargetDays': overTargetDays.length,
            'includesSupportResourceNote': true,
          },
        ),
      );
    }

    // 5. Practice an easier routine when a high-difficulty routine has repeated slips.
    final strugglingContext = _findStrugglingHighDifficultyContext(
      recentExperiences,
    );
    if (strugglingContext != null) {
      final matchedName = contexts
          .where((c) => c.id == strugglingContext.habitContextId)
          .map((c) => c.name)
          .firstOrNull;
      final displayName =
          matchedName ??
          strugglingContext.habitContextId
              .replaceFirst('routine_', '')
              .replaceAll('_', ' ');
      proposals.add(
        PlanProposal(
          id: 'proposal_${ProposalType.practiceEasierRoutine.name}_$todayKey',
          createdAtUtc: nowUtc,
          type: ProposalType.practiceEasierRoutine,
          title: 'Practice an Easier Routine First',
          explanation:
              '$displayName has had ${strugglingContext.slipCount} recent slips '
              '(average difficulty ${strugglingContext.avgDifficulty.toStringAsFixed(1)}/5). '
              'Building nicotine-free wins in a lower-difficulty situation first can strengthen confidence '
              'before returning to your toughest trigger.',
          evidenceSummary:
              '$displayName: ${strugglingContext.slipCount} slips, '
              'avg difficulty ${strugglingContext.avgDifficulty.toStringAsFixed(1)}/5 in the last 14 days.',
          payload: {
            'strugglingHabitContextId': strugglingContext.habitContextId,
            'slipCount': strugglingContext.slipCount,
            'avgDifficulty': double.parse(
              strugglingContext.avgDifficulty.toStringAsFixed(2),
            ),
          },
        ),
      );
    }

    return proposals;
  }

  /// Applies an explicitly accepted [PlanProposal] starting from [nowLocal]'s
  /// calendar date. Historical targets before today are NEVER modified or emitted.
  ///
  /// Returns `(updatedProfile, newRevision, futureDailyTargets)`.
  static (UserProfile, PlanRevision, List<DailyTarget>) applyAcceptedProposal(
    PlanProposal proposal,
    UserProfile profile,
    List<PlanRevision> revisions,
    DateTime nowLocal, {
    int horizonDays = 90,
  }) {
    final todayDate = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final todayKey = PouchEvent.dateKeyFor(todayDate);
    final nowUtc = nowLocal.toUtc();
    final activeRev = MetricsEngine.revisionForDate(revisions, todayKey);
    final revisionId =
        'rev_${proposal.type.name}_${todayKey}_${revisions.length + 1}';

    var updatedStrategy = profile.strategy;
    var updatedPace = profile.pace;
    var updatedTaperWeeks = profile.taperWeeks;
    var updatedTargetDateKey = profile.targetDateKey;
    var clearTargetDate = false;

    final currentTarget = _resolveCurrentTarget(
      profile: profile,
      revisions: revisions,
      todayDate: todayDate,
      summaries: const [],
    );

    switch (proposal.type) {
      case ProposalType.transitionMaintenance:
        updatedStrategy = GoalStrategy.postQuitMaintenance;
        updatedTargetDateKey = todayKey;
      case ProposalType.extendGoalDate:
        final addWeeks = (proposal.payload['addWeeks'] as num?)?.toInt() ?? 2;
        updatedTaperWeeks = max(1, profile.taperWeeks + max(1, addWeeks));
        final paceName = proposal.payload['suggestedPace'] as String?;
        if (paceName != null) {
          updatedPace = PlanPace.fromName(paceName);
        }
        final baseTargetDate = profile.targetDateKey != null
            ? PouchEvent.parseDateKey(profile.targetDateKey!)
            : MetricsEngine.addCalendarDays(
                profile.startDate,
                profile.taperWeeks * 7,
              );
        final shiftedDate = MetricsEngine.addCalendarDays(
          baseTargetDate,
          addWeeks * 7,
        );
        updatedTargetDateKey = PouchEvent.dateKeyFor(shiftedDate);
      case ProposalType.maintainTarget:
        // Extend taper by 1 week to accommodate the 7-day hold.
        final holdDays = (proposal.payload['holdDays'] as num?)?.toInt() ?? 7;
        final extraWeeks = (holdDays / 7).ceil();
        updatedTaperWeeks = max(1, profile.taperWeeks + extraWeeks);
        if (profile.targetDateKey != null) {
          final shifted = MetricsEngine.addCalendarDays(
            PouchEvent.parseDateKey(profile.targetDateKey!),
            holdDays,
          );
          updatedTargetDateKey = PouchEvent.dateKeyFor(shifted);
        }
      case ProposalType.reviewStrategy:
        final strategyName = proposal.payload['suggestedStrategy'] as String?;
        if (strategyName != null) {
          updatedStrategy = GoalStrategy.fromName(strategyName);
        } else {
          updatedStrategy = _suggestAlternativeStrategy(profile.strategy);
        }
        final paceName = proposal.payload['suggestedPace'] as String?;
        updatedPace = paceName != null
            ? PlanPace.fromName(paceName)
            : PlanPace.gentle;
        if (updatedStrategy == GoalStrategy.trackingOnly) {
          clearTargetDate = true;
        } else {
          updatedTaperWeeks = max(profile.taperWeeks, 6);
        }
      case ProposalType.practiceEasierRoutine:
        // Keeps schedule parameters unchanged while logging the behavioral focus.
        break;
    }

    final updatedProfile = profile.copyWith(
      strategy: updatedStrategy,
      pace: updatedPace,
      taperWeeks: updatedTaperWeeks,
      targetDateKey: clearTargetDate ? null : updatedTargetDateKey,
      clearTargetDate: clearTargetDate,
      updatedAtUtc: nowUtc,
    );

    final newRevision = PlanRevision(
      id: revisionId,
      effectiveDateKey: todayKey,
      strategy: updatedStrategy,
      baselinePouchesPerDay: profile.baselinePouchesPerDay,
      baselineMgPerPouch: profile.baselineMgPerPouch,
      targetDateKey: updatedProfile.targetDateKey,
      taperWeeks: updatedTaperWeeks,
      pace: updatedPace,
      minIntervalMinutes: activeRev?.minIntervalMinutes,
      strengthStepDownEnabled: activeRev?.strengthStepDownEnabled ?? false,
      rationale: '${proposal.title}: ${proposal.explanation}',
      source: 'adaptive_accepted',
      createdAtUtc: nowUtc,
    );

    final futureTargets = _generateFutureTargets(
      proposal: proposal,
      revision: newRevision,
      profileBaseline: profile.baselinePouchesPerDay,
      currentTargetBeforeChange: currentTarget,
      todayDate: todayDate,
      horizonDays: horizonDays,
      nowUtc: nowUtc,
    );

    return (updatedProfile, newRevision, futureTargets);
  }

  static List<DailyTarget> _generateFutureTargets({
    required PlanProposal proposal,
    required PlanRevision revision,
    required int profileBaseline,
    required int? currentTargetBeforeChange,
    required DateTime todayDate,
    required int horizonDays,
    required DateTime nowUtc,
  }) {
    if (revision.strategy == GoalStrategy.trackingOnly) {
      return const [];
    }

    final safeBaseline = max(0, profileBaseline);

    // Special handling for maintainTarget: hold the cap for holdDays, then step down.
    if (proposal.type == ProposalType.maintainTarget) {
      final holdDays = ((proposal.payload['holdDays'] as num?)?.toInt() ?? 7)
          .clamp(1, 21);
      final rawHold =
          (proposal.payload['holdTargetPouches'] as num?)?.toInt() ??
          currentTargetBeforeChange ??
          safeBaseline;
      final holdTarget = rawHold.clamp(0, safeBaseline);

      final results = <DailyTarget>[];
      var previousTarget = holdTarget;

      for (var i = 0; i < horizonDays; i++) {
        final date = MetricsEngine.addCalendarDays(todayDate, i);
        int target;
        if (i < holdDays) {
          target = holdTarget;
        } else {
          final stepDay = i - holdDays;
          final raw =
              MetricsEngine.deterministicTargetForDay(
                strategy: revision.strategy,
                baselinePouchesPerDay: holdTarget,
                taperWeeks: max(1, revision.taperWeeks - 1),
                pace: revision.pace,
                dayIndex: stepDay,
              ) ??
              holdTarget;
          target = min(previousTarget, raw).clamp(0, safeBaseline);
        }
        previousTarget = target;

        results.add(
          DailyTarget(
            dateKey: PouchEvent.dateKeyFor(date),
            planRevisionId: revision.id,
            targetPouches: target,
            targetMg: revision.baselineMgPerPouch > 0
                ? target * revision.baselineMgPerPouch
                : null,
            minIntervalMinutes: revision.minIntervalMinutes,
            isManualOverride: false,
            updatedAtUtc: nowUtc,
          ),
        );
      }
      return results;
    }

    // For extendGoalDate or other revisions, generate monotonic schedule from today,
    // never exceeding profileBaseline or jumping above currentTargetBeforeChange.
    final capStart =
        currentTargetBeforeChange != null &&
            proposal.type == ProposalType.extendGoalDate
        ? min(safeBaseline, currentTargetBeforeChange)
        : safeBaseline;

    final effectiveRevision = PlanRevision(
      id: revision.id,
      effectiveDateKey: revision.effectiveDateKey,
      strategy: revision.strategy,
      baselinePouchesPerDay: capStart,
      baselineMgPerPouch: revision.baselineMgPerPouch,
      targetDateKey: revision.targetDateKey,
      taperWeeks: revision.taperWeeks,
      pace: revision.pace,
      minIntervalMinutes: revision.minIntervalMinutes,
      strengthStepDownEnabled: revision.strengthStepDownEnabled,
      rationale: revision.rationale,
      source: revision.source,
      createdAtUtc: revision.createdAtUtc,
    );

    final generated = MetricsEngine.generateSchedule(
      revision: effectiveRevision,
      startDate: todayDate,
      horizonDays: horizonDays,
      nowUtc: nowUtc,
    );

    // Extra defensive guarantee: never exceed profileBaseline.
    return generated
        .map(
          (t) => t.targetPouches <= safeBaseline
              ? t
              : DailyTarget(
                  dateKey: t.dateKey,
                  planRevisionId: t.planRevisionId,
                  targetPouches: safeBaseline,
                  targetMg: revision.baselineMgPerPouch > 0
                      ? safeBaseline * revision.baselineMgPerPouch
                      : null,
                  minIntervalMinutes: t.minIntervalMinutes,
                  isManualOverride: t.isManualOverride,
                  updatedAtUtc: t.updatedAtUtc,
                ),
        )
        .toList();
  }

  static List<DaySummary> _recentWindowSummaries({
    required List<DaySummary> summaries,
    required DateTime nowLocal,
    required int windowDays,
  }) {
    final todayDate = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final windowStart = MetricsEngine.addCalendarDays(
      todayDate,
      -(windowDays - 1),
    );
    final startKey = PouchEvent.dateKeyFor(windowStart);
    final endKey = PouchEvent.dateKeyFor(todayDate);

    return summaries
        .where(
          (s) =>
              s.dateKey.compareTo(startKey) >= 0 &&
              s.dateKey.compareTo(endKey) <= 0,
        )
        .toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
  }

  static int _consecutiveConfirmedZeroDays(List<DaySummary> summaries) {
    if (summaries.isEmpty) return 0;
    final sorted = List<DaySummary>.from(summaries)
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    var cursor = sorted.length - 1;
    if (cursor >= 0 &&
        sorted[cursor].isTodayOrFuture &&
        !sorted[cursor].status.isConfirmedTracked) {
      cursor--;
    }

    var streak = 0;
    for (var i = cursor; i >= 0; i--) {
      if (sorted[i].isConfirmedZero) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  static int? _resolveCurrentTarget({
    required UserProfile profile,
    required List<PlanRevision> revisions,
    required DateTime todayDate,
    required List<DaySummary> summaries,
  }) {
    final todayKey = PouchEvent.dateKeyFor(todayDate);
    for (final s in summaries.reversed) {
      if (s.dateKey == todayKey && s.targetPouches != null) {
        return s.targetPouches;
      }
    }
    final activeRev = MetricsEngine.revisionForDate(revisions, todayKey);
    final revStart = activeRev != null
        ? PouchEvent.parseDateKey(activeRev.effectiveDateKey)
        : DateTime(
            profile.startDate.year,
            profile.startDate.month,
            profile.startDate.day,
          );
    final dayIdx = max(
      0,
      MetricsEngine.calendarDaysBetween(revStart, todayDate),
    );
    return MetricsEngine.deterministicTargetForDay(
      strategy: activeRev?.strategy ?? profile.strategy,
      baselinePouchesPerDay:
          activeRev?.baselinePouchesPerDay ?? profile.baselinePouchesPerDay,
      taperWeeks: activeRev?.taperWeeks ?? profile.taperWeeks,
      pace: activeRev?.pace ?? profile.pace,
      dayIndex: dayIdx,
    );
  }

  static PlanPace _softerPace(PlanPace pace) => switch (pace) {
    PlanPace.ambitious => PlanPace.steady,
    PlanPace.steady => PlanPace.gentle,
    PlanPace.gentle => PlanPace.gentle,
  };

  static GoalStrategy _suggestAlternativeStrategy(GoalStrategy current) =>
      switch (current) {
        GoalStrategy.immediateCessation => GoalStrategy.gradualReduction,
        GoalStrategy.targetDateQuit => GoalStrategy.gradualReduction,
        GoalStrategy.strengthReduction => GoalStrategy.gradualReduction,
        GoalStrategy.gradualReduction => GoalStrategy.gradualReduction,
        GoalStrategy.postQuitMaintenance => GoalStrategy.gradualReduction,
        GoalStrategy.trackingOnly => GoalStrategy.trackingOnly,
      };

  static _StrugglingContext? _findStrugglingHighDifficultyContext(
    List<RoutineExperience> recentExperiences,
  ) {
    final byContext = <String, List<RoutineExperience>>{};
    for (final exp in recentExperiences) {
      byContext.putIfAbsent(exp.habitContextId, () => []).add(exp);
    }

    _StrugglingContext? worst;
    final sortedIds = byContext.keys.toList()..sort();
    for (final id in sortedIds) {
      final list = byContext[id]!;
      final slips = list
          .where((e) => e.nicotineOutcome == NicotineOutcome.used)
          .length;
      if (slips < 2) continue;

      final diffs = list
          .where((e) => e.difficulty != null)
          .map((e) => e.difficulty!)
          .toList();
      if (diffs.isEmpty) continue;
      final avgDiff = diffs.reduce((a, b) => a + b) / diffs.length;
      if (avgDiff < 4.0) continue;

      final candidate = _StrugglingContext(
        habitContextId: id,
        slipCount: slips,
        avgDifficulty: avgDiff,
      );
      if (worst == null ||
          candidate.slipCount > worst.slipCount ||
          (candidate.slipCount == worst.slipCount &&
              candidate.avgDifficulty > worst.avgDifficulty)) {
        worst = candidate;
      }
    }
    return worst;
  }
}

class _StrugglingContext {
  const _StrugglingContext({
    required this.habitContextId,
    required this.slipCount,
    required this.avgDifficulty,
  });

  final String habitContextId;
  final int slipCount;
  final double avgDifficulty;
}
