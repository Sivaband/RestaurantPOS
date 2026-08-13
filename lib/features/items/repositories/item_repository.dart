import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/domain/product_model.dart';

class ItemRepository {
  final SupabaseRepository _supabaseRepository;

  ItemRepository(this._supabaseRepository);

  Future<List<ProductModel>> fetchProducts() async {
    return _supabaseRepository.fetchProducts();
  }

  Future<List<ProductModel>> fetchProductsForShop(String shopId) async {
    return _supabaseRepository.fetchProductsForShop(shopId);
  }

  Future<ProductModel> createProductForShop({
    required String shopId,
    required ProductModel product,
  }) async {
    return _supabaseRepository.createProductForShop(
      shopId: shopId,
      product: product,
    );
  }

  Future<ProductModel> updateProductForShop({
    required String shopId,
    required ProductModel product,
  }) async {
    return _supabaseRepository.updateProductForShop(
      shopId: shopId,
      product: product,
    );
  }

  Future<void> deleteProductFromShop({
    required String shopId,
    required String productId,
  }) async {
    return _supabaseRepository.deleteProductFromShop(
      shopId: shopId,
      productId: productId,
    );
  }

  Future<void> updateItemStatus({
    required String shopId,
    required String itemId,
    required bool isActive,
  }) async {
    return _supabaseRepository.updateItemStatus(
      shopId: shopId,
      itemId: itemId,
      isActive: isActive,
    );
  }
}
