import 'package:pos_bill/features/domain/product_model.dart';

enum DuplicateAction { skip, update, duplicate }

enum UpdateMode { ignoreEmpty, replaceWithEmpty }

enum ImageConflictPolicy { keepExisting, replaceExisting, removeExisting }

enum TransactionStrategy { skipInvalid, stopOnError, rollbackBatch }

enum RowValidationState { valid, warning, error, skipped }

class RowIssue {
  final String field;
  final String message;
  final bool isError; // true = error, false = warning

  const RowIssue({
    required this.field,
    required this.message,
    this.isError = true,
  });
}

class ImportRow {
  final int rowIndex; // 1-based line index in file
  final Map<String, dynamic> rawValues;
  ProductModel mappedProduct;
  RowValidationState state;
  final List<RowIssue> issues;
  bool isUserSkipped;
  bool isUserEdited;

  ImportRow({
    required this.rowIndex,
    required this.rawValues,
    required this.mappedProduct,
    this.state = RowValidationState.valid,
    List<RowIssue>? issues,
    this.isUserSkipped = false,
    this.isUserEdited = false,
  }) : issues = issues ?? [];

  bool get hasErrors => issues.any((i) => i.isError) || state == RowValidationState.error;
  bool get hasWarnings => issues.any((i) => !i.isError) || state == RowValidationState.warning;
  bool get isImportable => !hasErrors && !isUserSkipped;
}

class ImportOptions {
  final String businessType; // 'retail' | 'restaurant'
  final DuplicateAction duplicateAction;
  final UpdateMode updateMode;
  final ImageConflictPolicy imageConflictPolicy;
  final TransactionStrategy transactionStrategy;
  final bool autoCreateCategory;
  final bool autoCreateBrand;
  final bool autoCreateSupplier;
  final bool autoCreateWarehouse;
  final bool allowZeroPrice;
  final bool isDryRun;
  final bool continueOnErrors;
  final bool processImages;

  const ImportOptions({
    this.businessType = 'retail',
    this.duplicateAction = DuplicateAction.skip,
    this.updateMode = UpdateMode.ignoreEmpty,
    this.imageConflictPolicy = ImageConflictPolicy.keepExisting,
    this.transactionStrategy = TransactionStrategy.skipInvalid,
    this.autoCreateCategory = true,
    this.autoCreateBrand = true,
    this.autoCreateSupplier = true,
    this.autoCreateWarehouse = true,
    this.allowZeroPrice = false,
    this.isDryRun = false,
    this.continueOnErrors = true,
    this.processImages = true,
  });

  ImportOptions copyWith({
    String? businessType,
    DuplicateAction? duplicateAction,
    UpdateMode? updateMode,
    ImageConflictPolicy? imageConflictPolicy,
    TransactionStrategy? transactionStrategy,
    bool? autoCreateCategory,
    bool? autoCreateBrand,
    bool? autoCreateSupplier,
    bool? autoCreateWarehouse,
    bool? allowZeroPrice,
    bool? isDryRun,
    bool? continueOnErrors,
    bool? processImages,
  }) {
    return ImportOptions(
      businessType: businessType ?? this.businessType,
      duplicateAction: duplicateAction ?? this.duplicateAction,
      updateMode: updateMode ?? this.updateMode,
      imageConflictPolicy: imageConflictPolicy ?? this.imageConflictPolicy,
      transactionStrategy: transactionStrategy ?? this.transactionStrategy,
      autoCreateCategory: autoCreateCategory ?? this.autoCreateCategory,
      autoCreateBrand: autoCreateBrand ?? this.autoCreateBrand,
      autoCreateSupplier: autoCreateSupplier ?? this.autoCreateSupplier,
      autoCreateWarehouse: autoCreateWarehouse ?? this.autoCreateWarehouse,
      allowZeroPrice: allowZeroPrice ?? this.allowZeroPrice,
      isDryRun: isDryRun ?? this.isDryRun,
      continueOnErrors: continueOnErrors ?? this.continueOnErrors,
      processImages: processImages ?? this.processImages,
    );
  }
}

class DataQualityMetrics {
  final int totalRows;
  final int validRows;
  final int warningRows;
  final int errorRows;
  final int duplicateBarcodes;
  final int duplicateSkus;
  final int duplicateNames;
  final int missingCategories;
  final int unknownShifts;
  final int missingImages;

  const DataQualityMetrics({
    required this.totalRows,
    required this.validRows,
    required this.warningRows,
    required this.errorRows,
    required this.duplicateBarcodes,
    required this.duplicateSkus,
    required this.duplicateNames,
    required this.missingCategories,
    required this.unknownShifts,
    required this.missingImages,
  });

  double get qualityScore {
    if (totalRows <= 0) return 100.0;
    double score = 100.0 - (((errorRows * 3) + (warningRows * 1) + (missingImages * 0.5)) / totalRows * 10);
    if (score < 0) return 0.0;
    if (score > 100) return 100.0;
    return score;
  }
}

class ImportSummary {
  final String batchId;
  final int totalRows;
  final int importedCount;
  final int updatedCount;
  final int skippedCount;
  final int failedCount;
  final int durationMs;
  final List<String> createdCategories;
  final List<String> createdBrands;
  final List<String> createdSuppliers;
  final List<String> createdWarehouses;
  final List<ImportRow> failedRows;

  const ImportSummary({
    required this.batchId,
    required this.totalRows,
    required this.importedCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.failedCount,
    required this.durationMs,
    this.createdCategories = const [],
    this.createdBrands = const [],
    this.createdSuppliers = const [],
    this.createdWarehouses = const [],
    this.failedRows = const [],
  });
}

class ImportLog {
  final String id;
  final String batchId;
  final String shopId;
  final String fileName;
  final String businessType;
  final int totalRows;
  final int importedCount;
  final int updatedCount;
  final int failedCount;
  final int durationMs;
  final String createdBy;
  final DateTime createdAt;

  const ImportLog({
    required this.id,
    required this.batchId,
    required this.shopId,
    required this.fileName,
    required this.businessType,
    required this.totalRows,
    required this.importedCount,
    required this.updatedCount,
    required this.failedCount,
    required this.durationMs,
    required this.createdBy,
    required this.createdAt,
  });

  factory ImportLog.fromJson(Map<String, dynamic> json) {
    return ImportLog(
      id: json['id']?.toString() ?? '',
      batchId: json['batch_id']?.toString() ?? '',
      shopId: json['shop_id']?.toString() ?? '',
      fileName: json['file_name']?.toString() ?? '',
      businessType: json['business_type']?.toString() ?? 'retail',
      totalRows: (json['total_rows'] as num?)?.toInt() ?? 0,
      importedCount: (json['imported_count'] as num?)?.toInt() ?? 0,
      updatedCount: (json['updated_count'] as num?)?.toInt() ?? 0,
      failedCount: (json['failed_count'] as num?)?.toInt() ?? 0,
      durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
      createdBy: json['created_by']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'batch_id': batchId,
      'shop_id': shopId,
      'file_name': fileName,
      'business_type': businessType,
      'total_rows': totalRows,
      'imported_count': importedCount,
      'updated_count': updatedCount,
      'failed_count': failedCount,
      'duration_ms': durationMs,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
