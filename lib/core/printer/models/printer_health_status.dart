enum PrinterHealthState {
  ready,
  connecting,
  offline,
  paperOut,
  driverMissing,
  usbDisconnected,
  error,
}

class PrinterHealthStatus {
  final PrinterHealthState state;
  final String message;
  final String? port;
  final String? driverName;
  final int pendingJobs;
  final DateTime lastChecked;

  const PrinterHealthStatus({
    required this.state,
    required this.message,
    this.port,
    this.driverName,
    this.pendingJobs = 0,
    required this.lastChecked,
  });

  factory PrinterHealthStatus.ready({String? port, String? driverName, int pendingJobs = 0}) {
    return PrinterHealthStatus(
      state: PrinterHealthState.ready,
      message: 'Printer Ready',
      port: port,
      driverName: driverName,
      pendingJobs: pendingJobs,
      lastChecked: DateTime.now(),
    );
  }

  factory PrinterHealthStatus.offline(String message, {String? port, String? driverName}) {
    return PrinterHealthStatus(
      state: PrinterHealthState.offline,
      message: message,
      port: port,
      driverName: driverName,
      lastChecked: DateTime.now(),
    );
  }

  bool get isOperational => state == PrinterHealthState.ready;
}
