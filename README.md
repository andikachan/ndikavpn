# ndikavpn (`xyz.ndika.vpn`)

Klien VPN & tunneling multi-protokol berbasis **Flutter/Dart** dengan antarmuka **Apple Cupertino + Liquid Glass Materials** (mengikuti *Human Interface Guidelines*) serta 100% bebas iklan.

## Ringkasan Fitur
- **Home Dashboard Liquid Glass**: orb status animasi, grafik trafik spline real-time, kecepatan unduh/unggah, ping, puncak trafik, total sesi, IP publik, dan aksi cepat (Open/Save `.nvpn`, Cloud URL, Scan QR, Clipboard Import).
- **Multi-Protokol**: VLESS, VMess, Trojan, Shadowsocks, Hysteria2, WireGuard, SSH (+ Payload/SSL/SNI/SlowDNS), OpenVPN, Psiphon, UDP Custom, SOCKS5, HTTP.
- **Impor & Ekspor Cerdas**: URI parser (`vless://`, `vmess://`, `trojan://`, `ss://`, `hysteria2://`, `hy2://`, `wg://`), Batch/Base64 Subscription Manager, QR Scanner & Generator, format config terbungkus `.nvpn` dengan proteksi password, lock mode, expiry, HWID, MCC/MNC operator (`assets/data/mcodes.json`), block root, mobile-data-only, note, dan update URL.
- **Utilitas Jaringan Nyata (Dart)**:
  - **Payload Generator** (Normal, Front/Back Inject, WebSocket, Split/Delay/Instant + validator placeholder)
  - **Response Checker** (HTTP/HEAD/POST probe, deteksi CDN, DNS Lookup, IP Owner)
  - **Ping All / Connect Fastest** (TCP socket latency paralel)
  - **Diagnostik & Leak Test** (IP publik, ISP/ASN, negara, DNS resolver check, export log tersamarkan)
  - **IP Finder**, **Share Net (Hotspot)**, **Per-App Split Tunneling**, **V2Ray Routing Rules**, **Log Viewer** terfilter (`Essential` / `Normal` / `Detailed` / `Debug`).
- **Personalisasi**: Light / Dark / System, Accent Color (default *Warm Gold* selaras dengan logo kitsune), Contrast (Normal / Medium / High), *Reduce Transparency*, dan bahasa Indonesia / English.

## Ikon Aplikasi
Dihasilkan dari `assets/images/logo.png` (berasal dari `/storage/emulated/0/ndichan-base-update/assets/img/logo.png`) ke seluruh densitas Android:
- `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`
- `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher_round.png`
- `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher_foreground.png`
- Adaptive icon XML di `mipmap-anydpi-v26/` dengan background `#FFFAF2`
- Konfigurasi `flutter_launcher_icons` juga tersedia di `pubspec.yaml`.

## Cara Build APK

### Opsi 1: GitHub Actions (Tanpa PC)
1. Push folder `ndikavpn` ini ke repository GitHub.
2. Workflow `.github/workflows/build-apk.yml` otomatis menjalankan `flutter pub get`, `flutter analyze`, `flutter test`, dan `flutter build apk --release`.
3. Unduh hasil APK dari tab **Actions → Artifacts (`ndikavpn-arm64-release`)**.

### Opsi 2: Lokal (Flutter SDK + JDK 17 + Android SDK)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64 --split-per-abi
```

## Menghubungkan Native VPN Engine (Penting)
Layer UI, parser, storage, config `.nvpn`, dan diagnostik jaringan sudah berfungsi penuh.
**Proyek ini tidak memalsukan status koneksi VPN.** Untuk tunneling Android sungguhan:
1. Tempatkan binary native (`libxray.so` / `libv2ray.so` / `libhev-socks5-tunnel.so` / `libtun2socks.so` / `liblitevpn.so`) ke:
   ```text
   android/app/src/main/jniLibs/arm64-v8a/
   ```
2. Hubungkan pemrosesan TUN file descriptor di:
   `android/app/src/main/kotlin/xyz/ndika/vpn/service/NdikaVpnService.kt`
   (menggunakan `VpnService.Builder().establish()` lalu teruskan fd ke engine native pilihan).
3. Emit status/trafik/log real-time ke Flutter via `VpnEngineBridge.emit(mapOf(...))`.
