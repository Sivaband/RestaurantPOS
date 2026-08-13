import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/billing/models/cart_item_model.dart';
import 'package:pos_bill/features/billing/models/product_model.dart' as billing;
import 'package:pos_bill/features/domain/product_model.dart' as domain;
import 'package:pos_bill/features/setting/models/settings_model.dart';
import 'package:pos_bill/features/setting/models/shift_model.dart';

import 'parked_bills_sheet.dart';
import 'package:pos_bill/features/billing/presentation/screens/products_screen.dart';
import 'package:pos_bill/features/billing/presentation/screens/reports_screen.dart';
import 'package:pos_bill/features/billing/viewmodels/navigation_viewmodel.dart';
import 'package:pos_bill/features/billing/viewmodels/product_viewmodel.dart';
import 'package:pos_bill/core/services/barcode_scanner_screen.dart';
import 'package:pos_bill/core/services/voice_command_screen.dart';
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
import 'package:pos_bill/features/setting/view/more_options_screen.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
import 'package:pos_bill/features/setting/viewmodels/shifts_view_model.dart';
import 'package:pos_bill/core/printer/printer_manager.dart';

class HomeBilling extends ConsumerWidget {
  final String? selectedShopId;
  final String? selectedShopName;
  final bool isEmployeeMode;

  const HomeBilling({
    super.key,
    this.selectedShopId,
    this.selectedShopName,
    this.isEmployeeMode = false,
  });

  int _tabIndexFromQuery(String? tab) {
    switch (tab) {
      case 'products':
        return 1;
      case 'reports':
        return 2;
      case 'more':
        return 3;
      case 'billing':
      default:
        return 0;
    }
  }

  String _tabQueryFromIndex(int index) {
    switch (index) {
      case 1:
        return 'products';
      case 2:
        return 'reports';
      case 3:
        return 'more';
      default:
        return 'billing';
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    ref.read(cartProvider.notifier).bindToShop(null);
    await SupabaseRepository().signOut();
    EmployeeSession.clear();
    ShopSession.clear();
    if (context.mounted) {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storedIndex = ref.read(navigationProvider);
    final state = GoRouterState.of(context);
    final queryTab = state.uri.queryParameters['tab'];

    final fullPages = [
      BillingHome(
        shopName: selectedShopName ?? '',
        shopId: selectedShopId ?? ShopSession.selectedShopId,
      ),
      const ProductsScreen(),
      const ReportsScreen(),
      const MoreOptionsScreen(),
    ];

    const fullItems = [
      BottomNavigationBarItem(
        icon: Icon(Icons.shopping_cart_outlined),
        label: "Billing",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.inventory_2_outlined),
        label: "Products",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.show_chart),
        label: "Reports",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.more_horiz),
        label: "More",
      ),
    ];

    const employeeItems = [
      BottomNavigationBarItem(
        icon: Icon(Icons.shopping_cart_outlined),
        label: "Billing",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.inventory_2_outlined),
        label: "Products",
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.logout),
        label: "Logout",
      ),
    ];

    final pages = isEmployeeMode ? fullPages.sublist(0, 2) : fullPages;
    final items = isEmployeeMode ? employeeItems : fullItems;
    final queriedIndex = _tabIndexFromQuery(queryTab);
    final boundedQueriedIndex = queriedIndex >= pages.length ? 0 : queriedIndex;
    final safeStoredIndex = storedIndex >= pages.length ? 0 : storedIndex;
    final activeIndex =
        queryTab == null ? safeStoredIndex : boundedQueriedIndex;

    if (queryTab == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final extra = {
          'shopId': selectedShopId ?? ShopSession.selectedShopId,
          'shopName': selectedShopName ?? ShopSession.selectedShopName,
          'isEmployeeMode': isEmployeeMode,
        };
        context.replace('/billing-home?tab=${_tabQueryFromIndex(activeIndex)}',
            extra: extra);
      });
    } else if (boundedQueriedIndex != safeStoredIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(navigationProvider.notifier).changeIndex(boundedQueriedIndex);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xffF6F7FB),
      body: IndexedStack(index: activeIndex, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.white,
        currentIndex: activeIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xff6C63FF),
        unselectedItemColor: Colors.grey.shade800,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        onTap: (i) {
          if (isEmployeeMode && i == 2) {
            _logout(context, ref);
            return;
          }

          if (i == activeIndex) return;

          ref.read(navigationProvider.notifier).changeIndex(i);
          final targetTab = _tabQueryFromIndex(i);
          final extra = {
            'shopId': selectedShopId ?? ShopSession.selectedShopId,
            'shopName': selectedShopName ?? ShopSession.selectedShopName,
            'isEmployeeMode': isEmployeeMode,
          };
          context.go('/billing-home?tab=$targetTab', extra: extra);
        },
        items: items,
      ),
    );
  }
}

