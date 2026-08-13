class PrintPerformanceMetrics {
  final int discoveryTimeMs;
  final int connectionTimeMs;
  final int spoolingTimeMs;
  final int totalDurationMs;
  final int bytesSent;
  final int bytesWritten;
  final String? engineName;

  const PrintPerformanceMetrics({
    this.discoveryTimeMs = 0,
    this.connectionTimeMs = 0,
    this.spoolingTimeMs = 0,
    this.totalDurationMs = 0,
    this.bytesSent = 0,
    this.bytesWritten = 0,
    this.engineName,
  });

  Map<String, dynamic> toMap() {
    return {
      'discoveryTimeMs': discoveryTimeMs,
      'connectionTimeMs': connectionTimeMs,
      'spoolingTimeMs': spoolingTimeMs,
      'totalDurationMs': totalDurationMs,
      'bytesSent': bytesSent,
      'bytesWritten': bytesWritten,
      'engineName': engineName,
    };
  }

  @override
  String toString() {
    return 'Discovery: ${discoveryTimeMs}ms | Connection: ${connectionTimeMs}ms | Spool: ${spoolingTimeMs}ms | Total: ${totalDurationMs}ms ($bytesWritten/$bytesSent bytes via $engineName)';
  }
}
