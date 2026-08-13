import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:uuid/uuid.dart';
import 'package:http/http.dart' as http;
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/domain/product_model.dart';
import 'package:pos_bill/features/items/models/import_field_registry.dart';
import 'package:pos_bill/features/items/models/import_model.dart';
import 'package:pos_bill/features/setting/models/shift_model.dart';
import 'package:pos_bill/features/setting/viewmodels/shifts_view_model.dart';
import 'package:pos_bill/features/items/services/item_service.dart';

final bulkImportServiceProvider = Provider<BulkImportService>((ref) {
  return BulkImportService(
    ref.read(itemServiceProvider),
    SupabaseRepository(),
    ref,
  );
});

class BulkImportService {
  final ItemService _itemService;
  final SupabaseRepository _supabaseRepository;
  final Ref _ref;

  BulkImportService(this._itemService, this._supabaseRepository, this._ref);

  /// Generate sample CSV template string
  String generateSampleCsvTemplate({required String businessType}) {
    final fields = ImportFieldRegistry.getFieldsForMode(businessType);
    final headers = fields.map((f) => f.header).toList();

    List<dynamic> sampleRow1 = [];
    List<dynamic> sampleRow2 = [];

    if (businessType.toLowerCase() == 'restaurant') {
      sampleRow1 = [
        'Masala Dosa',
        'South Indian',
        120.0,
        'Crispy rice crepe served with chutney and sambar',
        'Active',
        'https://images.unsplash.com/photo-1589301760014-d929f3979dbc',
        'Veg',
        15,
        'TRUE',
        'Breakfast|Lunch',
        1,
        'Spicy:Medium|Portion:Single',
      ];
      sampleRow2 = [
        'Butter Chicken',
        'Main Course',
        350.0,
        'Tender chicken cooked in rich tomato gravy',
        'Active',
        '',
        'Non Veg',
        25,
        'FALSE',
        'Dinner',
        2,
        'Spicy:Mild|Portion:Full',
      ];
    } else {
      sampleRow1 = [
        'Coca Cola 1L',
        'Beverages > Soft Drinks',
        60.0,
        'Refreshing cold drink bottle',
        'Active',
        'https://images.unsplash.com/photo-1622483767028-3f66f32aef97',
        '890123456789',
        'CC-1L-001',
        45.0,
        100,
        50,
        'Beverage Corp Ltd',
        'Main Warehouse',
        'Shelf A1',
        'Bottle',
        18.0,
        '22021010',
        'Coca-Cola',
        'Color:Black|Size:1L',
      ];
      sampleRow2 = [
        'Basmati Rice 5kg',
        'Grocery > Rice',
        450.0,
        'Premium long grain basmati rice',
        'Active',
        '',
        '890987654321',
        'RICE-5KG-002',
        380.0,
        40,
        20,
        'Agro Foods India',
        'Store Room B',
        'Rack 3',
        'Bag',
        5.0,
        '10063010',
        'Fortune',
        'Weight:5kg',
      ];
    }

    final rows = [headers, sampleRow1, sampleRow2];
    return const ListToCsvConverter().convert(rows);
  }

  /// Normalize raw string value
  String _normalizeString(dynamic val) {
    if (val == null) return '';
    return val.toString().trim();
  }

  /// Flexible boolean parser
  bool _parseBool(dynamic val, {bool defaultValue = true}) {
    if (val == null) return defaultValue;
    final str = val.toString().trim().toLowerCase();
    if (str.isEmpty) return defaultValue;
    if (['true', 'yes', 'y', '1', 'veg', 'active'].contains(str)) {
      return true;
    }
    if (['false', 'no', 'n', '0', 'non veg', 'non-veg', 'inactive']
        .contains(str)) {
      return false;
    }
    return defaultValue;
  }

