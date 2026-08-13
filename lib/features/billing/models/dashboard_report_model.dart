enum ReportPeriod { today, yesterday, weekly, monthly, yearly, custom }

enum ShiftFilter { all, morning, afternoon, evening, night }

class TrendPoint {
  final String label; // e.g. "22/5" or "8 AM"
  final String subLabel; // e.g. "Thu" or "May 22"
  final double amount;
  final double factor; // 0.0 to 1.0 relative height for bar chart
  final int orderCount;

  const TrendPoint({
    required this.label,
    required this.subLabel,
    required this.amount,
    required this.factor,
    required this.orderCount,
  });
}

class HourlySalesPoint {
  final String hourLabel; // e.g. "8 AM"
  final double amount;
  final int orderCount;

  const HourlySalesPoint({
    required this.hourLabel,
    required this.amount,
    required this.orderCount,
  });
}

class TopSellingItem {
  final String name;
  final int quantitySold;
  final double totalRevenue;

  const TopSellingItem({
    required this.name,
    required this.quantitySold,
    required this.totalRevenue,
  });
}

class CategoryAnalytics {
  final String name;
  final double totalRevenue;
  final int itemCount;
  final double percentage;

  const CategoryAnalytics({
    required this.name,
    required this.totalRevenue,
    required this.itemCount,
    required this.percentage,
  });
}

class PaymentBreakdown {
  final String method; // 'Cash', 'UPI', 'Card', 'Split', 'Other'
  final double amount;
  final int count;
  final double percentage; // 0.0 to 100.0

  const PaymentBreakdown({
    required this.method,
    required this.amount,
    required this.count,
    required this.percentage,
  });
}

class ShiftSalesBreakdown {
  final String shiftName; // 'Morning', 'Afternoon', 'Evening', 'Night'
  final double amount;
  final int orderCount;

  const ShiftSalesBreakdown({
    required this.shiftName,
    required this.amount,
    required this.orderCount,
  });
}

class DashboardReport {
  final ReportPeriod period;
  final ShiftFilter shiftFilter;
  final String dateRangeText;
  final String lastUpdatedText;
  final String businessType; // 'retail', 'restaurant', 'service'

  // Key Metrics
  final double totalSales;
  final int completedOrdersCount;
  final int pendingOrdersCount;
  final int cancelledOrdersCount;
  final int refundedOrdersCount;
  final int totalOrdersCount;

  final double avgOrderValue;
  final double avgItemsPerOrder;
  final double highestOrderValue;
  final double lowestOrderValue;

  final double totalDiscount;
  final double avgDiscount;
  final double highestDiscount;

  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double totalTax;

  // Previous Period Comparison for Growth
  final double previousSales;
  final int previousCompletedOrders;
  final double previousAvgOrderValue;

  final double salesGrowthPct;
  final double ordersGrowthPct;
  final double aovGrowthPct;

  // Breakdown & Lists
  final List<PaymentBreakdown> paymentBreakdowns;
  final List<ShiftSalesBreakdown> shiftBreakdowns;
  final List<CategoryAnalytics> categoryBreakdowns;
  final List<TrendPoint> trendPoints;
  final List<HourlySalesPoint> hourlyPoints;
  final List<TopSellingItem> topItems;
  final List<TopSellingItem> lowItems;
  final List<String> insights;

  const DashboardReport({
    required this.period,
    required this.shiftFilter,
    required this.dateRangeText,
    required this.lastUpdatedText,
    required this.businessType,
    required this.totalSales,
    required this.completedOrdersCount,
    required this.pendingOrdersCount,
    required this.cancelledOrdersCount,
    required this.refundedOrdersCount,
    required this.totalOrdersCount,
    required this.avgOrderValue,
    required this.avgItemsPerOrder,
    required this.highestOrderValue,
    required this.lowestOrderValue,
    required this.totalDiscount,
    required this.avgDiscount,
    required this.highestDiscount,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.igstAmount,
    required this.totalTax,
    required this.previousSales,
    required this.previousCompletedOrders,
    required this.previousAvgOrderValue,
    required this.salesGrowthPct,
    required this.ordersGrowthPct,
    required this.aovGrowthPct,
    required this.paymentBreakdowns,
    required this.shiftBreakdowns,
    required this.categoryBreakdowns,
    required this.trendPoints,
    required this.hourlyPoints,
    required this.topItems,
    required this.lowItems,
    required this.insights,
  });

