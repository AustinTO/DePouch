import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/coping_models.dart';
import '../models/daily_log.dart';
import '../models/daily_record.dart';
import '../models/habit_models.dart';
import '../models/plan_models.dart';
import '../models/pouch_event.dart';
import '../models/pouch_profile.dart';
import '../models/product_profile.dart';
import '../models/user_profile.dart';
import 'app_database.dart';

/// Result of importing a versioned JSON backup.
class ImportResult {
  const ImportResult({
    required this.success,
    this.error,
    this.eventsImported = 0,
    this.productsImported = 0,
  });

  final bool success;
  final String? error;
  final int eventsImported;
  final int productsImported;
}

/// Transactional local-first repository for DePouch (S01.1–S01.5, S01.10).
class DePouchRepository {
  DePouchRepository(this._appDatabase);

  static const int exportFormatVersion = 1;
  static const String _legacyProfileKey = 'depouch_profile_v1';
  static const String _legacyLogsKey = 'depouch_daily_logs_v1';
  static const String _legacyMigrationKey = 'legacy_shared_prefs_v1_migrated';

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  String generateId(String prefix, {DateTime? now}) {
    final ts = (now ?? DateTime.now().toUtc()).microsecondsSinceEpoch;
    _idCounter = (_idCounter + 1) % 100000;
    return '${prefix}_${ts}_$_idCounter';
  }

  static int _idCounter = 0;

  // ---------------------------------------------------------------------------
  // Legacy non-destructive idempotent migration (S01.3)
  // ---------------------------------------------------------------------------

