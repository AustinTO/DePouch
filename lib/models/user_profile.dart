import 'dart:convert';

/// Supported reduction and cessation strategies (S04.1, S02.8).
enum GoalStrategy {
  trackingOnly(
    'Tracking Only',
    'Log honestly first without a strict daily cap.',
  ),
  gradualReduction(
    'Gradual Reduction',
    'Step down daily pouch count at a sustainable pace.',
  ),
  strengthReduction(
    'Strength Step-Down',
    'Reduce labeled nicotine strength alongside daily count.',
  ),
  targetDateQuit(
    'Target-Date Quit',
    'Work toward a chosen nicotine-free date with clear milestones.',
  ),
  immediateCessation(
    'Immediate Cessation',
    'Aim for zero pouches starting today with full craving support.',
  ),
  postQuitMaintenance(
    'Post-Quit Maintenance',
    'Already quit — stay steady, track cravings, and protect routines.',
  );

  const GoalStrategy(this.label, this.description);
  final String label;
  final String description;

  static GoalStrategy fromName(String? name) {
    return GoalStrategy.values.firstWhere(
      (e) => e.name == name,
      orElse: () => GoalStrategy.gradualReduction,
    );
  }
}

/// User-selected reduction pace.
enum PlanPace {
  gentle('Gentle', 'Slower step-downs with extra time to stabilize'),
  steady('Steady', 'Balanced weekly progress'),
  ambitious('Ambitious', 'Faster reduction toward your target date');

  const PlanPace(this.label, this.description);
  final String label;
  final String description;

  static PlanPace fromName(String? name) {
    return PlanPace.values.firstWhere(
      (e) => e.name == name,
      orElse: () => PlanPace.steady,
    );
  }
}

/// Primary personal motivations (descriptive, non-clinical).
enum QuitMotivation {
  oralComfort(
    'Oral comfort & gums',
    'Less irritation and healthier daily habits',
  ),
  calmFocus(
    'Calmer focus & sleep',
    'Fewer nicotine spikes and steadier energy',
  ),
  saveMoney('Keep more money', 'Redirect recurring pouch spending'),
  freedom('Break the routine', 'Stop reaching for a can on autopilot'),
  athleticEnergy(
    'Stamina & readiness',
    'Feel more present in workouts and daily life',
  );

  const QuitMotivation(this.title, this.subtitle);
  final String title;
  final String subtitle;

  static QuitMotivation fromName(String? name) {
    return QuitMotivation.values.firstWhere(
      (e) => e.name == name,
      orElse: () => QuitMotivation.freedom,
    );
  }
}

