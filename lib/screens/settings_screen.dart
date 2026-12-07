import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../l10n/app_strings.dart';
import '../services/app_settings.dart';
import '../services/backup_sync_service.dart';
import '../services/kavita_api.dart';
import '../services/local_db_service.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';

class SettingsScreen extends StatefulWidget {
  final KavitaApi api;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final BackupSyncService backupSync;
  final VoidCallback onAccountChanged;
  final VoidCallback onLogout;

  const SettingsScreen({
    super.key,
    required this.api,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.backupSync,
    required this.onAccountChanged,
    required this.onLogout,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _cacheBytes = 0;
  int _pendingSync = 0;
  int _notesCount = 0;
  Map<String, Map<String, int>> _heatmap = {};
  ReadingStatsSnapshot? _snap;

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    final cb = await widget.pageCache.currentSizeBytes();
    final pending = (await widget.api.syncQueue.getAll()).length;
    final snap = await widget.stats.getSnapshot();
    final db = LocalDbService();
    final hm = await db.getDailyHeatmap(widget.api.activeAccountId);
    final notes = await db.getReadingNotes(widget.api.activeAccountId);
    if (mounted) {
      setState(() {
        _cacheBytes = cb;
        _pendingSync = pending;
        _snap = snap;
        _heatmap = hm;
        _notesCount = notes.length;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final s = widget.api.session;
    final st = widget.settings;
    final l = S(st.locale);
    final cacheMb = (_cacheBytes / (1024 * 1024)).toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Account card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.paperBright,
            border: Border.all(color: p.ink, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COMPTE & SERVEUR',
                      style: TextStyle(color: p.inkMuted, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s?.username ?? 'Lecteur',
                      style: TextStyle(color: p.ink, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    Text(s?.serverUrl ?? '', style: TextStyle(color: p.inkSoft, fontSize: 12)),
                  ],
                ),
              ),
              if (_pendingSync > 0)
                OutlinedButton(
                  onPressed: () async {
                    final n = await widget.api.flushPendingProgress();
                    await _loadMeta();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(backgroundColor: p.ink, content: Text('$n progression(s) synchronisée(s).')),
                      );
                    }
                  },
                  child: Text('Sync ($_pendingSync)'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Reading Stats Card
        if (_snap != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.paperBright,
              border: Border.all(color: p.rule, width: 1),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STATISTIQUES DE LECTURE',
                  style: TextStyle(color: p.inkMuted, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Text(
                  '${l.readingStats} · ${_snap!.pagesToday} p / ${_snap!.minutesToday} min · ${_snap!.streakDays}d · Total: ${_snap!.totalPages} p',
                  style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Builder(builder: (_) {
                  final speed = _snap!.minutesToday > 0
                      ? (_snap!.pagesToday / _snap!.minutesToday).toStringAsFixed(1)
                      : '0.0';
                  return Text(
                    'Speed: $speed pages/min · Saved Notes: $_notesCount',
                    style: TextStyle(color: p.inkMuted, fontSize: 11.5),
                  );
                }),
                const SizedBox(height: 10),
                // 12-week (84 days) GitHub-style reading heatmap
                Wrap(
                  spacing: 3,
                  runSpacing: 3,
                  children: List.generate(84, (idx) {
                    final day = DateTime.now().subtract(Duration(days: 83 - idx));
                    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                    final pages = _heatmap[key]?['pages'] ?? 0;
                    final alpha = pages == 0
                        ? 0.08
                        : (pages < 10 ? 0.30 : (pages < 30 ? 0.60 : 1.0));
                    return Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.ink.withValues(alpha: alpha),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    );
                  }),
                ),
                if (_notesCount > 0) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final notes = await LocalDbService().getReadingNotes(widget.api.activeAccountId);
                      final buf = StringBuffer('# KomaPress Reading Notes\n\n');
                      for (final n in notes) {
                        buf.writeln('## ${n.seriesName} (Page ${n.page})');
                        if (n.quote.isNotEmpty) buf.writeln('> ${n.quote}\n');
                        if (n.note.isNotEmpty) buf.writeln('${n.note}\n');
                      }
                      await Share.share(buf.toString(), subject: 'KomaPress Reading Notes');
                    },
                    icon: const Icon(Icons.ios_share, size: 16),
                    label: Text('Export $_notesCount Notes (.md)'),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),

        // E-Ink Appearance & Language
        Container(
          decoration: BoxDecoration(
            color: p.paperBright,
            border: Border.all(color: p.rule, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Column(
            children: [
              ListTile(
                title: Text(l.languageLabel, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                trailing: DropdownButton<String>(
                  value: st.locale,
                  underline: const SizedBox.shrink(),
                  dropdownColor: p.paperBright,
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'fr', child: Text('Français')),
                  ],
                  onChanged: (v) { if (v != null) st.setLocale(v); },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text(l.nightMode, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(l.nightModeDesc, style: TextStyle(color: p.inkMuted, fontSize: 12)),
                activeColor: p.ink,
                value: st.nightMode,
                onChanged: (v) => st.setNightMode(v),
              ),
              if (st.nightMode) ...[
                const Divider(height: 1),
                SwitchListTile(
                  title: Text(l.invertPages, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                  activeColor: p.ink,
                  value: st.invertPagesInNight,
                  onChanged: (v) => st.setInvertPagesInNight(v),
                ),
              ],
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l.paperWarmth, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                        Text('${(st.paperWarmth * 100).round()}%', style: TextStyle(color: p.inkMuted, fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ],
                    ),
                    Slider(
                      value: st.paperWarmth,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      activeColor: p.ink,
                      inactiveColor: p.paperDeep,
                      onChanged: (v) => st.setPaperWarmth(v),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l.pureWhite, style: TextStyle(color: p.inkMuted, fontSize: 11)),
                        GestureDetector(
                          onTap: () => st.setPaperWarmth(0.15),
                          child: Text(l.defaultWarmth, style: TextStyle(color: p.ink, fontSize: 11, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                        ),
                        Text(l.warmSepia, style: TextStyle(color: p.inkMuted, fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Reader Behavior & Gestures
        Container(
          decoration: BoxDecoration(
            color: p.paperBright,
            border: Border.all(color: p.rule, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Column(
            children: [
              ListTile(
                title: Text(l.defaultViewMode, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                trailing: DropdownButton<ReaderViewMode>(
                  value: st.viewMode,
                  underline: const SizedBox.shrink(),
                  dropdownColor: p.paperBright,
                  items: const [
                    DropdownMenuItem(value: ReaderViewMode.rtl, child: Text('Manga RTL')),
                    DropdownMenuItem(value: ReaderViewMode.ltr, child: Text('Book LTR')),
                    DropdownMenuItem(value: ReaderViewMode.webtoon, child: Text('Webtoon')),
                  ],
                  onChanged: (v) { if (v != null) st.setViewMode(v); },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: Text(l.tapGestures, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                trailing: DropdownButton<TapGestureMode>(
                  value: st.gestureMode,
                  underline: const SizedBox.shrink(),
                  dropdownColor: p.paperBright,
                  items: [
                    DropdownMenuItem(value: TapGestureMode.manga, child: Text(l.gestureManga)),
                    DropdownMenuItem(value: TapGestureMode.book, child: Text(l.gestureBook)),
                    DropdownMenuItem(value: TapGestureMode.oneHand, child: Text(l.gestureOneHand)),
                  ],
                  onChanged: (v) { if (v != null) st.setGestureMode(v); },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text(l.spreadMode, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                activeColor: p.ink,
                value: st.spreadMode,
                onChanged: (v) => st.setSpreadMode(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text(l.autoDownload, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(l.autoDownloadDesc, style: TextStyle(color: p.inkMuted, fontSize: 12)),
                activeColor: p.ink,
                value: st.autoDownloadNext,
                onChanged: (v) => st.setAutoDownloadNext(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text(l.autoCrop, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(l.autoCropDesc, style: TextStyle(color: p.inkMuted, fontSize: 12)),
                activeColor: p.ink,
                value: st.autoCropMargins,
                onChanged: (v) => st.setAutoCropMargins(v),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('E-Ink Contrast / Gamma', style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                        Text('${st.einkContrast.toStringAsFixed(2)}x', style: TextStyle(color: p.inkMuted, fontSize: 12)),
                      ],
                    ),
                    Slider(
                      value: st.einkContrast,
                      min: 0.8,
                      max: 1.8,
                      divisions: 10,
                      activeColor: p.ink,
                      onChanged: (v) => st.setEinkContrast(v),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('Volume Keys Page Turn', style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('Use hardware Volume +/- buttons to turn pages', style: TextStyle(color: p.inkMuted, fontSize: 12)),
                activeColor: p.ink,
                value: st.volumeKeyPaging,
                onChanged: (v) => st.setVolumeKeyPaging(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('Zero-Flash E-Ink Transition', style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('Disable page animations for Boox/Kindle E-Ink screens', style: TextStyle(color: p.inkMuted, fontSize: 12)),
                activeColor: p.ink,
                value: st.zeroFlashEink,
                onChanged: (v) => st.setZeroFlashEink(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('Auto Wide-Spread Detection', style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                activeColor: p.ink,
                value: st.autoSpreadDetect,
                onChanged: (v) => st.setAutoSpreadDetect(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Multi-Account & Hybrid Sync Panel
        Container(
          decoration: BoxDecoration(
            color: p.paperBright,
            border: Border.all(color: p.ink, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l.savedAccounts,
                      style: TextStyle(color: p.inkMuted, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                    ),
                    TextButton(
                      onPressed: widget.onLogout,
                      child: Text('+ ${l.addAccount}', style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ],
                ),
              ),
              for (final acc in widget.api.accounts.accounts)
                ListTile(
                  dense: true,
                  leading: Icon(
                    acc.isLocal ? Icons.folder_outlined : Icons.cloud_outlined,
                    color: p.ink,
                    size: 20,
                  ),
                  title: Text(acc.displayName, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    acc.isLocal ? l.localBadge : acc.serverUrl,
                    style: TextStyle(color: p.inkMuted, fontSize: 11.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: acc.id == widget.api.activeAccountId
                      ? Icon(Icons.check_circle, color: p.ink, size: 20)
                      : TextButton(
                          onPressed: () async {
                            await widget.api.switchAccount(acc.id);
                            widget.onAccountChanged();
                          },
                          child: Text(l.switchAccount, style: TextStyle(color: p.ink, fontSize: 12)),
                        ),
                ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.upload_file_outlined, color: p.ink),
                title: Text(l.exportBackup, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                onTap: () async {
                  final acc = widget.api.accounts.activeAccount;
                  if (acc == null) return;
                  final f = await widget.backupSync.exportAccountBundle(acc);
                  await Share.shareXFiles([XFile(f.path)], text: 'KomaPress Sync Bundle');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.download_for_offline_outlined, color: p.ink),
                title: Text(l.importBackup, style: TextStyle(color: p.ink, fontWeight: FontWeight.w600, fontSize: 14)),
                onTap: () async {
                  final acc = widget.api.accounts.activeAccount;
                  if (acc == null) return;
                  final res = await FilePicker.platform.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: ['json'],
                  );
                  if (res == null || res.files.single.path == null) return;
                  final count = await widget.backupSync.importAccountBundle(acc, File(res.files.single.path!));
                  await _loadMeta();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(backgroundColor: p.ink, content: Text('Imported $count sync items.')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        OutlinedButton.icon(
          onPressed: () async {
            await widget.pageCache.clear();
            await CachedNetworkImage.evictFromCache('');
            PaintingBinding.instance.imageCache.clear();
            await _loadMeta();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(backgroundColor: p.ink, content: Text(l.cacheCleared)),
              );
            }
          },
          icon: const Icon(Icons.cleaning_services_outlined, size: 18),
          label: Text('${l.clearCache} ($cacheMb MB / 500 MB)'),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () async {
            await widget.api.logout();
            widget.onLogout();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: p.stampRed,
            side: BorderSide(color: p.stampRed, width: 1),
          ),
          icon: const Icon(Icons.logout, size: 18),
          label: Text(l.logout),
        ),
      ],
    );
  }
}
