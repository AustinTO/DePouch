import 'dart:convert';

/// Whether the user is quitting immediately or stepping down gradually.
enum QuitGoalMode {
  smartTaper,
  coldTurkey;

  String get label => switch (this) {
        QuitGoalMode.smartTaper => 'Smart Taper',
        QuitGoalMode.coldTurkey => 'Cold Turkey',
      };
}

/// Emotional/health motivation selected during onboarding.
enum QuitReason {
  gumHealth('Protect my gums & teeth', 'Gum recession & oral sensitivity'),
  heartAndEnergy('Lower heart rate & anxiety', 'Resting pulse & calm focus'),
  saveMoney('Stop burning cash', 'Reclaim hundreds every month'),
  freedom('Break the mental leash', 'No more panic when a can runs low');

  const QuitReason(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Persistent user configuration created during the onboarding assessment.
class PouchProfile {
  const PouchProfile({
    required this.pouchesPerDay,
    required this.mgPerPouch,
    required this.canPriceUsd,
    required this.pouchesPerCan,
    required this.goalMode,
    required this.taperWeeks,
    required this.startDate,
    required this.primaryReason,
    this.isPro = false,
  });

  final int pouchesPerDay;
  final int mgPerPouch;
  final double canPriceUsd;
  final int pouchesPerCan;
  final QuitGoalMode goalMode;
  final int taperWeeks;
  final DateTime startDate;
  final QuitReason primaryReason;
  final bool isPro;

  int get dailyMgBaseline => pouchesPerDay * mgPerPouch;

  double get dailySpendUsd =>
      pouchesPerCan > 0 ? (pouchesPerDay / pouchesPerCan) * canPriceUsd : 0.0;

  double get yearlySpendUsd => dailySpendUsd * 365.0;

  PouchProfile copyWith({
    int? pouchesPerDay,
    int? mgPerPouch,
    double? canPriceUsd,
    int? pouchesPerCan,
    QuitGoalMode? goalMode,
    int? taperWeeks,
    DateTime? startDate,
    QuitReason? primaryReason,
    bool? isPro,
  }) {
    return PouchProfile(
      pouchesPerDay: pouchesPerDay ?? this.pouchesPerDay,
      mgPerPouch: mgPerPouch ?? this.mgPerPouch,
      canPriceUsd: canPriceUsd ?? this.canPriceUsd,
      pouchesPerCan: pouchesPerCan ?? this.pouchesPerCan,
      goalMode: goalMode ?? this.goalMode,
      taperWeeks: taperWeeks ?? this.taperWeeks,
      startDate: startDate ?? this.startDate,
      primaryReason: primaryReason ?? this.primaryReason,
      isPro: isPro ?? this.isPro,
    );
  }

  Map<String, dynamic> toJson() => {
        'pouchesPerDay': pouchesPerDay,
        'mgPerPouch': mgPerPouch,
        'canPriceUsd': canPriceUsd,
        'pouchesPerCan': pouchesPerCan,
        'goalMode': goalMode.name,
        'taperWeeks': taperWeeks,
        'startDate': startDate.toIso8601String(),
        'primaryReason': primaryReason.name,
        'isPro': isPro,
      };

  factory PouchProfile.fromJson(Map<String, dynamic> json) {
    return PouchProfile(
      pouchesPerDay: (json['pouchesPerDay'] as num?)?.toInt() ?? 8,
      mgPerPouch: (json['mgPerPouch'] as num?)?.toInt() ?? 6,
      canPriceUsd: (json['canPriceUsd'] as num?)?.toDouble() ?? 6.50,
      pouchesPerCan: (json['pouchesPerCan'] as num?)?.toInt() ?? 15,
      goalMode: QuitGoalMode.values.firstWhere(
        (m) => m.name == json['goalMode'],
        orElse: () => QuitGoalMode.smartTaper,
      ),
      taperWeeks: (json['taperWeeks'] as num?)?.toInt() ?? 4,
      startDate: DateTime.tryParse(json['startDate'] as String? ?? '') ??
          DateTime.now(),
      primaryReason: QuitReason.values.firstWhere(
        (r) => r.name == json['primaryReason'],
        orElse: () => QuitReason.freedom,
      ),
      isPro: json['isPro'] as bool? ?? false,
    );
  }

  String encode() => jsonEncode(toJson());

  static PouchProfile? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return PouchProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
