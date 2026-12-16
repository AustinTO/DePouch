import 'package:flutter/foundation.dart';

import '../data/depouch_repository.dart';
import '../models/coping_models.dart';
import '../models/daily_record.dart';
import '../models/habit_models.dart';
import '../models/plan_models.dart';
import '../models/pouch_event.dart';
import '../models/product_profile.dart';
import '../models/user_profile.dart';
import '../services/adaptive_planner_service.dart';
import '../services/craving_intelligence_service.dart';
import '../services/entitlement_service.dart';
import '../services/habit_atlas_service.dart';
import '../services/metrics_engine.dart';
import '../services/notification_service.dart';
import '../services/watch_sync_service.dart';

/// Central local-first application controller coordinating persistence,
/// verified entitlements, reminders, and S01–S06 domain engines.
class AppController extends ChangeNotifier {
  AppController({
    required this.repository,
    required this.entitlements,
    required this.notifications,
    DateTime Function()? clockLocal,
  }) : _clockLocal = clockLocal ?? DateTime.now;

  final DePouchRepository repository;
  final EntitlementService entitlements;
  final NotificationService notifications;
  final DateTime Function() _clockLocal;

  bool _loading = true;
  bool get loading => _loading;
  bool _startupFailed = false;
  bool get startupFailed => _startupFailed;

  UserProfile? _profile;
  UserProfile? get profile => _profile;

  List<ProductProfile> _products = const [];
  List<ProductProfile> get products => _products;

  List<PouchEvent> _events = const [];
  List<PouchEvent> get events => _events;

  Map<String, DailyRecord> _dailyRecords = const {};
  Map<String, DailyRecord> get dailyRecords => _dailyRecords;

  List<PlanRevision> _planRevisions = const [];
  List<PlanRevision> get planRevisions => _planRevisions;

  Map<String, DailyTarget> _dailyTargets = const {};
  Map<String, DailyTarget> get dailyTargets => _dailyTargets;

  List<PlanProposal> _proposals = const [];
  List<PlanProposal> get proposals => _proposals;

  List<HabitContext> _habitContexts = const [];
  List<HabitContext> get habitContexts => _habitContexts;

  List<RoutineExperience> _routineExperiences = const [];
  List<RoutineExperience> get routineExperiences => _routineExperiences;

  List<RehearsalItem> _rehearsals = const [];
  List<RehearsalItem> get rehearsals => _rehearsals;

  List<CopingSession> _copingSessions = const [];
  List<CopingSession> get copingSessions => _copingSessions;

  List<SetbackReflection> _setbacks = const [];
  List<SetbackReflection> get setbacks => _setbacks;

  final List<PouchEvent> _undoStack = [];
  PouchEvent? get lastLoggedEvent =>
      _undoStack.isNotEmpty ? _undoStack.last : null;

  String? _lastKnownDateKey;

  DateTime get nowLocal => _clockLocal();
  String get todayKey => PouchEvent.dateKeyFor(nowLocal);

  /// Refreshes derived day state if the local calendar date rolled over while
  /// the app was backgrounded.
  void onAppResumed() {
    final currentKey = todayKey;
    if (_lastKnownDateKey != null && _lastKnownDateKey != currentKey) {
      _lastKnownDateKey = currentKey;
      notifyListeners();
    }
  }

  ProductProfile? get defaultProduct {
    if (_products.isEmpty) return null;
    final id = _profile?.defaultProductId;
    if (id != null) {
      final match = _products.where((p) => p.id == id);
      if (match.isNotEmpty) return match.first;
    }
    final flagged = _products.where((p) => p.isDefault);
    return flagged.isNotEmpty ? flagged.first : _products.first;
  }

  List<DaySummary> get daySummaries {
    final p = _profile;
    if (p == null) return const [];
    return MetricsEngine.buildDaySummaries(
      profile: p,
      events: _events,
      dailyRecords: _dailyRecords,
      revisions: _planRevisions,
      persistedTargets: _dailyTargets,
      nowLocal: nowLocal,
    );
  }

  ProgressSnapshot? get progressSnapshot {
    final p = _profile;
    if (p == null) return null;
    return MetricsEngine.computeSnapshot(
      profile: p,
      events: _events,
      dailyRecords: _dailyRecords,
      revisions: _planRevisions,
      persistedTargets: _dailyTargets,
      nowLocal: nowLocal,
    );
  }

