class ShopModel {
  String? id;
  String? ownerId;
  String name;
  String address;
  String phone;
  String? gstNumber;
  int employeeCount; // ✅ removed final

  ShopModel({
    this.id,
    this.ownerId,
    required this.name,
    required this.address,
    required this.phone,
    this.gstNumber,
    this.employeeCount = 0,
  });

  factory ShopModel.fromMap(Map<String, dynamic> map) {
    return ShopModel(
      id: map['id']?.toString(),
      ownerId: map['owner_id']?.toString(),
      name: (map['name'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      gstNumber: map['gst_number']?.toString(),
      employeeCount: map['employee_count'] ?? 0,
    );
  }
}
