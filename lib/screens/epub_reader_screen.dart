import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/local_library_service.dart';
import '../theme/eink_theme.dart';

class EpubReaderScreen extends StatefulWidget {
  final String title;
  final List<EpubChapter> chapters;
  final int initialChapter;
  final AppSettings settings;
  final Future<void> Function(int chapterIndex)? onProgress;

  const EpubReaderScreen({
    super.key,
    required this.title,
    required this.chapters,
    required this.initialChapter,
    required this.settings,
    this.onProgress,
  });

  @override
  State<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends State<EpubReaderScreen> {
  late int _chapterIdx;
  bool _showHud = false;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _chapterIdx = widget.initialChapter.clamp(0, (widget.chapters.length - 1).clamp(0, 99999));
    widget.settings.addListener(_onSettings);
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettings);
    widget.onProgress?.call(_chapterIdx);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _goChapter(int delta) {
    final next = _chapterIdx + delta;
    if (next < 0 || next >= widget.chapters.length) return;
    setState(() => _chapterIdx = next);
    _scrollCtrl.jumpTo(0);
    widget.onProgress?.call(_chapterIdx);
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final st = widget.settings;
    final ch = widget.chapters[_chapterIdx];

    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (!st.volumeKeyPaging || event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
          _goChapter(1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
          _goChapter(-1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: p.paper,
        body: SafeArea(
          child: Stack(
            children: [
              GestureDetector(
                onTap: () => setState(() => _showHud = !_showHud),
                child: ListView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(22, 28, 22, 72),
                  children: [
                    Text(
                      ch.title,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: st.epubFontSize + 5,
                        fontWeight: FontWeight.w800,
                        fontFamily: st.epubSerif ? 'serif' : null,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SelectableText(
                      ch.body,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: st.epubFontSize,
                        height: st.epubLineHeight,
                        fontFamily: st.epubSerif ? 'serif' : null,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton(
                          onPressed: _chapterIdx > 0 ? () => _goChapter(-1) : null,
                          child: const Text('Previous'),
                        ),
                        Text(
                          '${_chapterIdx + 1} / ${widget.chapters.length}',
                          style: TextStyle(color: p.inkMuted, fontWeight: FontWeight.w700),
                        ),
                        OutlinedButton(
                          onPressed: _chapterIdx + 1 < widget.chapters.length ? () => _goChapter(1) : null,
                          child: const Text('Next'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_showHud)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: p.paperBright,
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(Icons.arrow_back, color: p.ink),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              icon: Icon(st.epubSerif ? Icons.font_download : Icons.text_fields, color: p.ink),
                              tooltip: st.epubSerif ? 'Serif' : 'Sans',
                              onPressed: () => st.setEpubSerif(!st.epubSerif),
                            ),
                            IconButton(
                              icon: Icon(st.nightMode ? Icons.light_mode : Icons.dark_mode, color: p.ink),
                              onPressed: () => st.setNightMode(!st.nightMode),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Text('Size', style: TextStyle(fontSize: 12)),
                            Expanded(
                              child: Slider(
                                value: st.epubFontSize,
                                min: 13,
                                max: 28,
                                activeColor: p.ink,
                                onChanged: st.setEpubFontSize,
                              ),
                            ),
                            const Text('Line', style: TextStyle(fontSize: 12)),
                            Expanded(
                              child: Slider(
                                value: st.epubLineHeight,
                                min: 1.2,
                                max: 2.0,
                                activeColor: p.ink,
                                onChanged: st.setEpubLineHeight,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