  /// Clean numeric currency formatting (e.g., "₹ 1,200.50" -> 1200.5)
  double _parseDouble(dynamic val, {double defaultValue = 0.0}) {
    if (val == null) return defaultValue;
    final cleanStr = val.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleanStr) ?? defaultValue;
  }

  int _parseInt(dynamic val, {int defaultValue = 0}) {
    if (val == null) return defaultValue;
    final cleanStr = val.toString().replaceAll(RegExp(r'[^0-9-]'), '');
    return int.tryParse(cleanStr) ?? defaultValue;
  }

  /// Parse Pipe/Comma-separated shift names to active shift IDs
  List<String> _resolveShiftIds(
      String rawShifts, List<ShiftModel> activeShifts) {
    if (rawShifts.trim().isEmpty) return [];
    final shiftNames = rawShifts
        .split(RegExp(r'[|,]'))
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toList();

    final List<String> resolvedIds = [];
    for (final name in shiftNames) {
      for (final shift in activeShifts) {
        if (shift.name.trim().toLowerCase() == name) {
          if (!resolvedIds.contains(shift.id)) {
            resolvedIds.add(shift.id);
          }
        }
      }
    }
    return resolvedIds;
  }

  /// Parse file bytes into row maps
  List<Map<String, dynamic>> parseFileBytes(Uint8List bytes) {
    List<List<dynamic>> rows = [];

    // Check ZIP/XLSX magic bytes [0x50, 0x4B, 0x03, 0x04]
    final isXlsx = bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;

    if (isXlsx) {
      final excelObj = Excel.decodeBytes(bytes);
      if (excelObj.tables.isNotEmpty) {
        final sheetName = excelObj.tables.keys.first;
        final sheet = excelObj.tables[sheetName];
        if (sheet != null && sheet.rows.isNotEmpty) {
          for (final excelRow in sheet.rows) {
            final rowData = excelRow.map((cell) {
              final val = cell?.value;
              if (val == null) return '';
              if (val is TextCellValue) return val.toString();
              if (val is IntCellValue) return val.value;
              if (val is DoubleCellValue) return val.value;
              if (val is BoolCellValue) return val.value;
              if (val is DateCellValue) return val.asDateTimeLocal();
              if (val is TimeCellValue) return val.asDuration();
              if (val is DateTimeCellValue) return val.asDateTimeLocal();
              if (val is FormulaCellValue) return val.formula;
              return val.toString();
            }).toList();
            rows.add(rowData);
          }
        }
      }
    } else {
      final csvString = utf8.decode(bytes, allowMalformed: true);
      rows = const CsvToListConverter().convert(csvString);
    }

    if (rows.isEmpty) return [];

    // Strip BOM prefix from headers if present
    final headers = rows.first.map((e) {
      var headerStr = e.toString().trim();
      if (headerStr.startsWith('\uFEFF')) {
        headerStr = headerStr.substring(1);
      }
      return headerStr;
    }).toList();

    final List<Map<String, dynamic>> parsedRows = [];

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty ||
          row.every((element) =>
              element == null || element.toString().trim().isEmpty)) {
        continue;
      }
      final Map<String, dynamic> rowMap = {};
      for (int h = 0; h < headers.length; h++) {
        if (h < row.length) {
          rowMap[headers[h]] = row[h];
        } else {
          rowMap[headers[h]] = '';
        }
      }
      parsedRows.add(rowMap);
    }
    return parsedRows;
  }

  /// Validate rows against business rules & DB duplicates
  Future<({List<ImportRow> rows, DataQualityMetrics metrics})>
      parseAndValidateRows({
    required List<Map<String, dynamic>> rawRows,
    required String shopId,
    required ImportOptions options,
  }) async {
    final activeShifts =
        _ref.read(shiftsProvider).where((s) => s.status == 'Active').toList();
    final existingProducts = await _itemService.fetchProductsForShop(shopId);

    // Track in-file unique keys for duplicate detection
    final Map<String, int> seenBarcodes = {};
    final Map<String, int> seenSkus = {};
    final Map<String, int> seenNames = {};

    final List<ImportRow> validatedRows = [];

    int validRowsCount = 0;
    int warningRowsCount = 0;
    int errorRowsCount = 0;
    int dupBarcodesCount = 0;
    int dupSkusCount = 0;
    int dupNamesCount = 0;
    int missingCategoriesCount = 0;
    int unknownShiftsCount = 0;
    int missingImagesCount = 0;

    final isRestaurant = options.businessType.toLowerCase() == 'restaurant';

    for (int i = 0; i < rawRows.length; i++) {
      final rawMap = rawRows[i];
      final lineNo = i + 2; // Line 1 is header
      final List<RowIssue> issues = [];

      // Extract values by header lookup
      String name = '';
      String category = 'General';
      double price = 0.0;
      double purchasePrice = 0.0;
      int stock = 0;
      int openingStock = 0;
      String barcode = '';
      String sku = '';
      String supplier = '';
      String warehouse = '';
      String shelf = '';
      String unit = 'Pcs';
      String statusStr = 'Active';
      String description = '';
      String imageUrlsStr = '';
      bool isVeg = true;
      int prepTime = 0;
      bool availableAllDay = true;
      String shiftNamesStr = '';
      int displayOrder = 0;

      rawMap.forEach((header, val) {
        final def = ImportFieldRegistry.findByHeader(header);
        if (def != null) {
          switch (def.key) {
            case 'name':
              name = _normalizeString(val);
              break;
            case 'category':
              category = _normalizeString(val);
              if (category.isEmpty) category = 'General';
              break;
            case 'price':
              price = _parseDouble(val);
              break;
            case 'purchasePrice':
              purchasePrice = _parseDouble(val);
              break;
            case 'stock':
              stock = _parseInt(val);
              break;
            case 'openingStock':
              openingStock = _parseInt(val);
              break;
            case 'barcode':
              barcode = _normalizeString(val);
              break;
            case 'sku':
              sku = _normalizeString(val);
              break;
            case 'supplier':
              supplier = _normalizeString(val);
              break;
            case 'warehouse':
              warehouse = _normalizeString(val);
              break;
            case 'shelf':
              shelf = _normalizeString(val);
              break;
            case 'unit':
              unit = _normalizeString(val);
              if (unit.isEmpty) unit = 'Pcs';
              break;
            case 'status':
              statusStr = _normalizeString(val);
              if (statusStr.isEmpty) statusStr = 'Active';
              break;
            case 'description':
              description = _normalizeString(val);
              break;
            case 'imageUrls':
              imageUrlsStr = _normalizeString(val);
              break;
            case 'isVeg':
              isVeg = _parseBool(val, defaultValue: true);
              break;
            case 'prepTime':
              prepTime = _parseInt(val);
              break;
            case 'availableAllDay':
              availableAllDay = _parseBool(val, defaultValue: true);
              break;
            case 'shiftNames':
              shiftNamesStr = _normalizeString(val);
              break;
            case 'displayOrder':
              displayOrder = _parseInt(val);
              break;
          }
        }
      });

      // 1. Mandatory Field Validations
      if (name.isEmpty) {
        issues.add(const RowIssue(
            field: 'Product Name',
            message: 'Product/Item Name is required.',
            isError: true));
      }

      if (price <= 0 && !options.allowZeroPrice) {
        issues.add(const RowIssue(
            field: 'Selling Price',
            message: 'Selling price must be greater than 0.',
            isError: true));
      }

      // Status coercion
      final cleanStatusLower = statusStr.toLowerCase();
      bool isActive = true;
      if (cleanStatusLower == 'inactive' ||
          cleanStatusLower == 'false' ||
          cleanStatusLower == '0') {
        isActive = false;
        statusStr = 'Inactive';
      } else if (cleanStatusLower == 'active' ||
          cleanStatusLower == 'true' ||
          cleanStatusLower == '1') {
        isActive = true;
        statusStr = 'Active';
      } else {
        issues.add(RowIssue(
            field: 'Status',
            message: 'Unrecognized status "$statusStr". Converted to Active.',
            isError: false));
        statusStr = 'Active';
        isActive = true;
      }

      // 2. Shift Name Mapping & Validation (Restaurant)
      List<String> resolvedShiftIds = [];
      if (isRestaurant && shiftNamesStr.isNotEmpty) {
        resolvedShiftIds = _resolveShiftIds(shiftNamesStr, activeShifts);
        availableAllDay = false;
        if (resolvedShiftIds.isEmpty) {
          unknownShiftsCount++;
          final availNames = activeShifts.map((s) => s.name).join(', ');
          issues.add(RowIssue(
            field: 'Shift Names',
            message:
                'Unknown shift "$shiftNamesStr". Available active shifts: [${availNames.isEmpty ? "None" : availNames}]',
            isError: false,
          ));
        }
      }

      // 3. In-File Duplicate Checks
      if (barcode.isNotEmpty) {
        if (seenBarcodes.containsKey(barcode)) {
          dupBarcodesCount++;
          issues.add(RowIssue(
              field: 'Barcode',
              message:
                  'Duplicate Barcode "$barcode" found in Row ${seenBarcodes[barcode]}',
              isError: true));
        } else {
          seenBarcodes[barcode] = lineNo;
        }
      }

      if (sku.isNotEmpty) {
        if (seenSkus.containsKey(sku)) {
          dupSkusCount++;
          issues.add(RowIssue(
              field: 'SKU',
              message: 'Duplicate SKU "$sku" found in Row ${seenSkus[sku]}',
              isError: true));
        } else {
          seenSkus[sku] = lineNo;
        }
      }

      final nameKey = name.toLowerCase();
      if (name.isNotEmpty) {
        if (seenNames.containsKey(nameKey)) {
          dupNamesCount++;
          issues.add(RowIssue(
              field: 'Name',
              message:
                  'Duplicate Name "$name" found in Row ${seenNames[nameKey]}',
              isError: false));
        } else {
          seenNames[nameKey] = lineNo;
        }
      }

      // 4. Database Duplicate Checks & Lookup Priority (Barcode -> SKU -> Name)
      ProductModel? matchedDbProduct;
      if (barcode.isNotEmpty) {
        matchedDbProduct = existingProducts.cast<ProductModel?>().firstWhere(
              (p) => p?.barcode.trim() == barcode,
              orElse: () => null,
            );
      }
      if (matchedDbProduct == null && sku.isNotEmpty) {
        matchedDbProduct = existingProducts.cast<ProductModel?>().firstWhere(
              (p) => p?.barcode.trim() == sku,
              orElse: () => null,
            );
      }
      if (matchedDbProduct == null && name.isNotEmpty) {
        matchedDbProduct = existingProducts.cast<ProductModel?>().firstWhere(
              (p) => p?.name.trim().toLowerCase() == nameKey,
              orElse: () => null,
            );
      }

      if (matchedDbProduct != null) {
        if (options.duplicateAction == DuplicateAction.skip) {
          issues.add(RowIssue(
              field: 'Duplicate',
              message:
                  'Product already exists in database (Matched by ${matchedDbProduct.name}). Row will be skipped.',
              isError: false));
        } else if (options.duplicateAction == DuplicateAction.update) {
          issues.add(RowIssue(
              field: 'Duplicate',
              message:
                  'Existing product "${matchedDbProduct.name}" will be updated.',
              isError: false));
        }
      }

      // Images check
      final firstImageUrl = imageUrlsStr.split('|').first.trim();
      if (firstImageUrl.isEmpty) {
        missingImagesCount++;
      }

      // Construct target ProductModel
      final targetProduct = ProductModel(
        id: matchedDbProduct?.id ?? const Uuid().v4(),
        name: name,
        price: price,
        stock: isRestaurant ? 0 : (stock > 0 ? stock : openingStock),
        category: category,
        barcode: isRestaurant ? '' : barcode,
        lowStock: isRestaurant ? false : (stock < 10),
        image:
            firstImageUrl.isNotEmpty ? firstImageUrl : matchedDbProduct?.image,
        availableAllDay: availableAllDay,
        status: statusStr,
        isActive: isActive,
        prepTime: prepTime,
        isVeg: isVeg,
        description: description.isEmpty ? null : description,
        displayOrder: displayOrder,
        openingStock: isRestaurant ? 0 : openingStock,
        supplier: supplier.isEmpty ? null : supplier,
        purchasePrice: purchasePrice,
        warehouse: warehouse.isEmpty ? null : warehouse,
        shelf: shelf.isEmpty ? null : shelf,
        shiftIds: resolvedShiftIds,
      );

      RowValidationState state = RowValidationState.valid;
      if (issues.any((i) => i.isError)) {
        state = RowValidationState.error;
        errorRowsCount++;
      } else if (issues.isNotEmpty) {
        state = RowValidationState.warning;
        warningRowsCount++;
      } else {
        validRowsCount++;
      }

      validatedRows.add(ImportRow(
        rowIndex: lineNo,
        rawValues: rawMap,
        mappedProduct: targetProduct,
        state: state,
        issues: issues,
      ));
    }

    final metrics = DataQualityMetrics(
      totalRows: rawRows.length,
      validRows: validRowsCount,
      warningRows: warningRowsCount,
      errorRows: errorRowsCount,
      duplicateBarcodes: dupBarcodesCount,
      duplicateSkus: dupSkusCount,
      duplicateNames: dupNamesCount,
      missingCategories: missingCategoriesCount,
      unknownShifts: unknownShiftsCount,
      missingImages: missingImagesCount,
    );

    return (rows: validatedRows, metrics: metrics);
  }

  /// Download and retry uploading external image to Supabase storage
  Future<String?> _processImageUrl(
      String rawUrl, String shopId, String itemId) async {
    if (rawUrl.isEmpty || !rawUrl.startsWith('http')) return rawUrl;

    int retries = 3;
    while (retries > 0) {
      try {
        final res = await http
            .get(Uri.parse(rawUrl))
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final uploaded = await _ref.read(imageServiceProvider).uploadImage(
                shopId: shopId,
                itemId: itemId,
                imageBytes: res.bodyBytes,
              );
          if (uploaded != null && uploaded.isNotEmpty) {
            return uploaded;
          }
        }
      } catch (e) {
        debugPrint('Image download attempt failed ($retries left): $e');
      }
      retries--;
    }
    return rawUrl;
  }

  /// Batch execute product imports
  Future<ImportSummary> executeBatchImport({
    required String shopId,
    required String fileName,
    required List<ImportRow> rows,
    required ImportOptions options,
    required void Function(double progress, String statusMessage) onProgress,
  }) async {
    final startTime = DateTime.now();
    final batchId = 'IMP${startTime.millisecondsSinceEpoch}';

    final importableRows = rows.where((r) => r.isImportable).toList();
    int importedCount = 0;
    int updatedCount = 0;
    int skippedCount = rows.length - importableRows.length;
    int failedCount = 0;

    final List<ImportRow> failedRows = [];

    // Auto-create missing categories
    if (options.autoCreateCategory) {
      final categoriesToEnsure = importableRows
          .map((r) => r.mappedProduct.category)
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList();
      for (final cat in categoriesToEnsure) {
        try {
          await _supabaseRepository.createCategory(
              shopId: shopId, categoryName: cat);
        } catch (_) {}
      }
    }

    int batchSize = 50; // Adaptive batch size
    for (int i = 0; i < importableRows.length; i += batchSize) {
      final end = (i + batchSize < importableRows.length)
          ? i + batchSize
          : importableRows.length;
      final chunk = importableRows.sublist(i, end);

      onProgress((i / importableRows.length),
          'Processing batch ${(i ~/ batchSize) + 1} (${chunk.length} items)...');

      for (final importRow in chunk) {
        try {
          ProductModel productToSave = importRow.mappedProduct;

          // Image handling if URL supplied
          if (options.processImages &&
              productToSave.image != null &&
              productToSave.image!.startsWith('http')) {
            final processedUrl = await _processImageUrl(
                productToSave.image!, shopId, productToSave.id);
            if (processedUrl != null) {
              productToSave = productToSave.copyWith(image: processedUrl);
            }
          }

          final bool isUpdate =
              options.duplicateAction == DuplicateAction.update;
          await _itemService.saveProduct(
            shopId: shopId,
            product: productToSave,
            isEditMode: isUpdate,
          );

          if (isUpdate) {
            updatedCount++;
          } else {
            importedCount++;
          }
        } catch (e) {
          failedCount++;
          importRow.issues.add(RowIssue(
              field: 'Import',
              message: 'Failed database write: $e',
              isError: true));
          failedRows.add(importRow);

          if (options.transactionStrategy == TransactionStrategy.stopOnError) {
            break;
          }
        }
      }
    }

    final durationMs = DateTime.now().difference(startTime).inMilliseconds;

    // Log import session audit
    try {
      final log = ImportLog(
        id: const Uuid().v4(),
        batchId: batchId,
        shopId: shopId,
        fileName: fileName,
        businessType: options.businessType,
        totalRows: rows.length,
        importedCount: importedCount,
        updatedCount: updatedCount,
        failedCount: failedCount,
        durationMs: durationMs,
        createdBy: 'User',
        createdAt: DateTime.now(),
      );
      await _supabaseRepository.saveImportLog(log);
    } catch (_) {}

    onProgress(1.0, 'Import completed successfully!');

    return ImportSummary(
      batchId: batchId,
      totalRows: rows.length,
      importedCount: importedCount,
      updatedCount: updatedCount,
      skippedCount: skippedCount,
      failedCount: failedCount,
      durationMs: durationMs,
      failedRows: failedRows,
    );
  }

  /// Generate downloadable error report CSV string
  String generateErrorReportCsv(List<ImportRow> failedOrSkippedRows) {
    List<List<dynamic>> rows = [
      ['Row Index', 'Product Name', 'Category', 'Status', 'Error Messages'],
    ];

    for (final r in failedOrSkippedRows) {
      final issuesStr =
          r.issues.map((i) => '[${i.field}] ${i.message}').join(' | ');
      rows.add([
        r.rowIndex,
        r.mappedProduct.name,
        r.mappedProduct.category,
        r.state.name.toUpperCase(),
        issuesStr,
      ]);
    }

    return const ListToCsvConverter().convert(rows);
  }
}
