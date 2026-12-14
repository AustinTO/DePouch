/// Atomic pouch usage event with snapshot attributes so product edits
/// never rewrite historical consumption or cost.
class PouchEvent {
  const PouchEvent({
    required this.id,
    this.occurredAtUtc,
    required this.localDateKey,
    this.localHour,
    this.localWeekday,
    this.tzOffsetMinutes,
    required this.mgPerPouch,
    this.quantity = 1,
    this.productId,
    this.productNameSnapshot,
    this.canPriceSnapshot,
    this.pouchesPerCanSnapshot,
    required this.estimatedCost,
    this.currencyCode = 'USD',
    this.triggerContextId,
    this.triggerLabel,
    this.notes,
    this.insertedAtUtc,
    this.removedAtUtc,
    this.isLegacyAggregate = false,
    this.otherNicotineType,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;

  /// Null ONLY for migrated legacy daily aggregates (never fabricate timestamps).
  final DateTime? occurredAtUtc;

  /// Local calendar date key `YYYY-MM-DD` at the time of the event.
  final String localDateKey;

  /// Local hour (0-23) when recorded; null for legacy aggregates.
  final int? localHour;

  /// Local ISO weekday (1=Mon..7=Sun) when recorded; null for legacy aggregates.
  final int? localWeekday;

  /// Timezone offset in minutes from UTC at the time of the event.
  final int? tzOffsetMinutes;

  /// Labeled nicotine strength per pouch (supports fractional values like 1.5, 4.5).
  final double mgPerPouch;

  /// Normally 1; may be >1 for migrated legacy aggregate entries.
  final int quantity;

  final String? productId;
  final String? productNameSnapshot;
  final double? canPriceSnapshot;
  final int? pouchesPerCanSnapshot;

  /// Estimated cost for this event (quantity * snapshot cost per pouch).
  final double estimatedCost;
  final String currencyCode;

  final String? triggerContextId;
  final String? triggerLabel;
  final String? notes;

  /// Optional insertion/removal timestamps (never required for 1-tap logging).
  final DateTime? insertedAtUtc;
  final DateTime? removedAtUtc;

  /// True when migrated from legacy aggregate-only DailyLog.
  final bool isLegacyAggregate;

  /// Optional non-pouch nicotine report (e.g. 'vape', 'cigarette', 'gum').
  final String? otherNicotineType;

  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  double get totalLabeledMg => mgPerPouch * quantity;

  Duration? get wearDuration {
    if (insertedAtUtc == null || removedAtUtc == null) return null;
    final diff = removedAtUtc!.difference(insertedAtUtc!);
    return diff.isNegative ? null : diff;
  }

  static String dateKeyFor(DateTime localDate) {
    final y = localDate.year.toString().padLeft(4, '0');
    final m = localDate.month.toString().padLeft(2, '0');
    final d = localDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseDateKey(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    }
    return DateTime(
      int.tryParse(parts[0]) ?? 2026,
      int.tryParse(parts[1]) ?? 1,
      int.tryParse(parts[2]) ?? 1,
    );
  }

  PouchEvent copyWith({
    DateTime? occurredAtUtc,
    String? localDateKey,
    int? localHour,
    int? localWeekday,
    int? tzOffsetMinutes,
    double? mgPerPouch,
    int? quantity,
    String? productId,
    String? productNameSnapshot,
    double? canPriceSnapshot,
    int? pouchesPerCanSnapshot,
    double? estimatedCost,
    String? currencyCode,
    String? triggerContextId,
    bool clearTrigger = false,
    String? triggerLabel,
    String? notes,
    DateTime? insertedAtUtc,
    DateTime? removedAtUtc,
    String? otherNicotineType,
    DateTime? updatedAtUtc,
  }) {
    return PouchEvent(
      id: id,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      localDateKey: localDateKey ?? this.localDateKey,
      localHour: localHour ?? this.localHour,
      localWeekday: localWeekday ?? this.localWeekday,
      tzOffsetMinutes: tzOffsetMinutes ?? this.tzOffsetMinutes,
      mgPerPouch: mgPerPouch ?? this.mgPerPouch,
      quantity: quantity ?? this.quantity,
      productId: productId ?? this.productId,
      productNameSnapshot: productNameSnapshot ?? this.productNameSnapshot,
      canPriceSnapshot: canPriceSnapshot ?? this.canPriceSnapshot,
      pouchesPerCanSnapshot:
          pouchesPerCanSnapshot ?? this.pouchesPerCanSnapshot,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      currencyCode: currencyCode ?? this.currencyCode,
      triggerContextId: clearTrigger
          ? null
          : (triggerContextId ?? this.triggerContextId),
      triggerLabel: clearTrigger ? null : (triggerLabel ?? this.triggerLabel),
      notes: notes ?? this.notes,
      insertedAtUtc: insertedAtUtc ?? this.insertedAtUtc,
      removedAtUtc: removedAtUtc ?? this.removedAtUtc,
      isLegacyAggregate: isLegacyAggregate,
      otherNicotineType: otherNicotineType ?? this.otherNicotineType,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'occurred_at_utc': occurredAtUtc?.toUtc().toIso8601String(),
    'local_date_key': localDateKey,
    'local_hour': localHour,
    'local_weekday': localWeekday,
    'tz_offset_minutes': tzOffsetMinutes,
    'mg_per_pouch': mgPerPouch,
    'quantity': quantity,
    'product_id': productId,
    'product_name_snapshot': productNameSnapshot,
    'can_price_snapshot': canPriceSnapshot,
    'pouches_per_can_snapshot': pouchesPerCanSnapshot,
    'estimated_cost': estimatedCost,
    'currency_code': currencyCode,
    'trigger_context_id': triggerContextId,
    'trigger_label': triggerLabel,
    'notes': notes,
    'inserted_at_utc': insertedAtUtc?.toUtc().toIso8601String(),
    'removed_at_utc': removedAtUtc?.toUtc().toIso8601String(),
    'is_legacy_aggregate': isLegacyAggregate ? 1 : 0,
    'other_nicotine_type': otherNicotineType,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory PouchEvent.fromDbMap(Map<String, Object?> map) {
    return PouchEvent(
      id: map['id'] as String,
      occurredAtUtc: map['occurred_at_utc'] != null
          ? DateTime.tryParse(map['occurred_at_utc'] as String)
          : null,
      localDateKey: map['local_date_key'] as String,
      localHour: (map['local_hour'] as num?)?.toInt(),
      localWeekday: (map['local_weekday'] as num?)?.toInt(),
      tzOffsetMinutes: (map['tz_offset_minutes'] as num?)?.toInt(),
      mgPerPouch: (map['mg_per_pouch'] as num).toDouble(),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      productId: map['product_id'] as String?,
      productNameSnapshot: map['product_name_snapshot'] as String?,
      canPriceSnapshot: (map['can_price_snapshot'] as num?)?.toDouble(),
      pouchesPerCanSnapshot: (map['pouches_per_can_snapshot'] as num?)?.toInt(),
      estimatedCost: (map['estimated_cost'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (map['currency_code'] as String?) ?? 'USD',
      triggerContextId: map['trigger_context_id'] as String?,
      triggerLabel: map['trigger_label'] as String?,
      notes: map['notes'] as String?,
      insertedAtUtc: map['inserted_at_utc'] != null
          ? DateTime.tryParse(map['inserted_at_utc'] as String)
          : null,
      removedAtUtc: map['removed_at_utc'] != null
          ? DateTime.tryParse(map['removed_at_utc'] as String)
          : null,
      isLegacyAggregate: (map['is_legacy_aggregate'] as num?) == 1,
      otherNicotineType: map['other_nicotine_type'] as String?,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
