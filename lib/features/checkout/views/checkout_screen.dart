import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:pos_bill/core/printer/printer_manager.dart';
import 'package:pos_bill/core/printer/receipt_builder.dart';
import 'package:pos_bill/core/printer/models/printer_device.dart';
import 'package:pos_bill/core/printer/models/printer_capabilities.dart';

import 'package:flutter/foundation.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/exceptions/exception_mapper.dart';
import 'package:pos_bill/core/handlers/exception_handler.dart';
import 'package:pos_bill/core/logging/exception_logger.dart';
import 'package:pos_bill/core/models/exception_context.dart';
import 'package:pos_bill/features/setting/view/printer_list_screen.dart';
import 'package:pos_bill/features/setting/view/usb_diagnostic_screen.dart';

import '../models/payment_method.dart';
import '../providers/checkout_provider.dart';
import '../view_models/checkout_view_model.dart';
import 'package:pos_bill/features/billing/providers/reports_refresh_provider.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen>
    with SingleTickerProviderStateMixin {
  final SupabaseRepository _repository = SupabaseRepository();
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _splitCashController = TextEditingController();
  final TextEditingController _splitUpiController = TextEditingController();

  final FocusNode _cashFocusNode = FocusNode();
  final FocusNode _splitCashFocusNode = FocusNode();
  final FocusNode _splitUpiFocusNode = FocusNode();

  bool _isProcessingPayment = false;
  bool _showSuccessOverlay = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.35,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(settingsProvider.notifier).ensureLoaded();
      _initDefaultPayment();
    });

    _controller.forward();
  }

  void _initDefaultPayment() {
    final state = ref.read(checkoutStateProvider);
    final notifier = ref.read(checkoutStateProvider.notifier);

    // Default to Cash and prefill total
    notifier.selectPaymentMethod(PaymentMethod.cash);
    _cashController.text = state.totalAmount > 0
        ? (state.totalAmount % 1 == 0
            ? state.totalAmount.toStringAsFixed(0)
            : state.totalAmount.toStringAsFixed(2))
        : '';
    notifier.updateCashReceived(state.totalAmount);
  }

  @override
  void dispose() {
    _controller.dispose();
    _cashController.dispose();
    _splitCashController.dispose();
    _splitUpiController.dispose();
    _cashFocusNode.dispose();
    _splitCashFocusNode.dispose();
    _splitUpiFocusNode.dispose();
    super.dispose();
  }

  void _onMethodSelected(PaymentMethod method) {
    final state = ref.read(checkoutStateProvider);
    final notifier = ref.read(checkoutStateProvider.notifier);

    notifier.selectPaymentMethod(method);

    if (method == PaymentMethod.cash) {
      final initialVal = state.totalAmount > 0
          ? (state.totalAmount % 1 == 0
              ? state.totalAmount.toStringAsFixed(0)
              : state.totalAmount.toStringAsFixed(2))
          : '';
      _cashController.text = initialVal;
      notifier.updateCashReceived(state.totalAmount);
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _cashFocusNode.requestFocus();
      });
    } else if (method == PaymentMethod.split) {
      _splitCashController.clear();
      _splitUpiController.clear();
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _splitCashFocusNode.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(checkoutStateProvider);
    final notifier = ref.read(checkoutStateProvider.notifier);
    final settings = ref.watch(settingsProvider);

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Scaffold(
          backgroundColor: const Color(0xFFF8F9FB),
          body: Stack(
            children: [
              SingleChildScrollView(
                child: Column(
                  children: [
                    _buildExpandableHeader(state, notifier),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Select Payment Method",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 3 Large Touch-Friendly Payment Cards
                          Row(
                            children: [
                              Expanded(
                                child: _buildPaymentCard(
                                  method: PaymentMethod.cash,
                                  icon: Icons.payments_rounded,
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                              if (settings.enableUpi) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildPaymentCard(
                                    method: PaymentMethod.upi,
                                    icon: Icons.qr_code_scanner_rounded,
                                    color: const Color(0xFFEC4899),
                                  ),
                                ),
                              ],
                              if (settings.enableSplitPayment) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildPaymentCard(
                                    method: PaymentMethod.split,
                                    icon: Icons.call_split_rounded,
                                    color: const Color(0xFF8B5CF6),
                                  ),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Payment Method Interactive View
                          if (state.selectedMethod == PaymentMethod.cash)
                            _buildCashPaymentView(state, notifier, settings),
                          if (state.selectedMethod == PaymentMethod.upi)
                            _buildUpiPaymentView(state, settings),
                          if (state.selectedMethod == PaymentMethod.split)
                            _buildSplitPaymentView(state, notifier, settings),

                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // // Success Banner Overlay
              // if (_showSuccessOverlay)
              //   Positioned.fill(
              //     child: Container(
              //       color: Colors.black.withOpacity(0.65),
              //       child: Center(
              //         child: Container(
              //           padding: const EdgeInsets.symmetric(
              //               horizontal: 32, vertical: 28),
              //           decoration: BoxDecoration(
              //             color: Colors.white,
              //             borderRadius: BorderRadius.circular(24),
              //             boxShadow: [
              //               BoxShadow(
              //                 color: Colors.black.withOpacity(0.15),
              //                 blurRadius: 20,
              //               ),
              //             ],
              //           ),
              //           child: Column(
              //             mainAxisSize: MainAxisSize.min,
              //             children: [
              //               Container(
              //                 padding: const EdgeInsets.all(16),
              //                 decoration: const BoxDecoration(
              //                   color: Color(0xFFDCFCE7),
              //                   shape: BoxShape.circle,
              //                 ),
              //                 child: const Icon(
              //                   Icons.check_circle_rounded,
              //                   size: 54,
              //                   color: Color(0xFF16A34A),
              //                 ),
              //               ),
              //               const SizedBox(height: 16),
              //               const Text(
              //                 "Payment Successful",
              //                 style: TextStyle(
              //                   fontSize: 20,
              //                   fontWeight: FontWeight.bold,
              //                   color: Color(0xFF1F2937),
              //                 ),
              //               ),
              //               const SizedBox(height: 6),
              //               Text(
              //                 "₹${state.totalAmount.toStringAsFixed(2)} Received",
              //                 style: const TextStyle(
              //                   fontSize: 15,
              //                   fontWeight: FontWeight.w600,
              //                   color: Color(0xFF4B5563),
              //                 ),
              //               ),
              //             ],
              //           ),
              //         ),
              //       ),
              //     ),
              //   ),
            ],
          ),
          bottomNavigationBar: _buildBottomButton(context, state),
        ),
      ),
    );
  }

  Widget _buildPaymentCard({
    required PaymentMethod method,
    required IconData icon,
    required Color color,
  }) {
    final state = ref.watch(checkoutStateProvider);
    final isSelected = state.selectedMethod == method;

    return GestureDetector(
      onTap: () => _onMethodSelected(method),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 80,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF7E57C2) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF673AB7) : const Color(0xFFE2E8F0),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0xFF7E57C2).withOpacity(0.3)
                  : Colors.black.withOpacity(0.04),
              blurRadius: isSelected ? 12 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            if (isSelected)
              const Positioned(
                top: 6,
                right: 6,
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 26,
                    color: isSelected ? Colors.white : color,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    method.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color:
                          isSelected ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // CASH PAYMENT VIEW
  Widget _buildCashPaymentView(
    CheckoutState state,
    CheckoutViewModel notifier,
    dynamic settings,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Amount Received (₹)",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cashController,
            focusNode: _cashFocusNode,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
            decoration: InputDecoration(
              prefixText: "₹ ",
              prefixStyle: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6C63FF),
              ),
              hintText: "Enter amount",
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: Color(0xFF6C63FF), width: 2),
              ),
            ),
            onChanged: (val) {
              final d = double.tryParse(val) ?? 0.0;
              notifier.updateCashReceived(d);
            },
          ),

          // Quick Amount Chips
          if (settings.showQuickCashButtons == true) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickChip("Exact", () {
                  final val = state.totalAmount;
                  _cashController.text = val % 1 == 0
                      ? val.toStringAsFixed(0)
                      : val.toStringAsFixed(2);
                  notifier.updateCashReceived(val);
                }),
                _buildQuickChip("+₹50", () {
                  final current = double.tryParse(_cashController.text) ?? 0.0;
                  final updated = current + 50;
                  _cashController.text = updated.toStringAsFixed(0);
                  notifier.updateCashReceived(updated);
                }),
                _buildQuickChip("+₹100", () {
                  final current = double.tryParse(_cashController.text) ?? 0.0;
                  final updated = current + 100;
                  _cashController.text = updated.toStringAsFixed(0);
                  notifier.updateCashReceived(updated);
                }),
                _buildQuickChip("+₹500", () {
                  final current = double.tryParse(_cashController.text) ?? 0.0;
                  final updated = current + 500;
                  _cashController.text = updated.toStringAsFixed(0);
                  notifier.updateCashReceived(updated);
                }),
              ],
            ),
          ],

          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),

          // Change Indicator
          if (state.change > 0)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Cash Change to Return",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF15803D),
                    ),
                  ),
                  Text(
                    "₹${state.change.toStringAsFixed(2)}",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ],
              ),
            )
          else if (state.cashReceived < state.totalAmount)
            Text(
              "Remaining: ₹${state.remaining.toStringAsFixed(2)}",
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFFDC2626),
              ),
            )
          else
            const Text(
              "✔ Exact amount received",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2563EB),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  // UPI PAYMENT VIEW
  Widget _buildUpiPaymentView(CheckoutState state, dynamic settings) {
    final upiId = (settings.upiId != null && settings.upiId!.trim().isNotEmpty)
        ? settings.upiId!.trim()
        : "shop@upi";

    final shopName = settings.shopName.isNotEmpty ? settings.shopName : "Shop";
    final encodedShopName = Uri.encodeComponent(shopName);

    String amountParam = state.totalAmount.toStringAsFixed(2);
    String upiUrl =
        "upi://pay?pa=$upiId&pn=$encodedShopName&am=$amountParam&cu=INR";

    String displayAmount = state.totalAmount % 1 == 0
        ? state.totalAmount.toStringAsFixed(0)
        : state.totalAmount.toStringAsFixed(2);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Show this QR code to customer',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 12),
          QrImageView(
            data: upiUrl,
            version: QrVersions.auto,
            size: 220,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE7F3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              "Scan & Pay ₹$displayAmount",
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFFBE185D),
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SPLIT PAYMENT VIEW
  Widget _buildSplitPaymentView(
    CheckoutState state,
    CheckoutViewModel notifier,
    dynamic settings,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Split Payment Breakdown",
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 14),

          // Cash Input
          Row(
            children: [
              const SizedBox(
                width: 90,
                child: Text(
                  "💵 Cash",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _splitCashController,
                  focusNode: _splitCashFocusNode,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    prefixText: "₹ ",
                    hintText: "0.00",
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (val) {
                    final d = double.tryParse(val) ?? 0.0;
                    notifier.updateSplitCash(d);
                  },
                  onSubmitted: (_) {
                    _splitUpiFocusNode.requestFocus();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // UPI Input
          Row(
            children: [
              const SizedBox(
                width: 90,
                child: Text(
                  "📱 UPI",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _splitUpiController,
                  focusNode: _splitUpiFocusNode,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    prefixText: "₹ ",
                    hintText: "0.00",
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (val) {
                    final d = double.tryParse(val) ?? 0.0;
                    notifier.updateSplitUpi(d);
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),

          // Live Metrics Summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Invoice Total:",
                  style: TextStyle(color: Colors.grey)),
              Text("₹${state.totalAmount.toStringAsFixed(2)}",
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Total Paid:", style: TextStyle(color: Colors.grey)),
              Text(
                "₹${state.totalPaid.toStringAsFixed(2)}",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: state.isPaymentValid ? Colors.green : Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (state.remaining > 0)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Remaining:",
                    style: TextStyle(color: Color(0xFFDC2626))),
                Text(
                  "₹${state.remaining.toStringAsFixed(2)}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          if (state.change > 0)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Cash Change:",
                    style: TextStyle(color: Color(0xFF16A34A))),
                Text(
                  "₹${state.change.toStringAsFixed(2)}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
            ),

          // Dynamic QR for UPI Portion if splitUpi > 0
          if (state.splitUpi > 0) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 10),
            Center(
              child: Column(
                children: [
                  Text(
                    "Dynamic QR for UPI Portion (₹${state.splitUpi.toStringAsFixed(2)})",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      color: Color(0xFF8B5CF6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  QrImageView(
                    data:
                        "upi://pay?pa=${(settings.upiId != null && settings.upiId!.trim().isNotEmpty) ? settings.upiId!.trim() : "shop@upi"}&pn=${Uri.encodeComponent(settings.shopName.isNotEmpty ? settings.shopName : "Shop")}&am=${state.splitUpi.toStringAsFixed(2)}&cu=INR",
                    version: QrVersions.auto,
                    size: 160,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExpandableHeader(
    CheckoutState state,
    CheckoutViewModel notifier,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF615FFF),
            Color(0xFFAD46FF),
          ],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "Total Amount",
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            "₹${state.totalAmount.toStringAsFixed(2)}",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: notifier.toggleExpanded,
            child: Row(
              children: [
                Text(
                  "${state.items.length} items",
                  style: const TextStyle(color: Colors.white),
                ),
                Icon(
                  state.isExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Colors.white,
                ),
              ],
            ),
          ),
          if (state.isExpanded) ...[
            const Divider(color: Colors.white24),
            ...state.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "${item.quantity}x ${item.name}",
                      style: const TextStyle(color: Colors.white),
                    ),
                    Text(
                      "₹${item.price.toStringAsFixed(2)}",
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomButton(BuildContext context, CheckoutState state) {
    final isValid = state.isPaymentValid;

    return Container(
      padding: const EdgeInsets.all(20),
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isValid ? const Color(0xFF7E57C2) : Colors.grey.shade400,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: (_isProcessingPayment || !isValid)
                ? null
                : () async {
                    if (state.items.isEmpty) return;

                    final shopId =
                        EmployeeSession.shopId ?? ShopSession.selectedShopId;

                    if (shopId == null || shopId.isEmpty) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: Colors.red,
                          content: Text(
                              'No shop ID found in session. Please restart or log back in.'),
                        ),
                      );
                      return;
                    }

                    try {
                      await ref.read(settingsProvider.notifier).ensureLoaded();
                    } catch (_) {}

                    final settings = ref.read(settingsProvider);
                    final effectiveShopName = settings.shopName.isNotEmpty
                        ? settings.shopName
                        : (EmployeeSession.shopName ??
                            ShopSession.selectedShopName ??
                            '');
                    if (effectiveShopName.isEmpty) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: Colors.orange,
                          content: Text(
                              'Shop details missing or loading. Please go back to select your shop.'),
                        ),
                      );
                      return;
                    }

                    // 1. Check printer connection status
                    final printerManager = PrinterManager.instance;
                    bool isPrinterConnected = printerManager.isConnected;
                    if (!isPrinterConnected) {
                      setState(() {
                        _isProcessingPayment = true;
                      });
                      if (printerManager.selectedPrinter != null) {
                        isPrinterConnected = await printerManager.reconnect();
                      } else {
                        isPrinterConnected =
                            await printerManager.autoDetectAndConnect();
                      }
                      setState(() {
                        _isProcessingPayment = false;
                      });
                    }

                    bool shouldPrint = true;
                    if (!isPrinterConnected) {
                      // Log the technical details internally
                      final appEx = PrinterException(
                        message:
                            'Printer not connected. Checkout check failed.',
                        errorCode: ErrorCodes.printerOffline,
                        context: ExceptionContext(
                          screen: 'Checkout',
                          shopId: shopId,
                          feature: 'checkout',
                        ),
                        cause:
                            'Saved Printer: ${printerManager.selectedPrinter?.name ?? "None"} | Connected: false | Transport: ${printerManager.selectedPrinter?.transport.name ?? "None"}',
                      );
                      ExceptionLogger.log(appEx, StackTrace.current);

                      final isMandatory = settings.requirePrinterForPayment;
                      final result = await _showPrinterStatusDialog(
                        context: context,
                        isMandatory: isMandatory,
                      );

                      if (result == null) {
                        return; // Cancelled
                      }

                      if (isMandatory) {
                        if (result == true) {
                          if (!mounted) return;
                          _navigateToPrinterSetup(context);
                        }
                        return; // Block checkout
                      } else {
                        if (result == true) {
                          if (!mounted) return;
                          _navigateToPrinterSetup(context);
                          return; // Wait for printer setup
                        } else {
                          // Continue without printing
                          shouldPrint = false;
                        }
                      }
                    }

                    // Trigger 800ms Success Overlay Animation
                    setState(() {
                      _showSuccessOverlay = true;
                      _isProcessingPayment = true;
                    });
                    await Future.delayed(const Duration(milliseconds: 800));

                    try {
                      if (shouldPrint) {
                        try {
                          final shopName = settings.shopName;
                          final address = settings.address;
                          final phone = settings.phoneNumber;

                          final paperWidth =
                              printerManager.selectedPrinter?.paperWidth ??
                                  PrinterPaperWidth.mm80;
                          final caps =
                              printerManager.selectedPrinter?.capabilities ??
                                  const PrinterCapabilities();

                          // Generate receipt bytes with effective UPI amount & split payment breakdown
                          final receiptBytes =
                              await ReceiptBuilder.buildInvoiceBytes(
                            state: state,
                            paperWidth: paperWidth,
                            capabilities: caps,
                            shopName: shopName,
                            address: address,
                            phone: phone,
                            upiId: settings.upiId,
                            merchantName: settings.upiMerchantName,
                            enableUpiQr: settings.enableUpiQr,
                            printQrOnReceipt: settings.printQrOnReceipt,
                            upiAmount: state.effectiveUpiAmount,
                          );

                          // Print Bill
                          final copies = settings.billCopies.clamp(1, 5);
                          for (int i = 0; i < copies; i++) {
                            await printerManager.print(receiptBytes);
                            if (i < copies - 1) {
                              await Future.delayed(const Duration(milliseconds: 500));
                            }
                          }
                        } catch (printError, printStack) {
                          // Log the print error internally
                          final appEx = ExceptionMapper.map(
                            printError,
                            ExceptionContext(
                              screen: 'Checkout',
                              feature: 'checkout',
                              shopId: shopId,
                            ),
                          );
                          ExceptionLogger.log(appEx, printStack);

                          // If printer is mandatory for payment, rethrow to block checkout
                          if (settings.requirePrinterForPayment) {
                            rethrow;
                          } else {
                            // Show a non-blocking warning snackbar and proceed
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: Colors.orange,
                                  content: Text(
                                      'Order saved, but printing failed: ${appEx.message}'),
                                  duration: const Duration(seconds: 4),
                                ),
                              );
                            }
                          }
                        }
                      }

                      // Save Order to Supabase with payment_method and payment_details JSON
                      await _repository.createOrder(
                        shopId: shopId,
                        items: state.items,
                        customerMobile: null,
                        notes: null,
                        paymentMethod: state.selectedMethod.dbValue,
                        paymentDetailsJson: state.paymentDetailsJson,
                        status: 'paid',
                        isRestaurant: settings.businessType == 'restaurant',
                      );

                      // Refresh Reports
                      ref
                          .read(reportsRefreshProvider.notifier)
                          .notifyOrderCompleted(shopId);

                      // Clear Cart
                      ref.read(cartProvider.notifier).clearCart();

                      if (!mounted) return;
                      context.pop();
                    } catch (e, stack) {
                      if (!mounted) return;

                      // Map, log and handle printer/database exception
                      final appEx = ExceptionMapper.map(
                          e,
                          ExceptionContext(
                              screen: 'Checkout',
                              feature: 'checkout',
                              shopId: shopId));
                      ExceptionLogger.log(appEx, stack);

                      // User friendly snackbar instead of e.toString() raw exception message
                      final response = ExceptionHandler.handle(appEx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.red,
                          content: Text(response.message),
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    } finally {
                      if (mounted) {
                        setState(() {
                          _isProcessingPayment = false;
                          _showSuccessOverlay = false;
                        });
                      }
                    }
                  },
            child: Text(
              _isProcessingPayment
                  ? 'Processing...'
                  : (isValid
                      ? "Confirm Payment - ₹${state.totalAmount.toStringAsFixed(2)}"
                      : "Remaining ₹${state.remaining.toStringAsFixed(2)}"),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _navigateToPrinterSetup(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const UsbPrinterDiagnosticScreen(),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const PrinterSetupScreen(),
        ),
      );
    }
  }

  Future<bool?> _showPrinterStatusDialog({
    required BuildContext context,
    required bool isMandatory,
  }) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: !isMandatory,
      builder: (ctx) {
        if (isMandatory) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.orange, size: 28),
                SizedBox(width: 10),
                Text('Printer Not Connected',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: const Text(
              'A receipt printer is required to complete this payment.\n\nPlease connect a printer and try again.',
              style: TextStyle(fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child:
                    const Text('Cancel', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E57C2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Connect Printer',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        } else {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.print_disabled_outlined,
                    color: Colors.blueGrey, size: 28),
                SizedBox(width: 10),
                Text('Printer Not Connected',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: const Text(
              'Receipt printer not connected.\n\nContinue without printing?',
              style: TextStyle(fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Connect Printer',
                    style: TextStyle(color: Color(0xFF7E57C2))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E57C2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Continue',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        }
      },
    );
  }
}