class BillingHome extends ConsumerStatefulWidget {
  final String shopName; // ✅ Add this to receive the name
  final String? shopId;

  const BillingHome({super.key, required this.shopName, this.shopId});

  @override
  ConsumerState<BillingHome> createState() => _BillingHomeState();
}

class _BillingHomeState extends ConsumerState<BillingHome> {
  final TextEditingController searchController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  bool showSearchPanel = false;
  bool _isCartExpanded = true;
  String? _boundCartScopeKey;
  String _selectedCategory = 'All Items';

  String? get _activeShopId => widget.shopId ?? ShopSession.selectedShopId;
  String get _activeIdentityKey {
    final employeeId = EmployeeSession.employeeId;
    if (employeeId != null && employeeId.isNotEmpty) {
      return 'emp:$employeeId';
    }

    final userId = SupabaseRepository().currentUser?.id;
    if (userId != null && userId.isNotEmpty) {
      return 'user:$userId';
    }

    return 'anon';
  }

  String get _activeCartScopeKey =>
      '${_activeShopId ?? 'no-shop'}|$_activeIdentityKey';

  void _bindCartScopeDeferred(String? scopeKey) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(cartProvider.notifier).bindToShop(scopeKey);
    });
  }

  @override
  void initState() {
    super.initState();
    _boundCartScopeKey = _activeCartScopeKey;
    _bindCartScopeDeferred(_boundCartScopeKey);
    Future.microtask(() {
      if (mounted) {
        ref.read(settingsProvider.notifier).ensureLoaded();
      }
    });
  }

  Future<void> _attemptPrinterReconnect() async {
    final manager = PrinterManager.instance;
    if (manager.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text("Printer is connected: ${manager.selectedPrinter?.name}"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (manager.selectedPrinter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text("No saved printer. Please configure one in diagnostics."),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Connecting..."),
        duration: Duration(milliseconds: 800),
        behavior: SnackBarBehavior.floating,
      ),
    );

    final success = await manager.reconnect();
    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text("Printer connected: ${manager.selectedPrinter?.name}"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Reconnection failed. Ensure printer is turned ON."),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  void didUpdateWidget(covariant BillingHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentScopeKey = _activeCartScopeKey;
    if (_boundCartScopeKey != currentScopeKey) {
      _boundCartScopeKey = currentScopeKey;
      _bindCartScopeDeferred(_boundCartScopeKey);
    }
  }

  Future<void> _persistCartForCheckout({
    required String shopId,
    required List<CartItem> items,
  }) async {
    try {
      await SupabaseRepository().createCart(
        shopId: shopId,
        items: items,
      );
      ref.read(productViewModelProvider.notifier).loadProducts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save cart: $e')),
      );
    }
  }

  void toggleSearch() {
    setState(() {
      showSearchPanel = !showSearchPanel;
    });
  }

  Future<void> _scanAndAddToCart(BuildContext context) async {
    final scannedBarcode = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
    );

    if (scannedBarcode == null || scannedBarcode.isEmpty) {
      return;
    }

    final products = ref.read(productViewModelProvider);
    final matchingProduct = products.firstWhere(
      (p) => p.barcode == scannedBarcode,
      orElse: () => domain.ProductModel(
        name: '',
        price: 0,
        stock: 0,
        category: '',
        id: '',
        lowStock: false,
        barcode: '',
      ),
    );

    if (matchingProduct.name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Product not found for scanned barcode'),
            backgroundColor: Colors.red),
      );
      return;
    }

    final isRestaurant =
        ref.read(settingsProvider).businessType == 'restaurant';

    if (!isRestaurant && matchingProduct.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Product is out of stock'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    ref.read(cartProvider.notifier).addProduct(
          billing.ProductModel(
            id: matchingProduct.id,
            name: matchingProduct.name,
            price: matchingProduct.price,
            stock: matchingProduct.stock,
            category: matchingProduct.category,
            lowStock: matchingProduct.lowStock,
            quantity: 1,
          ),
        );
    if (!isRestaurant) {
      ref
          .read(productViewModelProvider.notifier)
          .decrementStock(matchingProduct.id);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${matchingProduct.name} added to cart')),
    );
  }

  Widget _headerActionButton({
    required IconData icon,
    required String label,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xffE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _holdCurrentBill() async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Cart is empty. Add items before holding bill.')),
      );
      return;
    }

    final shopId = ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No shop selected. Please select a shop first.')),
      );
      return;
    }

    try {
      await SupabaseRepository().parkBill(
        shopId: shopId,
        items: cart,
      );
      ref.read(cartProvider.notifier).clearCart();
      ref.read(productViewModelProvider.notifier).loadProducts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bill parked successfully.')),
      );
      _showParkedBills(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to park bill: $e')),
      );
    }
  }

  Future<void> _deleteCartItem(CartItem item) async {
    final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
    final isRestaurant =
        ref.read(settingsProvider).businessType == 'restaurant';

    if (!isRestaurant) {
      for (int i = 0; i < item.quantity; i++) {
        ref
            .read(productViewModelProvider.notifier)
            .incrementStock(item.productId);
      }
    }

    ref.read(cartProvider.notifier).removeItem(item.id);
    final updatedItems = List<CartItem>.from(ref.read(cartProvider));

    if (shopId == null || shopId.isEmpty) return;

    if (updatedItems.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cart is empty'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    await _persistCartForCheckout(shopId: shopId, items: updatedItems);
  }

  Future<void> _shopLogout(BuildContext context) async {
    ref.read(cartProvider.notifier).bindToShop(null);
    ShopSession.clear();
    if (!mounted) return;
    context.go('/shops');
  }

  IconData _getCategoryIcon(String categoryName) {
    categoryName = categoryName.trim().toLowerCase();
    if (categoryName.contains('all')) return Icons.grid_view_outlined;
    if (categoryName.contains('breakfast')) return Icons.wb_sunny_outlined;
    if (categoryName.contains('beverage') ||
        categoryName.contains('drink') ||
        categoryName.contains('coffee') ||
        categoryName.contains('tea')) {
      return Icons.local_cafe_outlined;
    }
    if (categoryName.contains('meal') ||
        categoryName.contains('lunch') ||
        categoryName.contains('dinner') ||
        categoryName.contains('food')) {
      return Icons.flatware_outlined;
    }
    if (categoryName.contains('snack')) return Icons.fastfood_outlined;
    if (categoryName.contains('dessert') || categoryName.contains('sweet'))
      return Icons.cake_outlined;
    return Icons.restaurant;
  }

  void _showShiftSelectionDialog(
      BuildContext context, List<ShiftModel> shifts, ShopSettings settings) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Select Active Shift"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: shifts.where((s) => s.status == 'Active').map((s) {
            return ListTile(
              title: Text(s.name),
              subtitle: Text("${s.startTime} - ${s.endTime}"),
              onTap: () {
                ref.read(settingsProvider.notifier).saveShopConfiguration(
                      businessType: settings.businessType,
                      enableShiftMenu: settings.enableShiftMenu,
                      autoDetectShift: settings.autoDetectShift,
                      manualShiftOverride: settings.manualShiftOverride,
                      currentActiveShiftId: s.id,
                      enableItemImages: settings.enableItemImages,
                    );
                Navigator.pop(context);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final products = ref.watch(productViewModelProvider);
    final settings = ref.watch(settingsProvider);
    final isRestaurant = settings.businessType == 'restaurant';

    var displayedList = List<domain.ProductModel>.from(products);
    if (isRestaurant) {
      // 1. Filter out inactive items
      displayedList = displayedList.where((p) => p.status == 'Active').toList();

      // 2. Filter by Active Shift if enabled
      if (settings.enableShiftMenu) {
        final activeShiftId = settings.manualShiftOverride
            ? settings.currentActiveShiftId
            : ref
                .read(productViewModelProvider.notifier)
                .getAutoDetectedShiftId();

        if (activeShiftId != null && activeShiftId.isNotEmpty) {
          displayedList = displayedList.where((product) {
            return product.availableAllDay ||
                product.shiftIds.contains(activeShiftId);
          }).toList();
        }
      }

      // 3. Sort: Category -> Display Order -> Item Name
      displayedList.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;

        final orderCompare = a.displayOrder.compareTo(b.displayOrder);
        if (orderCompare != 0) return orderCompare;

        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else {
      // Retail Sort: Category -> Item Name
      displayedList.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }

    final categories = [
      'All Items',
      ...displayedList.map((p) => p.category).toSet().toList()
    ];

    final displayProducts = _selectedCategory == 'All Items'
        ? displayedList
        : displayedList.where((p) => p.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: const Color(0xffF6F7FB),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Row 1: Restaurant/Shop Name + Action Icons with Labels
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.shopName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6C63FF),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  "Quick Billing",
                                  style: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (settings.businessType != 'restaurant') ...[
                            _headerActionButton(
                              icon: Icons.qr_code_scanner_rounded,
                              label: "Scan",
                              iconColor: const Color(0xFF6C63FF),
                              onTap: () => _scanAndAddToCart(context),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _headerActionButton(
                            icon: Icons.pause_circle_outline_rounded,
                            label: "Parked",
                            iconColor: Colors.orange.shade800,
                            onTap: () => _showParkedBills(context),
                          ),
                          if (!EmployeeSession.isActive) ...[
                            const SizedBox(width: 8),
                            _headerActionButton(
                              icon: Icons.logout_rounded,
                              label: "Logout",
                              iconColor: const Color(0xFFEF4444),
                              onTap: () => _shopLogout(context),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Row 2: Status Cards Row (Shift Selector & Printer Status)
                      Row(
                        children: [
                          // Shift Selector Card
                          if (settings.businessType == 'restaurant' &&
                              settings.enableShiftMenu) ...[
                            Expanded(
                              child: Builder(builder: (context) {
                                final shifts = ref.watch(shiftsProvider);
                                final activeId = settings.manualShiftOverride
                                    ? settings.currentActiveShiftId
                                    : ref
                                        .read(productViewModelProvider.notifier)
                                        .getAutoDetectedShiftId();
                                final activeShift = shifts
                                    .where((s) => s.id == activeId)
                                    .firstOrNull;
                                return GestureDetector(
                                  onTap: () {
                                    if (settings.manualShiftOverride ||
                                        !settings.autoDetectShift) {
                                      _showShiftSelectionDialog(
                                          context, shifts, settings);
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              "Auto-detect is active. Turn on Manual Shift Override in Settings to change shifts manually."),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: const Color(0xffE2E8F0)),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.wb_sunny_outlined,
                                            color: Colors.orange[800],
                                            size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                activeShift?.name ??
                                                    "No Shift Selected",
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12.5,
                                                  color: Color(0xFF1E293B),
                                                ),
                                              ),
                                              Text(
                                                activeShift != null
                                                    ? "${activeShift.startTime} - ${activeShift.endTime}"
                                                    : "Available All Shifts",
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Color(0xFF64748B),
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.keyboard_arrow_down,
                                            size: 16, color: Colors.grey),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(width: 10),
                          ],

                          // Printer Connection Status Card
                          Expanded(
                            child: AnimatedBuilder(
                              animation: PrinterManager.instance,
                              builder: (context, _) {
                                final state =
                                    PrinterManager.instance.connectionState;
                                Color bgColor;
                                Color borderColor;
                                Color titleColor;
                                String statusTitle;
                                String statusSubtext;

                                switch (state) {
                                  case PrinterConnectionState.connected:
                                    bgColor = const Color(0xFFF0FDF4);
                                    borderColor = const Color(0xFFBBF7D0);
                                    titleColor = Colors.green.shade700;
                                    statusTitle = "Connected";
                                    statusSubtext = PrinterManager
                                            .instance.selectedPrinter?.name ??
                                        "Printer Ready";
                                    break;
                                  case PrinterConnectionState.connecting:
                                    bgColor = const Color(0xFFFFFBEB);
                                    borderColor = const Color(0xFFFFE082);
                                    titleColor = Colors.orange.shade800;
                                    statusTitle = "Connecting...";
                                    statusSubtext = "Attempting Connection";
                                    break;
                                  case PrinterConnectionState.disconnected:
                                    bgColor = const Color(0xFFFFEBEE);
                                    borderColor = const Color(0xFFFFCDD2);
                                    titleColor = Colors.red.shade700;
                                    statusTitle = "Offline";
                                    statusSubtext = PrinterManager
                                                .instance.selectedPrinter !=
                                            null
                                        ? "Printer Disconnected"
                                        : "No Printer Configured";
                                }

                                return GestureDetector(
                                  onTap: _attemptPrinterReconnect,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: titleColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                statusTitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12.5,
                                                  color: titleColor,
                                                ),
                                              ),
                                              Text(
                                                statusSubtext,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Color(0xFF64748B),
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.chevron_right_rounded,
                                            size: 18, color: Colors.grey),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Row 3: Search Bar + Filter Button
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
                                  controller: searchController,
                                  onChanged: (value) {
                                    ref
                                        .read(productViewModelProvider.notifier)
                                        .updateSearchQuery(value);
                                    if (value.isNotEmpty && !showSearchPanel) {
                                      setState(() => showSearchPanel = true);
                                    } else if (value.isEmpty &&
                                        showSearchPanel) {
                                      setState(() => showSearchPanel = false);
                                    }
                                  },
                                  decoration: const InputDecoration(
                                    hintText:
                                        "Search items by name or scan barcode",
                                    hintStyle: TextStyle(
                                        color: Color(0xff94A3B8), fontSize: 13),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.mic_none_outlined,
                                    color: Color(0xff6C63FF), size: 20),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const VoiceCommandScreen()),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // const SizedBox(width: 10),
                      // GestureDetector(
                      //   onTap: () {
                      //     // Category / Filter Action
                      //   },
                      //   child: Container(
                      //     height: 48,
                      //     padding: const EdgeInsets.symmetric(horizontal: 14),
                      //     decoration: BoxDecoration(
                      //       color: const Color(0xffEEF0FF),
                      //       borderRadius: BorderRadius.circular(16),
                      //     ),
                      //     child: const Row(
                      //       children: [
                      //         Icon(Icons.filter_list_rounded,
                      //             color: Color(0xff6C63FF), size: 18),
                      //         SizedBox(width: 6),
                      //         Text(
                      //           "Filter",
                      //           style: TextStyle(
                      //             color: Color(0xff6C63FF),
                      //             fontWeight: FontWeight.bold,
                      //             fontSize: 13,
                      //           ),
                      //         ),
                      //       ],
                      //     ),
                      //   ),
                      // ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SizedBox(
                    height: 44,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        final isSelected = cat == _selectedCategory;
                        return _buildCategoryChip(cat, isSelected, () {
                          setState(() {
                            _selectedCategory = cat;
                          });
                        });
                      },
                    ),
                  ),
                ),
                if (showSearchPanel)
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Builder(
                      builder: (context) {
                        final filteredProducts = ref
                            .watch(productViewModelProvider.notifier)
                            .filteredProducts;
                        if (filteredProducts.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(
                                child: Text("No items found",
                                    style: TextStyle(color: Colors.grey))),
                          );
                        }
                        return SizedBox(
                          height: 160,
                          child: ListView.builder(
                            itemCount: filteredProducts.length,
                            itemBuilder: (context, index) {
                              final product = filteredProducts[index];
                              return ListTile(
                                leading: settings.enableItemImages &&
                                        product.image != null &&
                                        product.image!.isNotEmpty
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: CachedNetworkImage(
                                          imageUrl: product.image!,
                                          width: 40,
                                          height: 40,
                                          fit: BoxFit.cover,
                                          fadeInDuration:
                                              const Duration(milliseconds: 200),
                                          memCacheWidth: 400,
                                          maxWidthDiskCache: 1200,
                                          placeholder: (context, url) =>
                                              Container(
                                            width: 40,
                                            height: 40,
                                            color: Colors.grey[100],
                                            child: const Center(
                                              child: SizedBox(
                                                width: 15,
                                                height: 15,
                                                child:
                                                    CircularProgressIndicator(
                                                        strokeWidth: 1.5),
                                              ),
                                            ),
                                          ),
                                          errorWidget: (context, url, error) =>
                                              const Icon(Icons.fastfood,
                                                  color: Colors.grey),
                                        ),
                                      )
                                    : (settings.enableItemImages
                                        ? const Icon(Icons.fastfood,
                                            color: Colors.grey)
                                        : null),
                                title: Text(product.name),
                                trailing: Text("₹${product.price.toInt()}"),
                                onTap: () {
                                  if (!isRestaurant && product.stock <= 0) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content:
                                              Text('Product is out of stock'),
                                          backgroundColor: Colors.orange),
                                    );
                                    return;
                                  }
                                  ref
                                      .read(cartProvider.notifier)
                                      .addProduct(billing.ProductModel(
                                        id: product.id,
                                        name: product.name,
                                        price: product.price,
                                        stock: product.stock,
                                        category: product.category,
                                        lowStock: product.lowStock,
                                        quantity: 1,
                                      ));
                                  if (!isRestaurant) {
                                    ref
                                        .read(productViewModelProvider.notifier)
                                        .decrementStock(product.id);
                                  }
                                  searchController.clear();
                                  ref
                                      .read(productViewModelProvider.notifier)
                                      .updateSearchQuery('');
                                  setState(() => showSearchPanel = false);
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: displayProducts.isEmpty
                      ? Center(
                          child: Text(
                            "No items available in this shift.",
                            style: TextStyle(color: Colors.grey[500]),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final double minCardWidth =
                                settings.enableItemImages ? 135.0 : 105.0;
                            final int columns =
                                (constraints.maxWidth / minCardWidth)
                                    .floor()
                                    .clamp(
                                      3,
                                      settings.enableItemImages ? 6 : 7,
                                    );

                            return GridView.builder(
                              padding: EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  cart.isNotEmpty
                                      ? (_isCartExpanded ? 340 : 90)
                                      : 16),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio:
                                    settings.enableItemImages ? 0.65 : 1.4,
                              ),
                              itemCount: displayProducts.length,
                              itemBuilder: (context, index) {
                                return _buildGridProductItem(
                                    displayProducts[index],
                                    settings.enableItemImages,
                                    isRestaurant);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
            if (cart.isNotEmpty)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _buildCartBottomSheet(cart),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(
      String category, bool isSelected, VoidCallback onTap) {
    final icon = _getCategoryIcon(category);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xffEEF0FF) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xff6C63FF) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? const Color(0xff6C63FF) : Colors.grey[700],
            ),
            const SizedBox(width: 6),
            Text(
              category,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isSelected ? const Color(0xff6C63FF) : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addToCart(domain.ProductModel product, bool isRestaurant) {
    if (!isRestaurant && product.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Out of stock")),
      );
      return;
    }
    ref.read(cartProvider.notifier).addProduct(billing.ProductModel(
          name: product.name,
          price: product.price,
          stock: product.stock,
          category: product.category,
          id: product.id,
          lowStock: product.lowStock,
          quantity: 1,
        ));
    if (!isRestaurant) {
      ref.read(productViewModelProvider.notifier).decrementStock(product.id);
    }
  }

  Widget _buildGridProductItem(
      domain.ProductModel product, bool enableImages, bool isRestaurant) {
    final hasImage =
        enableImages && product.image != null && product.image!.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => _addToCart(product, isRestaurant),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (enableImages)
                AspectRatio(
                  aspectRatio: 1.25,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: hasImage
                            ? CachedNetworkImage(
                                imageUrl: product.image!,
                                fit: BoxFit.cover,
                                fadeInDuration:
                                    const Duration(milliseconds: 200),
                                memCacheWidth: 400,
                                maxWidthDiskCache: 1200,
                                placeholder: (context, url) => Container(
                                  color: Colors.grey[100],
                                  child: const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: Colors.grey[100],
                                  child: const Icon(Icons.fastfood,
                                      color: Colors.grey),
                                ),
                              )
                            : Container(
                                color: Colors.grey[100],
                                child: const Icon(Icons.fastfood,
                                    color: Colors.grey),
                              ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: product.isVeg
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444),
                                width: 1.8),
                            borderRadius: BorderRadius.circular(4),
                            color: Colors.white,
                          ),
                          child: Icon(
                            Icons.circle,
                            size: 7,
                            color: product.isVeg
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!enableImages) ...[
                            Row(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.all(1.5),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: product.isVeg
                                            ? const Color(0xFF10B981)
                                            : const Color(0xFFEF4444),
                                        width: 1.2),
                                    borderRadius: BorderRadius.circular(3),
                                    color: Colors.white,
                                  ),
                                  child: Icon(
                                    Icons.circle,
                                    size: 5,
                                    color: product.isVeg
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFFEF4444),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Color(0xFF1E293B)),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            SizedBox(
                              height: 40,
                              child: Text(
                                product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF1E293B),
                                    height: 1.2),
                              ),
                            ),
                          ],
                          if (enableImages &&
                              product.description?.trim().isNotEmpty == true) ...[
                            const SizedBox(height: 4),
                            Text(
                              product.description!.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 11,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "₹${product.price.toInt()}",
                            style: const TextStyle(
                                color: Color(0xff6C63FF),
                                fontWeight: FontWeight.bold,
                                fontSize: 14),
                          ),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Color(0xffEEF0FF),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Icon(Icons.add,
                                  color: Color(0xff6C63FF), size: 18),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleCheckout() {
    final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No shop selected. Please select a shop first.')),
      );
      return;
    }
    final cartItems = List<CartItem>.from(ref.read(cartProvider));
    context.push('/check-out');
    unawaited(_persistCartForCheckout(shopId: shopId, items: cartItems));
  }

  Widget _buildCartBottomSheet(List<CartItem> cart) {
    final total = ref.read(cartProvider.notifier).total;
    final totalQty = cart.fold(0, (sum, i) => sum + i.quantity);

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if (details.primaryVelocity! > 100) {
          if (_isCartExpanded) {
            setState(() {
              _isCartExpanded = false;
            });
          }
        } else if (details.primaryVelocity! < -100) {
          if (!_isCartExpanded) {
            setState(() {
              _isCartExpanded = true;
            });
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () {
                setState(() {
                  _isCartExpanded = !_isCartExpanded;
                });
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            if (_isCartExpanded) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.shopping_cart_outlined,
                        color: Color(0xff6C63FF)),
                    const SizedBox(width: 8),
                    const Text(
                      "Cart",
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xffEEF0FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        "${cart.length}",
                        style: const TextStyle(
                          color: Color(0xff6C63FF),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: _holdCurrentBill,
                      child: const Row(
                        children: [
                          Icon(Icons.pause, color: Colors.orange, size: 16),
                          SizedBox(width: 4),
                          Text(
                            "Hold",
                            style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.w600,
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () async {
                        final shopId = ShopSession.selectedShopId;
                        if (shopId != null &&
                            shopId.isNotEmpty &&
                            cart.isNotEmpty) {
                          ref.read(cartProvider.notifier).clearCart();
                          await ref
                              .read(productViewModelProvider.notifier)
                              .loadProducts();
                        } else {
                          ref.read(cartProvider.notifier).clearCart();
                        }
                      },
                      child: const Row(
                        children: [
                          Icon(Icons.delete_outline,
                              color: Colors.red, size: 16),
                          SizedBox(width: 4),
                          Text(
                            "Clear",
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w600,
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isCartExpanded = false;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.keyboard_arrow_down,
                            size: 20, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              if (cart.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: cart.length,
                    itemBuilder: (context, index) {
                      final item = cart[index];
                      final products = ref.read(productViewModelProvider);
                      final product = products
                          .where((p) => p.id == item.productId)
                          .firstOrNull;
                      return _buildCartItemRow(index + 1, item, product?.image);
                    },
                  ),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isCartExpanded = false;
                          });
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${cart.length} Items • $totalQty Qty",
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 12),
                            ),
                            Row(
                              children: [
                                const Text(
                                  "Bill Amount",
                                  style: TextStyle(
                                      color: Colors.grey, fontSize: 12),
                                ),
                                const SizedBox(width: 4),
                                Icon(Icons.keyboard_arrow_down,
                                    size: 14, color: Colors.grey[600]),
                              ],
                            ),
                            Text(
                              "₹${total.toStringAsFixed(2)}",
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xff6C63FF)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _handleCheckout,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff6C63FF),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: const Row(
                        children: [
                          Text(
                            "Proceed to Pay",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward,
                              color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isCartExpanded = true;
                          });
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          children: [
                            const Icon(Icons.shopping_cart_outlined,
                                color: Color(0xff6C63FF), size: 22),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xffEEF0FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                "${cart.length}",
                                style: const TextStyle(
                                  color: Color(0xff6C63FF),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "₹${total.toStringAsFixed(2)}",
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xff6C63FF)),
                                ),
                                Row(
                                  children: [
                                    Text(
                                      "$totalQty Qty • Tap to view",
                                      style: const TextStyle(
                                          color: Colors.grey, fontSize: 11),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(Icons.keyboard_arrow_up,
                                        size: 14, color: Colors.grey[600]),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _handleCheckout,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff6C63FF),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: const Row(
                        children: [
                          Text(
                            "Proceed to Pay",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward,
                              color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCartItemRow(int index, CartItem item, String? image) {
    final settings = ref.read(settingsProvider);
    final isRestaurant = settings.businessType == 'restaurant';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Text(
              "$index",
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54),
            ),
          ),
          if (settings.enableItemImages) ...[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
              ),
              child: image != null && image.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        fadeInDuration: const Duration(milliseconds: 200),
                        memCacheWidth: 400,
                        maxWidthDiskCache: 1200,
                        placeholder: (context, url) => Container(
                          color: Colors.grey[100],
                          child: const Center(
                            child: SizedBox(
                              width: 15,
                              height: 15,
                              child:
                                  CircularProgressIndicator(strokeWidth: 1.5),
                            ),
                          ),
                        ),
                        errorWidget: (context, url, error) => const Icon(
                            Icons.fastfood,
                            size: 18,
                            color: Colors.grey),
                      ),
                    )
                  : const Icon(Icons.fastfood, size: 18, color: Colors.grey),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text(
                  "₹${item.price.toInt()}",
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    ref.read(cartProvider.notifier).decreaseQty(item.id);
                    if (!isRestaurant) {
                      ref
                          .read(productViewModelProvider.notifier)
                          .incrementStock(item.productId);
                    }
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Icon(Icons.remove, size: 14, color: Colors.black54),
                  ),
                ),
                Text(
                  "${item.quantity}",
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
                InkWell(
                  onTap: () {
                    final products = ref.read(productViewModelProvider);
                    final currentProduct = products.firstWhere(
                      (p) => p.id == item.productId,
                      orElse: () => domain.ProductModel(
                        name: '',
                        price: 0,
                        stock: 0,
                        category: '',
                        id: '',
                        lowStock: false,
                        barcode: '',
                      ),
                    );
                    if (!isRestaurant && currentProduct.stock <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'Cannot add more. ${item.name} is out of stock!'),
                          backgroundColor: Colors.orange,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                      return;
                    }
                    ref.read(cartProvider.notifier).increaseQty(item.id);
                    if (!isRestaurant) {
                      ref
                          .read(productViewModelProvider.notifier)
                          .decrementStock(item.productId);
                    }
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Icon(Icons.add, size: 14, color: Colors.black54),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => _deleteCartItem(item),
            child: const Icon(Icons.delete_outline,
                color: Colors.redAccent, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _showParkedBills(BuildContext context) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ParkedBillsSheet(),
    );

    if (!mounted || result == null) return;

    final action = result['action']?.toString();
    final items = result['items'];
    if (items is! List<CartItem> || items.isEmpty) return;

    ref.read(cartProvider.notifier).setCart(items);

    if (action == 'checkout') {
      context.push('/check-out');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Parked bill restored. You can add more items now.')),
    );
  }
}