/// Versioned local user profile (never stores subscription authority).
class UserProfile {
  const UserProfile({
    required this.strategy,
    required this.baselinePouchesPerDay,
    required this.baselineMgPerPouch,
    required this.baselineCanPrice,
    required this.baselinePouchesPerCan,
    required this.currencyCode,
    required this.startDate,
    required this.primaryMotivation,
    this.motivations = const [],
    this.pace = PlanPace.steady,
    this.taperWeeks = 6,
    this.targetDateKey,
    this.defaultProductId,
    this.quietHoursStartMin = 22 * 60,
    this.quietHoursEndMin = 8 * 60,
    this.notificationsEnabled = false,
    this.dailyCheckinMin = 20 * 60,
    this.maxDailyNotifications = 3,
    this.discreetNotifications = true,
    this.lastKnownPouchAtUtc,
    this.onboardingCompleted = true,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final GoalStrategy strategy;
  final int baselinePouchesPerDay;
  final double baselineMgPerPouch;
  final double baselineCanPrice;
  final int baselinePouchesPerCan;
  final String currencyCode;
  final DateTime startDate;
  final QuitMotivation primaryMotivation;
  final List<QuitMotivation> motivations;
  final PlanPace pace;
  final int taperWeeks;
  final String? targetDateKey;
  final String? defaultProductId;
  final int quietHoursStartMin;
  final int quietHoursEndMin;
  final bool notificationsEnabled;
  final int? dailyCheckinMin;
  final int maxDailyNotifications;
  final bool discreetNotifications;
  final DateTime? lastKnownPouchAtUtc;
  final bool onboardingCompleted;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  double get baselineDailyLabeledMg =>
      baselinePouchesPerDay * baselineMgPerPouch;

  double get baselineCostPerPouch => baselinePouchesPerCan > 0
      ? baselineCanPrice / baselinePouchesPerCan
      : 0.0;

  double get baselineDailySpend => baselinePouchesPerDay * baselineCostPerPouch;

  double get baselineYearlySpend => baselineDailySpend * 365.0;

  String get currencySymbol => switch (currencyCode.toUpperCase()) {
    'USD' => '\$',
    'CAD' => 'CA\$',
    'EUR' => '€',
    'GBP' => '£',
    'SEK' => 'kr ',
    'NOK' => 'kr ',
    'AUD' => 'A\$',
    _ => '$currencyCode ',
  };

  UserProfile copyWith({
    GoalStrategy? strategy,
    int? baselinePouchesPerDay,
    double? baselineMgPerPouch,
    double? baselineCanPrice,
    int? baselinePouchesPerCan,
    String? currencyCode,
    DateTime? startDate,
    QuitMotivation? primaryMotivation,
    List<QuitMotivation>? motivations,
    PlanPace? pace,
    int? taperWeeks,
    String? targetDateKey,
    bool clearTargetDate = false,
    String? defaultProductId,
    bool clearDefaultProduct = false,
    int? quietHoursStartMin,
    int? quietHoursEndMin,
    bool? notificationsEnabled,
    int? dailyCheckinMin,
    bool clearDailyCheckin = false,
    int? maxDailyNotifications,
    bool? discreetNotifications,
    DateTime? lastKnownPouchAtUtc,
    bool clearLastKnownPouch = false,
    bool? onboardingCompleted,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return UserProfile(
      strategy: strategy ?? this.strategy,
      baselinePouchesPerDay:
          baselinePouchesPerDay ?? this.baselinePouchesPerDay,
      baselineMgPerPouch: baselineMgPerPouch ?? this.baselineMgPerPouch,
      baselineCanPrice: baselineCanPrice ?? this.baselineCanPrice,
      baselinePouchesPerCan:
          baselinePouchesPerCan ?? this.baselinePouchesPerCan,
      currencyCode: currencyCode ?? this.currencyCode,
      startDate: startDate ?? this.startDate,
      primaryMotivation: primaryMotivation ?? this.primaryMotivation,
      motivations: motivations ?? this.motivations,
      pace: pace ?? this.pace,
      taperWeeks: taperWeeks ?? this.taperWeeks,
      targetDateKey: clearTargetDate
          ? null
          : (targetDateKey ?? this.targetDateKey),
      defaultProductId: clearDefaultProduct
          ? null
          : (defaultProductId ?? this.defaultProductId),
      quietHoursStartMin: quietHoursStartMin ?? this.quietHoursStartMin,
      quietHoursEndMin: quietHoursEndMin ?? this.quietHoursEndMin,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      dailyCheckinMin: clearDailyCheckin
          ? null
          : (dailyCheckinMin ?? this.dailyCheckinMin),
      maxDailyNotifications:
          maxDailyNotifications ?? this.maxDailyNotifications,
      discreetNotifications:
          discreetNotifications ?? this.discreetNotifications,
      lastKnownPouchAtUtc: clearLastKnownPouch
          ? null
          : (lastKnownPouchAtUtc ?? this.lastKnownPouchAtUtc),
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': 'default',
    'goal_mode': strategy.name,
    'baseline_pouches_per_day': baselinePouchesPerDay,
    'baseline_mg_per_pouch': baselineMgPerPouch,
    'baseline_can_price': baselineCanPrice,
    'baseline_pouches_per_can': baselinePouchesPerCan,
    'currency_code': currencyCode,
    'start_date_iso': startDate.toIso8601String(),
    'primary_reason': primaryMotivation.name,
    'motivations_json': jsonEncode(motivations.map((m) => m.name).toList()),
    'pace': pace.name,
    'taper_weeks': taperWeeks,
    'target_date_key': targetDateKey,
    'default_product_id': defaultProductId,
    'quiet_hours_start_min': quietHoursStartMin,
    'quiet_hours_end_min': quietHoursEndMin,
    'notifications_enabled': notificationsEnabled ? 1 : 0,
    'daily_checkin_min': dailyCheckinMin,
    'max_daily_notifications': maxDailyNotifications,
    'discreet_notifications': discreetNotifications ? 1 : 0,
    'last_known_pouch_at_utc': lastKnownPouchAtUtc?.toUtc().toIso8601String(),
    'onboarding_completed': onboardingCompleted ? 1 : 0,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory UserProfile.fromDbMap(Map<String, Object?> map) {
    final motivationsRaw = map['motivations_json'] as String?;
    List<QuitMotivation> motivations = const [];
    if (motivationsRaw != null && motivationsRaw.isNotEmpty) {
      final decoded = jsonDecode(motivationsRaw) as List<dynamic>;
      motivations = decoded
          .map((e) => QuitMotivation.fromName(e.toString()))
          .toList();
    }
    return UserProfile(
      strategy: GoalStrategy.fromName(map['goal_mode'] as String?),
      baselinePouchesPerDay:
          (map['baseline_pouches_per_day'] as num?)?.toInt() ?? 0,
      baselineMgPerPouch:
          (map['baseline_mg_per_pouch'] as num?)?.toDouble() ?? 6.0,
      baselineCanPrice: (map['baseline_can_price'] as num?)?.toDouble() ?? 6.5,
      baselinePouchesPerCan:
          (map['baseline_pouches_per_can'] as num?)?.toInt() ?? 15,
      currencyCode: (map['currency_code'] as String?) ?? 'USD',
      startDate:
          DateTime.tryParse(map['start_date_iso'] as String? ?? '') ??
          DateTime.now(),
      primaryMotivation: QuitMotivation.fromName(
        map['primary_reason'] as String?,
      ),
      motivations: motivations,
      pace: PlanPace.fromName(map['pace'] as String?),
      taperWeeks: (map['taper_weeks'] as num?)?.toInt() ?? 6,
      targetDateKey: map['target_date_key'] as String?,
      defaultProductId: map['default_product_id'] as String?,
      quietHoursStartMin:
          (map['quiet_hours_start_min'] as num?)?.toInt() ?? 22 * 60,
      quietHoursEndMin: (map['quiet_hours_end_min'] as num?)?.toInt() ?? 8 * 60,
      notificationsEnabled: (map['notifications_enabled'] as num?) == 1,
      dailyCheckinMin: (map['daily_checkin_min'] as num?)?.toInt(),
      maxDailyNotifications:
          (map['max_daily_notifications'] as num?)?.toInt() ?? 3,
      discreetNotifications: (map['discreet_notifications'] as num?) != 0,
      lastKnownPouchAtUtc: map['last_known_pouch_at_utc'] != null
          ? DateTime.tryParse(map['last_known_pouch_at_utc'] as String)
          : null,
      onboardingCompleted: (map['onboarding_completed'] as num?) != 0,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
