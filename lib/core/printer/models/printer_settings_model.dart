class PrinterSettingsModel {
  final bool autoConnectOnStartup;
  final bool autoReconnectBeforePrint;
  final bool backgroundConnectionMonitor;
  final int retryCount;
  final int retryDelaySeconds;
  final bool autoRetryWhenDisconnected;

  const PrinterSettingsModel({
    this.autoConnectOnStartup = true,
    this.autoReconnectBeforePrint = true,
    this.backgroundConnectionMonitor = true,
    this.retryCount = 3,
    this.retryDelaySeconds = 2,
    this.autoRetryWhenDisconnected = true,
  });

  Map<String, dynamic> toMap() => {
        'autoConnectOnStartup': autoConnectOnStartup,
        'autoReconnectBeforePrint': autoReconnectBeforePrint,
        'backgroundConnectionMonitor': backgroundConnectionMonitor,
        'retryCount': retryCount,
        'retryDelaySeconds': retryDelaySeconds,
        'autoRetryWhenDisconnected': autoRetryWhenDisconnected,
      };

  factory PrinterSettingsModel.fromMap(Map<String, dynamic> map) {
    return PrinterSettingsModel(
      autoConnectOnStartup: map['autoConnectOnStartup'] ?? true,
      autoReconnectBeforePrint: map['autoReconnectBeforePrint'] ?? true,
      backgroundConnectionMonitor: map['backgroundConnectionMonitor'] ?? true,
      retryCount: map['retryCount'] ?? 3,
      retryDelaySeconds: map['retryDelaySeconds'] ?? 2,
      autoRetryWhenDisconnected: map['autoRetryWhenDisconnected'] ?? true,
    );
  }
}
