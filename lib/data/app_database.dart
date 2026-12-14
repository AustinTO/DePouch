import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Versioned local SQLite database for DePouch (S01.1).
/// Supports injectable [DatabaseFactory] and custom path for deterministic FFI tests.
class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this.customPath})
    : _factory = factory ?? databaseFactory;

  static const int currentSchemaVersion = 1;
  static const String dbFileName = 'depouch_v1.db';

  final DatabaseFactory _factory;
  final String? customPath;
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;

    final dbPath =
        customPath ?? p.join(await _factory.getDatabasesPath(), dbFileName);

    _db = await _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: currentSchemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE migration_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE user_profile (
        id TEXT PRIMARY KEY,
        goal_mode TEXT NOT NULL,
        baseline_pouches_per_day INTEGER NOT NULL,
        baseline_mg_per_pouch REAL NOT NULL,
        baseline_can_price REAL NOT NULL,
        baseline_pouches_per_can INTEGER NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'USD',
        start_date_iso TEXT NOT NULL,
        primary_reason TEXT NOT NULL,
        motivations_json TEXT NOT NULL DEFAULT '[]',
        pace TEXT NOT NULL DEFAULT 'steady',
        taper_weeks INTEGER NOT NULL DEFAULT 6,
        target_date_key TEXT,
        default_product_id TEXT,
        quiet_hours_start_min INTEGER NOT NULL DEFAULT 1320,
        quiet_hours_end_min INTEGER NOT NULL DEFAULT 480,
        notifications_enabled INTEGER NOT NULL DEFAULT 0,
        daily_checkin_min INTEGER,
        max_daily_notifications INTEGER NOT NULL DEFAULT 3,
        discreet_notifications INTEGER NOT NULL DEFAULT 1,
        last_known_pouch_at_utc TEXT,
        onboarding_completed INTEGER NOT NULL DEFAULT 1,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE product_profiles (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        mg_per_pouch REAL NOT NULL,
        pouches_per_can INTEGER NOT NULL,
        can_price REAL NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'USD',
        flavor TEXT NOT NULL DEFAULT '',
        is_default INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE pouch_events (
        id TEXT PRIMARY KEY,
        occurred_at_utc TEXT,
        local_date_key TEXT NOT NULL,
        local_hour INTEGER,
        local_weekday INTEGER,
        tz_offset_minutes INTEGER,
        mg_per_pouch REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        product_id TEXT,
        product_name_snapshot TEXT,
        can_price_snapshot REAL,
        pouches_per_can_snapshot INTEGER,
        estimated_cost REAL NOT NULL DEFAULT 0.0,
        currency_code TEXT NOT NULL DEFAULT 'USD',
        trigger_context_id TEXT,
        trigger_label TEXT,
        notes TEXT,
        inserted_at_utc TEXT,
        removed_at_utc TEXT,
        is_legacy_aggregate INTEGER NOT NULL DEFAULT 0,
        other_nicotine_type TEXT,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_pouch_events_date ON pouch_events(local_date_key)',
    );
    batch.execute(
      'CREATE INDEX idx_pouch_events_occurred ON pouch_events(occurred_at_utc)',
    );

    batch.execute('''
      CREATE TABLE daily_records (
        date_key TEXT PRIMARY KEY,
        tracking_status TEXT NOT NULL DEFAULT 'untracked',
        confirmed_at_utc TEXT,
        sleep_rating INTEGER,
        mood_rating INTEGER,
        oral_comfort_rating INTEGER,
        concentration_rating INTEGER,
        notes TEXT,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE plan_revisions (
        id TEXT PRIMARY KEY,
        effective_date_key TEXT NOT NULL,
        goal_mode TEXT NOT NULL,
        baseline_pouches_per_day INTEGER NOT NULL,
        baseline_mg_per_pouch REAL NOT NULL,
        target_date_key TEXT,
        taper_weeks INTEGER NOT NULL,
        pace TEXT NOT NULL,
        min_interval_minutes INTEGER,
        strength_step_down_enabled INTEGER NOT NULL DEFAULT 0,
        rationale TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'manual',
        created_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE daily_targets (
        date_key TEXT PRIMARY KEY,
        plan_revision_id TEXT NOT NULL,
        target_pouches INTEGER NOT NULL,
        target_mg REAL,
        min_interval_minutes INTEGER,
        is_manual_override INTEGER NOT NULL DEFAULT 0,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE plan_proposals (
        id TEXT PRIMARY KEY,
        created_at_utc TEXT NOT NULL,
        proposal_type TEXT NOT NULL,
        title TEXT NOT NULL,
        explanation TEXT NOT NULL,
        evidence_summary TEXT NOT NULL DEFAULT '',
        payload_json TEXT NOT NULL DEFAULT '{}',
        status TEXT NOT NULL DEFAULT 'pending',
        decision_reason TEXT,
        decided_at_utc TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE habit_contexts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        icon_key TEXT NOT NULL DEFAULT 'circle',
        category TEXT NOT NULL DEFAULT 'daily',
        is_custom INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        importance INTEGER NOT NULL DEFAULT 3,
        typical_hours_json TEXT NOT NULL DEFAULT '[]',
        typical_weekdays_json TEXT NOT NULL DEFAULT '[]',
        practice_objective TEXT,
        preferred_strategies_json TEXT NOT NULL DEFAULT '[]',
        notifications_opted_out INTEGER NOT NULL DEFAULT 0,
        progression_state TEXT NOT NULL DEFAULT 'discovering',
        ever_reclaimed INTEGER NOT NULL DEFAULT 0,
        reclaimed_at_utc TEXT,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE routine_experiences (
        id TEXT PRIMARY KEY,
        habit_context_id TEXT NOT NULL,
        occurred_at_utc TEXT NOT NULL,
        local_date_key TEXT NOT NULL,
        nicotine_outcome TEXT NOT NULL,
        craving_intensity INTEGER,
        difficulty INTEGER,
        coping_strategy TEXT,
        notes TEXT,
        source TEXT NOT NULL DEFAULT 'manual',
        created_at_utc TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_routine_exp_ctx ON routine_experiences(habit_context_id)',
    );

    batch.execute('''
      CREATE TABLE rehearsals (
        id TEXT PRIMARY KEY,
        template_id TEXT NOT NULL,
        habit_context_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        replacement_ritual TEXT NOT NULL DEFAULT '',
        scheduled_date_key TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'suggested',
        outcome_nicotine TEXT NOT NULL DEFAULT 'unknown',
        craving_intensity INTEGER,
        difficulty INTEGER,
        what_helped TEXT,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL,
        completed_at_utc TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE coping_sessions (
        id TEXT PRIMARY KEY,
        started_at_utc TEXT NOT NULL,
        completed_at_utc TEXT,
        local_date_key TEXT NOT NULL,
        local_hour INTEGER NOT NULL,
        local_weekday INTEGER NOT NULL,
        habit_context_id TEXT,
        trigger_label TEXT,
        strategy_id TEXT NOT NULL,
        strategy_name TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 60,
        completed INTEGER NOT NULL DEFAULT 0,
        intensity_before INTEGER,
        intensity_after INTEGER,
        helpfulness INTEGER,
        subsequent_use TEXT NOT NULL DEFAULT 'unknown',
        is_experiment INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at_utc TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE setback_reflections (
        id TEXT PRIMARY KEY,
        occurred_at_utc TEXT NOT NULL,
        local_date_key TEXT NOT NULL,
        habit_context_id TEXT,
        trigger_label TEXT,
        what_happened TEXT NOT NULL DEFAULT '',
        intensity INTEGER,
        attempted_coping TEXT,
        what_might_help TEXT,
        plan_manageable INTEGER,
        created_at_utc TEXT NOT NULL
      )
    ''');

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future schema migrations go here transactionally.
  }

  Future<void> close() async {
    final db = _db;
    if (db != null && db.isOpen) {
      await db.close();
      _db = null;
    }
  }
}
