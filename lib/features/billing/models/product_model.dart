class ProductModel {
  final String name;
  final double price;
  final int stock;
  final String category;
  final String id;
  final bool lowStock;

  int quantity;

  ProductModel({
    required this.name,
    required this.price,
    required this.stock,
    required this.category,
    required this.id,
    required this.lowStock,
    required this.quantity,
  });
}
