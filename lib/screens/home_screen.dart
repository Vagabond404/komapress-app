import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/kavita_models.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';
import '../widgets/eink_widgets.dart';
import 'reader_screen.dart';
import 'series_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final VoidCallback onOpenLibrary;

  const HomeScreen({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.onOpenLibrary,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<KavitaSeries> _onDeck = [];
  List<KavitaSeries> _recent = [];
  List<KavitaSeries> _wantToRead = [];
  ReadingStatsSnapshot? _statsSnap;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    // Silently flush any queued offline reading progress
    widget.api.flushPendingProgress();
    try {
      final results = await Future.wait([
        widget.api.getOnDeck(pageSize: 12),
        widget.api.getRecentlyAdded(pageSize: 12),
        widget.api.getWantToRead(),
      ]);
      final snap = await widget.stats.getSnapshot();
      if (mounted) {
        setState(() {
          _onDeck = results[0];
          _recent = results[1];
          _wantToRead = results[2];
          _statsSnap = snap;
          _loading = false;
        });
      }
    } catch (e) {
      final snap = await widget.stats.getSnapshot();
      if (mounted) {
        setState(() {
          _statsSnap = snap;
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Future<void> _resumeSeries(KavitaSeries s) async {
    try {
      final detail = await widget.api.getSeriesDetail(s.id);
      final cont = await widget.api.getContinuePoint(s.id);
      final target = cont ?? (detail.allReadableChapters.isNotEmpty ? detail.allReadableChapters.first : null);
      if (target == null) return;
      final page = await widget.api.getChapterProgress(target.id);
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
            seriesId: s.id,
            libraryId: s.libraryId,
            seriesName: s.displayTitle,
            chapter: target,
            allChapters: detail.allReadableChapters,
            initialPage: page,
          ),
        ),
      );
      _load();
    } catch (_) {
      if (!mounted) return;
      _openSeries(s);
    }
  }

  void _openSeries(KavitaSeries s) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SeriesDetailScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          series: s,
        ),
      ),
    ).then((_) => _load());
  }

  Widget _buildStatsStrip(EinkPalette p, S l, ReadingStatsSnapshot st) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.paperBright,
        border: Border.all(color: p.rule, width: 1),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatCell(label: l.today, value: '${st.pagesToday} p.', p: p),
          Container(width: 1, height: 24, color: p.rule),
          _StatCell(label: l.time, value: '${st.minutesToday} min', p: p),
          Container(width: 1, height: 24, color: p.rule),
          _StatCell(label: l.streak, value: '${st.streakDays} d', p: p),
          Container(width: 1, height: 24, color: p.rule),
          _StatCell(label: l.total, value: '${st.totalPages} p.', p: p),
        ],
      ),
    );
  }

  Widget _buildContinueHero(EinkPalette p, S l, KavitaSeries s) {
    final pct = (s.progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.paperBright,
        border: Border.all(color: p.ink, width: 1.5),
        borderRadius: BorderRadius.circular(2),
        boxShadow: [
          BoxShadow(color: p.paperDeep, offset: const Offset(3, 3), blurRadius: 0),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            height: 118,
            child: Container(
              decoration: BoxDecoration(border: Border.all(color: p.ink, width: 1)),
              child: EinkCoverImage(url: widget.api.seriesCoverUrl(s.id)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.continueReading,
                  style: TextStyle(
                    color: p.inkMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$pct% · ${s.pagesRead}/${s.pages} ${l.pagesLabel}',
                  style: TextStyle(color: p.inkSoft, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 4,
                  color: p.paperDeep,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: s.progress,
                    child: Container(color: p.ink),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _resumeSeries(s),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(l.resume),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => _openSeries(s),
                      child: Text(l.volumesBtn),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(List<KavitaSeries> items) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 1000 ? 6 : (w >= 700 ? 4 : 3);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 12,
        childAspectRatio: 0.56,
      ),
      itemBuilder: (context, i) {
        final s = items[i];
        return EinkSeriesCard(
          series: s,
          coverUrl: widget.api.seriesCoverUrl(s.id),
          onTap: () => _openSeries(s),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final l = S(widget.settings.locale);
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.ink, strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 36, color: p.inkMuted),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: Text(l.retry)),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: p.ink,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_statsSnap != null) ...[
            _buildStatsStrip(p, l, _statsSnap!),
            const SizedBox(height: 14),
          ],
          if (_onDeck.isNotEmpty) ...[
            _buildContinueHero(p, l, _onDeck.first),
            const SizedBox(height: 22),
            EinkSectionHeader(title: l.onDeck),
            _buildGrid(_onDeck),
            const SizedBox(height: 22),
          ],
          if (_wantToRead.isNotEmpty) ...[
            EinkSectionHeader(title: l.wantToRead),
            _buildGrid(_wantToRead),
            const SizedBox(height: 22),
          ],
          if (_recent.isNotEmpty) ...[
            EinkSectionHeader(
              title: l.recentlyAdded,
              trailing: l.seeAll,
              onTrailingTap: widget.onOpenLibrary,
            ),
            _buildGrid(_recent),
          ],
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final EinkPalette p;

  const _StatCell({required this.label, required this.value, required this.p});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(color: p.inkMuted, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
        ),
      ],
    );
  }
}
