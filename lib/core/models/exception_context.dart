class ExceptionContext {
  final String? screen;
  final String? feature;
  final String? shopId;
  final String? ownerId;
  final String? employeeId;
  final String? orderId;
  final String? productId;
  final String? invoiceNumber;
  final String? api;
  final String? endpoint;
  final String? method;
  final String? printerName;
  final String? bluetoothDevice;
  final String? userRole;
  final String? deviceInfo;
  final String? appVersion;

  const ExceptionContext({
    this.screen,
    this.feature,
    this.shopId,
    this.ownerId,
    this.employeeId,
    this.orderId,
    this.productId,
    this.invoiceNumber,
    this.api,
    this.endpoint,
    this.method,
    this.printerName,
    this.bluetoothDevice,
    this.userRole,
    this.deviceInfo,
    this.appVersion,
  });

  Map<String, dynamic> toMap() {
    return {
      if (screen != null) 'screen': screen,
      if (feature != null) 'feature': feature,
      if (shopId != null) 'shopId': shopId,
      if (ownerId != null) 'ownerId': ownerId,
      if (employeeId != null) 'employeeId': employeeId,
      if (orderId != null) 'orderId': orderId,
      if (productId != null) 'productId': productId,
      if (invoiceNumber != null) 'invoiceNumber': invoiceNumber,
      if (api != null) 'api': api,
      if (endpoint != null) 'endpoint': endpoint,
      if (method != null) 'method': method,
      if (printerName != null) 'printerName': printerName,
      if (bluetoothDevice != null) 'bluetoothDevice': bluetoothDevice,
      if (userRole != null) 'userRole': userRole,
      if (deviceInfo != null) 'deviceInfo': deviceInfo,
      if (appVersion != null) 'appVersion': appVersion,
    };
  }

  @override
  String toString() => toMap().toString();
}
