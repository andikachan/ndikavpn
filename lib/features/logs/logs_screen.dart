import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/models/log_entry.dart';
import '../../core/state/logs_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';

class LogsScreen extends StatefulWidget {
  final LogsController logs;

  const LogsScreen({super.key, required this.logs});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _tagColor(GlassPalette p, String tag) {
    final t = tag.toUpperCase();
    if (t.contains('ERR') || t.contains('FAIL')) return AppTokens.danger;
    if (t.contains('VPN') || t.contains('ENGINE')) return AppTokens.connected;
    if (t.contains('PING') || t.contains('SUB')) return AppTokens.connecting;
    return p.accent;
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final l = AppStrings.of(context);

    return ListenableBuilder(
      listenable: widget.logs,
      builder: (context, _) {
        final entries = widget.logs.filteredEntries;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            CupertinoSliverNavigationBar(
              backgroundColor: const Color(0x00000000),
              border: null,
              largeTitle: Text(l.tabLogs),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: widget.logs.exportText()),
                      );
                    },
                    child: Icon(CupertinoIcons.doc_on_doc, color: p.accent),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: widget.logs.clear,
                    child: const Icon(CupertinoIcons.trash,
                        color: AppTokens.danger),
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
                    placeholder: l.t('Filter log...', 'Filter logs...'),
                    onChanged: widget.logs.setQuery,
                  ),
                  const SizedBox(height: 10),
                  CupertinoSlidingSegmentedControl<LogLevel>(
                    groupValue: widget.logs.filterLevel,
                    children: const <LogLevel, Widget>{
                      LogLevel.essential: Text('Essential', style: TextStyle(fontSize: 11)),
                      LogLevel.normal: Text('Normal', style: TextStyle(fontSize: 11)),
                      LogLevel.detailed: Text('Detailed', style: TextStyle(fontSize: 11)),
                      LogLevel.debug: Text('Debug', style: TextStyle(fontSize: 11)),
                    },
                    onValueChanged: (v) {
                      if (v != null) widget.logs.setFilter(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(12),
                    child: entries.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                l.t('Belum ada log.', 'No logs yet.'),
                                style: TextStyle(color: p.textSecondary),
                              ),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: entries.reversed.map((e) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5,
                                      height: 1.35,
                                    ),
                                    children: <InlineSpan>[
                                      TextSpan(
                                        text: '[${e.timeText}] ',
                                        style: TextStyle(
                                          color: p.textTertiary,
                                          fontFeatures: AppTokens.tabular,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '[${e.tag}] ',
                                        style: TextStyle(
                                          color: _tagColor(p, e.tag),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      TextSpan(
                                        text: e.message,
                                        style: TextStyle(color: p.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
