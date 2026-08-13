import 'package:pos_bill/features/billing/models/product_model.dart';

class BillingRepository {
  List<ProductModel> fetchProducts() {
    return [
      ProductModel(
        name: "Milk",
        price: 30.0,
        stock: 5,
        category: "Dairy",
        id: "#123456",
        lowStock: false,
        quantity: 22,
      ),
      ProductModel(
        name: "Bread",
        price: 40.0,
        stock: 12,
        category: "Bakery",
        id: "#123457",
        lowStock: false,
        quantity: 2,
      ),
      ProductModel(
        name: "Rice",
        price: 60.0,
        stock: 2,
        category: "Grocery",
        id: "#123458",
        lowStock: true,
        quantity: 22,
      ),
    ];
  }
}