  EvidenceReadiness get evidenceReadiness {
    return AdaptivePlannerService.checkEvidenceReadiness(
      summaries: daySummaries,
      nowLocal: nowLocal,
    );
  }

  List<PlanProposal> get activeProposals {
    final persistedPending = _proposals
        .where((p) => p.status == ProposalStatus.pending)
        .toList();
    if (persistedPending.isNotEmpty) return persistedPending;
    final p = _profile;
    if (p == null) return const [];

    final nowUtc = nowLocal.toUtc();
    final decidedIds = <String>{};
    final recentlyDecidedTypes = <ProposalType>{};
    for (final existing in _proposals) {
      if (existing.status == ProposalStatus.accepted ||
          existing.status == ProposalStatus.rejected) {
        decidedIds.add(existing.id);
        final decidedAt = existing.decidedAtUtc ?? existing.createdAtUtc;
        if (nowUtc.difference(decidedAt) < const Duration(days: 7)) {
          recentlyDecidedTypes.add(existing.type);
        }
      }
    }

    final generated = AdaptivePlannerService.evaluateRecommendations(
      profile: p,
      summaries: daySummaries,
      copingSessions: _copingSessions,
      experiences: _routineExperiences,
      setbacks: _setbacks,
      revisions: _planRevisions,
      contexts: _habitContexts,
      nowLocal: nowLocal,
    );
    return generated
        .where(
          (g) =>
              !decidedIds.contains(g.id) &&
              !recentlyDecidedTypes.contains(g.type),
        )
        .toList();
  }

  Map<String, HabitEvidenceSummary> get habitEvidenceByContext {
    return {
      for (final ctx in _habitContexts)
        ctx.id: HabitAtlasService.evaluateProgression(ctx, _routineExperiences),
    };
  }

  RehearsalItem? get currentRehearsal {
    final activeToday = _rehearsals.where(
      (r) =>
          r.scheduledDateKey == todayKey &&
          (r.status == RehearsalStatus.accepted ||
              r.status == RehearsalStatus.suggested),
    );
    if (activeToday.isNotEmpty) return activeToday.first;
    return HabitAtlasService.suggestNextRehearsal(
      contexts: _habitContexts,
      experiences: _routineExperiences,
      history: _rehearsals,
      todayKey: todayKey,
      nowUtc: nowLocal.toUtc(),
    );
  }

  List<CopingPlaybookEntry> get copingPlaybook =>
      CravingIntelligenceService.buildPlaybook(_copingSessions);

  CravingRadarReport get cravingRadar =>
      CravingIntelligenceService.buildCravingRadar(
        events: _events,
        sessions: _copingSessions,
        contexts: _habitContexts,
      );

  // ---------------------------------------------------------------------------
  // Bootstrap & Reload
  // ---------------------------------------------------------------------------

  Future<void> initialize() async {
    _loading = true;
    _startupFailed = false;
    notifyListeners();

    WatchSyncService.instance.attach(
      onLogPouch: ({triggerContextId, triggerLabel, occurredAtLocal}) async {
        await logQuickPouch(
          triggerContextId: triggerContextId,
          triggerLabel: triggerLabel,
          occurredAtLocal: occurredAtLocal,
        );
      },
      onUndoLastPouch: undoLastPouch,
      onRequestSync: syncWatchState,
    );

    try {
      await repository.migrateLegacySharedPreferencesIfNeeded();
    } catch (_) {
      // Non-fatal: continue loading local SQLite state.
    }
    try {
      await reloadAll();
    } catch (_) {
      // An unreadable profile must never be treated as a new installation.
      _startupFailed = true;
      return;
    } finally {
      // Unblock UI immediately after local SQLite hydration so offline/VPN
      // network stalls in billing or notifications never trap cold launch.
      _loading = false;
      notifyListeners();
    }

    await Future.wait<void>([
      entitlements
          .initialize()
          .timeout(const Duration(seconds: 8), onTimeout: () {})
          .catchError((_) {}),
      notifications
          .initialize()
          .timeout(const Duration(seconds: 4), onTimeout: () {})
          .catchError((_) {}),
    ]);
  }

