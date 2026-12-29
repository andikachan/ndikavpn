import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class PingResult {
  final int? ms;
  final String? error;
  const PingResult({this.ms, this.error});
}

class HttpCheckResult {
  final bool ok;
  final int statusCode;
  final int elapsedMs;
  final String cdn;
  final String headersText;
  final String bodyPreview;
  final String? error;
  final String? remoteIp;

  const HttpCheckResult({
    required this.ok,
    this.statusCode = 0,
    this.elapsedMs = 0,
    this.cdn = 'Tidak terdeteksi',
    this.headersText = '',
    this.bodyPreview = '',
    this.error,
    this.remoteIp,
  });
}

/// Real Dart network diagnostics (TCP ping, HTTP response checker, CDN detect, public IP).
class NetworkDiagnostics {
  static Future<PingResult> tcpPing(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (host.trim().isEmpty) {
      return const PingResult(error: 'Host kosong');
    }
    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(
        host.trim(),
        port > 0 ? port : 443,
        timeout: timeout,
      );
      sw.stop();
      await socket.close();
      return PingResult(ms: sw.elapsedMilliseconds);
    } on TimeoutException {
      return const PingResult(error: 'Timeout');
    } on SocketException catch (e) {
      return PingResult(error: e.message);
    } catch (e) {
      return PingResult(error: e.toString());
    }
  }

  static Future<HttpCheckResult> checkHttp({
    required String url,
    String method = 'GET',
    Map<String, String> customHeaders = const <String, String>{},
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final normalized = url.startsWith('http://') || url.startsWith('https://')
        ? url.trim()
        : 'https://${url.trim()}';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) {
      return const HttpCheckResult(ok: false, error: 'URL tidak valid.');
    }

    String? ip;
    try {
      final addrs = await InternetAddress.lookup(uri.host).timeout(const Duration(seconds: 3));
      if (addrs.isNotEmpty) ip = addrs.first.address;
    } catch (_) {}

    final sw = Stopwatch()..start();
    final client = http.Client();
    try {
      final req = http.Request(method.toUpperCase(), uri);
      req.headers.addAll(customHeaders);
      final streamed = await client.send(req).timeout(timeout);
      final bodyBytes = await streamed.stream.take(4096).fold<List<int>>(
            <int>[],
            (acc, chunk) => acc..addAll(chunk),
          );
      sw.stop();
      final cdn = detectCdn(streamed.headers);
      final headersText = streamed.headers.entries
          .map((e) => '${e.key}: ${e.value}')
          .join('\n');
      final preview = utf8.decode(bodyBytes, allowMalformed: true);
      return HttpCheckResult(
        ok: true,
        statusCode: streamed.statusCode,
        elapsedMs: sw.elapsedMilliseconds,
        cdn: cdn,
        headersText: headersText,
        bodyPreview: preview.length > 600 ? preview.substring(0, 600) : preview,
        remoteIp: ip,
      );
    } on TimeoutException {
      return HttpCheckResult(ok: false, error: 'Request timeout', remoteIp: ip);
    } catch (e) {
      return HttpCheckResult(ok: false, error: e.toString(), remoteIp: ip);
    } finally {
      client.close();
    }
  }

  static String detectCdn(Map<String, String> headers) {
    final lower = headers.map((k, v) => MapEntry(k.toLowerCase(), v.toLowerCase()));
    final server = lower['server'] ?? '';
    if (lower.containsKey('cf-ray') || server.contains('cloudflare')) {
      return 'Cloudflare';
    }
    if (lower.containsKey('x-amz-cf-id') || server.contains('cloudfront')) {
      return 'AWS CloudFront';
    }
    if (lower.containsKey('x-served-by') &&
        (lower['x-served-by']!.contains('cache-'))) {
      return 'Fastly';
    }
    if (server.contains('akamaighost') || lower.containsKey('x-akamai-transformed')) {
      return 'Akamai';
    }
    if (server.contains('gws') || lower.containsKey('x-cloud-trace-context')) {
      return 'Google CDN';
    }
    if (server.contains('nginx')) return 'Nginx';
    if (server.contains('caddy')) return 'Caddy';
    return 'Tidak terdeteksi';
  }

  static Future<String> fetchPublicIp() async {
    try {
      final res = await http
          .get(Uri.parse('https://api.ipify.org?format=text'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) return res.body.trim();
    } catch (_) {}
    return '';
  }

  static Future<Map<String, dynamic>?> lookupIpOwner(String ip) async {
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/${Uri.encodeComponent(ip)}'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<List<String>> resolveDns(String domain) async {
    try {
      final addrs = await InternetAddress.lookup(domain.trim())
          .timeout(const Duration(seconds: 5));
      return addrs.map((e) => '${e.address} (${e.type.name})').toList();
    } catch (_) {
      return const <String>[];
    }
  }
}
