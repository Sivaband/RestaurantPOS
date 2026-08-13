import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ImageService {
  final SupabaseClient _supabaseClient = Supabase.instance.client;

  /// Open picker to select an image from Camera or Gallery.
  Future<File?> pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source);
    if (picked != null) {
      return File(picked.path);
    }
    return null;
  }

  /// Compresses the image to JPEG under 5 MB,
  /// resizing it to a maximum of 1200 x 1200 px while maintaining aspect ratio.
  Future<Uint8List?> compressImage(File file) async {
    try {
      final bytes = await file.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      if (image == null) return null;

      // Resize the image if width or height exceeds 1200px
      if (image.width > 1200 || image.height > 1200) {
        if (image.width > image.height) {
          image = img.copyResize(image, width: 1200);
        } else {
          image = img.copyResize(image, height: 1200);
        }
      }

      // Try encoding to JPEG with 80% quality
      Uint8List compressed = img.encodeJpg(image, quality: 80);

      // Check if it's still over 5MB, if so encode to JPEG with lower quality
      if (compressed.lengthInBytes > 5 * 1024 * 1024) {
        compressed = img.encodeJpg(image, quality: 70);
      }

      // Final check: if still above 5MB, throw or return null
      if (compressed.lengthInBytes > 5 * 1024 * 1024) {
        throw Exception("Compressed image exceeds 5 MB limit.");
      }

      return compressed;
    } catch (e) {
      print("Error compressing image: $e");
      return null;
    }
  }

  /// Upload the compressed image bytes to the backend.
  /// Generates the directory items/{shopId}/{itemId}/main_{timestamp}.jpg
  Future<String?> uploadImage({
    required String shopId,
    required String itemId,
    required Uint8List imageBytes,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = "main_$timestamp.jpg";
    final s3Path = "items/$shopId/$itemId/$fileName";

    // 1. Check if a custom backend endpoint is specified in .env
    final customUrl = dotenv.env['BACKEND_UPLOAD_URL'];
    if (customUrl != null && customUrl.isNotEmpty) {
      try {
        final uri = Uri.parse(customUrl);
        final client = HttpClient();
        final request = await client.postUrl(uri);
        request.headers.set('Content-Type', 'image/jpeg');
        request.headers.set('X-Shop-Id', shopId);
        request.headers.set('X-Item-Id', itemId);
        request.headers.set('X-S3-Path', s3Path);
        request.add(imageBytes);

        final response = await request.close();
        if (response.statusCode == 200 || response.statusCode == 201) {
          final bodyString = await response.transform(utf8.decoder).join();
          final data = jsonDecode(bodyString);
          if (data is Map && data.containsKey('url')) {
            return data['url'] as String;
          }
          return bodyString.trim();
        } else {
          throw Exception(
              "Custom backend returned status code ${response.statusCode}");
        }
      } catch (e) {
        print("Error uploading to custom backend: $e");
        rethrow;
      }
    }

    // 2. Default fallback: Call Supabase Edge Function 'upload-image'
    try {
      final response = await _supabaseClient.functions.invoke(
        'upload-image',
        method: HttpMethod.post,
        headers: {
          'Content-Type': 'image/jpeg',
        },
        queryParameters: {
          'shop_id': shopId,
          'item_id': itemId,
          'path': s3Path,
        },
        body: imageBytes,
      );

      if (response.status == 200 || response.status == 201) {
        final data = response.data;
        if (data is Map && data.containsKey('url')) {
          return data['url'] as String;
        } else if (data is String) {
          try {
            final parsed = jsonDecode(data);
            if (parsed is Map && parsed.containsKey('url')) {
              return parsed['url'] as String;
            }
          } catch (_) {}
          return data.trim();
        }
      }
      throw Exception("Backend API returned status code ${response.status}");
    } catch (e) {
      print(
          "Supabase Edge Function failed, falling back to direct storage upload: $e");
      try {
        await _supabaseClient.storage.from('product-images').uploadBinary(
              s3Path,
              imageBytes,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: true,
              ),
            );
        final String publicUrl =
            _supabaseClient.storage.from('product-images').getPublicUrl(s3Path);
        return publicUrl;
      } catch (storageError) {
        print("Direct storage upload failed: $storageError");
        throw Exception(
            "Failed to upload image: both Edge Function and direct storage upload failed. Error: $storageError");
      }
    }
  }

  /// Fire-and-forget request to delete an S3 image by public URL.
  Future<void> deleteImage(String imageUrl) async {
    if (imageUrl.isEmpty) return;

    // Execute in background so it doesn't block the UI
    Future.microtask(() async {
      try {
        final customUrl = dotenv.env['BACKEND_DELETE_URL'] ??
            dotenv.env['BACKEND_UPLOAD_URL'];
        if (customUrl != null && customUrl.isNotEmpty) {
          final uri = Uri.parse(customUrl);
          final client = HttpClient();
          final request = await client.deleteUrl(uri);
          request.headers.set('Content-Type', 'application/json');
          request.add(utf8.encode(jsonEncode({'url': imageUrl})));
          await request.close();
          return;
        }

        // Fallback to Supabase Edge Function
        await _supabaseClient.functions.invoke(
          'upload-image',
          method: HttpMethod.delete,
          body: {
            'url': imageUrl,
          },
        );
      } catch (e) {
        print(
            "Supabase Edge Function delete failed, attempting direct storage delete: $e");
        try {
          if (imageUrl.contains('/storage/v1/object/public/product-images/')) {
            final parts =
                imageUrl.split('/storage/v1/object/public/product-images/');
            if (parts.length > 1) {
              final storagePath = Uri.decodeComponent(parts[1]);
              await _supabaseClient.storage
                  .from('product-images')
                  .remove([storagePath]);
              print(
                  "Direct storage deletion successful for path: $storagePath");
            }
          }
        } catch (storageError) {
          print("Direct storage deletion failed: $storageError");
        }
      }
    });
  }
}