  Future<void> reloadAll() async {
    _profile = await repository.loadUserProfile();
    _products = await repository.loadProducts();
    _events = await repository.loadAllPouchEvents();
    _dailyRecords = await repository.loadDailyRecords();
    _planRevisions = await repository.loadPlanRevisions();
    _dailyTargets = await repository.loadDailyTargets();
    _proposals = await repository.loadPlanProposals();
    _habitContexts = await repository.loadHabitContexts();
    _routineExperiences = await repository.loadRoutineExperiences();
    _rehearsals = await repository.loadRehearsals();
    _copingSessions = await repository.loadCopingSessions();
    _setbacks = await repository.loadSetbackReflections();

    if (_profile != null && _habitContexts.isEmpty) {
      final seeded = HabitAtlasService.seedDefaultRoutines(
        nowUtc: nowLocal.toUtc(),
      );
      await repository.saveHabitContextsBatch(seeded);
      _habitContexts = await repository.loadHabitContexts();
    }
    _lastKnownDateKey = todayKey;
    notifyListeners();
    syncWatchState();
  }

  /// Pushes the latest daily snapshot and quick cues to the companion Watch.
  Future<void> syncWatchState() async {
    final p = _profile;
    if (p == null) return;
    final snap = progressSnapshot;
    if (snap == null) return;
    final prod = defaultProduct;
    final cues = _habitContexts
        .take(6)
        .map((c) => <String, dynamic>{'id': c.id, 'name': c.name})
        .toList();
    final lastPouchUtc = snap.timeSinceLastReportedPouch != null
        ? nowLocal.toUtc().subtract(snap.timeSinceLastReportedPouch!)
        : null;
    await WatchSyncService.instance.syncState(<String, dynamic>{
      'todayPouches': snap.todayPouches,
      'todayTarget': snap.todayTargetPouches,
      'todayMg': snap.todayLabeledMg,
      'defaultProductName': prod?.name ?? 'Pouch',
      'defaultMg': prod?.mgPerPouch ?? p.baselineMgPerPouch,
      'canUndo': lastLoggedEvent != null,
      'lastPouchIso': lastPouchUtc?.toIso8601String(),
      'strategyLabel': p.strategy.label,
      'zeroStreakDays': snap.confirmedNicotineFreeStreakDays,
      'cues': cues,
      'updatedAtMs': nowLocal.toUtc().millisecondsSinceEpoch,
    });
  }

  // ---------------------------------------------------------------------------
  // Onboarding
  // ---------------------------------------------------------------------------

