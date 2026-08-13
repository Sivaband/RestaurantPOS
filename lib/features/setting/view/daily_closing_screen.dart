import 'package:flutter/material.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';

class DailyClosingScreen extends StatelessWidget {
  const DailyClosingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF5E6782)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Daily Closing",
              style: TextStyle(
                color: Color(0xFF6A5EFF),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              "Today's summary",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // --- Opening Cash Card ---
            _buildOpeningCashCard(),
            const SizedBox(height: 16),

            const SizedBox(height: 16),

            // --- Combined daily stats and payment breakdown ---
            (() {
              final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
              if (shopId == null || shopId.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Text('No shop selected. Select a shop to view daily stats.', style: TextStyle(color: Colors.grey)),
                  ),
                );
              }

              final combinedFuture = Future.wait([
                SupabaseRepository().fetchShopMetrics(shopId),
                SupabaseRepository().fetchDailyPaymentBreakdown(shopId),
              ]);

              return FutureBuilder<List<dynamic>>(
                future: combinedFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                      ),
                    );
                  }

                  if (snapshot.hasError || snapshot.data == null) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: const Text('Failed to load shop stats.'),
                      ),
                    );
                  }

                  final metrics = (snapshot.data![0] as Map<String, dynamic>?) ?? {};
                  final breakdown = (snapshot.data![1] as Map<String, double>?) ?? {};

                  final todaysOrders = (metrics['todaysOrders'] as int?) ?? 0;
                  final todaysSales = (metrics['todaysSales'] as num?)?.toDouble() ?? 0.0;

                  final cash = breakdown['cash'] ?? 0.0;
                  final card = breakdown['card'] ?? 0.0;
                  final upi = breakdown['upi'] ?? 0.0;
                  final wallet = breakdown['wallet'] ?? 0.0;

                  final openingCash = 0.0; // replace with stored opening cash if available
                  final cashInDrawer = openingCash + cash;

                  return Column(
                    children: [
                      // Top summary row
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("Today's Orders", style: TextStyle(color: Colors.grey, fontSize: 12)),
                                  const SizedBox(height: 6),
                                  Text('$todaysOrders', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xff6C63FF))),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text("Today's Sales", style: TextStyle(color: Colors.grey, fontSize: 12)),
                                  const SizedBox(height: 6),
                                  Text('₹${todaysSales.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xff8B5CF6))),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Payment breakdown card
                      _buildSectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Payment Method Breakdown",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF34405E),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildPaymentRow(Icons.attach_money, "Cash", '₹${cash.toStringAsFixed(2)}', const Color(0xFFE8F5E9), const Color(0xFF4CAF50)),
                            _buildPaymentRow(Icons.credit_card, "Card", '₹${card.toStringAsFixed(2)}', const Color(0xFFE3F2FD), const Color(0xFF2196F3)),
                            _buildPaymentRow(Icons.smartphone, "UPI", '₹${upi.toStringAsFixed(2)}', const Color(0xFFF3E5F5), const Color(0xFF9C27B0)),
                            _buildPaymentRow(Icons.account_balance_wallet_outlined, "Wallet", '₹${wallet.toStringAsFixed(2)}', const Color(0xFFFFF3E0), const Color(0xFFFF9800), isLast: true),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Cash Summary card (dynamic)
                      _buildSectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Cash Summary",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF34405E),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildSimpleRow("Opening Cash", '₹${openingCash.toStringAsFixed(2)}'),
                            _buildSimpleRow("Cash Sales", '+₹${cash.toStringAsFixed(2)}', valueColor: const Color(0xFF4CAF50)),
                            const Divider(height: 32),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Cash in Drawer",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '₹${cashInDrawer.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6A5EFF),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            })(),

            

            // --- Payment Method Breakdown ---
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Payment Method Breakdown",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF34405E),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildPaymentRow(
                    Icons.attach_money,
                    "Cash",
                    "₹31.50",
                    const Color(0xFFE8F5E9),
                    const Color(0xFF4CAF50),
                  ),
                  _buildPaymentRow(
                    Icons.credit_card,
                    "Card",
                    "₹0.00",
                    const Color(0xFFE3F2FD),
                    const Color(0xFF2196F3),
                  ),
                  _buildPaymentRow(
                    Icons.smartphone,
                    "UPI",
                    "₹0.00",
                    const Color(0xFFF3E5F5),
                    const Color(0xFF9C27B0),
                  ),
                  _buildPaymentRow(
                    Icons.account_balance_wallet_outlined,
                    "Wallet",
                    "₹0.00",
                    const Color(0xFFFFF3E0),
                    const Color(0xFFFF9800),
                    isLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- Cash Summary ---
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Cash Summary",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF34405E),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSimpleRow("Opening Cash", "₹0.00"),
                  _buildSimpleRow(
                    "Cash Sales",
                    "+₹31.50",
                    valueColor: const Color(0xFF4CAF50),
                  ),
                  const Divider(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text(
                        "Cash in Drawer",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "₹31.50",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6A5EFF),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () => _showCloseDayPopup(context),
              icon: const Icon(Icons.check_circle_outline, color: Colors.white),
              label: const Text(
                "Close Day & Generate Report",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6A5EFF),
                padding: const EdgeInsets.all(10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                elevation: 0,
              ),
            ), // Space for bottom button
          ],
        ),
      ),

      // --- Bottom Action Button ---
    );
  }

  // --- Helper: Opening Cash Purple Card ---
  Widget _buildOpeningCashCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8B78FF), Color(0xFFAB68FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Opening Cash",
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  "Set",
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            "₹0.00",
            style: TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // --- Helper: White Section Card ---
  Widget _buildSectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  // --- Helper: Payment Rows ---
  Widget _buildPaymentRow(
    IconData icon,
    String label,
    String value,
    Color bgColor,
    Color iconColor, {
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Text(
            label,
            style: const TextStyle(color: Color(0xFF5E6782), fontSize: 15),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ],
      ),
    );
  }

  // --- Helper: Simple Text Rows ---
  Widget _buildSimpleRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF5E6782))),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: valueColor ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // --- POPUP: Close Day Confirmation ---
  void _showCloseDayPopup(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Green Success Header
            Container(
              width: double.infinity,
              height: 100,
              color: const Color(0xFF00C853),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 40),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  const Text(
                    "Close Day?",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "This will finalize today's report with 1 orders and ₹31.50 in sales. Continue?",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF5E6782),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            side: const BorderSide(color: Color(0xFFE0E0E0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: const Text(
                            "Cancel",
                            style: TextStyle(color: Color(0xFF5E6782)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00C853),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            "Close Day",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
