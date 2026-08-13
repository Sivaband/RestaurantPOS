import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/features/billing/viewmodels/product_viewmodel.dart';
import 'package:pos_bill/features/items/models/import_model.dart';
import 'package:pos_bill/features/items/services/bulk_import_service.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';

class ImportProductsDialog extends ConsumerStatefulWidget {
  const ImportProductsDialog({super.key});

  @override
  ConsumerState<ImportProductsDialog> createState() => _ImportProductsDialogState();
}

class _ImportProductsDialogState extends ConsumerState<ImportProductsDialog> {
  int _currentStep = 1; // 1: Pick, 2: Options, 3: Preview, 4: Importing, 5: Summary
  bool _isLoading = false;
  String _statusMessage = '';
  double _importProgress = 0.0;

  String? _fileName;
  Uint8List? _fileBytes;

  ImportOptions _options = const ImportOptions();
  List<ImportRow> _parsedRows = [];
  DataQualityMetrics? _qualityMetrics;
  ImportSummary? _importSummary;

  String _filterTab = 'All'; // 'All', 'Ready', 'Warnings', 'Errors'

  String? get _activeShopId => EmployeeSession.shopId ?? ShopSession.selectedShopId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(settingsProvider);
      setState(() {
        _options = _options.copyWith(businessType: settings.businessType);
      });
    });
  }

  void _downloadSampleTemplate() async {
    final service = ref.read(bulkImportServiceProvider);
    final csvContent = service.generateSampleCsvTemplate(businessType: _options.businessType);
    final fileName = 'sample_${_options.businessType}_products.csv';

    try {
      await Share.shareXFiles([
        XFile.fromData(
          utf8.encode(csvContent),
          name: fileName,
          mimeType: 'text/csv',
        )
      ], text: 'Download Sample ${_options.businessType.toUpperCase()} Import Template');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share template file: $e')),
      );
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx'],
        withData: true,
      );

      if (result != null) {
        final file = result.files.first;
        Uint8List? bytes = file.bytes;

        // Fallback for mobile/desktop platforms where bytes might be null
        if (bytes == null && !kIsWeb && file.path != null) {
          final ioFile = io.File(file.path!);
          bytes = await ioFile.readAsBytes();
        }

        if (bytes != null) {
          setState(() {
            _fileName = file.name;
            _fileBytes = bytes;
            _currentStep = 2;
          });
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read the file data. Please try another file.')),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to select file: $e')),
      );
    }
  }

  Future<void> _validateFile() async {
    if (_fileBytes == null || _activeShopId == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Parsing and validating file rows...';
    });

    try {
      final service = ref.read(bulkImportServiceProvider);
      final rawMapRows = service.parseFileBytes(_fileBytes!);

      final result = await service.parseAndValidateRows(
        rawRows: rawMapRows,
        shopId: _activeShopId!,
        options: _options,
      );

      setState(() {
        _parsedRows = result.rows;
        _qualityMetrics = result.metrics;
        _isLoading = false;
        _currentStep = 3;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Validation error: $e')),
      );
    }
  }

  Future<void> _startImport() async {
    if (_activeShopId == null) return;

    setState(() {
      _currentStep = 4;
      _isLoading = true;
      _importProgress = 0.0;
      _statusMessage = 'Initializing batch import...';
    });

    try {
      final service = ref.read(bulkImportServiceProvider);

      final summary = await service.executeBatchImport(
        shopId: _activeShopId!,
        fileName: _fileName ?? 'import.csv',
        rows: _parsedRows,
        options: _options,
        onProgress: (progress, message) {
          if (mounted) {
            setState(() {
              _importProgress = progress;
              _statusMessage = message;
            });
          }
        },
      );

      // Reload products in riverpod state
      await ref.read(productViewModelProvider.notifier).loadProducts();

      setState(() {
        _importSummary = summary;
        _isLoading = false;
        _currentStep = 5;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  void _downloadErrorReport() async {
    if (_importSummary == null) return;
    final service = ref.read(bulkImportServiceProvider);
    final errorCsv = service.generateErrorReportCsv(_importSummary!.failedRows);

    try {
      await Share.shareXFiles([
        XFile.fromData(
          utf8.encode(errorCsv),
          name: 'import_error_report.csv',
          mimeType: 'text/csv',
        )
      ], text: 'Download Import Error Report');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to share report: $e')),
      );
    }
  }

  void _editRowInline(ImportRow row) {
    final nameCtrl = TextEditingController(text: row.mappedProduct.name);
    final priceCtrl = TextEditingController(text: row.mappedProduct.price.toString());
    final catCtrl = TextEditingController(text: row.mappedProduct.category);
    final barcodeCtrl = TextEditingController(text: row.mappedProduct.barcode);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit Row ${row.rowIndex}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Product Name')),
              const SizedBox(height: 8),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category')),
              const SizedBox(height: 8),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Selling Price')),
              const SizedBox(height: 8),
              TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'Barcode')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newPrice = double.tryParse(priceCtrl.text) ?? 0.0;
              setState(() {
                row.mappedProduct = row.mappedProduct.copyWith(
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  price: newPrice,
                  barcode: barcodeCtrl.text.trim(),
                );
                row.isUserEdited = true;
                row.state = RowValidationState.valid;
                row.issues.clear();
              });
              Navigator.pop(context);
            },
            child: const Text('Save & Validate'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = screenSize.width > 850 ? 800.0 : screenSize.width * 0.95;
    final dialogHeight = screenSize.height > 700 ? 650.0 : screenSize.height * 0.9;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: dialogWidth,
        height: dialogHeight,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildDialogHeader(),
            const Divider(),
            Expanded(child: _buildStepContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              const Icon(Icons.cloud_upload_outlined, color: Color(0xff5C56E1), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Bulk Product Import (${_options.businessType.toUpperCase()})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Step $_currentStep of 5',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildStepContent() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(value: _currentStep == 4 ? _importProgress : null),
            const SizedBox(height: 16),
            Text(_statusMessage, style: const TextStyle(fontWeight: FontWeight.w500)),
            if (_currentStep == 4) ...[
              const SizedBox(height: 8),
              Text('${(_importProgress * 100).toStringAsFixed(1)}% Completed', style: const TextStyle(color: Colors.grey)),
            ],
          ],
        ),
      );
    }

    switch (_currentStep) {
      case 1:
        return _buildStep1FilePick();
      case 2:
        return _buildStep2Options();
      case 3:
        return _buildStep3PreviewGrid();
      case 4:
        return const Center(child: CircularProgressIndicator());
      case 5:
        return _buildStep5Summary();
      default:
        return _buildStep1FilePick();
    }
  }

  // Step 1: Upload File & Template Download
  Widget _buildStep1FilePick() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: _pickFile,
          child: Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xff5C56E1).withOpacity(0.4), width: 2),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.upload_file, size: 56, color: Color(0xff5C56E1)),
                SizedBox(height: 12),
                Text('Click to select Excel (.xlsx) or CSV (.csv) file', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                SizedBox(height: 6),
                Text('Supports up to 5,000 items per file upload', style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: OutlinedButton(
            onPressed: _downloadSampleTemplate,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.download, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Download Sample ${_options.businessType.toUpperCase()} Template',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Step 2: Configure Import Settings
  Widget _buildStep2Options() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.description, color: Color(0xff5C56E1)),
            title: Text(_fileName ?? 'Selected File', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Ready for configuration & validation'),
            trailing: TextButton(
              onPressed: () => setState(() => _currentStep = 1),
              child: const Text('Change File'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(
            children: [
              const Text('Conflict & Duplicate Strategy', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Skip Duplicate Barcodes/SKUs'),
                    selected: _options.duplicateAction == DuplicateAction.skip,
                    onSelected: (val) {
                      if (val) setState(() => _options = _options.copyWith(duplicateAction: DuplicateAction.skip));
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Update Existing Products'),
                    selected: _options.duplicateAction == DuplicateAction.update,
                    onSelected: (val) {
                      if (val) setState(() => _options = _options.copyWith(duplicateAction: DuplicateAction.update));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Auto-Create Entities', style: TextStyle(fontWeight: FontWeight.bold)),
              CheckboxListTile(
                title: const Text('Auto-create Missing Categories'),
                value: _options.autoCreateCategory,
                onChanged: (v) => setState(() => _options = _options.copyWith(autoCreateCategory: v ?? true)),
              ),
              CheckboxListTile(
                title: const Text('Allow Zero Selling Price (Free Menu Items)'),
                value: _options.allowZeroPrice,
                onChanged: (v) => setState(() => _options = _options.copyWith(allowZeroPrice: v ?? false)),
              ),
              CheckboxListTile(
                title: const Text('Process External Image URLs'),
                value: _options.processImages,
                onChanged: (v) => setState(() => _options = _options.copyWith(processImages: v ?? true)),
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ElevatedButton.icon(
              onPressed: _validateFile,
              icon: const Icon(Icons.analytics_outlined),
              label: const Text('Validate File Rows'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff5C56E1), foregroundColor: Colors.white),
            ),
          ],
        ),
      ],
    );
  }

  // Step 3: Interactive Data Preview Grid
  Widget _buildStep3PreviewGrid() {
    final metrics = _qualityMetrics;
    final displayedRows = _parsedRows.where((r) {
      if (_filterTab == 'Ready') return r.isImportable;
      if (_filterTab == 'Warnings') return r.hasWarnings;
      if (_filterTab == 'Errors') return r.hasErrors;
      return true;
    }).toList();

    return Column(
      children: [
        // Metrics Summary Header
        if (metrics != null) ...[
          Row(
            children: [
              Expanded(child: _buildMetricCard('Total Rows', '${metrics.totalRows}', Colors.blue)),
              Expanded(child: _buildMetricCard('Data Quality', '${metrics.qualityScore.toStringAsFixed(0)}%', Colors.green)),
              Expanded(child: _buildMetricCard('Ready Rows', '${metrics.validRows}', Colors.purple)),
              Expanded(child: _buildMetricCard('Errors', '${metrics.errorRows}', Colors.red)),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // Filter Tabs
        Row(
          children: ['All', 'Ready', 'Warnings', 'Errors'].map((tab) {
            final isSel = _filterTab == tab;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(tab),
                selected: isSel,
                onSelected: (v) => setState(() => _filterTab = tab),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),

        // Data Table Grid
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('#')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Product Name')),
                  DataColumn(label: Text('Category')),
                  DataColumn(label: Text('Price')),
                  DataColumn(label: Text('Barcode/SKU')),
                  DataColumn(label: Text('Issues / Notes')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: displayedRows.map((r) {
                  final p = r.mappedProduct;
                  Color statusColor = Colors.green;
                  if (r.hasErrors) statusColor = Colors.red;
                  else if (r.hasWarnings) statusColor = Colors.orange;
                  if (r.isUserSkipped) statusColor = Colors.grey;

                  return DataRow(
                    cells: [
                      DataCell(Text('${r.rowIndex}')),
                      DataCell(
                        Chip(
                          label: Text(r.isUserSkipped ? 'SKIPPED' : r.state.name.toUpperCase(), style: const TextStyle(fontSize: 10, color: Colors.white)),
                          backgroundColor: statusColor,
                        ),
                      ),
                      DataCell(Text(p.name)),
                      DataCell(Text(p.category)),
                      DataCell(Text('₹${p.price.toStringAsFixed(2)}')),
                      DataCell(Text(p.barcode)),
                      DataCell(Text(r.issues.map((i) => i.message).join('\n'), style: TextStyle(fontSize: 11, color: statusColor))),
                      DataCell(
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18),
                              onPressed: () => _editRowInline(r),
                            ),
                            IconButton(
                              icon: Icon(r.isUserSkipped ? Icons.undo : Icons.block, size: 18, color: Colors.red),
                              onPressed: () {
                                setState(() {
                                  r.isUserSkipped = !r.isUserSkipped;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          children: [
            OutlinedButton(
              onPressed: () => setState(() => _currentStep = 2),
              child: const Text('Back to Options'),
            ),
            ElevatedButton.icon(
              onPressed: _parsedRows.any((r) => r.isImportable) ? _startImport : null,
              icon: const Icon(Icons.cloud_done),
              label: Text('Import ${_parsedRows.where((r) => r.isImportable).length} Items'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff5C56E1), foregroundColor: Colors.white),
            ),
          ],
        ),
      ],
    );
  }

  // Step 5: Post Import Summary
  Widget _buildStep5Summary() {
    final s = _importSummary;
    if (s == null) return const SizedBox();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_circle, color: Colors.green, size: 64),
        const SizedBox(height: 12),
        const Text('Import Process Completed!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _buildSummaryStat('Total', '${s.totalRows}', Colors.blue),
            _buildSummaryStat('Imported', '${s.importedCount}', Colors.green),
            _buildSummaryStat('Updated', '${s.updatedCount}', Colors.purple),
            _buildSummaryStat('Failed', '${s.failedCount}', Colors.red),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            if (s.failedRows.isNotEmpty)
              OutlinedButton.icon(
                onPressed: _downloadErrorReport,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Download Error Report CSV'),
              ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff5C56E1), foregroundColor: Colors.white),
              child: const Text('Done & View Products'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard(String title, String val, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(title, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(val, style: TextStyle(fontSize: 18, color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildSummaryStat(String title, String val, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(val, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(title, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}
