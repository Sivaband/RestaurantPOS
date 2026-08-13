class ShopSettings {
  final String shopName;
  final String address;
  final String phoneNumber;
  final String gstNumber;
  final double taxRate;
  final String currencySymbol;
  final String timeZone;
  final String receiptHeader;
  final String receiptFooter;
  final bool showPrintPreview;
  final String selectedTemplate;
  final String? shopId;
  final String? upiId;

  // Business Type & Features
  final String businessType; // 'retail' or 'restaurant'
  final bool enableShiftMenu;
  final bool autoDetectShift;
  final bool manualShiftOverride;
  final String? currentActiveShiftId;
  final bool enableItemImages;

  // Restaurant Features
  final bool enableTableManagement;
  final bool enableKot;
  final bool enableCombo;

  // Retail Features
  final bool enableInventory;
  final bool enableBarcode;
  final bool enableLowStockAlerts;

  // Billing & Payment
  final String defaultPaymentMethod;
  final bool enableTax;

  // Printer
  final bool autoConnectPrinter;
  final String? savedPrinterName;
  final String paperWidth;
  final bool requirePrinterForPayment;

  // Reports
  final bool enableDailyReport;

  // Bill Copies
  final int billCopies;

  // UPI configuration fields
  final String upiMerchantName;
  final bool enableUpiQr;
  final bool printQrOnReceipt;

  // Extended Payment Settings
  final bool enableUpi;
  final bool enableSplitPayment;
  final bool showQuickCashButtons;

  ShopSettings({
    this.shopName = "",
    this.address = "",
    this.phoneNumber = "",
    this.gstNumber = "",
    this.taxRate = 5.0,
    this.currencySymbol = "₹",
    this.timeZone = "Asia/Kolkata",
    this.receiptHeader = "Thank you for shopping!",
    this.receiptFooter = "Visit again!",
    this.showPrintPreview = true,
    this.selectedTemplate = "Classic Receipt",
    this.shopId,
    this.upiId,
    this.businessType = "restaurant",
    this.enableShiftMenu = true,
    this.autoDetectShift = true,
    this.manualShiftOverride = false,
    this.currentActiveShiftId,
    this.enableItemImages = true,
    this.enableTableManagement = true,
    this.enableKot = true,
    this.enableCombo = false,
    this.enableInventory = true,
    this.enableBarcode = true,
    this.enableLowStockAlerts = true,
    this.defaultPaymentMethod = "cash",
    this.enableTax = true,
    this.autoConnectPrinter = true,
    this.savedPrinterName,
    this.paperWidth = "80mm",
    this.enableDailyReport = true,
    this.upiMerchantName = "",
    this.enableUpiQr = false,
    this.printQrOnReceipt = false,
    this.enableUpi = true,
    this.enableSplitPayment = true,
    this.showQuickCashButtons = true,
    this.requirePrinterForPayment = false,
    int? billCopies,
  }) : this.billCopies = (billCopies ?? 1).clamp(1, 5);

  factory ShopSettings.fromMap(Map<String, dynamic> map) {
    return ShopSettings(
      shopId: map['shop_id']?.toString(),
      upiId: map['scanner']?.toString() ?? map['upi_id']?.toString(),
      shopName: map['shop_name']?.toString() ?? map['name']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      phoneNumber:
          map['phone_number']?.toString() ?? map['phone']?.toString() ?? '',
      gstNumber: map['gst_number']?.toString() ?? '',
      taxRate: (map['tax_rate'] as num?)?.toDouble() ?? 5.0,
      currencySymbol: map['currency_symbol']?.toString() ?? '₹',
      timeZone: map['time_zone']?.toString() ?? 'Asia/Kolkata',
      receiptHeader:
          map['receipt_header']?.toString() ?? 'Thank you for shopping!',
      receiptFooter: map['receipt_footer']?.toString() ?? 'Visit again!',
      showPrintPreview: map['show_print_preview'] == null ? true : (map['show_print_preview'] == true),
      selectedTemplate:
          map['selected_template']?.toString() ?? 'Classic Receipt',
      businessType: map['business_type']?.toString() ?? 'restaurant',
      enableShiftMenu: map['enable_shift_menu'] == null ? true : (map['enable_shift_menu'] == true),
      autoDetectShift: map['auto_detect_shift'] == null ? true : (map['auto_detect_shift'] == true),
      manualShiftOverride: map['manual_shift_override'] == true,
      currentActiveShiftId: map['current_active_shift_id']?.toString(),
      enableItemImages: map['enable_item_images'] == true,
      enableTableManagement: map['enable_table_management'] == null ? true : (map['enable_table_management'] == true),
      enableKot: map['enable_kot'] == null ? true : (map['enable_kot'] == true),
      enableCombo: map['enable_combo'] == true,
      enableInventory: map['enable_inventory'] == null ? true : (map['enable_inventory'] == true),
      enableBarcode: map['enable_barcode'] == null ? true : (map['enable_barcode'] == true),
      enableLowStockAlerts: map['enable_low_stock_alerts'] == null ? true : (map['enable_low_stock_alerts'] == true),
      defaultPaymentMethod: map['default_payment_method']?.toString() ?? 'cash',
      enableTax: map['enable_tax'] == null ? true : (map['enable_tax'] == true),
      autoConnectPrinter: map['auto_connect_printer'] == null ? true : (map['auto_connect_printer'] == true),
      savedPrinterName: map['saved_printer_name']?.toString(),
      paperWidth: map['paper_width']?.toString() ?? '80mm',
      enableDailyReport: map['enable_daily_report'] == null ? true : (map['enable_daily_report'] == true),
      upiMerchantName: map['upi_merchant_name']?.toString() ?? '',
      enableUpiQr: map['enable_upi_qr'] == true,
      printQrOnReceipt: map['print_qr_on_receipt'] == true,
      enableUpi: map['enable_upi'] == null ? true : (map['enable_upi'] == true),
      enableSplitPayment: map['enable_split_payment'] == null ? true : (map['enable_split_payment'] == true),
      showQuickCashButtons: map['show_quick_cash_buttons'] == null ? true : (map['show_quick_cash_buttons'] == true),
      requirePrinterForPayment: map['require_printer_for_payment'] == true,
      billCopies: ((map['bill_copies'] as num?)?.toInt() ?? 1).clamp(1, 5),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'shop_id': shopId,
      'upi_id': upiId,
      'scanner': upiId,
      'shop_name': shopName,
      'address': address,
      'phone_number': phoneNumber,
      'gst_number': gstNumber,
      'tax_rate': taxRate,
      'currency_symbol': currencySymbol,
      'time_zone': timeZone,
      'receipt_header': receiptHeader,
      'receipt_footer': receiptFooter,
      'show_print_preview': showPrintPreview,
      'selected_template': selectedTemplate,
      'business_type': businessType,
      'enable_shift_menu': enableShiftMenu,
      'auto_detect_shift': autoDetectShift,
      'manual_shift_override': manualShiftOverride,
      'current_active_shift_id': currentActiveShiftId,
      'enable_item_images': enableItemImages,
      'enable_table_management': enableTableManagement,
      'enable_kot': enableKot,
      'enable_combo': enableCombo,
      'enable_inventory': enableInventory,
      'enable_barcode': enableBarcode,
      'enable_low_stock_alerts': enableLowStockAlerts,
      'default_payment_method': defaultPaymentMethod,
      'enable_tax': enableTax,
      'auto_connect_printer': autoConnectPrinter,
      'saved_printer_name': savedPrinterName,
      'paper_width': paperWidth,
      'enable_daily_report': enableDailyReport,
      'upi_merchant_name': upiMerchantName,
      'enable_upi_qr': enableUpiQr,
      'print_qr_on_receipt': printQrOnReceipt,
      'enable_upi': enableUpi,
      'enable_split_payment': enableSplitPayment,
      'show_quick_cash_buttons': showQuickCashButtons,
      'require_printer_for_payment': requirePrinterForPayment,
      'bill_copies': billCopies,
    };
  }

  ShopSettings copyWith({
    String? shopName,
    String? address,
    String? phoneNumber,
    String? gstNumber,
    double? taxRate,
    String? currencySymbol,
    String? timeZone,
    String? receiptHeader,
    String? receiptFooter,
    bool? showPrintPreview,
    String? selectedTemplate,
    String? shopId,
    String? upiId,
    String? businessType,
    bool? enableShiftMenu,
    bool? autoDetectShift,
    bool? manualShiftOverride,
    String? currentActiveShiftId,
    bool? enableItemImages,
    bool? enableTableManagement,
    bool? enableKot,
    bool? enableCombo,
    bool? enableInventory,
    bool? enableBarcode,
    bool? enableLowStockAlerts,
    String? defaultPaymentMethod,
    bool? enableTax,
    bool? autoConnectPrinter,
    String? savedPrinterName,
    String? paperWidth,
    bool? enableDailyReport,
    String? upiMerchantName,
    bool? enableUpiQr,
    bool? printQrOnReceipt,
    bool? enableUpi,
    bool? enableSplitPayment,
    bool? showQuickCashButtons,
    bool? requirePrinterForPayment,
    int? billCopies,
  }) {
    return ShopSettings(
      shopName: shopName ?? this.shopName,
      address: address ?? this.address,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      gstNumber: gstNumber ?? this.gstNumber,
      taxRate: taxRate ?? this.taxRate,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      timeZone: timeZone ?? this.timeZone,
      receiptHeader: receiptHeader ?? this.receiptHeader,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      showPrintPreview: showPrintPreview ?? this.showPrintPreview,
      selectedTemplate: selectedTemplate ?? this.selectedTemplate,
      shopId: shopId ?? this.shopId,
      upiId: upiId ?? this.upiId,
      businessType: businessType ?? this.businessType,
      enableShiftMenu: enableShiftMenu ?? this.enableShiftMenu,
      autoDetectShift: autoDetectShift ?? this.autoDetectShift,
      manualShiftOverride: manualShiftOverride ?? this.manualShiftOverride,
      currentActiveShiftId: currentActiveShiftId ?? this.currentActiveShiftId,
      enableItemImages: enableItemImages ?? this.enableItemImages,
      enableTableManagement:
          enableTableManagement ?? this.enableTableManagement,
      enableKot: enableKot ?? this.enableKot,
      enableCombo: enableCombo ?? this.enableCombo,
      enableInventory: enableInventory ?? this.enableInventory,
      enableBarcode: enableBarcode ?? this.enableBarcode,
      enableLowStockAlerts: enableLowStockAlerts ?? this.enableLowStockAlerts,
      defaultPaymentMethod: defaultPaymentMethod ?? this.defaultPaymentMethod,
      enableTax: enableTax ?? this.enableTax,
      autoConnectPrinter: autoConnectPrinter ?? this.autoConnectPrinter,
      savedPrinterName: savedPrinterName ?? this.savedPrinterName,
      paperWidth: paperWidth ?? this.paperWidth,
      enableDailyReport: enableDailyReport ?? this.enableDailyReport,
      upiMerchantName: upiMerchantName ?? this.upiMerchantName,
      enableUpiQr: enableUpiQr ?? this.enableUpiQr,
      printQrOnReceipt: printQrOnReceipt ?? this.printQrOnReceipt,
      enableUpi: enableUpi ?? this.enableUpi,
      enableSplitPayment: enableSplitPayment ?? this.enableSplitPayment,
      showQuickCashButtons: showQuickCashButtons ?? this.showQuickCashButtons,
      requirePrinterForPayment: requirePrinterForPayment ?? this.requirePrinterForPayment,
      billCopies: billCopies ?? this.billCopies,
    );
  }
}
