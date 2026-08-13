import 'package:flutter/material.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
// Avoid depending on external intl package; use simple formatter below.

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() => _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  String selectedFilter = "All Time";

  String _periodKey(String label) {
    switch (label) {
      case 'Today':
        return 'today';
      case 'This Week':
        return 'week';
      case 'This Month':
        return 'month';
      default:
        return 'all';
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
    final period = _periodKey(selectedFilter);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF6A5EFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Transaction History",
              style: TextStyle(
                color: Color(0xFF6A5EFF),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: shopId == null ? Future.value([]) : SupabaseRepository().fetchOrdersForShop(shopId: shopId, period: period),
              builder: (context, snap) {
                final count = (snap.data ?? []).length;
                return Text(
                  "$count total invoices",
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                );
              },
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          children: [
            const SizedBox(height: 10),
            TextField(
              decoration: InputDecoration(
                hintText: "Search by ID or product...",
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFFF8F9FE),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterChip("Today"),
                  _buildFilterChip("This Week"),
                  _buildFilterChip("This Month"),
                  _buildFilterChip("All Time"),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Expanded(
              child: shopId == null
                  ? const Center(child: Text('No shop selected'))
                  : FutureBuilder<List<Map<String, dynamic>>>(
                      future: SupabaseRepository().fetchOrdersForShop(shopId: shopId, period: period),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Failed to load invoices: ${snapshot.error}'));
                        }

                        final orders = snapshot.data ?? [];
                        if (orders.isEmpty) return const Center(child: Text('No invoices found'));

                        return ListView.separated(
                          itemCount: orders.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final o = orders[i];
                            final amount = (o['total_amount'] as num?)?.toDouble() ?? 0.0;
                            final createdAtRaw = o['created_at']?.toString();
                            DateTime? createdAt = DateTime.tryParse(createdAtRaw ?? '');
                            final createdStr = createdAt == null ? '' : _formatDate(createdAt.toLocal());

                            return InkWell(
                              onTap: () => _showInvoicePopup(context, o),
                              borderRadius: BorderRadius.circular(15),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(createdStr, style: TextStyle(color: Colors.grey.shade500, fontSize: 14)),
                                    Text('₹${amount.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF6A5EFF), fontWeight: FontWeight.bold, fontSize: 18)),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final month = months[dt.month - 1];
    final day = dt.day;
    final year = dt.year;

    int hour = dt.hour % 12;
    if (hour == 0) hour = 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';

    return '$month $day, $year • $hour:$minute $ampm';
  }

  Widget _buildFilterChip(String label) {
    bool isSelected = selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => selectedFilter = label),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF6A5EFF) : const Color(0xFFF1F3FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  void _showInvoicePopup(BuildContext context, Map<String, dynamic> order) {
    final id = order['id']?.toString() ?? '';
    final createdAtRaw = order['created_at']?.toString();
    DateTime? createdAt = DateTime.tryParse(createdAtRaw ?? '');
    final createdStr = createdAt == null ? '' : _formatDate(createdAt.toLocal());
    final amount = (order['total_amount'] as num?)?.toDouble() ?? 0.0;
    final pm = (order['payment_method'] ?? 'Unknown').toString();

    List<Map<String, dynamic>> items = [];
    try {
      final raw = order['line_items'] ?? order['items'];
      if (raw is List) {
        items = raw.cast<Map<String, dynamic>>();
      }
    } catch (_) {}

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        child: Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Invoice", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('#$id', style: const TextStyle(color: Colors.grey, fontSize: 13)),
              Text(createdStr, style: const TextStyle(color: Colors.grey, fontSize: 13)),
              const Divider(height: 40),
              ...items.map((it) => _buildPopupRow('${it['quantity'] ?? 1}x ${it['name'] ?? it['product_name'] ?? '-'}', '₹${(it['unit_price'] ?? it['price'] ?? 0).toString()}')),
              if (items.isNotEmpty) const Divider(height: 30),
              _buildPopupRow('Subtotal', '₹${(order['subtotal'] ?? order['total_amount'] ?? 0).toString()}', isSecondary: true),
              const SizedBox(height: 8),
              _buildPopupRow('Tax', '₹${(order['tax_amount'] ?? 0).toString()}', isSecondary: true),
              const Divider(height: 30),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), Text('₹${amount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF6A5EFF)))]),
              const SizedBox(height: 25),
              Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(30)), child: Text('Paid via $pm', style: const TextStyle(color: Color(0xFF4CAF50), fontWeight: FontWeight.bold))),
              const SizedBox(height: 30),
              Row(children: [Expanded(flex: 2, child: ElevatedButton.icon(onPressed: () {}, icon: const Icon(Icons.print_outlined, color: Colors.white), label: const Text('Print', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5EFF), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))))), const SizedBox(width: 12), Expanded(child: TextButton(onPressed: () => Navigator.pop(context), style: TextButton.styleFrom(backgroundColor: const Color(0xFFF1F3FF), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), child: const Text('Close', style: TextStyle(color: Color(0xFF5E6782), fontWeight: FontWeight.bold))))]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopupRow(String label, String value, {bool isSecondary = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: TextStyle(color: isSecondary ? Colors.grey : Colors.black87, fontSize: 15)), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]);
  }
}
