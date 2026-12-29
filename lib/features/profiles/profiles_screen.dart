import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/models/vpn_profile.dart';
import '../../core/services/uri_parser.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';
import '../config_io/hotspot_pair_sheet.dart';
import 'profile_editor_screen.dart';

class ProfilesScreen extends StatefulWidget {
  final ProfilesController profiles;
  final VpnController vpn;
  final SettingsController settings;
  final LogsController logs;

  const ProfilesScreen({
    super.key,
    required this.profiles,
    required this.vpn,
    required this.settings,
    required this.logs,
  });

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddSheet(BuildContext context) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Tambah Profil'),
        message: const Text('Pilih metode pembuatan atau impor profil'),
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => ProfileEditorScreen(
                    profiles: widget.profiles,
                  ),
                ),
              );
            },
            child: const Text('Buat Profil Manual (Semua Protokol)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              final clip = await Clipboard.getData(Clipboard.kTextPlain);
              final text = clip?.text ?? '';
              final count = await widget.profiles.importFromText(text);
              widget.logs.info('PROFILES', 'Clipboard import: $count profil.');
              if (context.mounted) {
                showCupertinoDialog<void>(
                  context: context,
                  builder: (d) => CupertinoAlertDialog(
                    title: Text(count > 0 ? 'Impor Berhasil' : 'Gagal'),
                    content: Text(count > 0
                        ? '$count profil ditambahkan dari clipboard.'
                        : 'Tidak ditemukan URI VPN valid di clipboard.'),
                    actions: <Widget>[
                      CupertinoDialogAction(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              }
            },
            child: const Text('Impor dari Clipboard (URI / Base64)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _showAddSubscriptionDialog(context);
            },
            child: const Text('Tambah Link Subscription'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              showLiquidGlassSheet<void>(
                context: context,
                builder: (_) => HotspotPairSheet(
                  vpn: widget.vpn,
                  profiles: widget.profiles,
                  logs: widget.logs,
                ),
              );
            },
            child: const Text('Sambung ke Hotspot HP (TV / Tanpa Kamera)'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
  }

  void _showAddSubscriptionDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Tambah Subscription'),
        content: Column(
          children: <Widget>[
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: nameCtrl,
              placeholder: 'Nama (opsional)',
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: urlCtrl,
              placeholder: 'https://...',
              keyboardType: TextInputType.url,
            ),
          ],
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              final url = urlCtrl.text.trim();
              Navigator.pop(ctx);
              if (url.isEmpty) return;
              try {
                final count = await widget.profiles
                    .addAndRefreshSubscription(nameCtrl.text, url);
                widget.logs.info('SUB', 'Subscription dimuat: $count node.');
              } catch (e) {
                widget.logs.info('SUB', 'Gagal memuat subscription: $e');
              }
            },
            child: const Text('Impor'),
          ),
        ],
      ),
    );
  }

  void _showProfileActions(BuildContext context, VpnProfile profile) {
    final exported = UriParser.export(profile);
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(profile.name),
        message: Text('${profile.protocol.displayName} • ${profile.endpointDisplay}'),
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              await widget.profiles.selectProfile(profile.id);
              await widget.vpn.connect(profile);
            },
            child: const Text('Hubungkan Sekarang'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => ProfileEditorScreen(
                    profiles: widget.profiles,
                    existing: profile,
                  ),
                ),
              );
            },
            child: Text(profile.isLocked ? 'Edit Kredensial Terkunci' : 'Edit Profil'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              final ms = await widget.profiles.pingSingle(profile.id);
              widget.logs.info(
                'PING',
                '${profile.name}: ${ms != null ? "$ms ms" : "timeout"}',
              );
            },
            child: const Text('Uji Ping TCP'),
          ),
          if (exported != null && !profile.isLocked)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                _showQrDialog(context, profile.name, exported);
              },
              child: const Text('Bagikan QR & URI'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              widget.profiles.duplicateProfile(profile.id);
            },
            child: const Text('Duplikat'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              widget.profiles.deleteProfile(profile.id);
            },
            child: const Text('Hapus'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
  }

  void _showQrDialog(BuildContext context, String title, String uri) {
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: GlassPaletteScope.of(ctx).textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CupertinoColors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: QrImageView(
              data: uri,
              version: QrVersions.auto,
              size: 210,
            ),
          ),
          const SizedBox(height: 14),
          LiquidGlassButton(
            label: 'Salin URI',
            icon: CupertinoIcons.doc_on_doc,
            primary: true,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: uri));
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Color _pingColor(int? ms) {
    if (ms == null) return const Color(0xFF8E8E93);
    if (ms < 120) return AppTokens.connected;
    if (ms < 280) return AppTokens.warning;
    return AppTokens.danger;
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final l = AppStrings.of(context);

    return ListenableBuilder(
      listenable: widget.profiles,
      builder: (context, _) {
        final q = _query.trim().toLowerCase();
        final list = widget.profiles.profiles.where((item) {
          if (q.isEmpty) return true;
          return item.name.toLowerCase().contains(q) ||
              item.host.toLowerCase().contains(q) ||
              item.protocol.displayName.toLowerCase().contains(q);
        }).toList();

        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            CupertinoSliverNavigationBar(
              backgroundColor: const Color(0x00000000),
              border: null,
              largeTitle: Text(l.tabProfiles),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: widget.profiles.pingingAll
                        ? null
                        : () async {
                            final fastest =
                                await widget.profiles.pingAllAndPickFastest();
                            if (fastest != null) {
                              await widget.profiles.selectProfile(fastest.id);
                              widget.logs.info(
                                'PING',
                                'Server tercepat: ${fastest.name} (${fastest.lastPingMs} ms)',
                              );
                            }
                          },
                    child: widget.profiles.pingingAll
                        ? const CupertinoActivityIndicator(radius: 9)
                        : Icon(CupertinoIcons.bolt_fill, color: p.accent),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => _openAddSheet(context),
                    child: Icon(CupertinoIcons.add_circled_solid,
                        color: p.accent, size: 26),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
              sliver: SliverList.list(
                children: <Widget>[
                  CupertinoSearchTextField(
                    controller: _searchCtrl,
                    placeholder: l.t('Cari profil, host, atau protokol',
                        'Search profile, host, or protocol'),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                  if (widget.profiles.subscriptions.isNotEmpty) ...<Widget>[
                    SectionLabel(l.t('Langganan Aktif', 'Subscriptions')),
                    ...widget.profiles.subscriptions.map(
                      (sub) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LiquidGlassCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          child: Row(
                            children: <Widget>[
                              const Icon(CupertinoIcons.antenna_radiowaves_left_right,
                                  size: 18, color: AppTokens.purple),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      sub.name,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${sub.nodeCount} node',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: p.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () =>
                                    widget.profiles.removeSubscription(sub.id),
                                child: const Icon(CupertinoIcons.trash,
                                    size: 18, color: AppTokens.danger),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (list.isEmpty)
                    EmptyGlassState(
                      icon: CupertinoIcons.square_stack_3d_up,
                      title: l.t('Belum Ada Profil', 'No Profiles Yet'),
                      message: l.t(
                        'Tekan + untuk menambah profil manual, tempel link URI, atau tambah subscription.',
                        'Tap + to add a manual profile, paste a share URI, or add a subscription.',
                      ),
                      action: LiquidGlassButton(
                        label: l.t('Tambah Profil', 'Add Profile'),
                        icon: CupertinoIcons.add,
                        primary: true,
                        onPressed: () => _openAddSheet(context),
                      ),
                    )
                  else ...<Widget>[
                    SectionLabel(
                      '${list.length} ${l.t('Profil', 'Profiles')}',
                      trailing: Text(
                        l.t('Ketuk petir untuk tercepat', 'Tap bolt for fastest'),
                        style: TextStyle(fontSize: 11, color: p.textTertiary),
                      ),
                    ),
                    ...list.map((item) {
                      final isSelected =
                          item.id == widget.profiles.activeProfile?.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LiquidGlassCard(
                          onTap: () => widget.profiles.selectProfile(item.id),
                          tintColor: isSelected
                              ? p.accent.withValues(alpha: p.isDark ? 0.18 : 0.12)
                              : null,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppTokens.rSmall),
                                  color: item.protocol.accentColor
                                      .withValues(alpha: 0.18),
                                ),
                                child: Center(
                                  child: Text(
                                    item.protocol.shortTag,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: item.protocol.accentColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                        ),
                                        if (item.isLocked)
                                          const Padding(
                                            padding: EdgeInsets.only(left: 4),
                                            child: Icon(
                                                CupertinoIcons.lock_fill,
                                                size: 13,
                                                color: AppTokens.warning),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.endpointDisplay,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: p.textSecondary,
                                        fontFeatures: AppTokens.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  StatusBadge(
                                    text: item.lastPingMs != null
                                        ? '${item.lastPingMs} ms'
                                        : '--',
                                    color: _pingColor(item.lastPingMs),
                                  ),
                                  const SizedBox(height: 4),
                                  CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    minSize: 28,
                                    onPressed: () =>
                                        _showProfileActions(context, item),
                                    child: Icon(CupertinoIcons.ellipsis_circle,
                                        size: 20, color: p.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
