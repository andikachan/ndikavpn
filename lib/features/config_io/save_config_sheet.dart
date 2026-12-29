import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/config_protection.dart';
import '../../core/models/vpn_profile.dart';
import '../../core/models/vpn_protocol.dart';
import '../../core/services/nvpn_codec.dart';
import '../../core/state/logs_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass.dart';

class SaveConfigSheet extends StatefulWidget {
  final VpnProfile profile;
  final LogsController logs;

  const SaveConfigSheet({
    super.key,
    required this.profile,
    required this.logs,
  });

  @override
  State<SaveConfigSheet> createState() => _SaveConfigSheetState();
}

class _SaveConfigSheetState extends State<SaveConfigSheet> {
  late final TextEditingController _nameCtrl;
  final _passCtrl = TextEditingController();
  final _hwidCtrl = TextEditingController();
  final _providerCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _updateUrlCtrl = TextEditingController();
  ConfigAccessMode _mode = ConfigAccessMode.lockPayload;
  bool _blockRoot = false;
  bool _mobileDataOnly = false;
  bool _enableExpiry = false;
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 7));
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: widget.profile.name.replaceAll(RegExp(r'[^\w\- ]'), '_'),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _passCtrl.dispose();
    _hwidCtrl.dispose();
    _providerCtrl.dispose();
    _noteCtrl.dispose();
    _updateUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    setState(() => _saving = true);
    try {
      final protection = ConfigProtection(
        accessMode: _mode,
        requirePassword: _passCtrl.text.trim().isNotEmpty,
        expiresAt: _enableExpiry ? _expiryDate : null,
        allowedHwids: _hwidCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        allowedProviderCodes: _providerCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        blockRoot: _blockRoot,
        mobileDataOnly: _mobileDataOnly,
        noteHtml: _noteCtrl.text.trim(),
        updateUrl: _updateUrlCtrl.text.trim(),
        updateMode: _updateUrlCtrl.text.trim().isEmpty ? 'none' : 'killswitch',
      );
      final encoded = NvpnCodec.encode(
        profile: widget.profile,
        protection: protection,
        password: _passCtrl.text.trim(),
      );
      final dir = await getTemporaryDirectory();
      final fname = _nameCtrl.text.trim().isEmpty
          ? 'ndikavpn_config'
          : _nameCtrl.text.trim();
      final file = File('${dir.path}/$fname.nvpn');
      await file.writeAsString(encoded);
      widget.logs.info('EXPORT', 'Config disimpan: $fname.nvpn');
      if (mounted) Navigator.pop(context);
      await Share.shareXFiles(
        <XFile>[XFile(file.path)],
        text: 'ndikavpn config: $fname.nvpn',
      );
    } catch (e) {
      widget.logs.info('EXPORT', 'Gagal export: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Ekspor Config (.nvpn)',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _nameCtrl,
            placeholder: 'Nama file config',
          ),
          const SizedBox(height: 12),
          CupertinoSlidingSegmentedControl<ConfigAccessMode>(
            groupValue: _mode,
            children: const <ConfigAccessMode, Widget>{
              ConfigAccessMode.unlocked: Text('Bebas', style: TextStyle(fontSize: 12)),
              ConfigAccessMode.lockPayload: Text('Lock Payload', style: TextStyle(fontSize: 11)),
              ConfigAccessMode.lockAll: Text('Lock All', style: TextStyle(fontSize: 12)),
            },
            onValueChanged: (v) {
              if (v != null) setState(() => _mode = v);
            },
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _passCtrl,
            obscureText: true,
            placeholder: 'Password (opsional)',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _hwidCtrl,
            placeholder: 'Lock HWID (pisah koma, opsional)',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _providerCtrl,
            placeholder: 'Lock MCC/MNC operator (mis. 51010,51011)',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _updateUrlCtrl,
            placeholder: 'Update URL (opsional)',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _noteCtrl,
            maxLines: 2,
            placeholder: 'Catatan config (opsional)',
          ),
          const SizedBox(height: 8),
          _toggle('Aktifkan Expiry', _enableExpiry, (v) {
            setState(() => _enableExpiry = v);
          }),
          if (_enableExpiry)
            SizedBox(
              height: 120,
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                minimumDate: DateTime.now(),
                initialDateTime: _expiryDate,
                onDateTimeChanged: (d) => _expiryDate = d,
              ),
            ),
          _toggle('Blokir Root', _blockRoot, (v) {
            setState(() => _blockRoot = v);
          }),
          _toggle('Hanya Data Seluler', _mobileDataOnly, (v) {
            setState(() => _mobileDataOnly = v);
          }),
          const SizedBox(height: 12),
          LiquidGlassButton(
            label: 'Simpan & Bagikan .nvpn',
            icon: CupertinoIcons.share,
            primary: true,
            busy: _saving,
            onPressed: _export,
          ),
        ],
      ),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    final p = GlassPaletteScope.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: TextStyle(fontSize: 14, color: p.textPrimary)),
        CupertinoSwitch(value: value, onChanged: onChanged),
      ],
    );
  }
}
