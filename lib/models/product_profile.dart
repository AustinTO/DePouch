/// Customizable nicotine pouch product profile (supports fractional/custom mg).
class ProductProfile {
  const ProductProfile({
    required this.id,
    required this.name,
    this.brand = '',
    required this.mgPerPouch,
    required this.pouchesPerCan,
    required this.canPrice,
    this.currencyCode = 'USD',
    this.flavor = '',
    this.isDefault = false,
    this.archived = false,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final String brand;
  final double mgPerPouch;
  final int pouchesPerCan;
  final double canPrice;
  final String currencyCode;
  final String flavor;
  final bool isDefault;
  final bool archived;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  double get estimatedCostPerPouch =>
      pouchesPerCan > 0 ? canPrice / pouchesPerCan : 0.0;

  String get formattedMg {
    if (mgPerPouch == mgPerPouch.roundToDouble()) {
      return '${mgPerPouch.toInt()} mg';
    }
    return '${mgPerPouch.toStringAsFixed(1)} mg';
  }

  ProductProfile copyWith({
    String? name,
    String? brand,
    double? mgPerPouch,
    int? pouchesPerCan,
    double? canPrice,
    String? currencyCode,
    String? flavor,
    bool? isDefault,
    bool? archived,
    DateTime? updatedAtUtc,
  }) {
    return ProductProfile(
      id: id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      mgPerPouch: mgPerPouch ?? this.mgPerPouch,
      pouchesPerCan: pouchesPerCan ?? this.pouchesPerCan,
      canPrice: canPrice ?? this.canPrice,
      currencyCode: currencyCode ?? this.currencyCode,
      flavor: flavor ?? this.flavor,
      isDefault: isDefault ?? this.isDefault,
      archived: archived ?? this.archived,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'name': name,
    'brand': brand,
    'mg_per_pouch': mgPerPouch,
    'pouches_per_can': pouchesPerCan,
    'can_price': canPrice,
    'currency_code': currencyCode,
    'flavor': flavor,
    'is_default': isDefault ? 1 : 0,
    'archived': archived ? 1 : 0,
    'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
    'updated_at_utc': updatedAtUtc.toUtc().toIso8601String(),
  };

  factory ProductProfile.fromDbMap(Map<String, Object?> map) {
    return ProductProfile(
      id: map['id'] as String,
      name: map['name'] as String,
      brand: (map['brand'] as String?) ?? '',
      mgPerPouch: (map['mg_per_pouch'] as num).toDouble(),
      pouchesPerCan: (map['pouches_per_can'] as num).toInt(),
      canPrice: (map['can_price'] as num).toDouble(),
      currencyCode: (map['currency_code'] as String?) ?? 'USD',
      flavor: (map['flavor'] as String?) ?? '',
      isDefault: (map['is_default'] as num?) == 1,
      archived: (map['archived'] as num?) == 1,
      createdAtUtc:
          DateTime.tryParse(map['created_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc:
          DateTime.tryParse(map['updated_at_utc'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
