import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/kavita_models.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../services/local_library_service.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';
import '../widgets/eink_widgets.dart';
import 'epub_reader_screen.dart';
import 'reader_screen.dart';
import 'series_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final LocalLibraryService localLib;

  const LibraryScreen({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.localLib,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  int _mode = 0; // 0: Series, 1: Collections, 2: Reading Lists
  int _statusFilter = 0; // 0: All, 1: Unread, 2: In Progress, 3: Completed, 4: Local
  List<KavitaLibrary> _libraries = [];
  int? _selectedLibraryId;
  List<KavitaSeries> _series = [];
  List<KavitaCollection> _collections = [];
  List<KavitaReadingList> _readingLists = [];
  KavitaCollection? _activeCollection;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      if (_mode == 0) {
        final localSeries = await widget.localLib.listAsSeries(widget.api.activeAccountId);
        final libs = await widget.api.getLibraries();
        final serverList = await widget.api.getAllSeries(libraryId: _selectedLibraryId);
        final combined = _selectedLibraryId == null ? [...localSeries, ...serverList] : serverList;
        final filtered = _applyStatusFilter(combined);
        if (mounted) {
          setState(() {
            _libraries = libs;
            _series = filtered;
            _loading = false;
          });
        }
      } else if (_mode == 1) {
        if (_activeCollection != null) {
          final list = await widget.api.getCollectionSeries(_activeCollection!.id);
          if (mounted) setState(() { _series = list; _loading = false; });
        } else {
          final cols = await widget.api.getCollections();
          if (mounted) setState(() { _collections = cols; _loading = false; });
        }
      } else {
        final rls = await widget.api.getReadingLists();
        if (mounted) setState(() { _readingLists = rls; _loading = false; });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      if (q.trim().isEmpty) {
        _load();
        return;
      }
      setState(() => _loading = true);
      final res = await widget.api.searchSeries(q.trim());
      if (mounted) {
        setState(() {
          _mode = 0;
          _series = res;
          _loading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<KavitaSeries> _applyStatusFilter(List<KavitaSeries> input) {
    switch (_statusFilter) {
      case 1:
        return input.where((s) => s.pagesRead == 0).toList();
      case 2:
        return input.where((s) => s.pagesRead > 0 && s.pagesRead < s.pages).toList();
      case 3:
        return input.where((s) => s.pages > 0 && s.pagesRead >= s.pages).toList();
      case 4:
        return input.where((s) => s.id < 0).toList();
      default:
        return input;
    }
  }

  Future<void> _importLocalCbz() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['cbz', 'zip', 'cbr', 'cb7', 'epub'],
    );
    if (res == null || res.files.single.path == null) return;
    setState(() => _loading = true);
    try {
      await widget.localLib.importArchive(
        accountId: widget.api.activeAccountId,
        sourcePath: res.files.single.path!,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _importLocalFolder() async {
    final dirPath = await FilePicker.platform.getDirectoryPath();
    if (dirPath == null) return;
    setState(() => _loading = true);
    try {
      final count = await widget.localLib.importFolder(
        accountId: widget.api.activeAccountId,
        folderPath: dirPath,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $count archive(s) from folder.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _editLocalMetadata(KavitaSeries s) async {
    if (s.id >= 0) return;
    final row = await widget.localLib.getLocalBookRow(widget.api.activeAccountId, s.id);
    if (row == null || !mounted) return;
    final titleCtrl = TextEditingController(text: row['title'] as String? ?? s.displayTitle);
    final authorCtrl = TextEditingController(text: row['author'] as String? ?? '');
    final tagsCtrl = TextEditingController(text: row['tags'] as String? ?? '');
    final p = EinkPalette.of(context);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.paperBright,
        title: Text('Edit Local Metadata', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 8),
            TextField(controller: authorCtrl, decoration: const InputDecoration(labelText: 'Author')),
            const SizedBox(height: 8),
            TextField(controller: tagsCtrl, decoration: const InputDecoration(labelText: 'Tags (comma-separated)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) {
      await widget.localLib.db.updateLocalBookMetadata(
        bookId: s.id.abs(),
        title: titleCtrl.text.trim().isEmpty ? s.displayTitle : titleCtrl.text.trim(),
        author: authorCtrl.text.trim(),
        tags: tagsCtrl.text.trim(),
      );
      _load();
    }
  }

  void _openSeries(KavitaSeries s) async {
    if (s.id < 0) {
      final row = await widget.localLib.getLocalBookRow(widget.api.activeAccountId, s.id);
      if (row != null && (row['format'] as String? ?? 'cbz') == 'epub') {
        final chapters = await widget.localLib.loadEpubChapters(row['file_path'] as String);
        if (!mounted || chapters.isEmpty) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EpubReaderScreen(
              title: s.displayTitle,
              chapters: chapters,
              initialChapter: s.pagesRead.clamp(0, chapters.length - 1),
              settings: widget.settings,
              onProgress: (ch) => widget.localLib.db.updateLocalBookProgress(s.id.abs(), ch + 1),
            ),
          ),
        );
        _load();
        return;
      }
      final files = await widget.localLib.getPageFiles(widget.api.activeAccountId, s.id);
      if (!mounted || files.isEmpty) return;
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
            libraryId: -1,
            seriesName: s.displayTitle,
            chapter: KavitaChapter(
              id: s.id,
              volumeId: 0,
              range: '1',
              number: '1',
              title: s.displayTitle,
              pages: files.length,
              pagesRead: s.pagesRead,
              isSpecial: false,
              fileName: s.displayTitle,
            ),
            allChapters: [
              KavitaChapter(
                id: s.id,
                volumeId: 0,
                range: '1',
                number: '1',
                title: s.displayTitle,
                pages: files.length,
                pagesRead: s.pagesRead,
                isSpecial: false,
                fileName: s.displayTitle,
              ),
            ],
            initialPage: s.pagesRead.clamp(0, files.length - 1),
            localFiles: files,
            onLocalProgress: (page) => widget.localLib.db.updateLocalBookProgress(s.id.abs(), page + 1),
          ),
        ),
      );
      _load();
      return;
    }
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final l = S(widget.settings.locale);
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 1000 ? 6 : (w >= 700 ? 4 : 3);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: p.paperBright,
            border: Border(bottom: BorderSide(color: p.rule, width: 1)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: l.searchHint,
                        prefixIcon: Icon(Icons.search, color: p.ink, size: 20),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close, color: p.ink, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _load();
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: l.importCbz,
                    onPressed: _importLocalCbz,
                    icon: Icon(Icons.add_box_outlined, color: p.ink),
                  ),
                  IconButton(
                    tooltip: 'Import Folder',
                    onPressed: _importLocalFolder,
                    icon: Icon(Icons.create_new_folder_outlined, color: p.ink),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterChipButton(
                      label: l.seriesTab,
                      active: _mode == 0 && _selectedLibraryId == null,
                      onTap: () {
                        setState(() {
                          _mode = 0;
                          _selectedLibraryId = null;
                          _activeCollection = null;
                        });
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChipButton(
                      label: l.collectionsTab,
                      active: _mode == 1,
                      onTap: () {
                        setState(() {
                          _mode = 1;
                          _activeCollection = null;
                        });
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChipButton(
                      label: l.readingListsTab,
                      active: _mode == 2,
                      onTap: () {
                        setState(() {
                          _mode = 2;
                          _activeCollection = null;
                        });
                        _load();
                      },
                    ),
                    if (_mode == 0)
                      for (final lib in _libraries) ...[
                        const SizedBox(width: 8),
                        _FilterChipButton(
                          label: lib.name,
                          active: _selectedLibraryId == lib.id,
                          onTap: () {
                            setState(() => _selectedLibraryId = lib.id);
                            _load();
                          },
                        ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_mode == 1 && _activeCollection != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: p.paperDim,
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() => _activeCollection = null);
                    _load();
                  },
                  child: Icon(Icons.arrow_back, color: p.ink, size: 18),
                ),
                const SizedBox(width: 8),
                Text(
                  _activeCollection!.title,
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.ink, strokeWidth: 2))
              : RefreshIndicator(
                  color: p.ink,
                  onRefresh: _load,
                  child: _buildContent(p, cols),
                ),
        ),
      ],
    );
  }

  Widget _buildContent(EinkPalette p, int cols) {
    if (_mode == 1 && _activeCollection == null) {
      if (_collections.isEmpty) {
        return ListView(children: [
          const SizedBox(height: 80),
          Center(child: Text('Aucune collection sur Kavita.', style: TextStyle(color: p.inkMuted))),
        ]);
      }
      return ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _collections.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final c = _collections[i];
          return ListTile(
            tileColor: p.paperBright,
            shape: RoundedRectangleBorder(side: BorderSide(color: p.ink), borderRadius: BorderRadius.circular(2)),
            leading: Icon(Icons.folder_copy_outlined, color: p.ink),
            title: Text(c.title, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
            trailing: Icon(Icons.chevron_right, color: p.ink),
            onTap: () {
              setState(() => _activeCollection = c);
              _load();
            },
          );
        },
      );
    }

    if (_mode == 2) {
      if (_readingLists.isEmpty) {
        return ListView(children: [
          const SizedBox(height: 80),
          Center(child: Text('Aucune liste de lecture sur Kavita.', style: TextStyle(color: p.inkMuted))),
        ]);
      }
      return ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _readingLists.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final r = _readingLists[i];
          return ListTile(
            tileColor: p.paperBright,
            shape: RoundedRectangleBorder(side: BorderSide(color: p.ink), borderRadius: BorderRadius.circular(2)),
            leading: Icon(Icons.playlist_play, color: p.ink),
            title: Text(r.title, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
            subtitle: r.summary.isNotEmpty ? Text(r.summary, maxLines: 2, style: TextStyle(color: p.inkMuted)) : null,
          );
        },
      );
    }

    if (_series.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 80),
          Center(child: Text('Aucune série trouvée.', style: TextStyle(color: p.inkMuted))),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _series.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 12,
        childAspectRatio: 0.56,
      ),
      itemBuilder: (context, i) {
        final s = _series[i];
        return GestureDetector(
          onLongPress: s.id < 0 ? () => _editLocalMetadata(s) : null,
          child: EinkSeriesCard(
            series: s,
            coverUrl: widget.api.seriesCoverUrl(s.id),
            onTap: () => _openSeries(s),
          ),
        );
      },
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.ink : p.paper,
          border: Border.all(color: p.ink, width: 1),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? p.paperBright : p.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
