/// Generates and validates HTTP injection payloads with standard placeholders.
class PayloadGenerator {
  static const List<String> placeholders = <String>[
    '[host]',
    '[host_port]',
    '[protocol]',
    '[crlf]',
    '[cr]',
    '[lf]',
    '[lfcr]',
    '[split]',
    '[delay_split]',
    '[instant_split]',
    '[ua]',
    '[netData]',
    '[raw]',
  ];

  static String generate({
    required String bugHost,
    String requestMethod = 'GET',
    String injectionMode = 'normal', // normal | front_inject | back_inject | websocket
    String splitMode = 'none', // none | split | delay_split | instant_split
    bool keepAlive = true,
    bool userAgent = true,
    bool dualConnect = false,
    bool onlineHost = true,
    bool forwardHost = false,
  }) {
    final host = bugHost.trim().isEmpty ? 'example.com' : bugHost.trim();
    final split = splitMode == 'split'
        ? '[split]'
        : (splitMode == 'delay_split'
            ? '[delay_split]'
            : (splitMode == 'instant_split' ? '[instant_split]' : ''));

    if (injectionMode == 'websocket') {
      final buf = StringBuffer();
      buf.write('$requestMethod / HTTP/1.1[crlf]');
      buf.write('Host: [host][crlf]');
      if (onlineHost) buf.write('Upgrade: websocket[crlf]');
      buf.write('Connection: Upgrade[crlf]');
      if (userAgent) buf.write('User-Agent: [ua][crlf]');
      buf.write('[crlf]');
      if (split.isNotEmpty) return '$split${buf.toString()}';
      return buf.toString();
    }

    final connect = StringBuffer();
    if (injectionMode == 'front_inject') {
      connect.write('$requestMethod http://$host/ HTTP/1.1[crlf]');
      connect.write('Host: $host[crlf]');
      if (onlineHost) connect.write('X-Online-Host: $host[crlf]');
      if (forwardHost) connect.write('X-Forward-Host: $host[crlf]');
      if (keepAlive) connect.write('Connection: Keep-Alive[crlf]');
      if (userAgent) connect.write('User-Agent: [ua][crlf]');
      connect.write('[crlf]');
      connect.write(split);
      connect.write('CONNECT [host_port] [protocol][crlf][crlf]');
      return connect.toString();
    }

    if (injectionMode == 'back_inject') {
      connect.write('CONNECT [host_port] [protocol][crlf]');
      connect.write(split);
      connect.write('$requestMethod http://$host/ HTTP/1.1[crlf]');
      connect.write('Host: $host[crlf]');
      if (onlineHost) connect.write('X-Online-Host: $host[crlf]');
      if (keepAlive) connect.write('Connection: Keep-Alive[crlf]');
      if (userAgent) connect.write('User-Agent: [ua][crlf]');
      connect.write('[crlf]');
      return connect.toString();
    }

    // Normal CONNECT
    if (dualConnect) {
      connect.write('CONNECT [host_port] [protocol][crlf][crlf]');
    }
    connect.write('$requestMethod / HTTP/1.1[crlf]');
    connect.write('Host: $host[crlf]');
    if (onlineHost) connect.write('X-Online-Host: $host[crlf]');
    if (forwardHost) connect.write('X-Forward-Host: $host[crlf]');
    if (keepAlive) connect.write('Connection: Keep-Alive[crlf]');
    if (userAgent) connect.write('User-Agent: [ua][crlf]');
    connect.write('[crlf]');
    if (split.isNotEmpty) {
      return 'CONNECT [host_port] [protocol][crlf]$split${connect.toString()}';
    }
    return connect.toString();
  }

  static List<String> validate(String payload) {
    final warnings = <String>[];
    final p = payload.trim();
    if (p.isEmpty) {
      warnings.add('Payload masih kosong.');
      return warnings;
    }
    if (!p.contains('[crlf]') && !p.contains('\n')) {
      warnings.add('Header belum ditutup dengan [crlf].');
    }
    if (!p.endsWith('[crlf][crlf]') && !p.endsWith('[crlf]')) {
      warnings.add('Saran: tutup blok header dengan baris kosong ([crlf][crlf]).');
    }
    if (!p.contains('Host:') && !p.contains('host:')) {
      warnings.add('Header Host belum ditemukan.');
    }
    return warnings;
  }
}
