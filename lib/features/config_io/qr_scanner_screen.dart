import 'package:flutter/cupertino.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';

class QrScannerScreen extends StatefulWidget {
  final ProfilesController profiles;
  final LogsController logs;

  const QrScannerScreen({
    super.key,
    required this.profiles,
    required this.logs,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _scanner = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.trim().isEmpty) return;
    _handled = true;
    final count = await widget.profiles.importFromText(code);
    widget.logs.info('QR', 'Scan QR: $count profil diimpor.');
    if (!mounted) return;
    if (count > 0) {
      Navigator.pop(context);
    } else {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('QR Tidak Valid'),
          content: const Text('Kode QR tidak berisi URI VPN yang didukung.'),
          actions: <Widget>[
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      _handled = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Pindai QR Config'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _scanner.toggleTorch,
          child: const Icon(CupertinoIcons.bolt_fill),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MobileScanner(
            controller: _scanner,
            onDetect: _onDetect,
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppTokens.brandGold,
                  width: 3,
                ),
              ),
            ),
          ),
          const Positioned(
            left: 24,
            right: 24,
            bottom: 40,
            child: LiquidGlassContainer(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              borderRadius: AppTokens.rPill,
              child: Text(
                'Arahkan kamera ke QR vless / vmess / trojan / ss / hy2 / wg / socks5',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: CupertinoColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
