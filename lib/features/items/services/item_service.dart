import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/models/exception_context.dart';
import 'package:uuid/uuid.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import '../repositories/item_repository.dart';
import 'image_service.dart';
import 'package:pos_bill/features/domain/product_model.dart';

final imageServiceProvider = Provider<ImageService>((ref) {
  return ImageService();
});

final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  return ItemRepository(SupabaseRepository());
});

final itemServiceProvider = Provider<ItemService>((ref) {
  return ItemService(
    ref.read(itemRepositoryProvider),
    ref.read(imageServiceProvider),
  );
});

class ItemService {
  final ItemRepository _itemRepository;
  final ImageService _imageService;

  ItemService(this._itemRepository, this._imageService);

  Future<List<ProductModel>> fetchProducts() async {
    return _itemRepository.fetchProducts();
  }

  Future<List<ProductModel>> fetchProductsForShop(String shopId) async {
    return _itemRepository.fetchProductsForShop(shopId);
  }

  /// Create or update product, managing S3 image upload & old image deletion.
  Future<ProductModel> saveProduct({
    required ProductModel product,
    required String shopId,
    required bool isEditMode,
    File? newImageFile,
    String? oldImageUrl,
  }) async {
    String productId = product.id;
    if (!isEditMode && productId.isEmpty) {
      productId = const Uuid().v4();
    }

    String? finalImageUrl = product.image;

    // 1. If there's a new image file, compress and upload it first
    if (newImageFile != null) {
      final compressedBytes = await _imageService.compressImage(newImageFile);
      if (compressedBytes == null) {
        throw ImageUploadException(
          message: 'Failed to compress selected image.',
          errorCode: ErrorCodes.imageUploadFailed,
          context: ExceptionContext(
            feature: 'products',
            productId: productId,
            shopId: shopId,
          ),
        );
      }

      final uploadedUrl = await _imageService.uploadImage(
        shopId: shopId,
        itemId: productId,
        imageBytes: compressedBytes,
      );

      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        throw ImageUploadException(
          message: 'Failed to upload image.',
          errorCode: ErrorCodes.imageUploadFailed,
          context: ExceptionContext(
            feature: 'products',
            productId: productId,
            shopId: shopId,
          ),
        );
      }

      finalImageUrl = uploadedUrl;
    }

    // 2. Prepare the updated product model
    final updatedProduct = product.copyWith(
      id: productId,
      image: finalImageUrl,
    );

    // 3. Save database record
    ProductModel savedProduct;
    if (isEditMode) {
      savedProduct = await _itemRepository.updateProductForShop(
        shopId: shopId,
        product: updatedProduct,
      );

      // 4. Queue old image deletion if it was replaced
      if (newImageFile != null && oldImageUrl != null && oldImageUrl.isNotEmpty) {
        _imageService.deleteImage(oldImageUrl);
      }
    } else {
      savedProduct = await _itemRepository.createProductForShop(
        shopId: shopId,
        product: updatedProduct,
      );
    }

    return savedProduct;
  }

  /// Delete product from database and queue associated S3 image deletion.
  Future<void> deleteProduct({
    required String shopId,
    required String productId,
    String? imageUrl,
  }) async {
    // 1. Delete database record first
    await _itemRepository.deleteProductFromShop(
      shopId: shopId,
      productId: productId,
    );

    // 2. Queue S3 image deletion (fire-and-forget, non-blocking)
    if (imageUrl != null && imageUrl.isNotEmpty) {
      _imageService.deleteImage(imageUrl);
    }
  }

  /// Update item active status in database
  Future<void> updateItemStatus({
    required String shopId,
    required String itemId,
    required bool isActive,
  }) async {
    await _itemRepository.updateItemStatus(
      shopId: shopId,
      itemId: itemId,
      isActive: isActive,
    );
  }

  Future<void> activateItem({
    required String shopId,
    required String itemId,
  }) async {
    await updateItemStatus(shopId: shopId, itemId: itemId, isActive: true);
  }

  Future<void> deactivateItem({
    required String shopId,
    required String itemId,
  }) async {
    await updateItemStatus(shopId: shopId, itemId: itemId, isActive: false);
  }

  Future<void> toggleItemStatus({
    required String shopId,
    required String itemId,
    required bool currentIsActive,
  }) async {
    await updateItemStatus(
      shopId: shopId,
      itemId: itemId,
      isActive: !currentIsActive,
    );
  }
}
