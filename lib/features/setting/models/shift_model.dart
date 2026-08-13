class ShiftModel {
  final String id;
  final String shopId;
  final String name;
  final String startTime;
  final String endTime;
  final int displayOrder;
  final String status; // 'Active', 'Inactive'
  final String? color; // hex color or color name
  final String? icon;  // icon key name

  ShiftModel({
    required this.id,
    required this.shopId,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.displayOrder,
    required this.status,
    this.color,
    this.icon,
  });

  factory ShiftModel.fromMap(Map<String, dynamic> map) {
    return ShiftModel(
      id: map['id']?.toString() ?? '',
      shopId: map['shop_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      startTime: map['start_time']?.toString() ?? '',
      endTime: map['end_time']?.toString() ?? '',
      displayOrder: (map['display_order'] as num?)?.toInt() ?? 0,
      status: map['status']?.toString() ?? 'Active',
      color: map['color']?.toString(),
      icon: map['icon']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty) 'id': id,
      'shop_id': shopId,
      'name': name,
      'start_time': startTime,
      'end_time': endTime,
      'display_order': displayOrder,
      'status': status,
      'color': color,
      'icon': icon,
    };
  }

  ShiftModel copyWith({
    String? id,
    String? shopId,
    String? name,
    String? startTime,
    String? endTime,
    int? displayOrder,
    String? status,
    String? color,
    String? icon,
  }) {
    return ShiftModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      displayOrder: displayOrder ?? this.displayOrder,
      status: status ?? this.status,
      color: color ?? this.color,
      icon: icon ?? this.icon,
    );
  }
}
