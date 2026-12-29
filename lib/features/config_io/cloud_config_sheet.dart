import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import '../../core/services/nvpn_codec.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';

class CloudConfigSheet extends StatefulWidget {
  final ProfilesController profiles;
  final LogsController logs;

  const CloudConfigSheet({
    super.key,
    required this.profiles,
    required this.logs,
  });

  @override
  State<CloudConfigSheet> createState() => _CloudConfigSheetState();
}

class _CloudConfigSheetState extends State<CloudConfigSheet> {
  final _urlCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _status;
  bool _isError = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty || (!url.startsWith('https://') && !url.startsWith('http://'))) {
      setState(() {
        _status = 'Masukkan URL HTTPS/HTTP yang valid.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('HTTP ${res.statusCode}');
      }
      if (res.bodyBytes.length > 2 * 1024 * 1024) {
        throw Exception('Ukuran file terlalu besar (>2 MB).');
      }
      final nvpn = NvpnCodec.decode(
        content: res.body,
        password: _passCtrl.text.trim(),
      );
      if (nvpn.success && nvpn.profile != null) {
        await widget.profiles.upsertProfile(nvpn.profile!, select: true);
        widget.logs.info('CLOUD', 'Config cloud diimpor: ${nvpn.profile!.name}');
        if (mounted) Navigator.pop(context);
        return;
      }
      final count = await widget.profiles.importFromText(res.body);
      if (count > 0) {
        widget.logs.info('CLOUD', '$count node diimpor dari Cloud URL.');
        if (mounted) Navigator.pop(context);
        return;
      }
      setState(() {
        _status = nvpn.errorMessage ?? 'Isi URL bukan config .nvpn atau URI VPN.';
        _isError = true;
      });
    } catch (e) {
      setState(() {
        _status = 'Gagal mengambil config: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Open Cloud Config',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Impor config .nvpn atau daftar node subscription dari URL HTTPS.',
          style: TextStyle(fontSize: 13, color: p.textSecondary),
        ),
        const SizedBox(height: 12),
        CupertinoTextField(
          controller: _urlCtrl,
          keyboardType: TextInputType.url,
          placeholder: 'https://example.com/config.nvpn',
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _passCtrl,
          obscureText: true,
          placeholder: 'Password (jika config terkunci)',
        ),
        if (_status != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _status!,
            style: TextStyle(
              fontSize: 12.5,
              color: _isError ? AppTokens.danger : AppTokens.connected,
            ),
          ),
        ],
        const SizedBox(height: 14),
        LiquidGlassButton(
          label: 'Unduh & Impor',
          icon: CupertinoIcons.cloud_download,
          primary: true,
          busy: _loading,
          onPressed: _fetch,
        ),
      ],
    );
  }
}