  factory DashboardReport.empty({
    ReportPeriod period = ReportPeriod.weekly,
    ShiftFilter shiftFilter = ShiftFilter.all,
    String businessType = 'restaurant',
  }) {
    final now = DateTime.now();
    return DashboardReport(
      period: period,
      shiftFilter: shiftFilter,
      dateRangeText: 'Selected Period',
      lastUpdatedText: '${now.hour}:${now.minute.toString().padLeft(2, '0')}',
      businessType: businessType,
      totalSales: 0.0,
      completedOrdersCount: 0,
      pendingOrdersCount: 0,
      cancelledOrdersCount: 0,
      refundedOrdersCount: 0,
      totalOrdersCount: 0,
      avgOrderValue: 0.0,
      avgItemsPerOrder: 0.0,
      highestOrderValue: 0.0,
      lowestOrderValue: 0.0,
      totalDiscount: 0.0,
      avgDiscount: 0.0,
      highestDiscount: 0.0,
      cgstAmount: 0.0,
      sgstAmount: 0.0,
      igstAmount: 0.0,
      totalTax: 0.0,
      previousSales: 0.0,
      previousCompletedOrders: 0,
      previousAvgOrderValue: 0.0,
      salesGrowthPct: 0.0,
      ordersGrowthPct: 0.0,
      aovGrowthPct: 0.0,
      paymentBreakdowns: const [],
      shiftBreakdowns: const [],
      categoryBreakdowns: const [],
      trendPoints: const [],
      hourlyPoints: const [],
      topItems: const [],
      lowItems: const [],
      insights: const ['Start billing to see real-time store performance insights.'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'period': period.index,
      'shiftFilter': shiftFilter.index,
      'dateRangeText': dateRangeText,
      'lastUpdatedText': lastUpdatedText,
      'businessType': businessType,
      'totalSales': totalSales,
      'completedOrdersCount': completedOrdersCount,
      'pendingOrdersCount': pendingOrdersCount,
      'cancelledOrdersCount': cancelledOrdersCount,
      'refundedOrdersCount': refundedOrdersCount,
      'totalOrdersCount': totalOrdersCount,
      'avgOrderValue': avgOrderValue,
      'avgItemsPerOrder': avgItemsPerOrder,
      'highestOrderValue': highestOrderValue,
      'lowestOrderValue': lowestOrderValue,
      'totalDiscount': totalDiscount,
      'avgDiscount': avgDiscount,
      'highestDiscount': highestDiscount,
      'cgstAmount': cgstAmount,
      'sgstAmount': sgstAmount,
      'igstAmount': igstAmount,
      'totalTax': totalTax,
      'previousSales': previousSales,
      'previousCompletedOrders': previousCompletedOrders,
      'previousAvgOrderValue': previousAvgOrderValue,
      'salesGrowthPct': salesGrowthPct,
      'ordersGrowthPct': ordersGrowthPct,
      'aovGrowthPct': aovGrowthPct,
      'paymentBreakdowns': paymentBreakdowns
          .map((p) => {
                'method': p.method,
                'amount': p.amount,
                'count': p.count,
                'percentage': p.percentage,
              })
          .toList(),
      'shiftBreakdowns': shiftBreakdowns
          .map((s) => {
                'shiftName': s.shiftName,
                'amount': s.amount,
                'orderCount': s.orderCount,
              })
          .toList(),
      'categoryBreakdowns': categoryBreakdowns
          .map((c) => {
                'name': c.name,
                'totalRevenue': c.totalRevenue,
                'itemCount': c.itemCount,
                'percentage': c.percentage,
              })
          .toList(),
      'trendPoints': trendPoints
          .map((t) => {
                'label': t.label,
                'subLabel': t.subLabel,
                'amount': t.amount,
                'factor': t.factor,
                'orderCount': t.orderCount,
              })
          .toList(),
      'hourlyPoints': hourlyPoints
          .map((h) => {
                'hourLabel': h.hourLabel,
                'amount': h.amount,
                'orderCount': h.orderCount,
              })
          .toList(),
      'topItems': topItems
          .map((i) => {
                'name': i.name,
                'quantitySold': i.quantitySold,
                'totalRevenue': i.totalRevenue,
              })
          .toList(),
      'lowItems': lowItems
          .map((i) => {
                'name': i.name,
                'quantitySold': i.quantitySold,
                'totalRevenue': i.totalRevenue,
              })
          .toList(),
      'insights': insights,
    };
  }

  factory DashboardReport.fromMap(Map<String, dynamic> map) {
    final periodIdx = map['period'] as int? ?? 2;
    final shiftIdx = map['shiftFilter'] as int? ?? 0;

    return DashboardReport(
      period: ReportPeriod.values[periodIdx.clamp(0, ReportPeriod.values.length - 1)],
      shiftFilter: ShiftFilter.values[shiftIdx.clamp(0, ShiftFilter.values.length - 1)],
      dateRangeText: map['dateRangeText']?.toString() ?? 'Selected Period',
      lastUpdatedText: map['lastUpdatedText']?.toString() ?? '',
      businessType: map['businessType']?.toString() ?? 'restaurant',
      totalSales: (map['totalSales'] as num?)?.toDouble() ?? 0.0,
      completedOrdersCount: (map['completedOrdersCount'] as num?)?.toInt() ?? 0,
      pendingOrdersCount: (map['pendingOrdersCount'] as num?)?.toInt() ?? 0,
      cancelledOrdersCount: (map['cancelledOrdersCount'] as num?)?.toInt() ?? 0,
      refundedOrdersCount: (map['refundedOrdersCount'] as num?)?.toInt() ?? 0,
      totalOrdersCount: (map['totalOrdersCount'] as num?)?.toInt() ?? 0,
      avgOrderValue: (map['avgOrderValue'] as num?)?.toDouble() ?? 0.0,
      avgItemsPerOrder: (map['avgItemsPerOrder'] as num?)?.toDouble() ?? 0.0,
      highestOrderValue: (map['highestOrderValue'] as num?)?.toDouble() ?? 0.0,
      lowestOrderValue: (map['lowestOrderValue'] as num?)?.toDouble() ?? 0.0,
      totalDiscount: (map['totalDiscount'] as num?)?.toDouble() ?? 0.0,
      avgDiscount: (map['avgDiscount'] as num?)?.toDouble() ?? 0.0,
      highestDiscount: (map['highestDiscount'] as num?)?.toDouble() ?? 0.0,
      cgstAmount: (map['cgstAmount'] as num?)?.toDouble() ?? 0.0,
      sgstAmount: (map['sgstAmount'] as num?)?.toDouble() ?? 0.0,
      igstAmount: (map['igstAmount'] as num?)?.toDouble() ?? 0.0,
      totalTax: (map['totalTax'] as num?)?.toDouble() ?? 0.0,
      previousSales: (map['previousSales'] as num?)?.toDouble() ?? 0.0,
      previousCompletedOrders: (map['previousCompletedOrders'] as num?)?.toInt() ?? 0,
      previousAvgOrderValue: (map['previousAvgOrderValue'] as num?)?.toDouble() ?? 0.0,
      salesGrowthPct: (map['salesGrowthPct'] as num?)?.toDouble() ?? 0.0,
      ordersGrowthPct: (map['ordersGrowthPct'] as num?)?.toDouble() ?? 0.0,
      aovGrowthPct: (map['aovGrowthPct'] as num?)?.toDouble() ?? 0.0,
      paymentBreakdowns: (map['paymentBreakdowns'] as List? ?? [])
          .map((p) => PaymentBreakdown(
                method: p['method']?.toString() ?? '',
                amount: (p['amount'] as num?)?.toDouble() ?? 0.0,
                count: (p['count'] as num?)?.toInt() ?? 0,
                percentage: (p['percentage'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList(),
      shiftBreakdowns: (map['shiftBreakdowns'] as List? ?? [])
          .map((s) => ShiftSalesBreakdown(
                shiftName: s['shiftName']?.toString() ?? '',
                amount: (s['amount'] as num?)?.toDouble() ?? 0.0,
                orderCount: (s['orderCount'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
      categoryBreakdowns: (map['categoryBreakdowns'] as List? ?? [])
          .map((c) => CategoryAnalytics(
                name: c['name']?.toString() ?? '',
                totalRevenue: (c['totalRevenue'] as num?)?.toDouble() ?? 0.0,
                itemCount: (c['itemCount'] as num?)?.toInt() ?? 0,
                percentage: (c['percentage'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList(),
      trendPoints: (map['trendPoints'] as List? ?? [])
          .map((t) => TrendPoint(
                label: t['label']?.toString() ?? '',
                subLabel: t['subLabel']?.toString() ?? '',
                amount: (t['amount'] as num?)?.toDouble() ?? 0.0,
                factor: (t['factor'] as num?)?.toDouble() ?? 0.0,
                orderCount: (t['orderCount'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
      hourlyPoints: (map['hourlyPoints'] as List? ?? [])
          .map((h) => HourlySalesPoint(
                hourLabel: h['hourLabel']?.toString() ?? '',
                amount: (h['amount'] as num?)?.toDouble() ?? 0.0,
                orderCount: (h['orderCount'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
      topItems: (map['topItems'] as List? ?? [])
          .map((i) => TopSellingItem(
                name: i['name']?.toString() ?? '',
                quantitySold: (i['quantitySold'] as num?)?.toInt() ?? 0,
                totalRevenue: (i['totalRevenue'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList(),
      lowItems: (map['lowItems'] as List? ?? [])
          .map((i) => TopSellingItem(
                name: i['name']?.toString() ?? '',
                quantitySold: (i['quantitySold'] as num?)?.toInt() ?? 0,
                totalRevenue: (i['totalRevenue'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList(),
      insights: (map['insights'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}
