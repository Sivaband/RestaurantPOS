// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:qr_flutter/qr_flutter.dart';
// import 'package:shared_preferences/shared_preferences.dart'; // Add this import!
// import 'dart:typed_data';
// import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
// import 'package:pos_bill/features/setting/models/settings_model.dart';
// import 'package:pos_bill/core/services/supabase_repository.dart';
// import 'package:pos_bill/core/services/employee_session.dart';
// import 'package:pos_bill/core/services/shop_session.dart';
// import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
// import '../providers/checkout_provider.dart';
// import '../services/pdf_service.dart';

// class PrintPreviewScreen extends ConsumerWidget {
//   const PrintPreviewScreen({super.key});
//   static const double _scannerPreviewSize = PdfService.scannerImageSize;

//   bool _isUpiOrQr(String paymentMethod) {
//     final normalized = paymentMethod.toLowerCase();
//     return normalized.contains('upi') || normalized.contains('qr');
//   }

//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(checkoutStateProvider);
//     final settings = ref.watch(settingsProvider);

//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       ref.read(settingsProvider.notifier).ensureLoaded();
//     });

//     return Scaffold(
//       backgroundColor: Colors.grey[200],
//       appBar: AppBar(
//         title: const Text("Print Preview", style: TextStyle(fontSize: 18)),
//         leading: IconButton(
//           icon: const Icon(Icons.close),
//           onPressed: () => Navigator.pop(context),
//         ),
//         backgroundColor: Colors.white,
//         foregroundColor: Colors.black,
//         elevation: 0,
//       ),
//       body: Center(
//         child: Container(
//           margin: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
//           padding: const EdgeInsets.all(20),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(12),
//             boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
//           ),
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Text(
//                 settings.shopName.isNotEmpty ? settings.shopName : 'Shop Name',
//                 style:
//                     const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
//               ),
//               Text(
//                 '${settings.address.isNotEmpty ? settings.address : ''}${settings.address.isNotEmpty && settings.phoneNumber.isNotEmpty ? '\n' : ''}Tel: ${settings.phoneNumber.isNotEmpty ? settings.phoneNumber : ''}',
//                 textAlign: TextAlign.center,
//               ),
//               const Divider(height: 30, thickness: 1, color: Colors.black12),
//               _buildReceiptRow("Invoice:", "INV-20260306-001"),
//               _buildReceiptRow("Date:", "06 Mar 2026, 10:45 AM"),
//               _buildReceiptRow("Payment:", state.selectedPaymentMethod),
//               if (_isUpiOrQr(state.selectedPaymentMethod)) ...[
//                 const SizedBox(height: 12),
//                 _buildScannerPreview(state.totalAmount),
//                 const SizedBox(height: 12),
//               ],
//               const Divider(height: 30),

//               // Add this to show items in the preview
//               ...state.items
//                   .map(
//                     (item) => Padding(
//                       padding: const EdgeInsets.symmetric(vertical: 4),
//                       child: Row(
//                         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                         children: [
//                           Text("${item.quantity} ${item.name}"),
//                           Text(
//                             "₹${item.price.toStringAsFixed(2)}",
//                             style: const TextStyle(fontWeight: FontWeight.w500),
//                           ),
//                         ],
//                       ),
//                     ),
//                   )
//                   .toList(),

//               const Divider(height: 30),
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   const Text(
//                     "TOTAL:",
//                     style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
//                   ),
//                   Text(
//                     "₹${state.totalAmount.toStringAsFixed(2)}",
//                     style: const TextStyle(
//                       fontWeight: FontWeight.bold,
//                       fontSize: 18,
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 20),
//               Text(settings.receiptFooter.isNotEmpty ? settings.receiptFooter : 'Visit again!', style: const TextStyle(color: Colors.grey)),
//               const Text(
//                 "Powered by Anarav POS",
//                 style: TextStyle(color: Colors.blueGrey, fontSize: 12),
//               ),
//             ],
//           ),
//         ),
//       ),
//       // Pass 'ref' here so the button can access your printer manager later
//       bottomNavigationBar: _buildActionButtons(context, ref, state, settings),
//     );
//   }

//   Widget _buildScannerPreview() {
//     final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
//     if (shopId == null || shopId.isEmpty) {
//       return const SizedBox.shrink();
//     }

//     final repo = SupabaseRepository();

//     return FutureBuilder<String?>(
//       future: repo.fetchShopUpiForCurrentOwner(shopId: shopId),
//       builder: (context, snapshot) {
//         if (snapshot.connectionState == ConnectionState.waiting) {
//           return const Center(child: CircularProgressIndicator());
//         }

//         final upiId = snapshot.data;

//         if (upiId == null || upiId.isEmpty) {
//           return const Text(
//             "No UPI ID configured",
//             style: TextStyle(fontSize: 12, color: Colors.grey),
//           );
//         }

//         final upiUrl = "upi://pay?pa=$upiId&pn=Shop&am=$totalAmount&cu=INR";

//         return Column(
//           children: [
//             const Text(
//               "Scan to Pay",
//               style: TextStyle(fontWeight: FontWeight.w600),
//             ),
//             const SizedBox(height: 8),
//             QrImageView(
//               data: upiUrl,
//               size: 150,
//               backgroundColor: Colors.white,
//             ),
//           ],
//         );
//       },
//     );
//   }

//   Widget _buildReceiptRow(String label, String value) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 2),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Text(label),
//           Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
//         ],
//       ),
//     );
//   }

//   // Added WidgetRef ref to the parameters
//   Widget _buildActionButtons(BuildContext context, WidgetRef ref, dynamic state,
//       ShopSettings settings) {
//     return Padding(
//       padding: const EdgeInsets.all(20),
//       child: Row(
//         children: [
//           Expanded(
//             child: OutlinedButton(
//               style: OutlinedButton.styleFrom(
//                 minimumSize: const Size(0, 60),
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               onPressed: () {
//                 Navigator.pop(context);
//               },
//               child: const Text("Cancel"),
//             ),
//           ),
//           const SizedBox(width: 15),
//           Expanded(
//             child: ElevatedButton.icon(
//               icon: const Icon(Icons.print),
//               label: const Text("Print Bill"),
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: const Color(0xFF5C59E8),
//                 foregroundColor: Colors.white,
//                 minimumSize: const Size(0, 60),
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               onPressed: () async {
//                 // 1. Check if a Bluetooth Printer was saved
//                 final prefs = await SharedPreferences.getInstance();
//                 final savedMac = prefs.getString('saved_printer_mac');

//                 // Determine active shop: prefer employee session, then selected shop
//                 final shopId =
//                     EmployeeSession.shopId ?? ShopSession.selectedShopId;
//                 if (shopId == null || shopId.isEmpty) {
//                   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
//                       content: Text(
//                           'No shop selected for this session. Please select a shop.')));
//                   return;
//                 }

//                 try {
//                   // Save order in DB (will include line_items)
//                   final repo = SupabaseRepository();
//                   await repo.createOrder(
//                     shopId: shopId,
//                     items: state.items,
//                     customerMobile: null,
//                     notes: null,
//                     paymentMethod: state.selectedPaymentMethod,
//                     status: 'paid',
//                   );

//                   // Print to saved Bluetooth printer if configured
//                   if (savedMac != null && savedMac.isNotEmpty) {
//                     ScaffoldMessenger.of(context).showSnackBar(
//                       const SnackBar(
//                           content:
//                               Text('Printing to saved Bluetooth printer...')),
//                     );
//                     // TODO: call Bluetooth printing service here
//                   } else {
//                     // Show system print dialog
//                     await PdfService.generateAndPrintReceipt(
//                       state,
//                       settings,
//                       shopId: shopId,
//                     );
//                   }

//                   // Clear cart and close preview
//                   ref.read(cartProvider.notifier).clearCart();
//                   Navigator.pop(context);
//                 } catch (e) {
//                   ScaffoldMessenger.of(context).showSnackBar(SnackBar(
//                       content: Text('Failed to save/print order: $e')));
//                 }
//               },
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
