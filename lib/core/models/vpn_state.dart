enum VpnConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  disconnecting,
  failed;

  bool get isActive =>
      this == connected || this == connecting || this == reconnecting;

  static VpnConnectionStatus fromName(String? value) {
    for (final s in VpnConnectionStatus.values) {
      if (s.name.toLowerCase() == (value ?? '').toLowerCase()) return s;
    }
    return VpnConnectionStatus.disconnected;
  }
}

class VpnTelemetry {
  final VpnConnectionStatus status;
  final String message;
  final String? errorCode;
  final int attempt;
  final int rxBytesPerSec;
  final int txBytesPerSec;
  final int peakRxBytesPerSec;
  final int totalRxBytes;
  final int totalTxBytes;
  final int? pingMs;
  final String publicIp;
  final Duration connectedDuration;
  final bool nativeEngineAvailable;

  const VpnTelemetry({
    this.status = VpnConnectionStatus.disconnected,
    this.message = '',
    this.errorCode,
    this.attempt = 0,
    this.rxBytesPerSec = 0,
    this.txBytesPerSec = 0,
    this.peakRxBytesPerSec = 0,
    this.totalRxBytes = 0,
    this.totalTxBytes = 0,
    this.pingMs,
    this.publicIp = '',
    this.connectedDuration = Duration.zero,
    this.nativeEngineAvailable = false,
  });

  VpnTelemetry copyWith({
    VpnConnectionStatus? status,
    String? message,
    String? errorCode,
    bool clearError = false,
    int? attempt,
    int? rxBytesPerSec,
    int? txBytesPerSec,
    int? peakRxBytesPerSec,
    int? totalRxBytes,
    int? totalTxBytes,
    int? pingMs,
    bool clearPing = false,
    String? publicIp,
    Duration? connectedDuration,
    bool? nativeEngineAvailable,
  }) {
    return VpnTelemetry(
      status: status ?? this.status,
      message: message ?? this.message,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      attempt: attempt ?? this.attempt,
      rxBytesPerSec: rxBytesPerSec ?? this.rxBytesPerSec,
      txBytesPerSec: txBytesPerSec ?? this.txBytesPerSec,
      peakRxBytesPerSec: peakRxBytesPerSec ?? this.peakRxBytesPerSec,
      totalRxBytes: totalRxBytes ?? this.totalRxBytes,
      totalTxBytes: totalTxBytes ?? this.totalTxBytes,
      pingMs: clearPing ? null : (pingMs ?? this.pingMs),
      publicIp: publicIp ?? this.publicIp,
      connectedDuration: connectedDuration ?? this.connectedDuration,
      nativeEngineAvailable:
          nativeEngineAvailable ?? this.nativeEngineAvailable,
    );
  }
}

String formatBytesPerSec(int bytesPerSec) {
  if (bytesPerSec < 1024) return '$bytesPerSec B/s';
  if (bytesPerSec < 1024 * 1024) {
    return '${(bytesPerSec / 1024).toStringAsFixed(1)} KB/s';
  }
  if (bytesPerSec < 1024 * 1024 * 1024) {
    return '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(2)} MB/s';
  }
  return '${(bytesPerSec / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB/s';
}

String formatTotalBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String formatDuration(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}
