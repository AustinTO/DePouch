/// Explicit daily tracking confirmation status (S01.5).
/// Missing days are NEVER inferred as zero-use abstinence.
enum DayTrackingStatus {
  untracked('Untracked'),
  partial('Partially Tracked'),
  complete('Complete'),
  confirmedZero('Confirmed Zero-Use');

  const DayTrackingStatus(this.label);
  final String label;

  bool get isConfirmedTracked =>
      this == DayTrackingStatus.complete ||
      this == DayTrackingStatus.confirmedZero;

  static DayTrackingStatus fromName(String? name) {
    return DayTrackingStatus.values.firstWhere(
      (e) => e.name == name,
      orElse: () => DayTrackingStatus.untracked,
    );
  }
}

/// Daily confirmation and optional self-reported wellness ratings (S01.5, S01.9).
class DailyRecord {
  const DailyRecord({
    required this.dateKey,
    this.status = DayTrackingStatus.untracked,
    this.confirmedAtUtc,
    this.sleepRating,
    this.moodRating,
    this.oralComfortRating,
    this.concentrationRating,
    this.notes,
    required this.updatedAtUtc,
  });

  final String dateKey;
  final DayTrackingStatus status;
  final DateTime? confirmedAtUtc;

  /// Optional 1-5 self-reported ratings (replaces fake biological percentages).
  final int? sleepRating;
  final int? moodRating;
  final int? oralComfortRating;
  final int? concentrationRating;
  final String? notes;
  final DateTime updatedAtUtc;

  DailyRecord copyWith({
    DayTrackingStatus? status,
    DateTime? confirmedAtUtc,
    bool clearConfirmedAt = false,
    int? sleepRating,
    int? moodRating,
    int? oralComfortRating,
    int? concentrationRating,
    String? notes,
    DateTime? updatedAtUtc,
  }) {
    return DailyRecord(
      dateKey: dateKey,
      status: status ?? this.status,
      confirmedAtUtc: clearConfirmedAt
          ? null
          : (confirmedAtUtc ?? this.confirmedAtUtc),
      sleepRating: sleepRating ?? this.sleepRating,
      moodRating: moodRating ?? this.moodRating,
      oralComfortRating: oralComfortRating ?? this.oralComfortRating,
      concentrationRating: concentrationRating ?? this.concentrationRating,
      notes: notes ?? this.notes,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'date_key': dateKey,
    'tracking_status': status.name,
    'confirmed_at_utc': confirmedAtUtc?.toUtc().toIso8601String(),
    'sleep_rating': sleepRating,
    'mood_rating': moodRating,
    'oral_comfort_rating': oralComfortRating,
    'concentration_rating': concentrationRating,
    'notes': notes,
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory DailyRecord.fromDbMap(Map<String, Object?> map) {
    return DailyRecord(
      dateKey: map['date_key'] as String,
      status: DayTrackingStatus.fromName(map['tracking_status'] as String?),
      confirmedAtUtc: map['confirmed_at_utc'] != null
          ? DateTime.tryParse(map['confirmed_at_utc'] as String)
          : null,
      sleepRating: (map['sleep_rating'] as num?)?.toInt(),
      moodRating: (map['mood_rating'] as num?)?.toInt(),
      oralComfortRating: (map['oral_comfort_rating'] as num?)?.toInt(),
      concentrationRating: (map['concentration_rating'] as num?)?.toInt(),
      notes: map['notes'] as String?,
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
