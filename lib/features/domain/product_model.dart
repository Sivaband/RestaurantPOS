class ProductModel {
  final String name;
  final double price;
  final int stock;
  final String category;
  final String id;
  final String barcode;
  final bool lowStock;

  // New Restaurant and Retail Mode Properties
  final String? image;
  final bool availableAllDay;
  final String status;
  final int prepTime;
  final bool isVeg;
  final String? description;
  final int displayOrder;
  
  // Retail specific details
  final int openingStock;
  final String? supplier;
  final double purchasePrice;
  final String? warehouse;
  final String? shelf;

  // Associated Shift IDs (m2m junction table mappings)
  final List<String> shiftIds;

  // Authoritative Active Status
  final bool isActive;

  bool get canSell => isActive;

  ProductModel({
    required this.name,
    required this.price,
    required this.stock,
    required this.category,
    required this.id,
    required this.barcode,
    required this.lowStock,
    this.image,
    this.availableAllDay = true,
    this.status = 'Active',
    bool? isActive,
    this.prepTime = 0,
    this.isVeg = true,
    this.description,
    this.displayOrder = 0,
    this.openingStock = 0,
    this.supplier,
    this.purchasePrice = 0.0,
    this.warehouse,
    this.shelf,
    this.shiftIds = const [],
  }) : isActive = isActive ?? (status.toLowerCase() == 'active');

  ProductModel copyWith({
    String? name,
    double? price,
    int? stock,
    String? category,
    String? id,
    String? barcode,
    bool? lowStock,
    String? image,
    bool? availableAllDay,
    String? status,
    bool? isActive,
    int? prepTime,
    bool? isVeg,
    String? description,
    int? displayOrder,
    int? openingStock,
    String? supplier,
    double? purchasePrice,
    String? warehouse,
    String? shelf,
    List<String>? shiftIds,
  }) {
    final nextStatus = status ?? this.status;
    final nextIsActive = isActive ?? (status != null ? (status.toLowerCase() == 'active') : this.isActive);
    return ProductModel(
      name: name ?? this.name,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      category: category ?? this.category,
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      lowStock: lowStock ?? this.lowStock,
      image: image ?? this.image,
      availableAllDay: availableAllDay ?? this.availableAllDay,
      status: nextStatus,
      isActive: nextIsActive,
      prepTime: prepTime ?? this.prepTime,
      isVeg: isVeg ?? this.isVeg,
      description: description ?? this.description,
      displayOrder: displayOrder ?? this.displayOrder,
      openingStock: openingStock ?? this.openingStock,
      supplier: supplier ?? this.supplier,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      warehouse: warehouse ?? this.warehouse,
      shelf: shelf ?? this.shelf,
      shiftIds: shiftIds ?? this.shiftIds,
    );
  }
}
