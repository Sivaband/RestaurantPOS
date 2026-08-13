import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
import 'package:pos_bill/features/billing/providers/reports_refresh_provider.dart';
import '../../models/dashboard_report_model.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  final String? shopId;
  const ReportsScreen({super.key, this.shopId});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  final SupabaseRepository _repository = SupabaseRepository();

  ReportPeriod _selectedPeriod = ReportPeriod.weekly;
  final ShiftFilter _selectedShift = ShiftFilter.all;
  DateTimeRange? _customDateRange;

  bool _isLoading = false;
  String? _errorMessage;
  DashboardReport? _report;
  bool _isOfflineCache = false;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  String get _activeShopId =>
      widget.shopId ??
      EmployeeSession.shopId ??
      ShopSession.selectedShopId ??
      '';

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final prefs = await SharedPreferences.getInstance();

    // 1. Restore static sessions if shop ID is missing
    if (_activeShopId.isEmpty) {
      await ShopSession.restore();
      await EmployeeSession.restore();
    }

    // 2. Resolve shop ID with fallbacks to SharedPreferences
    String targetShopId = _activeShopId;
    if (targetShopId.isEmpty) {
      targetShopId = prefs.getString('last_active_shop_id') ??
          prefs.getString('shop_session_selected_shop_id') ??
          '';
    }

    if (targetShopId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'No active shop selected. Please select a shop from settings or billing home.';
      });
      return;
    }

    final settings = ref.read(settingsProvider);
    final bType =
        settings.businessType.isNotEmpty ? settings.businessType : 'retail';

    // 3. Restore local offline cache immediately
    final cacheKey =
        'report_${targetShopId}_${_selectedPeriod.name}_${_selectedShift.name}';
    final cachedRaw = prefs.getString(cacheKey);
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final Map<String, dynamic> map = jsonDecode(cachedRaw);
        setState(() {
          _report = DashboardReport.fromMap(map);
          _isOfflineCache = true;
        });
      } catch (_) {}
    }

    // 4. Fetch fresh real-time analytics from database
    try {
      final freshReport = await _repository.fetchDashboardReport(
        shopId: targetShopId,
        period: _selectedPeriod,
        shiftFilter: _selectedShift,
        customRange: _customDateRange,
        businessType: bType,
      );

      setState(() {
        _report = freshReport;
        _isLoading = false;
        _isOfflineCache = false;
        _errorMessage = null;
      });

      // Update cache
      await prefs.setString(cacheKey, jsonEncode(freshReport.toMap()));
    } catch (e) {
      setState(() {
        _isLoading = false;
        if (_report == null) {
          _errorMessage = 'Unable to load live reports: $e';
        } else {
          _errorMessage =
              'Offline mode: Displaying last synced cached analytics.';
        }
      });
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _customDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xff6C63FF),
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _selectedPeriod = ReportPeriod.custom;
      });
      _loadReport();
    }
  }

  void _showPeriodMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Select Report Period',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.today, color: Color(0xff4F46E5)),
                title: const Text('Today'),
                selected: _selectedPeriod == ReportPeriod.today,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedPeriod = ReportPeriod.today);
                  _loadReport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.history, color: Color(0xff4F46E5)),
                title: const Text('Yesterday'),
                selected: _selectedPeriod == ReportPeriod.yesterday,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedPeriod = ReportPeriod.yesterday);
                  _loadReport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.view_week, color: Color(0xff4F46E5)),
                title: const Text('Weekly (Last 7 Days)'),
                selected: _selectedPeriod == ReportPeriod.weekly,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedPeriod = ReportPeriod.weekly);
                  _loadReport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_month, color: Color(0xff4F46E5)),
                title: const Text('Monthly (This Month)'),
                selected: _selectedPeriod == ReportPeriod.monthly,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedPeriod = ReportPeriod.monthly);
                  _loadReport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_today, color: Color(0xff4F46E5)),
                title: const Text('Yearly (This Year)'),
                selected: _selectedPeriod == ReportPeriod.yearly,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedPeriod = ReportPeriod.yearly);
                  _loadReport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.date_range, color: Color(0xff4F46E5)),
                title: const Text('Custom Date Range...'),
                selected: _selectedPeriod == ReportPeriod.custom,
                onTap: () {
                  Navigator.pop(context);
                  _pickCustomDateRange();
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _shareToWhatsApp() {
    if (_report == null) return;
    final r = _report!;
    final shopName =
        ShopSession.selectedShopName ?? EmployeeSession.shopName ?? 'Our Store';

    final text = '''
📊 *Today's Sales Report - $shopName*
📅 Period: ${r.dateRangeText}

💰 *Total Sales*: ₹${r.totalSales.toStringAsFixed(2)}
📦 *Orders*: ${r.completedOrdersCount}
🛒 *Avg Order Value*: ₹${r.avgOrderValue.toStringAsFixed(2)}

💳 *Payment Breakdown*:
${r.paymentBreakdowns.map((p) => '• ${p.method}: ₹${p.amount.toStringAsFixed(2)} (${p.percentage.toStringAsFixed(0)}%)').join('\n')}

🔥 *Top Seller*: ${r.topItems.isNotEmpty ? r.topItems.first.name : 'N/A'} (${r.topItems.isNotEmpty ? r.topItems.first.quantitySold : 0} sold)

_Generated by POS Mobile_
''';

    SharePlus.instance
        .share(ShareParams(text: text, subject: '$shopName Sales Report'));
  }

  String _formatCurrency(double value) {
    return '₹${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(reportsRefreshProvider, (_, __) {
      _loadReport();
    });

    final shopName = EmployeeSession.shopName ??
        ShopSession.selectedShopName ??
        'siva\'foods';
    final settings = ref.watch(settingsProvider);
    final businessType = settings.businessType.toUpperCase();

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 1024;

        return Scaffold(
          backgroundColor: const Color(0xffF8FAFC),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadReport,
              color: const Color(0xff4F46E5),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// 1. TOP HEADER BAR
                    _buildHeader(shopName, businessType),

                    const SizedBox(height: 16),

                    /// 2. PERIOD SELECTOR BAR WITH FILTER
                    _buildPeriodFilterBar(),

                    if (_isOfflineCache) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.wifi_off_rounded,
                                size: 14, color: Colors.amber),
                            const SizedBox(width: 6),
                            Text(
                              'Offline Cache • Last synced at ${_report?.lastUpdatedText ?? ''}',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.amber.shade900,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (_errorMessage != null && !_isOfflineCache) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          _errorMessage!,
                          style:
                              const TextStyle(color: Colors.red, fontSize: 12),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    if (_isLoading && _report == null)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 60),
                        child: Center(
                            child: CircularProgressIndicator(
                                color: Color(0xff4F46E5))),
                      )
                    else if (_report != null) ...[
                      /// 3. HERO TOTAL SALES CARD
                      _buildHeroSalesCard(_report!),

                      const SizedBox(height: 16),

                      /// 4. 4 KPI CARDS GRID (RESPONSIVE)
                      _buildKpiGrid(_report!, isDesktop),

                      const SizedBox(height: 16),

                      /// 5. PAYMENT SUMMARY & REVENUE TREND
                      if (width >= 800)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                flex: 5,
                                child: _buildPaymentSummaryCard(_report!)),
                            const SizedBox(width: 16),
                            Expanded(
                                flex: 6,
                                child: _buildRevenueTrendChart(_report!)),
                          ],
                        )
                      else ...[
                        _buildPaymentSummaryCard(_report!),
                        const SizedBox(height: 16),
                        _buildRevenueTrendChart(_report!),
                      ],

                      const SizedBox(height: 16),

                      /// 6. ORDER STATUS, TOP SELLING ITEMS & TOP CATEGORIES (RESPONSIVE)
                      if (width >= 960)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildOrderStatusCard(_report!)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: _buildTopSellingItemsCard(_report!)),
                            const SizedBox(width: 14),
                            Expanded(child: _buildTopCategoriesCard(_report!)),
                          ],
                        )
                      else if (width >= 650) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildOrderStatusCard(_report!)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: _buildTopSellingItemsCard(_report!)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildTopCategoriesCard(_report!),
                      ] else ...[
                        _buildOrderStatusCard(_report!),
                        const SizedBox(height: 16),
                        _buildTopSellingItemsCard(_report!),
                        const SizedBox(height: 16),
                        _buildTopCategoriesCard(_report!),
                      ],

                      const SizedBox(height: 16),

                      /// 7. INSIGHTS FOR YOU CARD
                      _buildInsightsCard(_report!),

                      const SizedBox(height: 20),

                      /// 8. EXPORT TOOLBAR
                      _buildExportToolbar(),

                      const SizedBox(height: 24),
                    ] else ...[
                      /// FALLBACK EMPTY / ERROR STATE
                      const SizedBox(height: 40),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bar_chart_rounded,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _errorMessage ?? 'No Sales Yet',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _errorMessage != null
                                    ? 'Ensure a valid shop is selected or pull down to reload.'
                                    : 'Start billing to see your real-time analytics.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13, color: Colors.grey.shade500),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                onPressed: _loadReport,
                                icon: const Icon(Icons.refresh_rounded,
                                    size: 18),
                                label: const Text('Reload Report'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xff4F46E5),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 1. TOP HEADER BAR
  Widget _buildHeader(String shopName, String businessType) {
    final dateRangeStr = _report?.dateRangeText ?? '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: const Text(
                  "Dashboard",
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              InkWell(
                onTap: () {
                  _showPeriodMenu(context);
                },
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.storefront_rounded,
                        size: 15, color: Colors.grey.shade700),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade800,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.keyboard_arrow_down_rounded,
                        size: 16, color: Colors.grey.shade600),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        /// DATE RANGE CHIP
        if (dateRangeStr.isNotEmpty)
          InkWell(
            onTap: _pickCustomDateRange,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 13, color: Color(0xff4F46E5)),
                  const SizedBox(width: 5),
                  Text(
                    dateRangeStr,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xff0F172A),
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 15, color: Colors.grey),
                ],
              ),
            ),
          ),

        const SizedBox(width: 6),

        /// REFRESH BUTTON
        InkWell(
          onTap: _loadReport,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.refresh_rounded,
                size: 17, color: Color(0xff4F46E5)),
          ),
        ),
      ],
    );
  }

  /// 2. PERIOD SELECTOR BAR WITH FILTER
  Widget _buildPeriodFilterBar() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xffF1F5F9),
              borderRadius: BorderRadius.circular(30),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildPillTab('Today', ReportPeriod.today),
                  _buildPillTab('Yesterday', ReportPeriod.yesterday),
                  _buildPillTab('Weekly', ReportPeriod.weekly),
                  _buildPillTab('Monthly', ReportPeriod.monthly),
                  _buildPillTab('Yearly', ReportPeriod.yearly),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _showPeriodMenu(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.tune_rounded,
                size: 18, color: Color(0xff4F46E5)),
          ),
        ),
      ],
    );
  }

  Widget _buildPillTab(String label, ReportPeriod period) {
    final active = _selectedPeriod == period;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPeriod = period;
          _customDateRange = null;
        });
        _loadReport();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xff4F46E5) : Colors.transparent,
          borderRadius: BorderRadius.circular(25),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: const Color(0xff4F46E5).withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
              color: active ? Colors.white : const Color(0xff64748B),
            ),
          ),
        ),
      ),
    );
  }

  /// 3. HERO TOTAL SALES CARD WITH GRADIENT & SPARKLINE
  Widget _buildHeroSalesCard(DashboardReport r) {
    final isNew = r.previousSales <= 0 && r.totalSales > 0;
    final isPositive = r.salesGrowthPct >= 0;
    final growthText = isNew
        ? 'New'
        : '${isPositive ? '↗' : '↘'} ${r.salesGrowthPct.abs().toStringAsFixed(1)}%';
    final totalSalesVal = r.totalSales;
    final updatedTime =
        r.lastUpdatedText.isNotEmpty ? r.lastUpdatedText : 'Just now';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff4F46E5), Color(0xff7C3AED), Color(0xff9333EA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xff4F46E5).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          /// SPARKLINE GRAPH GRAPHIC IN BOTTOM RIGHT
          Positioned(
            right: 0,
            bottom: 0,
            width: 170,
            height: 55,
            child: CustomPaint(
              painter: SparklinePainter(
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Text(
                        "Total Sales",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.info_outline_rounded,
                          size: 14, color: Colors.white.withValues(alpha: 0.7)),
                    ],
                  ),

                  /// FLOATING BAG ICON
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.monetization_on_rounded,
                        color: Colors.white, size: 22),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              Text(
                _formatCurrency(totalSalesVal),
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),

              const SizedBox(height: 10),

              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isPositive
                          ? const Color(0xffDCFCE7)
                          : const Color(0xffFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                            isPositive
                                ? Icons.trending_up_rounded
                                : Icons.trending_down_rounded,
                            color: isPositive
                                ? const Color(0xff16A34A)
                                : const Color(0xffDC2626),
                            size: 13),
                        const SizedBox(width: 3),
                        Text(
                          growthText,
                          style: TextStyle(
                            color: isPositive
                                ? const Color(0xff16A34A)
                                : const Color(0xffDC2626),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    "vs previous period",
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  Icon(Icons.access_time_rounded,
                      size: 13, color: Colors.white.withValues(alpha: 0.7)),
                  const SizedBox(width: 4),
                  Text(
                    updatedTime,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 4. 4 KPI GRID CARDS (REAL DATA)
  Widget _buildKpiGrid(DashboardReport r, bool isDesktop) {
    final completedCount = r.completedOrdersCount;
    final totalSalesVal = r.totalSales;
    final avgVal = r.avgOrderValue;
    final compRate = r.totalOrdersCount > 0
        ? ((r.completedOrdersCount / r.totalOrdersCount) * 100)
        : (r.completedOrdersCount > 0 ? 100.0 : 0.0);

    final isNew = r.previousSales <= 0 && r.totalSales > 0;

    final cards = [
      _buildKpiCard(
        icon: Icons.shopping_bag_outlined,
        iconBg: const Color(0xffDCFCE7),
        iconColor: const Color(0xff16A34A),
        title: 'Orders',
        value: '$completedCount',
        growthPct: r.ordersGrowthPct,
        isPositive: r.ordersGrowthPct >= 0,
        isNew: r.previousCompletedOrders <= 0 && completedCount > 0,
      ),
      _buildKpiCard(
        icon: Icons.trending_up_rounded,
        iconBg: const Color(0xffFEF3C7),
        iconColor: const Color(0xffD97706),
        title: 'Revenue',
        value: _formatCurrency(totalSalesVal),
        growthPct: r.salesGrowthPct,
        isPositive: r.salesGrowthPct >= 0,
        isNew: isNew,
      ),
      _buildKpiCard(
        icon: Icons.shopping_cart_outlined,
        iconBg: const Color(0xffDBEAFE),
        iconColor: const Color(0xff2563EB),
        title: 'Avg. Order Value',
        value: _formatCurrency(avgVal),
        growthPct: r.aovGrowthPct,
        isPositive: r.aovGrowthPct >= 0,
        isNew: r.previousAvgOrderValue <= 0 && avgVal > 0,
      ),
      _buildKpiCard(
        icon: Icons.percent_rounded,
        iconBg: const Color(0xffF3E8FF),
        iconColor: const Color(0xff9333EA),
        title: 'Completion Rate',
        value: '${compRate.toStringAsFixed(1)}%',
        growthPct: r.salesGrowthPct,
        isPositive: r.salesGrowthPct >= 0,
        isNew: isNew,
      ),
    ];

    if (isDesktop) {
      return Row(
        children: cards
            .map((c) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: c,
                  ),
                ))
            .toList(),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.15,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: cards,
    );
  }

  Widget _buildKpiCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String value,
    required double growthPct,
    required bool isPositive,
    bool isNew = false,
  }) {
    final growthStr = isNew
        ? 'New'
        : '${isPositive ? '↗' : '↘'} ${growthPct.abs().toStringAsFixed(1)}%';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                    color: iconBg, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: iconColor, size: 18),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                    fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0F172A),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    growthStr,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isPositive
                          ? const Color(0xff16A34A)
                          : const Color(0xffDC2626),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'vs last period',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 5. PAYMENT SUMMARY CARD WITH REAL DONUT CHART & DETAILS MODAL
  Widget _buildPaymentSummaryCard(DashboardReport r) {
    final payments = r.paymentBreakdowns;
    final totalAmt = r.totalSales;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Payment Summary',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0F172A)),
              ),
              InkWell(
                onTap: () => _showPaymentDetailsModal(context, r),
                child: const Row(
                  children: [
                    Text('View Details',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff4F46E5),
                            fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right_rounded,
                        size: 14, color: Color(0xff4F46E5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (payments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No payment transactions recorded for this period.',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            )
          else
            Row(
              children: [
                /// DONUT CHART CENTERED
                SizedBox(
                  width: 110,
                  height: 110,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(110, 110),
                        painter: DonutChartPainter(
                            items: payments, total: totalAmt),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Total',
                              style: TextStyle(
                                  fontSize: 9, color: Colors.grey.shade500)),
                          Text(
                            '₹${totalAmt.round()}',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xff0F172A)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                /// PAYMENT METHOD LIST
                Expanded(
                  child: Column(
                    children: payments.map((p) {
                      final color = _getPaymentColor(p.method);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                  color: color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                p.method,
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                            Text(
                              _formatCurrency(p.amount),
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 38,
                              child: Text(
                                '${p.percentage.toStringAsFixed(1)}%',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.grey.shade500),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Color _getPaymentColor(String method) {
    switch (method.toUpperCase()) {
      case 'UPI':
        return const Color(0xff6366F1);
      case 'CASH':
        return const Color(0xff22C55E);
      case 'CARD':
        return const Color(0xffF97316);
      case 'SPLIT PAYMENT':
      case 'SPLIT':
        return const Color(0xff3B82F6);
      default:
        return const Color(0xff94A3B8);
    }
  }

  /// 6. REVENUE TREND BAR CHART & DETAILS MODAL
  Widget _buildRevenueTrendChart(DashboardReport r) {
    final List<Map<String, dynamic>> points = r.trendPoints
        .map((t) => {'label': t.label, 'amount': t.amount})
        .toList();

    final double maxAmt = points.fold<double>(0.0,
        (m, t) => (t['amount'] as double) > m ? (t['amount'] as double) : m);
    final double chartMax = maxAmt > 0 ? maxAmt : 1.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Revenue Trend',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0F172A)),
              ),
              InkWell(
                onTap: () => _showTrendDetailsModal(context, r),
                child: const Row(
                  children: [
                    Text('View Details',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff4F46E5),
                            fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right_rounded,
                        size: 14, color: Color(0xff4F46E5)),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          if (points.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text('No order trend recorded for this period.',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            )
          else
            SizedBox(
              height: 130,
              child: Stack(
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildGridLine('₹${maxAmt.round()}'),
                      _buildGridLine('₹${(maxAmt * 0.75).round()}'),
                      _buildGridLine('₹${(maxAmt * 0.5).round()}'),
                      _buildGridLine('₹${(maxAmt * 0.25).round()}'),
                      _buildGridLine('₹0'),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 36, top: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: points.map((p) {
                        final double amt = p['amount'] as double;
                        final String label = p['label'] as String;
                        final double heightFactor =
                            (amt / chartMax).clamp(0.08, 1.0);
                        final bool isMax = amt > 0 && amt == maxAmt;

                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '₹${amt.round()}',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight:
                                    isMax ? FontWeight.bold : FontWeight.w500,
                                color: isMax
                                    ? const Color(0xff4F46E5)
                                    : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              width: 18,
                              height: 75 * heightFactor,
                              decoration: BoxDecoration(
                                color: isMax
                                    ? const Color(0xff4F46E5)
                                    : const Color(0xff818CF8),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight:
                                    isMax ? FontWeight.bold : FontWeight.w500,
                                color: isMax
                                    ? const Color(0xff4F46E5)
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGridLine(String label) {
    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(label,
              style: TextStyle(fontSize: 8, color: Colors.grey.shade400)),
        ),
        Expanded(
          child: Container(
            height: 1,
            color: Colors.grey.shade100,
          ),
        ),
      ],
    );
  }

  /// 7. ORDER STATUS CARD & DETAILS MODAL
  Widget _buildOrderStatusCard(DashboardReport r) {
    final comp = r.completedOrdersCount;
    final pend = r.pendingOrdersCount;
    final canc = r.cancelledOrdersCount;
    final refd = r.refundedOrdersCount;
    final total = r.totalOrdersCount > 0
        ? r.totalOrdersCount
        : (comp + pend + canc + refd);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Order Status',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff0F172A))),
              InkWell(
                onTap: () => _showOrderStatusModal(context, r),
                child: const Row(
                  children: [
                    Text('View All',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff4F46E5),
                            fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right_rounded,
                        size: 14, color: Color(0xff4F46E5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildStatusRow('Completed', comp, const Color(0xff22C55E)),
          const SizedBox(height: 10),
          _buildStatusRow('Pending', pend, const Color(0xffF97316)),
          const SizedBox(height: 10),
          _buildStatusRow('Cancelled', canc, const Color(0xffEF4444)),
          const SizedBox(height: 10),
          _buildStatusRow('Refunded', refd, const Color(0xff94A3B8)),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Orders',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey)),
              Text('$total',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff0F172A))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade700)),
        ),
        Text('$count',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xff0F172A))),
      ],
    );
  }

  /// 8. TOP SELLING ITEMS CARD & DETAILS MODAL
  Widget _buildTopSellingItemsCard(DashboardReport r) {
    final items = r.topItems;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Top Selling Items',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff0F172A))),
              InkWell(
                onTap: () => _showTopItemsModal(context, r),
                child: const Row(
                  children: [
                    Text('View All',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff4F46E5),
                            fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right_rounded,
                        size: 14, color: Color(0xff4F46E5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('No item sales recorded for this period.',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            )
          else
            ...items.take(4).toList().asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: Color(0xff4F46E5),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$idx',
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xffF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.fastfood_rounded,
                          size: 14, color: Color(0xff4F46E5)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${item.quantitySold} Qty',
                            style: TextStyle(
                                fontSize: 9.5, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${item.totalRevenue.round()}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xff0F172A)),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  /// 9. TOP CATEGORIES CARD & DETAILS MODAL
  Widget _buildTopCategoriesCard(DashboardReport r) {
    final categories = r.categoryBreakdowns;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Top Categories',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff0F172A))),
              InkWell(
                onTap: () => _showTopCategoriesModal(context, r),
                child: const Row(
                  children: [
                    Text('View All',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff4F46E5),
                            fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right_rounded,
                        size: 14, color: Color(0xff4F46E5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (categories.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('No category breakdown for this period.',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            )
          else
            ...categories.take(4).map((c) {
              final icon = _getCategoryIcon(c.name);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: const Color(0xff4F46E5)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(c.name,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                        Text('₹${c.totalRevenue.round()}',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Text('${c.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey.shade500)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (c.percentage / 100).clamp(0.02, 1.0),
                        backgroundColor: const Color(0xffEEF2F6),
                        color: const Color(0xff4F46E5),
                        minHeight: 4,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    final c = category.toLowerCase();
    if (c.contains('beverage') ||
        c.contains('drink') ||
        c.contains('tea') ||
        c.contains('coffee')) {
      return Icons.local_cafe_rounded;
    } else if (c.contains('main') ||
        c.contains('food') ||
        c.contains('meal') ||
        c.contains('biryani')) {
      return Icons.restaurant_rounded;
    } else if (c.contains('snack') ||
        c.contains('starter') ||
        c.contains('fast')) {
      return Icons.fastfood_rounded;
    } else if (c.contains('dessert') ||
        c.contains('sweet') ||
        c.contains('cake')) {
      return Icons.cake_rounded;
    }
    return Icons.category_rounded;
  }

  /// 10. INSIGHTS FOR YOU BANNER CARD & DETAILS MODAL
  Widget _buildInsightsCard(DashboardReport r) {
    final bullets = r.insights.isNotEmpty
        ? r.insights
        : [
            if (r.completedOrdersCount > 0)
              'Processed ${r.completedOrdersCount} orders totaling ${_formatCurrency(r.totalSales)}.',
            if (r.avgOrderValue > 0)
              'Average order value for this period is ${_formatCurrency(r.avgOrderValue)}.',
            if (r.topItems.isNotEmpty)
              'Top selling item is "${r.topItems.first.name}" with ${r.topItems.first.quantitySold} units sold.',
          ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xffEEF2FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xffC7D2FE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xff4F46E5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lightbulb_rounded,
                color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Insights for you',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff4F46E5),
                  ),
                ),
                const SizedBox(height: 4),
                ...bullets.map((b) => Text(
                      '• $b',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.indigo.shade900,
                          height: 1.3),
                    )),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () => _showFullReportModal(context, r),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff4F46E5),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text('View Full Report',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// 11. EXPORT TOOLBAR
  Widget _buildExportToolbar() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _shareToWhatsApp,
            icon: const Icon(Icons.share_rounded, size: 16),
            label: const Text('Share WhatsApp',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff25D366),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _loadReport,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Refresh Data',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xff4F46E5),
              side: const BorderSide(color: Color(0xff4F46E5)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }

  // ==================== INTERACTIVE DETAIL MODALS ====================

  void _showPaymentDetailsModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.85,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Payment Breakdown',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff0F172A)),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text('Total: ${_formatCurrency(r.totalSales)}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff4F46E5))),
                  const Divider(height: 24),
                  if (r.paymentBreakdowns.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(
                        child: Text(
                            'No payment transaction data for this period.',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ),
                    )
                  else
                    ...r.paymentBreakdowns.map((p) {
                      final color = _getPaymentColor(p.method);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xffF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.payment_rounded,
                                  color: color, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.method,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold)),
                                  Text('${p.count} transaction(s)',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(_formatCurrency(p.amount),
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                                Text('${p.percentage.toStringAsFixed(1)}%',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xff4F46E5),
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showTrendDetailsModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.85,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Revenue Trend Details',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff0F172A)),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (r.trendPoints.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(
                        child: Text('No revenue trend data available.',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ),
                    )
                  else
                    ...r.trendPoints.map((t) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xffF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(t.label.replaceAll('\n', ' - '),
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            Text(_formatCurrency(t.amount),
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xff4F46E5))),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showOrderStatusModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Order Status Breakdown',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xff0F172A)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(height: 20),
              _buildModalStatusTile(
                  'Completed Orders', r.completedOrdersCount, const Color(0xff22C55E)),
              _buildModalStatusTile(
                  'Pending Orders', r.pendingOrdersCount, const Color(0xffF97316)),
              _buildModalStatusTile(
                  'Cancelled Orders', r.cancelledOrdersCount, const Color(0xffEF4444)),
              _buildModalStatusTile(
                  'Refunded Orders', r.refundedOrdersCount, const Color(0xff94A3B8)),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Orders Processed',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  Text('${r.totalOrdersCount}',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xff4F46E5))),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalStatusTile(String title, int count, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
          Text('$count',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  void _showTopItemsModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'All Top Selling Items',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff0F172A)),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (r.topItems.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(
                        child: Text('No item sales recorded for this period.',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ),
                    )
                  else
                    ...r.topItems.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final item = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xffF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: const BoxDecoration(
                                color: Color(0xff4F46E5),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '$idx',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.name,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold)),
                                  Text('${item.quantitySold} Qty Sold',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600)),
                                ],
                              ),
                            ),
                            Text(_formatCurrency(item.totalRevenue),
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xff4F46E5))),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showTopCategoriesModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'All Category Analytics',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff0F172A)),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (r.categoryBreakdowns.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(
                        child: Text(
                            'No category breakdown data for this period.',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ),
                    )
                  else
                    ...r.categoryBreakdowns.map((c) {
                      final icon = _getCategoryIcon(c.name);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xffF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(icon,
                                    size: 18, color: const Color(0xff4F46E5)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(c.name,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold)),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(_formatCurrency(c.totalRevenue),
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold)),
                                    Text(
                                        '${c.percentage.toStringAsFixed(1)}%',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xff4F46E5),
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (c.percentage / 100).clamp(0.02, 1.0),
                                backgroundColor: const Color(0xffEEF2F6),
                                color: const Color(0xff4F46E5),
                                minHeight: 6,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showFullReportModal(BuildContext context, DashboardReport r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Full Analytics Report',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff0F172A)),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _buildReportStatTile(
                      'Total Sales', _formatCurrency(r.totalSales)),
                  _buildReportStatTile(
                      'Completed Orders', '${r.completedOrdersCount}'),
                  _buildReportStatTile(
                      'Average Order Value', _formatCurrency(r.avgOrderValue)),
                  _buildReportStatTile(
                      'Highest Order Value', _formatCurrency(r.highestOrderValue)),
                  _buildReportStatTile(
                      'Total Discount Given', _formatCurrency(r.totalDiscount)),
                  _buildReportStatTile('Total Tax Collected',
                      _formatCurrency(r.totalTax)),
                  _buildReportStatTile(
                      'CGST', _formatCurrency(r.cgstAmount)),
                  _buildReportStatTile(
                      'SGST', _formatCurrency(r.sgstAmount)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _shareToWhatsApp();
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share Report Summary'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff4F46E5),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReportStatTile(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade700)),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff0F172A))),
        ],
      ),
    );
  }
}

/// CUSTOM PAINTER FOR DONUT CHART
class DonutChartPainter extends CustomPainter {
  final List<PaymentBreakdown> items;
  final double total;

  DonutChartPainter({required this.items, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;
    const strokeWidth = 13.0;

    final bgPaint = Paint()
      ..color = const Color(0xffF1F5F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, bgPaint);

    if (items.isEmpty || total <= 0) return;

    double startAngle = -pi / 2;

    for (final item in items) {
      if (item.amount <= 0) continue;
      final sweepAngle = (item.amount / total) * 2 * pi;
      final paint = Paint()
        ..color = _getPaymentColor(item.method)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        max(0.01, sweepAngle - 0.05),
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  Color _getPaymentColor(String method) {
    switch (method.toUpperCase()) {
      case 'UPI':
        return const Color(0xff6366F1);
      case 'CASH':
        return const Color(0xff22C55E);
      case 'CARD':
        return const Color(0xffF97316);
      case 'SPLIT PAYMENT':
      case 'SPLIT':
        return const Color(0xff3B82F6);
      default:
        return const Color(0xff94A3B8);
    }
  }

  @override
  bool shouldRepaint(covariant DonutChartPainter oldDelegate) => true;
}

/// CUSTOM PAINTER FOR SPARKLINE GRAPH IN HERO CARD
class SparklinePainter extends CustomPainter {
  final Color color;

  SparklinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final w = size.width;
    final h = size.height;

    path.moveTo(0, h * 0.7);
    path.cubicTo(w * 0.25, h * 0.95, w * 0.4, h * 0.15, w * 0.65, h * 0.55);
    path.cubicTo(w * 0.8, h * 0.8, w * 0.9, h * 0.1, w, h * 0.15);

    canvas.drawPath(path, paint);

    final dotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(w, h * 0.15), 4.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant SparklinePainter oldDelegate) => false;
}
