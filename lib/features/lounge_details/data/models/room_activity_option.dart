import 'package:equatable/equatable.dart';

/// Server catalogue preview. Confirmation always uses the canonical checkout quote.
class RoomActivityOption extends Equatable {
  final String id;
  final String name;
  final String label;
  final String category;
  final double? singleRate;
  final double? multiRate;
  const RoomActivityOption({
    required this.id,
    required this.name,
    required this.label,
    required this.category,
    this.singleRate,
    this.multiRate,
  });
  String get displayName => label.isNotEmpty ? label : name;
  factory RoomActivityOption.fromJson(Map<String, dynamic> json) =>
      RoomActivityOption(
        id: json['activity_id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        category: json['category']?.toString() ?? '',
        singleRate: (json['base_hourly_rate_single'] as num?)?.toDouble(),
        multiRate: (json['base_hourly_rate_multi'] as num?)?.toDouble(),
      );
  static List<RoomActivityOption> decodeList(dynamic pricing) {
    if (pricing is! Map || pricing['activities'] is! List) return const [];
    return (pricing['activities'] as List)
        .whereType<Map>()
        .where((a) => a['enabled'] != false)
        .map((a) => RoomActivityOption.fromJson(Map<String, dynamic>.from(a)))
        .where(
          (a) => a.id.isNotEmpty && a.singleRate != null && a.singleRate! > 0,
        )
        .toList(growable: false);
  }

  Map<String, dynamic> toJson() => {
    'activity_id': id,
    'name': name,
    'label': label,
    'category': category,
    'base_hourly_rate_single': singleRate,
    'base_hourly_rate_multi': multiRate,
    'enabled': true,
  };
  @override
  List<Object?> get props => [id, name, label, category, singleRate, multiRate];
}
