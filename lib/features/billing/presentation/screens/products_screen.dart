import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/features/billing/presentation/screens/import_product_dailog.dart';
import 'package:pos_bill/features/billing/viewmodels/product_viewmodel.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
import 'package:pos_bill/features/setting/viewmodels/shifts_view_model.dart';
import 'package:pos_bill/features/setting/models/shift_model.dart';
import 'package:pos_bill/features/domain/product_model.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String? _selectedCategoryFilter;
  final Set<String> _updatingItemIds = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(settingsProvider.notifier).ensureLoaded();
      }
    });
  }

  Future<void> _handleToggleStatus(ProductModel product) async {
    final itemId = product.id;
    if (_updatingItemIds.contains(itemId)) return;

    final targetIsActive = !product.isActive;

    setState(() {
      _updatingItemIds.add(itemId);
    });

    final success = await ref
        .read(productViewModelProvider.notifier)
        .toggleItemStatus(itemId, targetIsActive);

    if (mounted) {
      setState(() {
        _updatingItemIds.remove(itemId);
      });

      if (success) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              targetIsActive
                  ? 'Item Activated Successfully'
                  : 'Item marked as Inactive',
            ),
            backgroundColor:
                targetIsActive ? const Color(0xFF10B981) : const Color(0xFF64748B),
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to update item status. Please try again.'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _showDeleteDialog(
      BuildContext context, WidgetRef ref, String productId) {
    final isRestaurant =
        ref.read(settingsProvider).businessType == 'restaurant';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isRestaurant ? "Delete Item" : "Delete Product"),
        content: const Text("Are you sure you want to remove this item?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              ref
                  .read(productViewModelProvider.notifier)
                  .deleteProduct(productId);
              Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showFilterModal(BuildContext context, List<String> categories) {
    final currentStatusFilter =
        ref.read(productViewModelProvider.notifier).statusFilter;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Filter Items",
                        style:
                            TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      if (_selectedCategoryFilter != null ||
                          currentStatusFilter != 'All')
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedCategoryFilter = null;
                            });
                            ref
                                .read(productViewModelProvider.notifier)
                                .setStatusFilter('All');
                            Navigator.pop(context);
                          },
                          child: const Text("Reset All"),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Status",
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['All', 'Active', 'Inactive'].map((statusOption) {
                      final isSelected = currentStatusFilter == statusOption;
                      return ChoiceChip(
                        label: Text(
                            statusOption == 'All' ? 'All Statuses' : statusOption),
                        selected: isSelected,
                        selectedColor: const Color(0xffEEF0FF),
                        labelStyle: TextStyle(
                          color: isSelected
                              ? const Color(0xff6C63FF)
                              : const Color(0xff475569),
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            ref
                                .read(productViewModelProvider.notifier)
                                .setStatusFilter(statusOption);
                            setModalState(() {});
                            setState(() {});
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Category",
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text("All Categories"),
                        selected: _selectedCategoryFilter == null,
                        onSelected: (selected) {
                          setState(() {
                            _selectedCategoryFilter = null;
                          });
                          Navigator.pop(context);
                        },
                      ),
                      ...categories.map((category) {
                        return ChoiceChip(
                          label: Text(category),
                          selected: _selectedCategoryFilter == category,
                          onSelected: (selected) {
                            setState(() {
                              _selectedCategoryFilter =
                                  selected ? category : null;
                            });
                            Navigator.pop(context);
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _getShiftBadgeText(ProductModel product, List<ShiftModel> activeShifts) {
    if (product.availableAllDay || product.shiftIds.isEmpty) {
      return "All Day";
    }
    final matchedNames = activeShifts
        .where((s) => product.shiftIds.contains(s.id))
        .map((s) => s.name)
        .toList();
    if (matchedNames.isEmpty) {
      return "All Day";
    }
    return matchedNames.join(", ");
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(productViewModelProvider.notifier);
    final allProducts = ref.watch(productViewModelProvider);
    final isEmployeeMode = EmployeeSession.isActive;
    final settings = ref.watch(settingsProvider);
    final isRestaurant = settings.businessType == 'restaurant';
    final activeShifts = ref.watch(shiftsProvider);

    // Products Screen is for item management only: Always display every item in the database, never filtered by shift
    List<ProductModel> filteredList = viewModel.allManagementProducts;
    if (_selectedCategoryFilter != null && _selectedCategoryFilter!.isNotEmpty) {
      filteredList = filteredList
          .where((p) => p.category == _selectedCategoryFilter)
          .toList();
    }

    bool isLoading = false;
    try {
      isLoading = (viewModel as dynamic).isLoading == true;
    } catch (_) {}

    // Calculate Summary Stats
    final totalItems = allProducts.length;
    final totalValue = allProducts.fold<double>(
      0,
      (sum, item) =>
          sum + (item.price * (isRestaurant ? 1 : (item.stock > 0 ? item.stock : 1))),
    );
    final categories = allProducts
        .map((p) => p.category)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    final categoriesCount = categories.length;
    final lowStockCount = allProducts
        .where((p) => p.lowStock || (!isRestaurant && p.stock <= 5))
        .length;

    return Scaffold(
      backgroundColor: const Color(0xffF6F7FB),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Row (Title + Subtitle + Filter Pill)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRestaurant ? "Items" : "Products",
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isRestaurant
                                ? "Manage your shop items"
                                : "Manage your shop products",
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () => _showFilterModal(context, categories),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xffEEF0FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: _selectedCategoryFilter != null
                                    ? const Color(0xff6C63FF)
                                    : const Color(0xffE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.tune_rounded,
                                  size: 16, color: Color(0xff6C63FF)),
                              const SizedBox(width: 6),
                              Text(
                                _selectedCategoryFilter ?? "Filter",
                                style: const TextStyle(
                                  color: Color(0xff6C63FF),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Metrics / Summary Stats Card Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildMetricItem(
                            icon: Icons.inventory_2_outlined,
                            iconBg: const Color(0xffEEF0FF),
                            iconColor: const Color(0xff6C63FF),
                            value: "$totalItems",
                            label: "Total Items",
                          ),
                        ),
                        Container(width: 1, height: 28, color: Colors.grey.shade200),
                        Expanded(
                          child: _buildMetricItem(
                            icon: Icons.local_offer_outlined,
                            iconBg: const Color(0xffE8F5E9),
                            iconColor: Colors.green.shade700,
                            value: "₹${totalValue.toInt()}",
                            label: "Total Value",
                          ),
                        ),
                        Container(width: 1, height: 28, color: Colors.grey.shade200),
                        Expanded(
                          child: _buildMetricItem(
                            icon: Icons.grid_view_outlined,
                            iconBg: const Color(0xffFFF3E0),
                            iconColor: Colors.orange.shade700,
                            value: "$categoriesCount",
                            label: "Categories",
                          ),
                        ),
                        if (!isRestaurant) ...[
                          Container(width: 1, height: 28, color: Colors.grey.shade200),
                          Expanded(
                            child: _buildMetricItem(
                              icon: Icons.format_list_bulleted_outlined,
                              iconBg: const Color(0xffE3F2FD),
                              iconColor: Colors.blue.shade700,
                              value: "$lowStockCount",
                              label: "Low Stock",
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Search Bar and Filter Icon Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xffE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded,
                                  color: Color(0xff94A3B8), size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  onChanged: (value) =>
                                      viewModel.updateSearchQuery(value),
                                  decoration: InputDecoration(
                                    hintText: isRestaurant
                                        ? "Search products by name, category..."
                                        : "Search products by name, category...",
                                    hintStyle: const TextStyle(
                                        color: Color(0xff94A3B8), fontSize: 13),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _showFilterModal(context, categories),
                        child: Container(
                          height: 48,
                          width: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xffEEF0FF),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.tune_rounded,
                              color: Color(0xff6C63FF), size: 20),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Product List
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                          onRefresh: () async {
                            await ref
                                .read(productViewModelProvider.notifier)
                                .loadProducts();
                          },
                          child: filteredList.isEmpty
                              ? ListView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    const SizedBox(height: 80),
                                    Center(
                                      child: Text(
                                        isRestaurant
                                            ? "No matching items found"
                                            : "No matching products found",
                                        style:
                                            const TextStyle(color: Colors.grey),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                      20, 4, 20, 160),
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  itemCount: filteredList.length + 1,
                                  itemBuilder: (context, index) {
                                    if (index == filteredList.length) {
                                      // Footer link "Can't find a product? Import from file >"
                                      return Padding(
                                        padding:
                                            const EdgeInsets.symmetric(
                                                vertical: 16),
                                        child: Center(
                                          child: GestureDetector(
                                            onTap: () {
                                              showDialog(
                                                context: context,
                                                builder: (context) =>
                                                    const ImportProductsDialog(),
                                              );
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 10),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                    color:
                                                        Colors.grey.shade200),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                      Icons.note_alt_outlined,
                                                      size: 16,
                                                      color: Color(0xff6C63FF)),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    isRestaurant
                                                        ? "Can't find an item? "
                                                        : "Can't find a product? ",
                                                    style: const TextStyle(
                                                        color: Colors.grey,
                                                        fontSize: 12),
                                                  ),
                                                  const Text(
                                                    "Import from file >",
                                                    style: TextStyle(
                                                      color: Color(0xff6C63FF),
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }

                                    final product = filteredList[index];
                                    final shiftText =
                                        _getShiftBadgeText(product, activeShifts);
                                    final isAllDay = product.availableAllDay ||
                                        product.shiftIds.isEmpty;
                                    final isUpdatingThisCard =
                                        _updatingItemIds.contains(product.id);

                                    return ProductCard(
                                      name: product.name,
                                      barcode: product.barcode,
                                      price: product.price.toString(),
                                      stock: product.stock.toString(),
                                      category: product.category,
                                      lowStock: product.lowStock,
                                      canDelete: !isEmployeeMode,
                                      image: product.image,
                                      showImage: settings.enableItemImages,
                                      businessType: settings.businessType,
                                      shiftBadgeText: shiftText,
                                      availableAllDay: isAllDay,
                                      isActive: product.isActive,
                                      isUpdating: isUpdatingThisCard,
                                      onToggleStatus: (val) =>
                                          _handleToggleStatus(product),
                                      onEdit: () async {
                                        await context.push(
                                          '/products-add',
                                          extra: product,
                                        );
                                        await ref
                                            .read(
                                                productViewModelProvider.notifier)
                                            .loadProducts();
                                      },
                                      onDelete: () => _showDeleteDialog(
                                          context, ref, product.id),
                                    );
                                  },
                                ),
                        ),
                ),
              ],
            ),

            /// FLOATING BOTTOM ACTION BAR
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) =>
                                const ImportProductsDialog(),
                          );
                        },
                        child: _buildBtn(
                          Icons.upload_outlined,
                          isRestaurant ? "Import Items" : "Import Products",
                          const Color(0xffF1F5F9),
                          const Color(0xff334155),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          await context.push('/products-add');
                          await ref
                              .read(productViewModelProvider.notifier)
                              .loadProducts();
                        },
                        child: _buildBtn(
                          Icons.add,
                          isRestaurant ? "Add Item" : "Add Product",
                          null,
                          Colors.white,
                          isGradient: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 15, color: iconColor),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBtn(IconData icon, String label, Color? color, Color textColor,
      {bool isGradient = false}) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: color,
        gradient: isGradient
            ? const LinearGradient(
                colors: [Color(0xff6C63FF), Color(0xff8B5CF6)])
            : null,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isGradient
            ? [
                BoxShadow(
                  color: const Color(0xff6C63FF).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: textColor, size: 18),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
                color: textColor, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class ProductCard extends StatelessWidget {
  final String name, barcode, price, stock, category;
  final bool lowStock;
  final bool canDelete;
  final String? image;
  final bool showImage;
  final String businessType;
  final String shiftBadgeText;
  final bool availableAllDay;
  final bool isActive;
  final bool isUpdating;
  final ValueChanged<bool> onToggleStatus;
  final VoidCallback onEdit, onDelete;

  const ProductCard({
    super.key,
    required this.name,
    required this.barcode,
    required this.price,
    required this.stock,
    required this.category,
    required this.lowStock,
    required this.canDelete,
    this.image,
    this.showImage = true,
    this.businessType = 'retail',
    this.shiftBadgeText = 'All Day',
    this.availableAllDay = true,
    this.isActive = true,
    this.isUpdating = false,
    required this.onToggleStatus,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isRestaurant = businessType == 'restaurant';
    final hasImage = showImage && image != null && image!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isActive ? Colors.white : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive ? const Color(0xffF1F5F9) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Product Image (Square Rounded) with 40% opacity when inactive
          Opacity(
            opacity: isActive ? 1.0 : 0.4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: hasImage
                  ? CachedNetworkImage(
                      imageUrl: image!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      fadeInDuration: const Duration(milliseconds: 200),
                      memCacheWidth: 400,
                      maxWidthDiskCache: 1200,
                      placeholder: (context, url) => Container(
                        width: 80,
                        height: 80,
                        color: const Color(0xffF8FAFC),
                        child: const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        width: 80,
                        height: 80,
                        color: const Color(0xffEEF0FF),
                        child: const Icon(Icons.fastfood,
                            color: Color(0xff6C63FF), size: 32),
                      ),
                    )
                  : Container(
                      width: 80,
                      height: 80,
                      color: const Color(0xffEEF0FF),
                      child: const Icon(Icons.fastfood,
                          color: Color(0xff6C63FF), size: 32),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          // Product Details (Middle Column)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isActive
                        ? const Color(0xFF1E293B)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 4),
                // Category Chip & Assigned Shift Badge Row
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xffEEF0FF)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        category,
                        style: TextStyle(
                          color: isActive
                              ? const Color(0xff6C63FF)
                              : const Color(0xFF94A3B8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: availableAllDay
                            ? const Color(0xffF1F5F9)
                            : const Color(0xffFFF7ED),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: availableAllDay
                              ? const Color(0xffCBD5E1)
                              : const Color(0xffFED7AA),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            availableAllDay
                                ? Icons.schedule_rounded
                                : Icons.wb_twilight_rounded,
                            size: 11,
                            color: availableAllDay
                                ? const Color(0xff475569)
                                : const Color(0xffEA580C),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            shiftBadgeText,
                            style: TextStyle(
                              color: availableAllDay
                                  ? const Color(0xff334155)
                                  : const Color(0xffC2410C),
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Price
                Text(
                  "₹$price",
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: isActive
                        ? const Color(0xff6C63FF)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                if (!isRestaurant && barcode.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    "Barcode: $barcode",
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Status Badge + Toggle Switch + Action Buttons Column (Right Column)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Dynamic Status Badge (Green Active vs Red Inactive)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: !isActive
                      ? const Color(0xFFFEF2F2)
                      : (lowStock && !isRestaurant
                          ? const Color(0xffFFF7ED)
                          : const Color(0xffF0FDF4)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: !isActive
                        ? const Color(0xFFFECACA)
                        : (lowStock && !isRestaurant
                            ? const Color(0xFFFED7AA)
                            : const Color(0xFFBBF7D0)),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: !isActive
                            ? const Color(0xFFDC2626)
                            : (lowStock && !isRestaurant
                                ? Colors.orange
                                : Colors.green),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      !isActive
                          ? "Inactive"
                          : (lowStock && !isRestaurant ? "Low Stock" : "Active"),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: !isActive
                            ? const Color(0xFFDC2626)
                            : (lowStock && !isRestaurant
                                ? Colors.orange.shade800
                                : Colors.green.shade700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Modern Animated Toggle Switch with per-card loading indicator
              isUpdating
                  ? const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFF6C63FF)),
                        ),
                      ),
                    )
                  : Transform.scale(
                      scale: 0.85,
                      child: Switch(
                        value: isActive,
                        onChanged: isUpdating ? null : onToggleStatus,
                        activeThumbColor: const Color(0xFF10B981),
                        activeTrackColor: const Color(0xFFA7F3D0),
                        inactiveThumbColor: const Color(0xFF94A3B8),
                        inactiveTrackColor: const Color(0xFFE2E8F0),
                      ),
                    ),
              const SizedBox(height: 6),
              // Action Icon Buttons (Edit & Delete) - disabled during update
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: isUpdating ? null : onEdit,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xffF1F0FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.edit_outlined,
                          color: Color(0xff6C63FF), size: 18),
                    ),
                  ),
                  if (canDelete) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: isUpdating ? null : onDelete,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xffFFEBEE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.delete_outline_rounded,
                            color: Colors.red, size: 18),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
