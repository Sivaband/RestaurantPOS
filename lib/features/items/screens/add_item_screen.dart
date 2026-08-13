  import 'dart:io';
  import 'package:flutter/material.dart';
  import 'package:flutter_riverpod/flutter_riverpod.dart';
  import 'package:go_router/go_router.dart';
  import 'package:image_picker/image_picker.dart';
  import 'package:uuid/uuid.dart';
  import 'package:cached_network_image/cached_network_image.dart';
  import 'package:pos_bill/core/services/employee_session.dart';
  import 'package:pos_bill/core/services/shop_session.dart';
  import 'package:pos_bill/core/services/supabase_repository.dart';
  import 'package:pos_bill/features/billing/viewmodels/product_viewmodel.dart';
  import 'package:pos_bill/features/domain/product_model.dart';
  import 'package:pos_bill/core/services/barcode_scanner_screen.dart';
  import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
  import 'package:pos_bill/features/setting/viewmodels/shifts_view_model.dart';
  import 'package:pos_bill/features/items/services/item_service.dart';

  class AddItemScreen extends ConsumerStatefulWidget {
    const AddItemScreen({super.key});

    @override
    ConsumerState<AddItemScreen> createState() => _AddItemScreenState();
  }

  class _AddItemScreenState extends ConsumerState<AddItemScreen> {
    final _formKey = GlobalKey<FormState>();

    final nameController = TextEditingController();
    final barcodeController = TextEditingController();
    final priceController = TextEditingController();
    final stockController = TextEditingController();
    final categoryController = TextEditingController();

    // Restaurant Mode Controllers
    final prepTimeController = TextEditingController(text: '0');
    final descriptionController = TextEditingController();
    final displayOrderController = TextEditingController(text: '0');
    bool _isVeg = true;
    bool _availableAllDay = true;
    List<String> _selectedShiftIds = [];
    String _status = 'Active';

    // Retail Mode Controllers
    final openingStockController = TextEditingController(text: '0');
    final supplierController = TextEditingController();
    final purchasePriceController = TextEditingController(text: '0.0');
    final warehouseController = TextEditingController();
    final shelfController = TextEditingController();

    final SupabaseRepository _repository = SupabaseRepository();
    ProductModel? _editingProduct;
    bool _didLoadInitialData = false;
    final List<String> _sessionCategories = [];

    // Image Picker details
    File? _imageFile;
    String? _imageUrl;
    bool _isUploadingImage = false;

    @override
    void dispose() {
      nameController.dispose();
      barcodeController.dispose();
      priceController.dispose();
      stockController.dispose();
      categoryController.dispose();
      prepTimeController.dispose();
      descriptionController.dispose();
      displayOrderController.dispose();
      openingStockController.dispose();
      supplierController.dispose();
      purchasePriceController.dispose();
      warehouseController.dispose();
      shelfController.dispose();
      super.dispose();
    }

    void _loadInitialDataIfNeeded(BuildContext context) {
      if (_didLoadInitialData) return;

      final extra = GoRouterState.of(context).extra;
      if (extra is ProductModel) {
        _editingProduct = extra;
        nameController.text = extra.name;
        barcodeController.text = extra.barcode;
        priceController.text = extra.price.toString();
        stockController.text = extra.stock.toString();
        categoryController.text = extra.category;
        
        // Restaurant Mode Load
        prepTimeController.text = extra.prepTime.toString();
        descriptionController.text = extra.description ?? '';
        displayOrderController.text = extra.displayOrder.toString();
        _isVeg = extra.isVeg;
        _availableAllDay = extra.availableAllDay;
        _selectedShiftIds = (extra.shiftIds as List?)?.map((e) => e.toString()).toList() ?? [];
        _status = extra.status;
        _imageUrl = extra.image;

        // Retail Mode Load
        openingStockController.text = extra.openingStock.toString();
        supplierController.text = extra.supplier ?? '';
        purchasePriceController.text = extra.purchasePrice.toString();
        warehouseController.text = extra.warehouse ?? '';
        shelfController.text = extra.shelf ?? '';
      }

      _didLoadInitialData = true;
    }

    bool get _isEditMode => _editingProduct != null;

    Future<void> _pickImage() async {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (BuildContext context) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    "Select Image Source",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B)),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library, color: Color(0xff5C56E1)),
                  title: const Text("Gallery"),
                  onTap: () => Navigator.pop(context, ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Color(0xff5C56E1)),
                  title: const Text("Camera"),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
                const SizedBox(height: 10),
              ],
            ),
          );
        },
      );

      if (source != null) {
        final picker = ImagePicker();
        final picked = await picker.pickImage(source: source);
        if (picked != null) {
          setState(() {
            _imageFile = File(picked.path);
          });
        }
      }
    }

    Future<void> _saveProduct() async {
      if (_formKey.currentState!.validate()) {
        final double? parsedPrice = double.tryParse(priceController.text);
        final int? parsedStock = int.tryParse(stockController.text);
        final int? parsedPrepTime = int.tryParse(prepTimeController.text);
        final int? parsedDisplayOrder = int.tryParse(displayOrderController.text);
        
        final int? parsedOpeningStock = int.tryParse(openingStockController.text);
        final double? parsedPurchasePrice = double.tryParse(purchasePriceController.text);

        final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
        if (shopId == null || shopId.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No shop selected.')),
          );
          return;
        }

        // Generate or retrieve product/item ID first
        final String itemId = _isEditMode ? _editingProduct!.id : const Uuid().v4();
        String? finalImageUrl = _imageUrl;

        if (_imageFile != null) {
          setState(() {
            _isUploadingImage = true;
          });

          bool uploadSuccess = false;
          while (!uploadSuccess) {
            try {
              final compressedBytes = await ref.read(imageServiceProvider).compressImage(_imageFile!);
              if (compressedBytes == null) {
                throw Exception("Compression failed.");
              }
              final uploadedUrl = await ref.read(imageServiceProvider).uploadImage(
                shopId: shopId,
                itemId: itemId,
                imageBytes: compressedBytes,
              );
              if (uploadedUrl == null || uploadedUrl.isEmpty) {
                throw Exception("No upload URL returned.");
              }
              finalImageUrl = uploadedUrl;
              uploadSuccess = true;
            } catch (e) {
              setState(() {
                _isUploadingImage = false;
              });
              
              final choice = await showDialog<String>(
                context: context,
                barrierDismissible: false,
                builder: (context) => AlertDialog(
                  title: const Text("Image Upload Failed"),
                  content: Text("Failed to upload image: $e\nWould you like to retry or save this product without an image?"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, "retry"),
                      child: const Text("Retry"),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, "save_without"),
                      child: const Text("Save without Image"),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, "cancel"),
                      child: const Text("Cancel"),
                    ),
                  ],
                ),
              );

              if (choice == "retry") {
                setState(() {
                  _isUploadingImage = true;
                });
                continue;
              } else if (choice == "save_without") {
                finalImageUrl = null;
                break;
              } else {
                // Cancel save process completely
                return;
              }
            }
          }

          setState(() {
            _isUploadingImage = false;
          });
        }

        final settings = ref.read(settingsProvider);
        final isRestaurantMode = settings.businessType == 'restaurant';

        final product = ProductModel(
          id: itemId,
          name: nameController.text.trim(),
          price: parsedPrice ?? 0.0,
          stock: isRestaurantMode ? 0 : (parsedStock ?? 0),
          category: categoryController.text.trim(),
          lowStock: isRestaurantMode ? false : ((parsedStock ?? 0) < 10),
          barcode: isRestaurantMode ? '' : barcodeController.text.trim(),
          image: finalImageUrl,
          availableAllDay: _availableAllDay,
          status: _status,
          isActive: _status == 'Active',
          prepTime: parsedPrepTime ?? 0,
          isVeg: _isVeg,
          description: descriptionController.text.trim().isEmpty ? null : descriptionController.text.trim(),
          displayOrder: parsedDisplayOrder ?? 0,
          openingStock: isRestaurantMode ? 0 : (parsedOpeningStock ?? 0),
          supplier: isRestaurantMode ? null : (supplierController.text.trim().isEmpty ? null : supplierController.text.trim()),
          purchasePrice: isRestaurantMode ? 0.0 : (parsedPurchasePrice ?? 0.0),
          warehouse: isRestaurantMode ? null : (warehouseController.text.trim().isEmpty ? null : warehouseController.text.trim()),
          shelf: isRestaurantMode ? null : (shelfController.text.trim().isEmpty ? null : shelfController.text.trim()),
          shiftIds: _selectedShiftIds,
        );

        final notifier = ref.read(productViewModelProvider.notifier);
        try {
          if (_isEditMode) {
            await ref.read(itemServiceProvider).saveProduct(
              product: product,
              shopId: shopId,
              isEditMode: true,
              oldImageUrl: _editingProduct!.image,
            );
          } else {
            await ref.read(itemServiceProvider).saveProduct(
              product: product,
              shopId: shopId,
              isEditMode: false,
            );
          }
          await notifier.loadProducts();
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save item: $e')),
          );
          return;
        }

        if (mounted) context.pop();
      }
    }

    Future<void> _scanBarcode() async {
      final scannedBarcode = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
      );

      if (scannedBarcode != null && scannedBarcode.isNotEmpty) {
        setState(() {
          barcodeController.text = scannedBarcode;
        });

        final allProducts = await _repository.fetchProducts();
        if (!mounted) return;

        final scannedCompact = scannedBarcode.replaceAll(RegExp(r'\s+'), '');
        ProductModel? found;
        for (final p in allProducts) {
          final existingBarcode = p.barcode.trim();
          if (existingBarcode.isEmpty) continue;
          final existingCompact = existingBarcode.replaceAll(RegExp(r'\s+'), '');
          if (existingBarcode == scannedBarcode ||
              existingCompact == scannedCompact) {
            found = p;
            break;
          }
        }

        if (found != null) {
          setState(() {
            nameController.text = found!.name;
          });
        }
      }
    }

    @override
    Widget build(BuildContext context) {
      _loadInitialDataIfNeeded(context);
      final settings = ref.watch(settingsProvider);
      final isRestaurantMode = settings.businessType == 'restaurant';
      final activeShifts = ref.watch(shiftsProvider).where((s) => s.status == 'Active').toList();

      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: Text(
            _isEditMode ? (isRestaurantMode ? "Edit Item" : "Edit Product") : (isRestaurantMode ? "Add New Item" : "Add New Product"),
            style: const TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              onPressed: () => context.pop(),
              icon: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Color(0xFF64748B), size: 20),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: _isUploadingImage
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text("Uploading image...", style: TextStyle(color: Colors.grey)),
                  ],
                ),
              )
            : Form(
                key: _formKey,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          // Common Fields
                          _buildSectionLabel(isRestaurantMode ? "Item Name *" : "Product Name *"),
                          _buildCustomTextField(nameController, isRestaurantMode ? "e.g., Masala Dosa" : "e.g., Milk"),

                          _buildSectionLabel("Category *"),
                          _buildCustomTextField(
                            categoryController,
                            "Select category",
                            readOnly: true,
                            onTap: _showCategorySelectorBottomSheet,
                            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
                          ),

                          _buildSectionLabel(isRestaurantMode ? "Selling Price (₹) *" : "Price (₹) *"),
                          _buildCustomTextField(priceController, "0.00", isNumber: true),

                          // Item Image Picker (Shown if images are enabled under Settings)
                          if (settings.enableItemImages) ...[
                            _buildSectionLabel("Item Image (Optional)"),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: _pickImage,
                                  child: Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.black12),
                                    ),
                                    child: _imageFile != null
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(11),
                                            child: Image.file(_imageFile!, fit: BoxFit.cover),
                                          )
                                        : _imageUrl != null
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(11),
                                                child: CachedNetworkImage(
                                                  imageUrl: _imageUrl!,
                                                  fit: BoxFit.cover,
                                                  fadeInDuration: const Duration(milliseconds: 200),
                                                  memCacheWidth: 400,
                                                  maxWidthDiskCache: 1200,
                                                  placeholder: (context, url) => Container(
                                                    color: Colors.grey[100],
                                                    child: const Center(
                                                      child: SizedBox(
                                                        width: 20,
                                                        height: 20,
                                                        child: CircularProgressIndicator(strokeWidth: 2),
                                                      ),
                                                    ),
                                                  ),
                                                  errorWidget: (context, url, error) => Container(
                                                    color: Colors.grey[100],
                                                    child: const Icon(Icons.broken_image, color: Colors.grey),
                                                  ),
                                                ),
                                              )
                                            : const Icon(Icons.add_a_photo_outlined, color: Colors.grey),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    _imageFile != null
                                        ? "New image selected"
                                        : _imageUrl != null
                                            ? "Current product photo"
                                            : "Upload item picture for visual quick add grid.",
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // Mode Specific Fields
                          if (isRestaurantMode) ...[
                            // Restaurant Mode Fields
                            _buildSectionLabel("Preparation Time (minutes)"),
                            _buildCustomTextField(prepTimeController, "e.g., 10", isNumber: true),

                            _buildSectionLabel("Veg / Non-Veg"),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                ChoiceChip(
                                  label: const Text("Veg"),
                                  selected: _isVeg,
                                  onSelected: (val) {
                                    if (val) setState(() => _isVeg = true);
                                  },
                                  selectedColor: Colors.green.shade100,
                                  labelStyle: TextStyle(color: _isVeg ? Colors.green[800] : Colors.black87),
                                ),
                                const SizedBox(width: 12),
                                ChoiceChip(
                                  label: const Text("Non-Veg"),
                                  selected: !_isVeg,
                                  onSelected: (val) {
                                    if (val) setState(() => _isVeg = false);
                                  },
                                  selectedColor: Colors.red.shade100,
                                  labelStyle: TextStyle(color: !_isVeg ? Colors.red[800] : Colors.black87),
                                ),
                              ],
                            ),

                            _buildSectionLabel("Description"),
                            _buildCustomTextField(descriptionController, "Write details, ingredients, etc.", isRequired: false),

                            _buildSectionLabel("Display Order"),
                            _buildCustomTextField(displayOrderController, "0", isNumber: true),

                            // Assign Shift Section
                            _buildSectionLabel("Assign Shift"),
                            CheckboxListTile(
                              title: const Text("Available All Shifts"),
                              value: _availableAllDay,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _availableAllDay = val;
                                    if (val) {
                                      _selectedShiftIds.clear();
                                    }
                                  });
                                }
                              },
                            ),
                            if (!_availableAllDay) ...[
                              const SizedBox(height: 8),
                              const Text("Select Active shifts:", style: TextStyle(fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 8),
                              activeShifts.isEmpty
                                  ? const Text("No shifts configured under Settings.", style: TextStyle(color: Colors.redAccent, fontSize: 12))
                                  : Wrap(
                                      spacing: 8,
                                      children: activeShifts.map((s) {
                                        final isSelected = _selectedShiftIds.contains(s.id);
                                        return FilterChip(
                                          label: Text(s.name),
                                          selected: isSelected,
                                          onSelected: (val) {
                                            setState(() {
                                              if (val) {
                                                _selectedShiftIds.add(s.id);
                                              } else {
                                                _selectedShiftIds.remove(s.id);
                                              }
                                            });
                                          },
                                        );
                                      }).toList(),
                                    ),
                            ],
                          ] else ...[
                            // Retail Mode Fields
                            _buildSectionLabel("Barcode"),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildCustomTextField(barcodeController, "1234567890", readOnly: _isEditMode, isRequired: false),
                                ),
                                if (!_isEditMode) ...[
                                  const SizedBox(width: 12),
                                  _buildScannerButton(),
                                ],
                              ],
                            ),

                            _buildSectionLabel("Stock (Optional)"),
                            _buildCustomTextField(stockController, "0", isNumber: true, isRequired: false),

                            _buildSectionLabel("Opening Stock"),
                            _buildCustomTextField(openingStockController, "0", isNumber: true, isRequired: false),

                            _buildSectionLabel("Supplier"),
                            _buildCustomTextField(supplierController, "e.g., ABC Ltd", isRequired: false),

                            _buildSectionLabel("Purchase Price (₹)"),
                            _buildCustomTextField(purchasePriceController, "0.00", isNumber: true, isRequired: false),

                            _buildSectionLabel("Warehouse"),
                            _buildCustomTextField(warehouseController, "e.g., Main Warehouse", isRequired: false),

                            _buildSectionLabel("Shelf"),
                            _buildCustomTextField(shelfController, "e.g., Aisle 4", isRequired: false),
                          ],

                          const SizedBox(height: 16),
                          _buildSectionLabel("Status"),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              ChoiceChip(
                                label: const Text("Active"),
                                selected: _status == 'Active',
                                onSelected: (val) {
                                  if (val) setState(() => _status = 'Active');
                                },
                                selectedColor: const Color(0xff5C56E1).withOpacity(0.15),
                                labelStyle: TextStyle(
                                  color: _status == 'Active' ? const Color(0xff5C56E1) : Colors.black87,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 12),
                              ChoiceChip(
                                label: const Text("Inactive"),
                                selected: _status == 'Inactive',
                                onSelected: (val) {
                                  if (val) setState(() => _status = 'Inactive');
                                },
                                selectedColor: Colors.red.shade100,
                                labelStyle: TextStyle(
                                  color: _status == 'Inactive' ? Colors.red[800] : Colors.black87,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),

                    // Fixed Bottom Button
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: GestureDetector(
                        onTap: _saveProduct,
                        child: Container(
                          height: 56,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xff5C56E1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isEditMode ? Icons.save_outlined : Icons.add,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isEditMode 
                                    ? (isRestaurantMode ? "Update Item" : "Update Product") 
                                    : (isRestaurantMode ? "Add Item" : "Add Product"),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      );
    }

    Widget _buildSectionLabel(String label) {
      return Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      );
    }

    Widget _buildCustomTextField(TextEditingController controller, String hint,
        {bool isNumber = false, bool readOnly = false, bool isRequired = true, Widget? suffixIcon, VoidCallback? onTap}) {
      return TextFormField(
        controller: controller,
        readOnly: readOnly,
        onTap: onTap,
        style: const TextStyle(color: Color(0xFF1E293B), fontSize: 15),
        keyboardType: isNumber
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          suffixIcon: suffixIcon,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.transparent),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xff5C56E1), width: 1),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.redAccent, width: 1),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.redAccent, width: 1),
          ),
        ),
        validator: isRequired ? (v) => v == null || v.isEmpty ? "Required" : null : null,
      );
    }

    Widget _buildScannerButton() {
      return GestureDetector(
        onTap: _scanBarcode,
        child: Container(
          height: 52,
          width: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFE0E7FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.qr_code_scanner, color: Color(0xFF6366F1)),
        ),
      );
    }

    String _normalizeCategoryName(String input) {
      return input.trim().replaceAll(RegExp(r'\s+'), ' ');
    }

    void _showCategorySelectorBottomSheet() {
      final products = ref.read(productViewModelProvider);
      final rawCategories = products
          .map((p) => _normalizeCategoryName(p.category))
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList();

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) {
          String searchQuery = "";
          return StatefulBuilder(
            builder: (context, setModalState) {
              final Map<String, String> uniqueCategoriesMap = {};
              
              for (final cat in rawCategories) {
                final normalizedKey = cat.toLowerCase();
                if (!uniqueCategoriesMap.containsKey(normalizedKey)) {
                  uniqueCategoriesMap[normalizedKey] = cat;
                }
              }
              
              for (final cat in _sessionCategories) {
                final normalizedKey = _normalizeCategoryName(cat).toLowerCase();
                if (!uniqueCategoriesMap.containsKey(normalizedKey)) {
                  uniqueCategoriesMap[normalizedKey] = cat;
                }
              }

              final List<String> allUniqueCategories = uniqueCategoriesMap.values.toList();
              allUniqueCategories.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

              final filteredCategories = allUniqueCategories
                  .where((c) => c.toLowerCase().contains(searchQuery.toLowerCase()))
                  .toList();

              return Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                  left: 20,
                  right: 20,
                  top: 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Select Category",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      onChanged: (val) {
                        setModalState(() {
                          searchQuery = val;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: "Search categories",
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xff5C56E1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.4,
                      ),
                      child: filteredCategories.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: Text(
                                  "No categories found",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredCategories.length,
                              separatorBuilder: (context, index) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final cat = filteredCategories[index];
                                final isSelected = categoryController.text == cat;
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    cat,
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? const Color(0xff5C56E1) : const Color(0xFF1E293B),
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(Icons.check, color: Color(0xff5C56E1))
                                      : null,
                                  onTap: () {
                                    setState(() {
                                      categoryController.text = cat;
                                    });
                                    Navigator.pop(context);
                                  },
                                );
                              },
                            ),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.add_circle_outline, color: Color(0xff5C56E1)),
                        title: const Text(
                          "Add New Category",
                          style: TextStyle(
                            color: Color(0xff5C56E1),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showAddNewCategoryDialog(rawCategories);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              );
            },
          );
        },
      );
    }

    void _showAddNewCategoryDialog(List<String> existingCategories) {
      final newCategoryController = TextEditingController();
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text("Add New Category"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Category Name",
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: newCategoryController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: "e.g., Breakfast",
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xff5C56E1)),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff5C56E1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  final text = newCategoryController.text;
                  final normalized = _normalizeCategoryName(text);
                  if (normalized.isEmpty) return;

                  final allCategories = {
                    ...existingCategories,
                    ..._sessionCategories,
                  };

                  String finalName = normalized;
                  for (var cat in allCategories) {
                    if (cat.toLowerCase() == normalized.toLowerCase()) {
                      finalName = cat;
                      break;
                    }
                  }

                  if (!allCategories.contains(finalName)) {
                    setState(() {
                      _sessionCategories.add(finalName);
                    });
                  }

                  setState(() {
                    categoryController.text = finalName;
                  });

                  Navigator.pop(context);
                },
                child: const Text("Add Category", style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      );
    }
  }