  /// Migrates legacy SharedPreferences (`PouchProfile` & `DailyLog`) into SQLite
  /// without fabricating timestamps or double-counting. Safe to run repeatedly.
  Future<bool> migrateLegacySharedPreferencesIfNeeded({
    SharedPreferences? prefsOverride,
  }) async {
    final db = await _db;
    final already = await db.query(
      'migration_meta',
      where: 'key = ?',
      whereArgs: [_legacyMigrationKey],
      limit: 1,
    );
    if (already.isNotEmpty) return false;

    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    final legacyProfileRaw = prefs.getString(_legacyProfileKey);
    final legacyLogsRaw = prefs.getString(_legacyLogsKey);

    if (legacyProfileRaw == null && legacyLogsRaw == null) {
      await db.insert('migration_meta', {
        'key': _legacyMigrationKey,
        'value': 'none_found',
        'updated_at_utc': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return false;
    }

    final legacyProfile = PouchProfile.decode(legacyProfileRaw);
    final legacyLogs = DailyLog.decodeList(legacyLogsRaw);
    final nowUtc = DateTime.now().toUtc();

    await db.transaction((txn) async {
      // Double-check inside transaction for crash-recovery idempotency.
      final check = await txn.query(
        'migration_meta',
        where: 'key = ?',
        whereArgs: [_legacyMigrationKey],
        limit: 1,
      );
      if (check.isNotEmpty) return;

      final existingProfile = await txn.query('user_profile', limit: 1);
      if (legacyProfile != null && existingProfile.isEmpty) {
        final defaultProductId = 'prod_legacy_default';
        final product = ProductProfile(
          id: defaultProductId,
          name: '${legacyProfile.mgPerPouch} mg Pouch',
          mgPerPouch: legacyProfile.mgPerPouch.toDouble(),
          pouchesPerCan: legacyProfile.pouchesPerCan > 0
              ? legacyProfile.pouchesPerCan
              : 15,
          canPrice: legacyProfile.canPriceUsd,
          currencyCode: 'USD',
          isDefault: true,
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        );
        await txn.insert(
          'product_profiles',
          product.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        final strategy = legacyProfile.goalMode == QuitGoalMode.coldTurkey
            ? GoalStrategy.immediateCessation
            : GoalStrategy.gradualReduction;

        final motivation = switch (legacyProfile.primaryReason) {
          QuitReason.gumHealth => QuitMotivation.oralComfort,
          QuitReason.heartAndEnergy => QuitMotivation.calmFocus,
          QuitReason.saveMoney => QuitMotivation.saveMoney,
          QuitReason.freedom => QuitMotivation.freedom,
        };

        final profile = UserProfile(
          strategy: strategy,
          baselinePouchesPerDay: legacyProfile.pouchesPerDay,
          baselineMgPerPouch: legacyProfile.mgPerPouch.toDouble(),
          baselineCanPrice: legacyProfile.canPriceUsd,
          baselinePouchesPerCan: legacyProfile.pouchesPerCan > 0
              ? legacyProfile.pouchesPerCan
              : 15,
          currencyCode: 'USD',
          startDate: legacyProfile.startDate,
          primaryMotivation: motivation,
          motivations: [motivation],
          pace: PlanPace.steady,
          taperWeeks: legacyProfile.taperWeeks,
          defaultProductId: defaultProductId,
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        );
        await txn.insert(
          'user_profile',
          profile.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        final rev = PlanRevision(
          id: 'rev_legacy_migration',
          effectiveDateKey: PouchEvent.dateKeyFor(legacyProfile.startDate),
          strategy: strategy,
          baselinePouchesPerDay: legacyProfile.pouchesPerDay,
          baselineMgPerPouch: legacyProfile.mgPerPouch.toDouble(),
          taperWeeks: legacyProfile.taperWeeks,
          pace: PlanPace.steady,
          rationale: 'Migrated from legacy v1 profile',
          source: 'migration',
          createdAtUtc: nowUtc,
        );
        await txn.insert(
          'plan_revisions',
          rev.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      final mgPerPouch = (legacyProfile?.mgPerPouch ?? 6).toDouble();
      final canPrice = legacyProfile?.canPriceUsd ?? 6.50;
      final pouchesPerCan = (legacyProfile?.pouchesPerCan ?? 15) > 0
          ? (legacyProfile?.pouchesPerCan ?? 15)
          : 15;
      final costPerPouch = canPrice / pouchesPerCan;

      for (final log in legacyLogs) {
        if (log.dateKey.isEmpty) continue;

        // Deterministic ID prevents duplicate insertion if retried.
        if (log.pouchesUsed > 0) {
          final eventId = 'legacy_agg_${log.dateKey}';
          final event = PouchEvent(
            id: eventId,
            occurredAtUtc: null, // Explicitly null: never fabricate timestamps.
            localDateKey: log.dateKey,
            localHour: null,
            localWeekday: null,
            tzOffsetMinutes: null,
            mgPerPouch: mgPerPouch,
            quantity: log.pouchesUsed,
            productId: 'prod_legacy_default',
            productNameSnapshot: '${mgPerPouch.toInt()} mg Pouch (Legacy)',
            canPriceSnapshot: canPrice,
            pouchesPerCanSnapshot: pouchesPerCan,
            estimatedCost: costPerPouch * log.pouchesUsed,
            currencyCode: 'USD',
            triggerLabel: log.triggers.isNotEmpty
                ? log.triggers.join(', ')
                : null,
            isLegacyAggregate: true,
            createdAtUtc: nowUtc,
            updatedAtUtc: nowUtc,
          );
          await txn.insert(
            'pouch_events',
            event.toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );

          // Mark day as partial/complete tracked since user logged usage.
          final record = DailyRecord(
            dateKey: log.dateKey,
            status: DayTrackingStatus.complete,
            confirmedAtUtc: nowUtc,
            updatedAtUtc: nowUtc,
          );
          await txn.insert(
            'daily_records',
            record.toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        // Preserve legacy cravings resisted without inventing timestamps.
        if (log.cravingsResisted > 0) {
          final localDate = PouchEvent.parseDateKey(log.dateKey);
          for (var i = 0; i < log.cravingsResisted; i++) {
            final trigger = i < log.triggers.length
                ? log.triggers[i]
                : 'Legacy SOS';
            final session = CopingSession(
              id: 'legacy_sos_${log.dateKey}_$i',
              startedAtUtc: DateTime.utc(
                localDate.year,
                localDate.month,
                localDate.day,
              ),
              completedAtUtc: DateTime.utc(
                localDate.year,
                localDate.month,
                localDate.day,
              ),
              localDateKey: log.dateKey,
              localHour: 12,
              localWeekday: localDate.weekday,
              triggerLabel: trigger,
              strategyId: 'physiological_sigh',
              strategyName: 'Physiological Sigh (Legacy)',
              durationSeconds: 60,
              completed: true,
              subsequentUse: NicotineOutcome.noUse,
              createdAtUtc: nowUtc,
            );
            await txn.insert(
              'coping_sessions',
              session.toDbMap(),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      }

      await txn.insert('migration_meta', {
        'key': _legacyMigrationKey,
        'value': 'migrated_${legacyLogs.length}_logs',
        'updated_at_utc': nowUtc.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });

    return true;
  }

  // ---------------------------------------------------------------------------
  // User Profile
  // ---------------------------------------------------------------------------

  Future<UserProfile?> loadUserProfile() async {
    final db = await _db;
    final rows = await db.query(
      'user_profile',
      where: 'id = ?',
      whereArgs: ['default'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProfile.fromDbMap(rows.first);
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    final db = await _db;
    await db.insert(
      'user_profile',
      profile.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Product Profiles
  // ---------------------------------------------------------------------------

  Future<List<ProductProfile>> loadProducts({
    bool includeArchived = false,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'product_profiles',
      where: includeArchived ? null : 'archived = 0',
      orderBy: 'is_default DESC, created_at_utc ASC',
    );
    return rows.map(ProductProfile.fromDbMap).toList();
  }

  Future<void> saveProduct(ProductProfile product) async {
    final db = await _db;
    await db.transaction((txn) async {
      if (product.isDefault) {
        await txn.update('product_profiles', {'is_default': 0});
      }
      await txn.insert(
        'product_profiles',
        product.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Pouch Events (Atomic logging, editing, deletion, undo — S01.2, S01.4)
  // ---------------------------------------------------------------------------

  Future<List<PouchEvent>> loadAllPouchEvents() async {
    final db = await _db;
    final rows = await db.query(
      'pouch_events',
      orderBy: 'local_date_key DESC, occurred_at_utc DESC, created_at_utc DESC',
    );
    return rows.map(PouchEvent.fromDbMap).toList();
  }

  Future<List<PouchEvent>> loadPouchEventsForDate(String dateKey) async {
    final db = await _db;
    final rows = await db.query(
      'pouch_events',
      where: 'local_date_key = ?',
      whereArgs: [dateKey],
      orderBy: 'occurred_at_utc DESC, created_at_utc DESC',
    );
    return rows.map(PouchEvent.fromDbMap).toList();
  }

  /// Atomically inserts a pouch event and updates the day's tracking record
  /// (never leaving a confirmedZero day with events) and lastKnownPouchAtUtc.
  Future<PouchEvent> logPouchEvent(PouchEvent event) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(
        'pouch_events',
        event.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // Ensure day record is at least partial (and never confirmedZero if pouch logged).
      final existingDay = await txn.query(
        'daily_records',
        where: 'date_key = ?',
        whereArgs: [event.localDateKey],
        limit: 1,
      );
      final nowIso = DateTime.now().toUtc().toIso8601String();
      if (existingDay.isEmpty) {
        await txn.insert('daily_records', {
          'date_key': event.localDateKey,
          'tracking_status': DayTrackingStatus.partial.name,
          'updated_at_utc': nowIso,
        });
      } else {
        final currentStatus = DayTrackingStatus.fromName(
          existingDay.first['tracking_status'] as String?,
        );
        if (currentStatus == DayTrackingStatus.untracked ||
            currentStatus == DayTrackingStatus.confirmedZero) {
          await txn.update(
            'daily_records',
            {
              'tracking_status': DayTrackingStatus.partial.name,
              'updated_at_utc': nowIso,
            },
            where: 'date_key = ?',
            whereArgs: [event.localDateKey],
          );
        }
      }

      if (event.occurredAtUtc != null) {
        final profileRows = await txn.query(
          'user_profile',
          where: 'id = ?',
          whereArgs: ['default'],
          limit: 1,
        );
        if (profileRows.isNotEmpty) {
          final existingLast =
              profileRows.first['last_known_pouch_at_utc'] as String?;
          final existingDt = existingLast != null
              ? DateTime.tryParse(existingLast)
              : null;
          if (existingDt == null || event.occurredAtUtc!.isAfter(existingDt)) {
            await txn.update(
              'user_profile',
              {
                'last_known_pouch_at_utc': event.occurredAtUtc!
                    .toUtc()
                    .toIso8601String(),
                'updated_at_utc': nowIso,
              },
              where: 'id = ?',
              whereArgs: ['default'],
            );
          }
        }
      }
    });
    return event;
  }

  Future<void> updatePouchEvent(PouchEvent event) async {
    final db = await _db;
    await db.update(
      'pouch_events',
      event.toDbMap(),
      where: 'id = ?',
      whereArgs: [event.id],
    );
  }

  /// Atomically deletes a pouch event (supports immediate Undo and history edits).
  Future<void> deletePouchEvent(String eventId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final existing = await txn.query(
        'pouch_events',
        columns: ['local_date_key'],
        where: 'id = ?',
        whereArgs: [eventId],
        limit: 1,
      );
      final dateKey = existing.isNotEmpty
          ? existing.first['local_date_key'] as String?
          : null;

      await txn.delete('pouch_events', where: 'id = ?', whereArgs: [eventId]);

      // If this was the last pouch on a partial (unconfirmed) day, revert the
      // day record back to untracked so Undo leaves no ghost partial status.
      if (dateKey != null) {
        final remaining = await txn.query(
          'pouch_events',
          columns: ['id'],
          where: 'local_date_key = ?',
          whereArgs: [dateKey],
          limit: 1,
        );
        if (remaining.isEmpty) {
          await txn.update(
            'daily_records',
            {
              'tracking_status': DayTrackingStatus.untracked.name,
              'updated_at_utc': DateTime.now().toUtc().toIso8601String(),
            },
            where: 'date_key = ? AND tracking_status = ? AND confirmed_at_utc IS NULL',
            whereArgs: [dateKey, DayTrackingStatus.partial.name],
          );
        }
      }

      // Recompute last_known_pouch_at_utc from remaining timestamped events.
      final latest = await txn.query(
        'pouch_events',
        columns: ['occurred_at_utc'],
        where: 'occurred_at_utc IS NOT NULL',
        orderBy: 'occurred_at_utc DESC',
        limit: 1,
      );
      final latestIso = latest.isNotEmpty
          ? latest.first['occurred_at_utc'] as String?
          : null;
      await txn.update(
        'user_profile',
        {
          'last_known_pouch_at_utc': latestIso,
          'updated_at_utc': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: ['default'],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Daily Records (S01.5, S01.9)
  // ---------------------------------------------------------------------------

  Future<Map<String, DailyRecord>> loadDailyRecords() async {
    final db = await _db;
    final rows = await db.query('daily_records');
    return {
      for (final row in rows)
        row['date_key'] as String: DailyRecord.fromDbMap(row),
    };
  }

  Future<void> saveDailyRecord(DailyRecord record) async {
    final db = await _db;
    await db.insert(
      'daily_records',
      record.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Plans, Daily Targets & Proposals (S01.6, S04)
  // ---------------------------------------------------------------------------

  Future<List<PlanRevision>> loadPlanRevisions() async {
    final db = await _db;
    final rows = await db.query(
      'plan_revisions',
      orderBy: 'effective_date_key ASC, created_at_utc ASC',
    );
    return rows.map(PlanRevision.fromDbMap).toList();
  }

  Future<void> savePlanRevision(
    PlanRevision revision, {
    List<DailyTarget> futureTargets = const [],
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(
        'plan_revisions',
        revision.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      // Clear stale future targets from prior revisions (essential when
      // switching to Tracking Only where futureTargets is empty).
      await txn.delete(
        'daily_targets',
        where: 'date_key >= ?',
        whereArgs: [revision.effectiveDateKey],
      );
      for (final target in futureTargets) {
        await txn.insert(
          'daily_targets',
          target.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<Map<String, DailyTarget>> loadDailyTargets() async {
    final db = await _db;
    final rows = await db.query('daily_targets');
    return {
      for (final row in rows)
        row['date_key'] as String: DailyTarget.fromDbMap(row),
    };
  }

  Future<void> saveDailyTarget(DailyTarget target) async {
    final db = await _db;
    await db.insert(
      'daily_targets',
      target.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PlanProposal>> loadPlanProposals() async {
    final db = await _db;
    final rows = await db.query(
      'plan_proposals',
      orderBy: 'created_at_utc DESC',
    );
    return rows.map(PlanProposal.fromDbMap).toList();
  }

  Future<void> savePlanProposal(PlanProposal proposal) async {
    final db = await _db;
    await db.insert(
      'plan_proposals',
      proposal.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Habit Atlas & Rehearsals (S05)
  // ---------------------------------------------------------------------------

  Future<List<HabitContext>> loadHabitContexts() async {
    final db = await _db;
    final rows = await db.query(
      'habit_contexts',
      orderBy: 'is_active DESC, importance DESC, name ASC',
    );
    return rows.map(HabitContext.fromDbMap).toList();
  }

  Future<void> saveHabitContext(HabitContext context) async {
    final db = await _db;
    await db.insert(
      'habit_contexts',
      context.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveHabitContextsBatch(List<HabitContext> contexts) async {
    final db = await _db;
    await db.transaction((txn) async {
      for (final ctx in contexts) {
        await txn.insert(
          'habit_contexts',
          ctx.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<RoutineExperience>> loadRoutineExperiences() async {
    final db = await _db;
    final rows = await db.query(
      'routine_experiences',
      orderBy: 'occurred_at_utc DESC',
    );
    return rows.map(RoutineExperience.fromDbMap).toList();
  }

  Future<void> saveRoutineExperience(RoutineExperience exp) async {
    final db = await _db;
    await db.insert(
      'routine_experiences',
      exp.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<RehearsalItem>> loadRehearsals() async {
    final db = await _db;
    final rows = await db.query(
      'rehearsals',
      orderBy: 'scheduled_date_key DESC, created_at_utc DESC',
    );
    return rows.map(RehearsalItem.fromDbMap).toList();
  }

  Future<void> saveRehearsal(RehearsalItem item) async {
    final db = await _db;
    await db.insert(
      'rehearsals',
      item.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Coping Sessions & Setback Reflections (S06)
  // ---------------------------------------------------------------------------

  Future<List<CopingSession>> loadCopingSessions() async {
    final db = await _db;
    final rows = await db.query(
      'coping_sessions',
      orderBy: 'started_at_utc DESC',
    );
    return rows.map(CopingSession.fromDbMap).toList();
  }

  Future<void> saveCopingSession(CopingSession session) async {
    final db = await _db;
    await db.insert(
      'coping_sessions',
      session.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SetbackReflection>> loadSetbackReflections() async {
    final db = await _db;
    final rows = await db.query(
      'setback_reflections',
      orderBy: 'occurred_at_utc DESC',
    );
    return rows.map(SetbackReflection.fromDbMap).toList();
  }

  Future<void> saveSetbackReflection(SetbackReflection reflection) async {
    final db = await _db;
    await db.insert(
      'setback_reflections',
      reflection.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Versioned Export, Validated Import & Confirmed Reset (S01.10)
  // ---------------------------------------------------------------------------

  static const List<String> _exportTables = [
    'user_profile',
    'product_profiles',
    'pouch_events',
    'daily_records',
    'plan_revisions',
    'daily_targets',
    'plan_proposals',
    'habit_contexts',
    'routine_experiences',
    'rehearsals',
    'coping_sessions',
    'setback_reflections',
  ];

  Future<String> exportToJson() async {
    final db = await _db;
    final data = <String, dynamic>{};
    for (final table in _exportTables) {
      data[table] = await db.query(table);
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'DePouch',
      'exportVersion': exportFormatVersion,
      'schemaVersion': AppDatabase.currentSchemaVersion,
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'tables': data,
    });
  }

  /// Validates the backup JSON completely before modifying any local data.
  /// If validation or transactional write fails, original data is preserved.
  Future<ImportResult> importFromJson(String rawJson) async {
    Map<String, dynamic> decoded;
    try {
      final parsed = jsonDecode(rawJson);
      if (parsed is! Map<String, dynamic>) {
        return const ImportResult(
          success: false,
          error: 'Backup file must be a JSON object.',
        );
      }
      decoded = parsed;
    } catch (e) {
      return ImportResult(success: false, error: 'Invalid JSON format: $e');
    }

    if (decoded['app'] != 'DePouch') {
      return const ImportResult(
        success: false,
        error: 'Backup file is not a valid DePouch export.',
      );
    }
    final version = (decoded['exportVersion'] as num?)?.toInt();
    if (version == null || version > exportFormatVersion || version < 1) {
      return ImportResult(
        success: false,
        error: 'Unsupported backup version: $version.',
      );
    }

    final tables = decoded['tables'];
    if (tables is! Map<String, dynamic>) {
      return const ImportResult(
        success: false,
        error: 'Backup file is missing table records.',
      );
    }

    // Validate row shapes before opening a write transaction.
    for (final table in _exportTables) {
      final rows = tables[table];
      if (rows != null && rows is! List) {
        return ImportResult(
          success: false,
          error: 'Malformed table "$table" in backup.',
        );
      }
    }

    final db = await _db;
    int eventsCount = 0;
    int productsCount = 0;
    try {
      await db.transaction((txn) async {
        for (final table in _exportTables) {
          await txn.delete(table);
        }
        for (final table in _exportTables) {
          final rows = (tables[table] as List<dynamic>?) ?? const [];
          for (final item in rows) {
            if (item is! Map<String, dynamic>) {
              throw FormatException('Row in $table is not an object');
            }
            await txn.insert(
              table,
              item.map((k, v) => MapEntry(k, v)),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            if (table == 'pouch_events') eventsCount++;
            if (table == 'product_profiles') productsCount++;
          }
        }
      });
      return ImportResult(
        success: true,
        eventsImported: eventsCount,
        productsImported: productsCount,
      );
    } catch (e) {
      // Transaction automatically rolls back, preserving original data.
      return ImportResult(
        success: false,
        error: 'Import failed safely; original data preserved ($e).',
      );
    }
  }

  /// Completely clears all user tables and legacy SharedPreferences keys.
  Future<void> clearAllUserData({SharedPreferences? prefsOverride}) async {
    final db = await _db;
    await db.transaction((txn) async {
      for (final table in _exportTables) {
        await txn.delete(table);
      }
      await txn.delete('migration_meta');
    });
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    await prefs.remove(_legacyProfileKey);
    await prefs.remove(_legacyLogsKey);
  }
}