  Future<void> completeOnboarding({
    required UserProfile profile,
    required String defaultProductName,
    required List<String> selectedRoutineIds,
  }) async {
    final nowUtc = nowLocal.toUtc();
    final productId = repository.generateId('prod', now: nowUtc);
    final product = ProductProfile(
      id: productId,
      name: defaultProductName,
      mgPerPouch: profile.baselineMgPerPouch,
      pouchesPerCan: profile.baselinePouchesPerCan,
      canPrice: profile.baselineCanPrice,
      currencyCode: profile.currencyCode,
      isDefault: true,
      createdAtUtc: nowUtc,
      updatedAtUtc: nowUtc,
    );

    final updatedProfile = profile.copyWith(defaultProductId: productId);
    await repository.saveProduct(product);
    await repository.saveUserProfile(updatedProfile);

    final revId = repository.generateId('rev', now: nowUtc);
    final revision = PlanRevision(
      id: revId,
      effectiveDateKey: PouchEvent.dateKeyFor(updatedProfile.startDate),
      strategy: updatedProfile.strategy,
      baselinePouchesPerDay: updatedProfile.baselinePouchesPerDay,
      baselineMgPerPouch: updatedProfile.baselineMgPerPouch,
      targetDateKey: updatedProfile.targetDateKey,
      taperWeeks: updatedProfile.taperWeeks,
      pace: updatedProfile.pace,
      rationale: 'Initial plan created during onboarding',
      source: 'onboarding',
      createdAtUtc: nowUtc,
    );
    final targets = MetricsEngine.generateSchedule(
      revision: revision,
      startDate: updatedProfile.startDate,
      nowUtc: nowUtc,
    );
    await repository.savePlanRevision(revision, futureTargets: targets);

    // Seed Habit Atlas routines with user's selected routines prioritized.
    final seeded = HabitAtlasService.seedDefaultRoutines(nowUtc: nowUtc)
        .map((c) {
          final isSelected = selectedRoutineIds.contains(c.id);
          return c.copyWith(
            importance: isSelected ? 5 : c.importance,
            progressionState: isSelected
                ? HabitProgressionState.identified
                : HabitProgressionState.discovering,
          );
        })
        .toList();
    await repository.saveHabitContextsBatch(seeded);

    if (updatedProfile.notificationsEnabled) {
      await notifications.requestPermission();
      await notifications.syncReminders(
        profile: updatedProfile,
        contexts: seeded,
        includeAnticipatoryProReminders: entitlements.canAccess(
          ProFeature.intelligentReminders,
        ),
      );
    }

    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Pouch Logging, Undo, Edit, Delete (S01.2, S01.4, S02.2, S02.3)
  // ---------------------------------------------------------------------------

  Future<PouchEvent?> logQuickPouch({
    ProductProfile? productOverride,
    double? mgOverride,
    int quantity = 1,
    String? triggerContextId,
    String? triggerLabel,
    DateTime? occurredAtLocal,
    String? notes,
  }) async {
    final p = _profile;
    if (p == null) return null;

    final product = productOverride ?? defaultProduct;
    final localDt = occurredAtLocal ?? nowLocal;
    final utcDt = localDt.toUtc();
    final safeQty = quantity.clamp(1, 20);
    final mg = mgOverride ?? product?.mgPerPouch ?? p.baselineMgPerPouch;
    final canPrice = product?.canPrice ?? p.baselineCanPrice;
    final perCan = product?.pouchesPerCan ?? p.baselinePouchesPerCan;
    final cost = perCan > 0 ? (canPrice / perCan) * safeQty : 0.0;
    final dateKey = PouchEvent.dateKeyFor(localDt);

    final event = PouchEvent(
      id: repository.generateId('ev', now: utcDt),
      occurredAtUtc: utcDt,
      localDateKey: dateKey,
      localHour: localDt.hour,
      localWeekday: localDt.weekday,
      tzOffsetMinutes: localDt.timeZoneOffset.inMinutes,
      mgPerPouch: mg,
      quantity: safeQty,
      productId: product?.id,
      productNameSnapshot:
          product?.name ??
          '${mg.toStringAsFixed(mg == mg.roundToDouble() ? 0 : 1)} mg Pouch',
      canPriceSnapshot: canPrice,
      pouchesPerCanSnapshot: perCan,
      estimatedCost: cost,
      currencyCode: product?.currencyCode ?? p.currencyCode,
      triggerContextId: triggerContextId,
      triggerLabel: triggerLabel,
      notes: notes,
      createdAtUtc: utcDt,
      updatedAtUtc: utcDt,
    );

    await repository.logPouchEvent(event);

    // If that day was previously confirmed zero-use, downgrade to partial so
    // the logged pouch and day status stay consistent.
    final existingDay = _dailyRecords[dateKey];
    if (existingDay != null &&
        existingDay.status == DayTrackingStatus.confirmedZero) {
      await repository.saveDailyRecord(
        existingDay.copyWith(
          status: DayTrackingStatus.partial,
          clearConfirmedAt: true,
          updatedAtUtc: utcDt,
        ),
      );
    }

    _undoStack.add(event);
    if (_undoStack.length > 10) {
      _undoStack.removeAt(0);
    }
    await reloadAll();
    return event;
  }

  Future<void> undoLastPouch() async {
    if (_undoStack.isEmpty) return;
    final last = _undoStack.removeLast();
    await repository.deletePouchEvent(last.id);
    await reloadAll();
  }

  Future<void> deletePouchEvent(String eventId) async {
    await repository.deletePouchEvent(eventId);
    _undoStack.removeWhere((e) => e.id == eventId);
    await reloadAll();
  }

  Future<void> updatePouchEvent(PouchEvent event) async {
    await repository.updatePouchEvent(event);
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Daily Confirmation & Self-Reported Wellness (S01.5, S01.9)
  // ---------------------------------------------------------------------------

  Future<void> setDayStatus(
    String dateKey,
    DayTrackingStatus status, {
    int? sleepRating,
    int? moodRating,
    int? oralComfortRating,
    int? concentrationRating,
  }) async {
    final nowUtc = nowLocal.toUtc();
    final existing = _dailyRecords[dateKey];
    final updated =
        (existing ?? DailyRecord(dateKey: dateKey, updatedAtUtc: nowUtc))
            .copyWith(
              status: status,
              confirmedAtUtc: status.isConfirmedTracked ? nowUtc : null,
              clearConfirmedAt: !status.isConfirmedTracked,
              sleepRating: sleepRating,
              moodRating: moodRating,
              oralComfortRating: oralComfortRating,
              concentrationRating: concentrationRating,
              updatedAtUtc: nowUtc,
            );
    await repository.saveDailyRecord(updated);
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Products & Profile Updates
  // ---------------------------------------------------------------------------

  Future<void> saveProduct(ProductProfile product) async {
    await repository.saveProduct(product);
    if (product.isDefault && _profile != null) {
      await repository.saveUserProfile(
        _profile!.copyWith(
          defaultProductId: product.id,
          updatedAtUtc: nowLocal.toUtc(),
        ),
      );
    }
    await reloadAll();
  }

  Future<void> updateProfile(UserProfile updated) async {
    await repository.saveUserProfile(updated);
    await notifications.syncReminders(
      profile: updated,
      contexts: _habitContexts,
      includeAnticipatoryProReminders: entitlements.canAccess(
        ProFeature.intelligentReminders,
      ),
    );
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Plan Updates & Adaptive Proposals (S02.5, S04)
  // ---------------------------------------------------------------------------

  Future<void> updatePlanManually({
    required GoalStrategy strategy,
    required PlanPace pace,
    required int taperWeeks,
    int? minIntervalMinutes,
    String rationale = 'Manual plan adjustment',
  }) async {
    final p = _profile;
    if (p == null) return;
    final nowUtc = nowLocal.toUtc();
    final updatedProfile = p.copyWith(
      strategy: strategy,
      pace: pace,
      taperWeeks: taperWeeks,
      updatedAtUtc: nowUtc,
    );
    final rev = PlanRevision(
      id: repository.generateId('rev', now: nowUtc),
      effectiveDateKey: todayKey,
      strategy: strategy,
      baselinePouchesPerDay: p.baselinePouchesPerDay,
      baselineMgPerPouch: p.baselineMgPerPouch,
      taperWeeks: taperWeeks,
      pace: pace,
      minIntervalMinutes: minIntervalMinutes,
      rationale: rationale,
      source: 'manual',
      createdAtUtc: nowUtc,
    );
    final futureTargets = MetricsEngine.generateSchedule(
      revision: rev,
      startDate: DateTime(nowLocal.year, nowLocal.month, nowLocal.day),
      nowUtc: nowUtc,
    );
    await repository.saveUserProfile(updatedProfile);
    await repository.savePlanRevision(rev, futureTargets: futureTargets);
    await reloadAll();
  }

  Future<void> setManualDailyTarget(String dateKey, int targetPouches) async {
    final p = _profile;
    if (p == null) return;
    final nowUtc = nowLocal.toUtc();
    final revId = _planRevisions.isNotEmpty ? _planRevisions.last.id : 'manual';
    await repository.saveDailyTarget(
      DailyTarget(
        dateKey: dateKey,
        planRevisionId: revId,
        targetPouches: targetPouches.clamp(0, 99),
        targetMg: targetPouches * p.baselineMgPerPouch,
        isManualOverride: true,
        updatedAtUtc: nowUtc,
      ),
    );
    await reloadAll();
  }

  Future<void> acceptProposal(PlanProposal proposal) async {
    final p = _profile;
    if (p == null) return;
    final (
      updatedProfile,
      newRev,
      futureTargets,
    ) = AdaptivePlannerService.applyAcceptedProposal(
      proposal,
      p,
      _planRevisions,
      nowLocal,
    );
    await repository.saveUserProfile(updatedProfile);
    await repository.savePlanRevision(newRev, futureTargets: futureTargets);
    await repository.savePlanProposal(
      proposal.copyWith(
        status: ProposalStatus.accepted,
        decidedAtUtc: nowLocal.toUtc(),
      ),
    );
    await reloadAll();
  }

  Future<void> rejectProposal(PlanProposal proposal, {String? reason}) async {
    await repository.savePlanProposal(
      proposal.copyWith(
        status: ProposalStatus.rejected,
        decisionReason: reason,
        decidedAtUtc: nowLocal.toUtc(),
      ),
    );
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Habit Atlas & Freedom Rehearsals (S05)
  // ---------------------------------------------------------------------------

  Future<void> addOrUpdateHabitContext(HabitContext ctx) async {
    await repository.saveHabitContext(ctx);
    await reloadAll();
  }

  Future<void> logRoutineExperience({
    required HabitContext context,
    required NicotineOutcome outcome,
    int? cravingIntensity,
    int? difficulty,
    String? copingStrategy,
    String? notes,
    String source = 'manual',
  }) async {
    final nowUtc = nowLocal.toUtc();
    final exp = RoutineExperience(
      id: repository.generateId('rexp', now: nowUtc),
      habitContextId: context.id,
      occurredAtUtc: nowUtc,
      localDateKey: todayKey,
      nicotineOutcome: outcome,
      cravingIntensity: cravingIntensity,
      difficulty: difficulty,
      copingStrategy: copingStrategy,
      notes: notes,
      source: source,
      createdAtUtc: nowUtc,
    );
    await repository.saveRoutineExperience(exp);

    final updatedExperiences = [exp, ..._routineExperiences];
    final updatedCtx = HabitAtlasService.applyProgressionToContext(
      context,
      updatedExperiences,
      nowUtc: nowUtc,
    );
    await repository.saveHabitContext(updatedCtx);
    await reloadAll();
  }

  Future<void> updateRehearsalStatus({
    required RehearsalItem rehearsal,
    required RehearsalStatus status,
    NicotineOutcome outcome = NicotineOutcome.unknown,
    int? cravingIntensity,
    int? difficulty,
    String? whatHelped,
  }) async {
    final nowUtc = nowLocal.toUtc();
    final (
      updatedRehearsal,
      experience,
    ) = HabitAtlasService.recordRehearsalOutcome(
      rehearsal: rehearsal,
      status: status,
      outcome: outcome,
      cravingIntensity: cravingIntensity,
      difficulty: difficulty,
      whatHelped: whatHelped,
      nowUtc: nowUtc,
    );
    await repository.saveRehearsal(updatedRehearsal);

    if (experience != null) {
      await repository.saveRoutineExperience(experience);
      final ctxMatch = _habitContexts
          .where((c) => c.id == rehearsal.habitContextId)
          .toList();
      if (ctxMatch.isNotEmpty) {
        final updatedExps = [experience, ..._routineExperiences];
        final updatedCtx = HabitAtlasService.applyProgressionToContext(
          ctxMatch.first,
          updatedExps,
          nowUtc: nowUtc,
        );
        await repository.saveHabitContext(updatedCtx);
      }
    }
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Coping Sessions & Setback Reflections (S06)
  // ---------------------------------------------------------------------------

  Future<void> saveCopingSession(CopingSession session) async {
    await repository.saveCopingSession(session);
    // If linked to a habit context with a known outcome, also record routine experience.
    if (session.habitContextId != null &&
        session.subsequentUse != NicotineOutcome.unknown) {
      final ctxMatch = _habitContexts
          .where((c) => c.id == session.habitContextId)
          .toList();
      if (ctxMatch.isNotEmpty) {
        await logRoutineExperience(
          context: ctxMatch.first,
          outcome: session.subsequentUse,
          cravingIntensity: session.intensityBefore,
          copingStrategy: session.strategyName,
          source: 'sos',
        );
        return;
      }
    }
    await reloadAll();
  }

  Future<void> saveSetbackReflection(SetbackReflection reflection) async {
    await repository.saveSetbackReflection(reflection);
    if (reflection.habitContextId != null) {
      final ctxMatch = _habitContexts
          .where((c) => c.id == reflection.habitContextId)
          .toList();
      if (ctxMatch.isNotEmpty) {
        await logRoutineExperience(
          context: ctxMatch.first,
          outcome: NicotineOutcome.used,
          cravingIntensity: reflection.intensity,
          notes: reflection.whatHappened,
          source: 'setback',
        );
        return;
      }
    }
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Export, Import & Confirmed Reset (S01.10)
  // ---------------------------------------------------------------------------

  Future<String> exportBackupJson() => repository.exportToJson();

  Future<ImportResult> importBackupJson(String rawJson) async {
    final result = await repository.importFromJson(rawJson);
    if (result.success) {
      await reloadAll();
    }
    return result;
  }

  Future<void> resetAllData() async {
    await notifications.cancelAll();
    await repository.clearAllUserData();
    _undoStack.clear();
    await reloadAll();
  }
}
