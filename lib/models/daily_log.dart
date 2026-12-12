import 'dart:convert';

/// Daily pouch usage, craving resistance, and trigger log.
class DailyLog {
  const DailyLog({
    required this.dateKey,
    this.pouchesUsed = 0,
    this.cravingsResisted = 0,
    this.triggers = const [],
  });

  final String dateKey;
  final int pouchesUsed;
  final int cravingsResisted;
  final List<String> triggers;

  DailyLog copyWith({
    int? pouchesUsed,
    int? cravingsResisted,
    List<String>? triggers,
  }) {
    return DailyLog(
      dateKey: dateKey,
      pouchesUsed: pouchesUsed ?? this.pouchesUsed,
      cravingsResisted: cravingsResisted ?? this.cravingsResisted,
      triggers: triggers ?? this.triggers,
    );
  }

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'pouchesUsed': pouchesUsed,
        'cravingsResisted': cravingsResisted,
        'triggers': triggers,
      };

  factory DailyLog.fromJson(Map<String, dynamic> json) {
    return DailyLog(
      dateKey: json['dateKey'] as String? ?? '',
      pouchesUsed: (json['pouchesUsed'] as num?)?.toInt() ?? 0,
      cravingsResisted: (json['cravingsResisted'] as num?)?.toInt() ?? 0,
      triggers: (json['triggers'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  static String keyFor(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String encodeList(List<DailyLog> logs) =>
      jsonEncode(logs.map((l) => l.toJson()).toList());

  static List<DailyLog> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => DailyLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
