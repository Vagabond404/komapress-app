import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../models/kavita_models.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../services/local_db_service.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../services/smart_panel_service.dart';
import '../theme/eink_theme.dart';

class ReaderScreen extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final int seriesId;
  final int libraryId;
  final String seriesName;
  final KavitaChapter chapter;
  final List<KavitaChapter> allChapters;
  final int initialPage;
  final List<File>? localFiles;
  final Future<void> Function(int page)? onLocalProgress;

  const ReaderScreen({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.seriesId,
    required this.libraryId,
    required this.seriesName,
    required this.chapter,
    required this.allChapters,
    required this.initialPage,
    this.localFiles,
    this.onLocalProgress,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late KavitaChapter _chapter;
  late PageController _pageController;
  late ScrollController _webtoonController;
  late int _currentPage;
  late DateTime _openedAt;

  bool _showHud = false;
  bool _fullscreen = true;
  bool _autoQueuedNext = false;
  int _komaStep = 0; // Active smart-panel index when komaPanelZoom is active
  bool _jumpToLastPanelOnPrev = false;
  Offset? _loupePos; // Long-press magnifier position
  final Map<int, Future<File?>> _pageFutures = {};
  final Map<int, PagePanelResult> _panelResults = {};

  static const ColorFilter _invertFilter = ColorFilter.matrix(<double>[
    -1,  0,  0, 0, 255,
     0, -1,  0, 0, 255,
     0,  0, -1, 0, 255,
     0,  0,  0, 1,   0,
  ]);

  @override
  void initState() {
    super.initState();
    _chapter = widget.chapter;
    _openedAt = DateTime.now();
    _currentPage = widget.initialPage.clamp(0, (_chapter.pages - 1).clamp(0, 99999));
    _pageController = PageController(initialPage: _currentPage);
    _webtoonController = ScrollController();
    _applyFullscreen(true);
    _applyOrientation(widget.settings.orientationLock);
    widget.settings.addListener(_onSettingsChanged);
    _precacheAround(_currentPage);
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _applyFullscreen(bool enable) {
    _fullscreen = enable;
    if (enable) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _applyOrientation(OrientationLockMode mode) {
    switch (mode) {
      case OrientationLockMode.portrait:
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        break;
      case OrientationLockMode.landscape:
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        break;
      case OrientationLockMode.auto:
        SystemChrome.setPreferredOrientations([]);
        break;
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _saveProgress(_currentPage);
    final secs = DateTime.now().difference(_openedAt).inSeconds;
    widget.stats.recordReadingSeconds(secs);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([]);
    _pageController.dispose();
    _webtoonController.dispose();
    super.dispose();
  }

  Future<void> _saveProgress(int page) async {
    if (widget.onLocalProgress != null) {
      await widget.onLocalProgress!(page);
    }
    await widget.offlineManager.updateLocalLastPage(_chapter.id, page);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('kp_widget_title', widget.seriesName);
    await prefs.setString('kp_widget_progress', 'Page ${page + 1} / ${_chapter.pages}');
    await LocalDbService().recordDailyProgress(widget.api.activeAccountId, pages: 1);
    await widget.api.saveProgress(
      volumeId: _chapter.volumeId,
      chapterId: _chapter.id,
      pageNum: page,
      seriesId: widget.seriesId,
      libraryId: widget.libraryId,
    );
  }

  Future<File?> _loadPageFile(int page) async {
    if (widget.localFiles != null && page >= 0 && page < widget.localFiles!.length) {
      return widget.localFiles![page];
    }
    // 1. Check permanent offline download
    final offline = await widget.offlineManager.getLocalPageFile(_chapter.id, page);
    if (offline != null) return offline;

    // 2. Check 500 MB LRU disk cache & fetch if needed
    final isPdf = _chapter.fileName.toLowerCase().endsWith('.pdf');
    final url = widget.api.readerPageUrl(_chapter.id, page, extractPdf: isPdf);
    try {
      return await widget.pageCache.fetchAndCache(
        chapterId: _chapter.id,
        page: page,
        url: url,
        headers: {'Authorization': 'Bearer ${widget.api.session?.token ?? ''}'},
      );
    } on HttpException catch (e) {
      if (e.message.contains('401') && await widget.api.trySilentReauth()) {
        return widget.pageCache.fetchAndCache(
          chapterId: _chapter.id,
          page: page,
          url: widget.api.readerPageUrl(_chapter.id, page, extractPdf: isPdf),
          headers: {'Authorization': 'Bearer ${widget.api.session?.token ?? ''}'},
        );
      }
      rethrow;
    }
  }

  Future<File?> _getFutureFor(int page) {
    return _pageFutures.putIfAbsent(page, () => _loadPageFile(page));
  }

  void _ensurePanels(int page) {
    if (!widget.settings.komaPanelZoom || widget.settings.viewMode == ReaderViewMode.webtoon) return;
    if (page < 0 || page >= _chapter.pages) return;
    if (_panelResults.containsKey(page)) return;
    final rtl = widget.settings.viewMode == ReaderViewMode.rtl;
    _getFutureFor(page).then((file) async {
      if (file == null || !mounted) return;
      final res = await SmartPanelService.detectPanels(file, rtl: rtl);
      if (!mounted) return;
      setState(() {
        _panelResults[page] = res;
        if (page == _currentPage && _jumpToLastPanelOnPrev) {
          _jumpToLastPanelOnPrev = false;
          _komaStep = (res.panels.length - 1).clamp(0, 99);
        }
      });
    }).catchError((_) {});
  }

  void _precacheAround(int page) {
    final targets = [page, page + 1, page + 2, page + 3, page - 1];
    for (final p in targets) {
      if (p < 0 || p >= _chapter.pages) continue;
      _getFutureFor(p).then((file) {
        if (file != null && mounted) {
          precacheImage(FileImage(file), context);
        }
      }).catchError((_) {});
    }
    if (widget.settings.komaPanelZoom) {
      _ensurePanels(page);
      _ensurePanels(page + 1);
      _ensurePanels(page - 1);
    }
    _maybeAutoDownloadNext(page);
  }

  Future<void> _maybeAutoDownloadNext(int page) async {
    if (_autoQueuedNext || !widget.settings.autoDownloadNext) return;
    if (_chapter.pages <= 0 || page < (_chapter.pages * 0.8).floor()) return;
    final idx = widget.allChapters.indexWhere((c) => c.id == _chapter.id);
    if (idx == -1 || idx + 1 >= widget.allChapters.length) return;
    final nextCh = widget.allChapters[idx + 1];
    _autoQueuedNext = true;
    if (await widget.offlineManager.isChapterDownloaded(nextCh.id)) return;
    try {
      await widget.offlineManager.downloadChapter(
        api: widget.api,
        chapterId: nextCh.id,
        volumeId: nextCh.volumeId,
        seriesId: widget.seriesId,
        libraryId: widget.libraryId,
        seriesName: widget.seriesName,
        chapterTitle: nextCh.displayLabel,
        pages: nextCh.pages,
        initialPage: 0,
        onProgress: (_, __) {},
      );
    } catch (_) {}
  }

  int get _step => widget.settings.spreadMode && widget.settings.viewMode != ReaderViewMode.webtoon ? 2 : 1;

  void _onPageChanged(int p) {
    setState(() => _currentPage = p);
    widget.stats.recordPageRead();
    _precacheAround(p);
    _saveProgress(p);
  }

  void _goToPage(int page) {
    final maxPage = (_chapter.pages - 1).clamp(0, 99999);
    if (page < 0) {
      _switchAdjacentChapter(-1);
      return;
    }
    if (page > maxPage) {
      _switchAdjacentChapter(1);
      return;
    }
    if (widget.settings.viewMode == ReaderViewMode.webtoon) {
      setState(() => _currentPage = page);
      _saveProgress(page);
    } else {
      _pageController.jumpToPage(page);
    }
  }

  void _nextPage() {
    if (widget.settings.komaPanelZoom && widget.settings.viewMode != ReaderViewMode.webtoon) {
      final panels = _panelResults[_currentPage]?.panels;
      final count = panels?.length ?? 1;
      if (_komaStep + 1 < count) {
        setState(() => _komaStep++);
        return;
      }
      setState(() {
        _komaStep = 0;
        _jumpToLastPanelOnPrev = false;
      });
    }
    _goToPage(_currentPage + _step);
  }

  void _prevPage() {
    if (widget.settings.komaPanelZoom && widget.settings.viewMode != ReaderViewMode.webtoon) {
      if (_komaStep > 0) {
        setState(() => _komaStep--);
        return;
      }
      final prevPage = _currentPage - _step;
      final prevPanels = _panelResults[prevPage]?.panels;
      setState(() {
        if (prevPanels != null && prevPanels.isNotEmpty) {
          _komaStep = prevPanels.length - 1;
          _jumpToLastPanelOnPrev = false;
        } else {
          _komaStep = 0;
          _jumpToLastPanelOnPrev = true;
        }
      });
    }
    _goToPage(_currentPage - _step);
  }

  Future<void> _switchAdjacentChapter(int delta) async {
    if (widget.allChapters.isEmpty) return;
    final idx = widget.allChapters.indexWhere((c) => c.id == _chapter.id);
    if (idx == -1) return;
    final nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= widget.allChapters.length) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: EinkPalette.of(context).ink,
            content: Text(
              delta > 0 ? S(widget.settings.locale).endOfSeries : S(widget.settings.locale).startOfSeries,
              style: TextStyle(color: EinkPalette.of(context).paperBright),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }
    final nextCh = widget.allChapters[nextIdx];
    await _saveProgress(_currentPage);
    final savedPage = await widget.api.getChapterProgress(nextCh.id);
    if (!mounted) return;
    setState(() {
      _chapter = nextCh;
      _autoQueuedNext = false;
      _pageFutures.clear();
      _currentPage = savedPage.clamp(0, (nextCh.pages - 1).clamp(0, 99999));
      _pageController.dispose();
      _pageController = PageController(initialPage: _currentPage);
    });
    _precacheAround(_currentPage);
  }

  Widget _buildSinglePageImage(int pageIndex, EinkPalette p) {
    return FutureBuilder<File?>(
      future: _getFutureFor(pageIndex),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.ink),
            ),
          );
        }
        if (snap.hasError || snap.data == null) {
          final l = S(widget.settings.locale);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.wifi_off_outlined, color: p.inkMuted, size: 34),
                  const SizedBox(height: 8),
                  Text(
                    '${l.pageUnavailable} (${snap.error ?? l.offlineLabel})',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.inkMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _pageFutures.remove(pageIndex));
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(l.retry),
                  ),
                ],
              ),
            ),
          );
        }

        final dpr = MediaQuery.of(context).devicePixelRatio;
        final targetWidth = (MediaQuery.of(context).size.width * dpr).round().clamp(720, 2400);
        Widget img = Image.file(
          snap.data!,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          cacheWidth: targetWidth,
        );
        if (widget.settings.autoCropMargins) {
          img = ClipRect(child: Transform.scale(scale: 1.08, child: img));
        }
        if (widget.settings.komaPanelZoom && widget.settings.viewMode != ReaderViewMode.webtoon) {
          final res = _panelResults[pageIndex];
          if (res == null) {
            _ensurePanels(pageIndex);
          } else if (res.panels.isNotEmpty) {
            final idx = (pageIndex == _currentPage ? _komaStep : 0).clamp(0, res.panels.length - 1);
            final panel = res.panels[idx];
            if (panel.width < 0.94 || panel.height < 0.94) {
              final baseImg = img;
              img = LayoutBuilder(
                builder: (ctx, box) {
                  final vw = box.maxWidth;
                  final vh = box.maxHeight;
                  if (vw <= 0 || vh <= 0) return baseImg;
                  final fitted = applyBoxFit(
                    BoxFit.contain,
                    Size(res.imageWidth.toDouble(), res.imageHeight.toDouble()),
                    Size(vw, vh),
                  );
                  final rw = fitted.destination.width;
                  final rh = fitted.destination.height;
                  final ox = (vw - rw) / 2.0;
                  final oy = (vh - rh) / 2.0;
                  final panelW = math.max(1.0, rw * panel.width);
                  final panelH = math.max(1.0, rh * panel.height);
                  final scale = (math.min(vw / panelW, vh / panelH) * 0.94).clamp(1.0, 4.0);
                  final px = ox + rw * panel.center.dx;
                  final py = oy + rh * panel.center.dy;
                  final tx = vw / 2.0 - px * scale;
                  final ty = vh / 2.0 - py * scale;
                  final matrix = Matrix4.identity()
                    ..translate(tx, ty)
                    ..scale(scale, scale, 1.0);
                  return ClipRect(
                    child: AnimatedContainer(
                      duration: widget.settings.zeroFlashEink
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      transform: matrix,
                      child: SizedBox(width: vw, height: vh, child: Center(child: baseImg)),
                    ),
                  );
                },
              );
            }
          }
        }
        final c = widget.settings.einkContrast;
        if ((c - 1.0).abs() > 0.02) {
          final t = 128.0 * (1.0 - c);
          img = ColorFiltered(
            colorFilter: ColorFilter.matrix(<double>[
              c, 0, 0, 0, t,
              0, c, 0, 0, t,
              0, 0, c, 0, t,
              0, 0, 0, 1, 0,
            ]),
            child: img,
          );
        }
        if (widget.settings.nightMode && widget.settings.invertPagesInNight) {
          img = ColorFiltered(colorFilter: _invertFilter, child: img);
        } else if (!widget.settings.nightMode && widget.settings.paperWarmth > 0.25) {
          final w = widget.settings.paperWarmth;
          img = ColorFiltered(
            colorFilter: ColorFilter.matrix(<double>[
              1.0, 0, 0, 0, 0,
              0, 1.0 - w * 0.04, 0, 0, 0,
              0, 0, 1.0 - w * 0.12, 0, 0,
              0, 0, 0, 1, 0,
            ]),
            child: img,
          );
        }
        return img;
      },
    );
  }

  Widget _buildSpreadOrSingle(int pageIndex, EinkPalette p) {
    final rtl = widget.settings.viewMode == ReaderViewMode.rtl;
    if (!widget.settings.spreadMode || pageIndex + 1 >= _chapter.pages) {
      return InteractiveViewer(
        minScale: 1.0,
        maxScale: 3.5,
        child: Center(child: _buildSinglePageImage(pageIndex, p)),
      );
    }
    final first = _buildSinglePageImage(pageIndex, p);
    final second = _buildSinglePageImage(pageIndex + 1, p);
    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 3.5,
      child: Row(
        children: rtl
            ? [
                Expanded(child: Align(alignment: Alignment.centerRight, child: second)),
                const SizedBox(width: 2),
                Expanded(child: Align(alignment: Alignment.centerLeft, child: first)),
              ]
            : [
                Expanded(child: Align(alignment: Alignment.centerRight, child: first)),
                const SizedBox(width: 2),
                Expanded(child: Align(alignment: Alignment.centerLeft, child: second)),
              ],
      ),
    );
  }

  void _handleTap(TapUpDetails details, double width) {
    if (widget.settings.viewMode == ReaderViewMode.webtoon) {
      setState(() => _showHud = !_showHud);
      return;
    }
    final x = details.globalPosition.dx;
    if (x >= width * 0.28 && x <= width * 0.72) {
      setState(() => _showHud = !_showHud);
      return;
    }
    switch (widget.settings.gestureMode) {
      case TapGestureMode.manga:
        x < width * 0.28 ? _nextPage() : _prevPage();
        break;
      case TapGestureMode.book:
        x > width * 0.72 ? _nextPage() : _prevPage();
        break;
      case TapGestureMode.oneHand:
        _nextPage();
        break;
    }
  }

  void _showChaptersSheet(EinkPalette p) {
    showModalBottomSheet(
      context: context,
      backgroundColor: p.paperBright,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        side: BorderSide(color: p.ink, width: 1.5),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: p.paperDim,
                border: Border(bottom: BorderSide(color: p.ink, width: 1)),
              ),
              child: Row(
                children: [
                  Icon(Icons.list_alt, color: p.ink, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.seriesName,
                      style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.allChapters.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  final c = widget.allChapters[i];
                  final active = c.id == _chapter.id;
                  return ListTile(
                    dense: true,
                    tileColor: active ? p.paperDim : p.paperBright,
                    leading: Icon(
                      active ? Icons.bookmark : Icons.menu_book_outlined,
                      color: p.ink,
                      size: 18,
                    ),
                    title: Text(
                      c.displayLabel,
                      style: TextStyle(
                        color: p.ink,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    trailing: Text('${c.pages} p.', style: TextStyle(color: p.inkMuted, fontSize: 12)),
                    onTap: () async {
                      Navigator.pop(ctx);
                      if (!active) {
                        await _saveProgress(_currentPage);
                        final pg = await widget.api.getChapterProgress(c.id);
                        if (!mounted) return;
                        setState(() {
                          _chapter = c;
                          _autoQueuedNext = false;
                          _pageFutures.clear();
                          _currentPage = pg.clamp(0, (c.pages - 1).clamp(0, 99999));
                          _pageController.dispose();
                          _pageController = PageController(initialPage: _currentPage);
                        });
                        _precacheAround(_currentPage);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final width = MediaQuery.of(context).size.width;
    final viewMode = widget.settings.viewMode;
    final l = S(widget.settings.locale);
    final viewLabels = {
      ReaderViewMode.rtl: 'Manga RTL',
      ReaderViewMode.ltr: l.bookLtrLabel,
      ReaderViewMode.webtoon: 'Webtoon',
    };
    final orientLabels = {
      OrientationLockMode.auto: l.rotAutoLabel,
      OrientationLockMode.portrait: 'Portrait',
      OrientationLockMode.landscape: l.landscapeLabel,
    };

    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (!widget.settings.volumeKeyPaging || event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
          _nextPage();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
          _prevPage();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
      backgroundColor: p.paper,
      body: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (d) => _handleTap(d, width),
            onLongPressStart: (d) => setState(() => _loupePos = d.globalPosition),
            onLongPressMoveUpdate: (d) => setState(() => _loupePos = d.globalPosition),
            onLongPressEnd: (_) => setState(() => _loupePos = null),
            child: viewMode == ReaderViewMode.webtoon
                ? ListView.builder(
                    controller: _webtoonController,
                    itemCount: _chapter.pages,
                    itemBuilder: (ctx, index) {
                      if (index > _currentPage) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && index != _currentPage) {
                            setState(() => _currentPage = index);
                            _precacheAround(index);
                            _saveProgress(index);
                          }
                        });
                      }
                      return SizedBox(
                        width: width,
                        child: _buildSinglePageImage(index, p),
                      );
                    },
                  )
                : PageView.builder(
                    controller: _pageController,
                    reverse: viewMode == ReaderViewMode.rtl,
                    itemCount: _chapter.pages,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) => _buildSpreadOrSingle(index, p),
                  ),
          ),

          // Dedicated Brightness Dimmer Overlay
          if (widget.settings.readerBrightness < 0.99)
            IgnorePointer(
              child: Container(
                color: Colors.black.withValues(
                  alpha: (1.0 - widget.settings.readerBrightness).clamp(0.0, 0.65),
                ),
              ),
            ),

          if (!_showHud)
            Positioned(
              bottom: 10,
              right: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.paperBright.withValues(alpha: 0.9),
                    border: Border.all(color: p.rule, width: 1),
                  ),
                  child: Builder(
                    builder: (_) {
                      final panels = _panelResults[_currentPage]?.panels;
                      final panelBadge = (widget.settings.komaPanelZoom &&
                              widget.settings.viewMode != ReaderViewMode.webtoon &&
                              panels != null &&
                              panels.length > 1)
                          ? ' · P${(_komaStep + 1).clamp(1, panels.length)}/${panels.length}'
                          : '';
                      return Text(
                        '${_currentPage + 1} / ${_chapter.pages}$panelBadge',
                        style: TextStyle(color: p.ink, fontSize: 10.5, fontWeight: FontWeight.w700),
                      );
                    },
                  ),
                ),
              ),
            ),

          // Top HUD Bar
          if (_showHud)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.paperBright,
                    border: Border(bottom: BorderSide(color: p.ink, width: 1.5)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back, color: p.ink),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.seriesName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            Text(
                              _chapter.displayLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.inkMuted, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Mode Nuit E-Ink',
                        icon: Icon(
                          widget.settings.nightMode ? Icons.light_mode : Icons.dark_mode,
                          color: p.ink,
                        ),
                        onPressed: () => widget.settings.setNightMode(!widget.settings.nightMode),
                      ),
                      IconButton(
                        tooltip: 'Note / Quote',
                        icon: Icon(Icons.edit_note_outlined, color: p.ink),
                        onPressed: () => _showNoteDialog(p),
                      ),
                      IconButton(
                        tooltip: 'Marque-page',
                        icon: Icon(Icons.bookmark_add_outlined, color: p.ink),
                        onPressed: () async {
                          try {
                            await widget.api.bookmarkPage(
                              volumeId: _chapter.volumeId,
                              chapterId: _chapter.id,
                              pageNum: _currentPage,
                              seriesId: widget.seriesId,
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: p.ink,
                                  content: Text('Page ajoutée aux marque-pages', style: TextStyle(color: p.paperBright)),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            }
                          } catch (_) {}
                        },
                      ),
                      IconButton(
                        tooltip: 'Plein écran',
                        icon: Icon(_fullscreen ? Icons.fullscreen_exit : Icons.fullscreen, color: p.ink),
                        onPressed: () => setState(() => _applyFullscreen(!_fullscreen)),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Bottom HUD Bar
          if (_showHud)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: p.paperBright,
                    border: Border(top: BorderSide(color: p.ink, width: 1.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.skip_previous, color: p.ink),
                            onPressed: () => _switchAdjacentChapter(-1),
                          ),
                          Expanded(
                            child: Slider(
                              value: _currentPage.toDouble(),
                              min: 0,
                              max: (_chapter.pages - 1).clamp(1, 99999).toDouble(),
                              activeColor: p.ink,
                              inactiveColor: p.paperDeep,
                              onChanged: (v) => _goToPage(v.round()),
                            ),
                          ),
                          Text(
                            '${_currentPage + 1}/${_chapter.pages}',
                            style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          IconButton(
                            icon: Icon(Icons.skip_next, color: p.ink),
                            onPressed: () => _switchAdjacentChapter(1),
                          ),
                        ],
                      ),
                      // Dedicated Brightness + Paper Warmth Sliders
                      Row(
                        children: [
                          Icon(Icons.brightness_6_outlined, size: 16, color: p.inkMuted),
                          Expanded(
                            child: Slider(
                              value: widget.settings.readerBrightness,
                              min: 0.35,
                              max: 1.0,
                              activeColor: p.ink,
                              inactiveColor: p.paperDeep,
                              onChanged: (v) => widget.settings.setReaderBrightness(v),
                            ),
                          ),
                          Icon(Icons.palette_outlined, size: 16, color: p.inkMuted),
                          Expanded(
                            child: Slider(
                              value: widget.settings.paperWarmth,
                              min: 0.0,
                              max: 1.0,
                              activeColor: p.ink,
                              inactiveColor: p.paperDeep,
                              onChanged: (v) => widget.settings.setPaperWarmth(v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _HudChip(icon: Icons.list, label: 'Tomes', onTap: () => _showChaptersSheet(p)),
                            const SizedBox(width: 8),
                            _HudChip(
                              icon: Icons.swap_horiz,
                              label: viewLabels[viewMode]!,
                              onTap: () {
                                final next = ReaderViewMode.values[(viewMode.index + 1) % 3];
                                widget.settings.setViewMode(next);
                              },
                            ),
                            const SizedBox(width: 8),
                            _HudChip(
                              icon: Icons.chrome_reader_mode_outlined,
                              label: widget.settings.spreadMode ? '2 Pages' : '1 Page',
                              active: widget.settings.spreadMode,
                              onTap: () => widget.settings.setSpreadMode(!widget.settings.spreadMode),
                            ),
                            const SizedBox(width: 8),
                            _HudChip(
                              icon: Icons.screen_rotation_outlined,
                              label: orientLabels[widget.settings.orientationLock]!,
                              active: widget.settings.orientationLock != OrientationLockMode.auto,
                              onTap: () {
                                final next = OrientationLockMode.values[(widget.settings.orientationLock.index + 1) % 3];
                                widget.settings.setOrientationLock(next);
                                _applyOrientation(next);
                              },
                            ),
                            const SizedBox(width: 8),
                            _HudChip(
                              icon: Icons.grid_view_outlined,
                              label: 'Koma Zoom',
                              active: widget.settings.komaPanelZoom,
                              onTap: () {
                                final next = !widget.settings.komaPanelZoom;
                                setState(() {
                                  _komaStep = 0;
                                  _jumpToLastPanelOnPrev = false;
                                });
                                widget.settings.setKomaPanelZoom(next);
                                if (next) {
                                  _ensurePanels(_currentPage);
                                  _ensurePanels(_currentPage + 1);
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                            _HudChip(
                              icon: Icons.bolt_outlined,
                              label: '0-Flash',
                              active: widget.settings.zeroFlashEink,
                              onTap: () => widget.settings.setZeroFlashEink(!widget.settings.zeroFlashEink),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_loupePos != null)
            Positioned(
              left: (_loupePos!.dx - 68).clamp(0.0, width - 136),
              top: (_loupePos!.dy - 150).clamp(0.0, MediaQuery.of(context).size.height - 136),
              child: const RawMagnifier(
                size: Size(136, 136),
                magnificationScale: 2.2,
                decoration: MagnifierDecoration(
                  shape: CircleBorder(side: BorderSide(color: Color(0xFF141413), width: 2.5)),
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }

  Future<void> _showNoteDialog(EinkPalette p) async {
    final quoteCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.paperBright,
        title: Text('Note · Page ${_currentPage + 1}', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: quoteCtrl,
              decoration: const InputDecoration(labelText: 'Quote (optional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Your note'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true && (noteCtrl.text.trim().isNotEmpty || quoteCtrl.text.trim().isNotEmpty)) {
      await LocalDbService().addReadingNote(ReadingNoteEntry(
        accountId: widget.api.activeAccountId,
        seriesId: widget.seriesId,
        chapterId: _chapter.id,
        seriesName: widget.seriesName,
        page: _currentPage + 1,
        quote: quoteCtrl.text.trim(),
        note: noteCtrl.text.trim(),
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: p.ink, content: const Text('Note saved to SQLite')),
        );
      }
    }
  }
}

class _HudChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _HudChip({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.ink : p.paper,
          border: Border.all(color: p.ink, width: 1),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? p.paperBright : p.ink),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? p.paperBright : p.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
