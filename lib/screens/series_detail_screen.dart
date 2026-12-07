import 'package:flutter/material.dart';
import '../models/kavita_models.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';
import '../widgets/eink_widgets.dart';
import 'reader_screen.dart';

class SeriesDetailScreen extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final KavitaSeries series;

  const SeriesDetailScreen({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.series,
  });

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  late KavitaSeries _series;
  SeriesDetailData? _detail;
  KavitaChapter? _continueChapter;
  int _continuePage = 0;
  bool _loading = true;
  bool _wantToRead = false;
  bool _selectMode = false;
  final Set<int> _selectedIds = {};
  final Set<int> _downloadedIds = {};
  final Map<int, double> _downloadProgress = {};

  @override
  void initState() {
    super.initState();
    _series = widget.series;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final fullSeries = await widget.api.getSeries(_series.id);
      final detail = await widget.api.getSeriesDetail(_series.id);
      final cont = await widget.api.getContinuePoint(_series.id);
      int contPage = 0;
      if (cont != null) {
        contPage = await widget.api.getChapterProgress(cont.id);
      }
      final wtr = await widget.api.getWantToRead();
      final isWtr = wtr.any((s) => s.id == _series.id);

      final dl = <int>{};
      for (final ch in detail.allReadableChapters) {
        if (await widget.offlineManager.isChapterDownloaded(ch.id)) {
          dl.add(ch.id);
        }
      }

      if (mounted) {
        setState(() {
          _series = fullSeries;
          _detail = detail;
          _continueChapter = cont;
          _continuePage = contPage;
          _wantToRead = isWtr;
          _downloadedIds
            ..clear()
            ..addAll(dl);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openChapter(KavitaChapter chapter, {int? overridePage}) async {
    final startPage = overridePage ?? await widget.api.getChapterProgress(chapter.id);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          seriesId: _series.id,
          libraryId: _series.libraryId,
          seriesName: _series.displayTitle,
          chapter: chapter,
          allChapters: _detail?.allReadableChapters ?? [chapter],
          initialPage: startPage,
        ),
      ),
    );
    _load();
  }

  Future<void> _downloadChapter(KavitaChapter ch, String label) async {
    setState(() => _downloadProgress[ch.id] = 0.01);
    try {
      final initialPage = await widget.api.getChapterProgress(ch.id);
      await widget.offlineManager.downloadChapter(
        api: widget.api,
        chapterId: ch.id,
        volumeId: ch.volumeId,
        seriesId: _series.id,
        libraryId: _series.libraryId,
        seriesName: _series.displayTitle,
        chapterTitle: label,
        pages: ch.pages,
        initialPage: initialPage,
        onProgress: (done, total) {
          if (mounted && total > 0) {
            setState(() => _downloadProgress[ch.id] = done / total);
          }
        },
      );
      if (mounted) {
        setState(() {
          _downloadProgress.remove(ch.id);
          _downloadedIds.add(ch.id);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadProgress.remove(ch.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: EinkPalette.of(context).stampRed,
            content: Text('Erreur téléchargement: $e', style: const TextStyle(color: Colors.white)),
          ),
        );
      }
    }
  }

  Future<void> _downloadSelected(List<({KavitaChapter ch, String title, int pages, int pagesRead, int? volumeId})> items) async {
    final targets = items.where((i) => _selectedIds.contains(i.ch.id)).toList();
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
    for (final item in targets) {
      if (!_downloadedIds.contains(item.ch.id)) {
        await _downloadChapter(item.ch, item.title);
      }
    }
  }

  List<({KavitaChapter ch, String title, int pages, int pagesRead, int? volumeId})> _collectItems() {
    final detail = _detail;
    if (detail == null) return [];
    final items = <({KavitaChapter ch, String title, int pages, int pagesRead, int? volumeId})>[];
    for (final v in detail.volumes) {
      if (v.chapters.length == 1) {
        final ch = v.chapters.first;
        items.add((ch: ch, title: v.name, pages: v.pages, pagesRead: v.pagesRead, volumeId: v.id));
      } else {
        for (final ch in v.chapters) {
          items.add((
            ch: ch,
            title: '${v.name} · ${ch.displayLabel}',
            pages: ch.pages,
            pagesRead: ch.pagesRead,
            volumeId: v.id,
          ));
        }
      }
    }
    for (final ch in detail.chapters) {
      items.add((ch: ch, title: ch.displayLabel, pages: ch.pages, pagesRead: ch.pagesRead, volumeId: null));
    }
    for (final ch in detail.specials) {
      items.add((ch: ch, title: 'Spécial · ${ch.displayLabel}', pages: ch.pages, pagesRead: ch.pagesRead, volumeId: null));
    }
    return items;
  }

  Widget _buildHeaderCard(EinkPalette p) {
    final pct = (_series.progress * 100).round();
    final cont = _continueChapter;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.paperBright,
        border: Border.all(color: p.ink, width: 1),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 112,
                height: 162,
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: p.ink, width: 1)),
                  child: EinkCoverImage(url: widget.api.seriesCoverUrl(_series.id)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _series.displayTitle,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_series.pages} pages · $pct% lu',
                      style: TextStyle(color: p.inkMuted, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 4,
                      color: p.paperDeep,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _series.progress,
                        child: Container(color: p.ink),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: cont == null
                                ? null
                                : () => _openChapter(cont, overridePage: _continuePage),
                            icon: const Icon(Icons.menu_book_rounded, size: 18),
                            label: Text(
                              _continuePage > 0 ? 'Reprendre (p.${_continuePage + 1})' : 'Lire',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'À lire plus tard',
                          onPressed: () async {
                            final next = !_wantToRead;
                            setState(() => _wantToRead = next);
                            await widget.api.setWantToRead(_series.id, next);
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: _wantToRead ? p.ink : p.paper,
                            foregroundColor: _wantToRead ? p.paperBright : p.ink,
                            side: BorderSide(color: p.ink, width: 1),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
                          ),
                          icon: Icon(_wantToRead ? Icons.star : Icons.star_border, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_series.summary.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              _series.summary.trim(),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.inkSoft, fontSize: 12.5, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVolumesList(EinkPalette p) {
    final items = _collectItems();
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EinkSectionHeader(
          title: 'Tomes & Chapitres (${items.length})',
          trailing: _selectMode ? 'Annuler' : 'Sélection multiple',
          onTrailingTap: () {
            setState(() {
              _selectMode = !_selectMode;
              _selectedIds.clear();
            });
          },
        ),
        if (_selectMode) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedIds.length == items.length) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds.addAll(items.map((e) => e.ch.id));
                      }
                    });
                  },
                  child: Text(_selectedIds.length == items.length ? 'Tout décocher' : 'Tout cocher'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _selectedIds.isEmpty ? null : () => _downloadSelected(items),
                    icon: const Icon(Icons.download, size: 17),
                    label: Text('Télécharger (${_selectedIds.length})'),
                  ),
                ),
              ],
            ),
          ),
        ],
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final item = items[idx];
            final ch = item.ch;
            final pct = item.pages > 0 ? (item.pagesRead / item.pages).clamp(0.0, 1.0) : 0.0;
            final isDl = _downloadedIds.contains(ch.id);
            final dlProg = _downloadProgress[ch.id];
            final isSelected = _selectedIds.contains(ch.id);

            return InkWell(
              onTap: () {
                if (_selectMode) {
                  setState(() {
                    if (isSelected) {
                      _selectedIds.remove(ch.id);
                    } else {
                      _selectedIds.add(ch.id);
                    }
                  });
                } else {
                  _openChapter(ch);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isSelected ? p.paperDim : p.paperBright,
                  border: Border.all(color: isSelected ? p.ink : p.rule, width: isSelected ? 1.5 : 1),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Row(
                  children: [
                    if (_selectMode) ...[
                      Checkbox(
                        value: isSelected,
                        activeColor: p.ink,
                        checkColor: p.paperBright,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selectedIds.add(ch.id);
                            } else {
                              _selectedIds.remove(ch.id);
                            }
                          });
                        },
                      ),
                    ],
                    SizedBox(
                      width: 44,
                      height: 62,
                      child: Container(
                        decoration: BoxDecoration(border: Border.all(color: p.rule, width: 1)),
                        child: EinkCoverImage(
                          url: item.volumeId != null
                              ? widget.api.volumeCoverUrl(item.volumeId!)
                              : widget.api.chapterCoverUrl(ch.id),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${item.pagesRead}/${item.pages} pages (${(pct * 100).round()}%)',
                            style: TextStyle(color: p.inkMuted, fontSize: 11.5),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            height: 3,
                            color: p.paperDeep,
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: pct,
                              child: Container(color: p.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!_selectMode)
                      if (dlProg != null)
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: Center(
                            child: Text(
                              '${(dlProg * 100).round()}%',
                              style: TextStyle(color: p.ink, fontSize: 10.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        )
                      else
                        IconButton(
                          tooltip: isDl ? 'Supprimer hors-ligne' : 'Télécharger hors-ligne',
                          icon: Icon(
                            isDl ? Icons.offline_pin : Icons.download_outlined,
                            color: isDl ? p.stampGreen : p.ink,
                            size: 20,
                          ),
                          onPressed: () async {
                            if (isDl) {
                              await widget.offlineManager.deleteChapter(ch.id);
                              setState(() => _downloadedIds.remove(ch.id));
                            } else {
                              await _downloadChapter(ch, item.title);
                            }
                          },
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final isTablet = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      appBar: AppBar(title: Text(_series.displayTitle)),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: p.ink, strokeWidth: 2))
          : RefreshIndicator(
              color: p.ink,
              onRefresh: _load,
              child: isTablet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 340,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: _buildHeaderCard(p),
                          ),
                        ),
                        Container(width: 1, color: p.rule),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: _buildVolumesList(p),
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        _buildHeaderCard(p),
                        const SizedBox(height: 18),
                        _buildVolumesList(p),
                      ],
                    ),
            ),
    );
  }
}
