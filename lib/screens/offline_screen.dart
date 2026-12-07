import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/kavita_models.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';
import 'reader_screen.dart';

class OfflineScreen extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;

  const OfflineScreen({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
  });

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  List<OfflineChapterMeta> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await widget.offlineManager.listDownloadedChapters();
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  Future<void> _openOffline(OfflineChapterMeta meta) async {
    final ch = KavitaChapter(
      id: meta.chapterId,
      volumeId: meta.volumeId,
      range: meta.chapterTitle,
      number: '1',
      title: meta.chapterTitle,
      pages: meta.pages,
      pagesRead: meta.lastPage,
      isSpecial: false,
      fileName: meta.chapterTitle,
    );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          seriesId: meta.seriesId,
          libraryId: meta.libraryId,
          seriesName: meta.seriesName,
          chapter: ch,
          allChapters: [ch],
          initialPage: meta.lastPage,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final l = S(widget.settings.locale);
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.ink, strokeWidth: 2));
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.offline_pin_outlined, size: 42, color: p.inkMuted),
              const SizedBox(height: 12),
              Text(
                l.offlineEmptyTitle,
                style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                l.offlineEmptyDesc,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.inkMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: p.ink,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final m = _items[i];
          final pct = m.pages > 0 ? ((m.lastPage + 1) / m.pages).clamp(0.0, 1.0) : 0.0;
          return InkWell(
            onTap: () => _openOffline(m),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.paperBright,
                border: Border.all(color: p.ink, width: 1),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book, color: p.ink, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.seriesName,
                          style: TextStyle(color: p.inkMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          m.chapterTitle,
                          style: TextStyle(color: p.ink, fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Page ${m.lastPage + 1} / ${m.pages} (${(pct * 100).round()}%)',
                          style: TextStyle(color: p.inkSoft, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: p.stampRed),
                    onPressed: () async {
                      await widget.offlineManager.deleteChapter(m.chapterId);
                      _load();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
