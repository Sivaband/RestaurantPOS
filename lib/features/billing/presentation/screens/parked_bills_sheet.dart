import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/billing/models/cart_item_model.dart';

class ParkedBillsSheet extends StatefulWidget {
  const ParkedBillsSheet({super.key});

  @override
  State<ParkedBillsSheet> createState() => _ParkedBillsSheetState();
}

class _ParkedBillsSheetState extends State<ParkedBillsSheet> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _isProcessingAction = false;

  String? _readFirstId(Map<String, dynamic> bill, List<String> keys) {
    for (final key in keys) {
      final value = bill[key];
      final id = value?.toString().trim();
      if (id != null && id.isNotEmpty) {
        return id;
      }
    }
    return null;
  }

  dynamic _readFirstValue(Map<String, dynamic> source, List<String> keys) {
    for (final key in keys) {
      if (!source.containsKey(key)) continue;
      final value = source[key];
      if (value != null) return value;
    }
    return null;
  }

  int _parseInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  double _parseDouble(dynamic value, {double fallback = 0.0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  List<CartItem> _parseItemsFromNotes(Map<String, dynamic> order) {
    final notesRaw = order['notes']?.toString();
    if (notesRaw == null || notesRaw.isEmpty) {
      return const [];
    }

    const marker = '__PARKED_ITEMS__:';
    final markerIndex = notesRaw.indexOf(marker);
    if (markerIndex == -1) {
      return const [];
    }

    final jsonText = notesRaw.substring(markerIndex + marker.length).trim();
    if (jsonText.isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! List) {
        return const [];
      }
      return _parseCartItems({'items': decoded});
    } catch (_) {
      return const [];
    }
  }

  String _displayNote(String? rawNote) {
    if (rawNote == null || rawNote.isEmpty) return '';
    const marker = '__PARKED_ITEMS__:';
    final markerIndex = rawNote.indexOf(marker);
    if (markerIndex == -1) return rawNote;
    return rawNote.substring(0, markerIndex).trim();
  }

  @override
  void initState() {
    super.initState();
    _future = _loadParkedBills();
  }

  Future<List<Map<String, dynamic>>> _loadParkedBills() async {
    final shopId = ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      return const [];
    }
    return SupabaseRepository().fetchParkedBillsForShop(shopId);
  }

  String _formatCurrency(num? value) {
    final amount = (value ?? 0).toDouble();
    return 'Rs.${amount.toStringAsFixed(2)}';
  }

  String _formatDateTime(String? raw) {
    final date = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '-';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month ${hour}:$minute';
  }

  Future<void> _refreshParkedBills() async {
    setState(() {
      _future = _loadParkedBills();
    });
  }

  List<CartItem> _parseCartItems(Map<String, dynamic> order) {
    dynamic rawItems = _readFirstValue(order, const [
      'line_items',
      'lineItems',
      'items',
      'cart_items',
      'cartItems',
      'order_items',
      'orderItems',
      'products',
    ]);

    // Some APIs wrap order rows in nested maps.
    if (rawItems == null) {
      final nested = _readFirstValue(order, const ['order', 'data', 'payload']);
      if (nested is Map) {
        rawItems = _readFirstValue(Map<String, dynamic>.from(nested), const [
          'line_items',
          'lineItems',
          'items',
          'cart_items',
          'cartItems',
          'order_items',
          'orderItems',
          'products',
        ]);
      }
    }

    if (rawItems is String && rawItems.isNotEmpty) {
      try {
        rawItems = jsonDecode(rawItems);
      } catch (_) {
        rawItems = null;
      }
    }

    // Some backends return item collections as keyed maps instead of arrays.
    if (rawItems is Map) {
      rawItems = rawItems.values.toList();
    }

    if (rawItems is! List) {
      return const [];
    }

    final parsed = <CartItem>[];
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final name = (_readFirstValue(item, const [
                'name',
                'item_name',
                'product_name',
                'title',
              ])?.toString() ??
              '')
          .trim();
      if (name.isEmpty) continue;

      final quantity = _parseInt(
        _readFirstValue(item, const ['quantity', 'qty', 'count']),
        fallback: 1,
      );
      final price = _parseDouble(
        _readFirstValue(item, const [
          'price',
          'unit_price',
          'unitPrice',
          'rate',
          'amount',
        ]),
      );

      if (quantity <= 0) continue;

      parsed.add(
        CartItem(
          id: DateTime.now().toString(),
          productId: (_readFirstValue(item, const [
                'product_id',
                'productId',
                'id',
                'item_id',
                'sku',
              ])?.toString() ??
              name),
          name: name,
          price: price,
          quantity: quantity,
        ),
      );
    }

    return parsed;
  }

  Future<void> _resumeBill({
    required Map<String, dynamic> bill,
    required bool goToCheckout,
  }) async {
    if (_isProcessingAction) return;

    final parkedBillId = _readFirstId(bill, const ['parked_bill_id', 'id']);
    final orderId = _readFirstId(
      bill,
      const ['order_id', 'orderId', 'bill_id', 'billId', 'id'],
    );
    if (orderId == null || orderId.isEmpty) return;

    setState(() {
      _isProcessingAction = true;
    });

    try {
      final fullOrder =
          await SupabaseRepository().fetchOrderById(orderId) ?? bill;
      var items = _parseCartItems(fullOrder);
      if (items.isEmpty) {
        // Fallback to original parked row payload if fetched order lacks item fields.
        items = _parseCartItems(bill);
      }
      if (items.isEmpty) {
        items = _parseItemsFromNotes(fullOrder);
      }
      if (items.isEmpty) {
        items = _parseItemsFromNotes(bill);
      }

      if (items.isEmpty) {
        final total = _parseDouble(
          _readFirstValue(
              fullOrder, const ['total_amount', 'totalAmount', 'total']),
          fallback: _parseDouble(
            _readFirstValue(
                bill, const ['total_amount', 'totalAmount', 'total']),
          ),
        );

        if (total > 0) {
          items = [
            CartItem(
              id: 'restored_$orderId',
              productId: 'restored_$orderId',
              name: 'Restored Parked Bill',
              price: total,
              quantity: 1,
            ),
          ];
        }
      }

      if (items.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No saved items found for this parked bill.'),
          ),
        );
        return;
      }

      // Removing parked row ensures it disappears from parked list immediately.
      await SupabaseRepository().deleteParkedOrder(
        orderId: orderId,
        parkedBillId: parkedBillId,
      );

      if (!mounted) return;
      if (items.length == 1 && items.first.name == 'Restored Parked Bill') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Bill restored with total only. Item details were not available.'),
          ),
        );
      }
      Navigator.pop(context, {
        'action': goToCheckout ? 'checkout' : 'add_items',
        'items': items,
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to open parked bill: $e')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isProcessingAction = false;
      });
    }
  }

  Future<void> _deleteBill(Map<String, dynamic> bill) async {
    if (_isProcessingAction) return;

    final parkedBillId = _readFirstId(bill, const ['parked_bill_id', 'id']);
    final orderId = _readFirstId(
      bill,
      const ['order_id', 'orderId', 'bill_id', 'billId', 'id'],
    );
    if (orderId == null || orderId.isEmpty) return;

    final shouldDelete = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete parked bill?'),
            content:
                const Text('This parked bill will be removed permanently.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style:
                    FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!shouldDelete) return;

    setState(() {
      _isProcessingAction = true;
    });

    try {
      await SupabaseRepository().deleteParkedOrder(
        orderId: orderId,
        parkedBillId: parkedBillId,
      );
      await _refreshParkedBills();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parked bill deleted.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete parked bill: $e')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isProcessingAction = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      // Limits height to half the screen
      height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          /// HEADER SECTION
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              children: [
                // Icon with tinted background
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.shopping_bag_outlined,
                      color: Colors.orange, size: 28),
                ),
                const SizedBox(width: 15),
                // Title and Count
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _future,
                  builder: (context, snapshot) {
                    final count = snapshot.data?.length ?? 0;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Parked Bills",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xff1E293B)),
                        ),
                        Text(
                          "$count saved",
                          style: const TextStyle(
                              fontSize: 13, color: Colors.blueGrey),
                        ),
                      ],
                    );
                  },
                ),
                const Spacer(),
                // Close Button
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child:
                        const Icon(Icons.close, size: 20, color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),

          const Divider(thickness: 1, color: Color(0xffF1F5F9)),

          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Failed to load parked bills: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  );
                }

                final bills = snapshot.data ?? const [];
                if (bills.isEmpty) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shopping_bag_outlined,
                        size: 100,
                        color: Colors.blueGrey.withOpacity(0.1),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        "No parked bills",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff64748B),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 40),
                        child: Text(
                          "Hold bills to save them for later and process other customers first.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.grey, fontSize: 14, height: 1.4),
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: bills.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final bill = bills[index];
                    final mobile = bill['customer_mobile']?.toString();
                    final note = _displayNote(bill['notes']?.toString());

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xffF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xffE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Bill ${index + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xff1E293B),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Total: ${_formatCurrency(bill['total_amount'] as num?)}',
                                  style:
                                      const TextStyle(color: Color(0xff334155)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  mobile == null || mobile.isEmpty
                                      ? 'Mobile: -'
                                      : 'Mobile: $mobile',
                                  style: const TextStyle(
                                      color: Color(0xff64748B), fontSize: 12),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Saved: ${_formatDateTime(bill['created_at']?.toString())}',
                                  style: const TextStyle(
                                      color: Color(0xff64748B), fontSize: 12),
                                ),
                                if (note.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Note: $note',
                                    style: const TextStyle(
                                        color: Color(0xff64748B), fontSize: 12),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Parked',
                                  style: TextStyle(
                                      color: Colors.orange,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: _isProcessingAction
                                        ? null
                                        : () => _deleteBill(bill),
                                    child: const Text('Delete'),
                                  ),
                                  const SizedBox(width: 4),
                                  TextButton(
                                    onPressed: _isProcessingAction
                                        ? null
                                        : () => _resumeBill(
                                            bill: bill, goToCheckout: false),
                                    child: const Text('Add Items'),
                                  ),
                                  const SizedBox(width: 4),
                                  ElevatedButton(
                                    onPressed: _isProcessingAction
                                        ? null
                                        : () => _resumeBill(
                                            bill: bill, goToCheckout: true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xff6C63FF),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      minimumSize: Size.zero,
                                    ),
                                    child: const Text('Checkout'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
