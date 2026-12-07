import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class PagePanelResult {
  final int imageWidth;
  final int imageHeight;
  final List<Rect> panels; // Normalized 0..1 rects in reading order

  const PagePanelResult({
    required this.imageWidth,
    required this.imageHeight,
    required this.panels,
  });

  static const empty = PagePanelResult(
    imageWidth: 1,
    imageHeight: 1,
    panels: [Rect.fromLTWH(0, 0, 1, 1)],
  );
}

class SmartPanelService {
  static final Map<String, PagePanelResult> _cache = {};
  static final Map<String, Future<PagePanelResult>> _inflight = {};

  static String _key(String path, bool rtl) => '$path|${rtl ? 1 : 0}';

  static PagePanelResult? getCached(String path, {required bool rtl}) {
    return _cache[_key(path, rtl)];
  }

  static Future<PagePanelResult> detectPanels(
    File file, {
    required bool rtl,
  }) {
    final key = _key(file.path, rtl);
    final cached = _cache[key];
    if (cached != null) return Future.value(cached);
    final existing = _inflight[key];
    if (existing != null) return existing;

    final future = _detectInternal(file, rtl).then((res) {
      _inflight.remove(key);
      if (_cache.length > 80) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = res;
      return res;
    }).catchError((_) {
      _inflight.remove(key);
      return PagePanelResult.empty;
    });

    _inflight[key] = future;
    return future;
  }

  static Future<PagePanelResult> _detectInternal(File file, bool rtl) async {
    if (!await file.exists()) return PagePanelResult.empty;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return PagePanelResult.empty;

    // Decode full dimensions first (fast header) or downscaled image for CV
    final fullCodec = await ui.instantiateImageCodec(bytes, targetWidth: 320);
    final frame = await fullCodec.getNextFrame();
    final uiImage = frame.image;
    final w = uiImage.width;
    final h = uiImage.height;
    final bd = await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImage.dispose();
    fullCodec.dispose();

    if (bd == null || w < 32 || h < 32) return PagePanelResult.empty;
    final rgba = bd.buffer.asUint8List();

    final rawRects = await Isolate.run(() => _detectPanelsIsolate(rgba, w, h, rtl));
    final rects = rawRects.map((r) => Rect.fromLTWH(r[0], r[1], r[2], r[3])).toList();

    return PagePanelResult(
      imageWidth: w,
      imageHeight: h,
      panels: rects.isEmpty ? const [Rect.fromLTWH(0, 0, 1, 1)] : rects,
    );
  }
}

/// Pure-Dart computer vision panel detector using adaptive gutter detection,
/// recursive XY-cut splitting, tight foreground shrink-wrapping, and
/// manga/comic reading-order sorting.
List<List<double>> _detectPanelsIsolate(
  Uint8List rgba,
  int w,
  int h,
  bool rtl,
) {
  final lum = Uint8List(w * h);
  for (int i = 0, p = 0; i < lum.length; i++, p += 4) {
    // Fast ITU-R BT.601 luminance
    lum[i] = (rgba[p] * 77 + rgba[p + 1] * 150 + rgba[p + 2] * 29) >> 8;
  }

  // Estimate gutter background brightness from outer 2px border
  int borderSum = 0;
  int borderCount = 0;
  for (int x = 0; x < w; x++) {
    borderSum += lum[x] + lum[(h - 1) * w + x];
    borderCount += 2;
  }
  for (int y = 0; y < h; y++) {
    borderSum += lum[y * w] + lum[y * w + (w - 1)];
    borderCount += 2;
  }
  final borderMean = borderSum / math.max(1, borderCount);
  final darkGutter = borderMean < 95;

  // Binary foreground ink mask (1 = content/panel ink, 0 = gutter)
  final fg = Uint8List(w * h);
  if (darkGutter) {
    final thr = (borderMean + 38).clamp(55, 175).round();
    for (int i = 0; i < lum.length; i++) {
      fg[i] = lum[i] > thr ? 1 : 0;
    }
  } else {
    final thr = (borderMean - 32).clamp(115, 232).round();
    for (int i = 0; i < lum.length; i++) {
      fg[i] = lum[i] < thr ? 1 : 0;
    }
  }

  // Trim outer page margins
  final root = _tightBox(fg, w, 0, 0, w, h);
  if (root == null) {
    return [
      [0.0, 0.0, 1.0, 1.0]
    ];
  }

  final boxes = <_Box>[];
  _xyCut(fg, w, h, root, boxes, depth: 0);

  // Filter out tiny noise/page-number fragments
  final minW = math.max(24, (w * 0.14).round());
  final minH = math.max(24, (h * 0.10).round());
  final minArea = (w * h) * 0.025;
  final filtered = boxes.where((b) {
    return b.w >= minW && b.h >= minH && (b.w * b.h) >= minArea;
  }).toList();

  if (filtered.length <= 1) {
    return [
      [0.0, 0.0, 1.0, 1.0]
    ];
  }

  // Sort in reading order: group into rows by vertical overlap, then RTL/LTR
  final ordered = _sortReadingOrder(filtered, rtl: rtl);

  // Add subtle 1.5% padding so borders/bubbles aren't clipped
  final padX = (w * 0.015).round();
  final padY = (h * 0.015).round();
  return ordered.map((b) {
    final x0 = (b.x0 - padX).clamp(0, w - 1);
    final y0 = (b.y0 - padY).clamp(0, h - 1);
    final x1 = (b.x1 + padX).clamp(x0 + 1, w);
    final y1 = (b.y1 + padY).clamp(y0 + 1, h);
    return [x0 / w, y0 / h, (x1 - x0) / w, (y1 - y0) / h];
  }).toList();
}

class _Box {
  final int x0, y0, x1, y1;
  const _Box(this.x0, this.y0, this.x1, this.y1);
  int get w => x1 - x0;
  int get h => y1 - y0;
}

_Box? _tightBox(Uint8List fg, int stride, int x0, int y0, int x1, int y1) {
  int minX = x1, minY = y1, maxX = -1, maxY = -1;
  for (int y = y0; y < y1; y++) {
    final row = y * stride;
    for (int x = x0; x < x1; x++) {
      if (fg[row + x] != 0) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) return null;
  return _Box(minX, minY, maxX + 1, maxY + 1);
}

void _xyCut(
  Uint8List fg,
  int imgW,
  int imgH,
  _Box box,
  List<_Box> out, {
  required int depth,
}) {
  if (depth > 6 || box.w < 36 || box.h < 36) {
    out.add(box);
    return;
  }

  // Horizontal gutter scan (row projection)
  final hGutters = <_Span>[];
  final maxRowInk = math.max(1, (box.w * 0.022).round());
  int? gStart;
  for (int y = box.y0; y < box.y1; y++) {
    int ink = 0;
    final row = y * imgW;
    for (int x = box.x0; x < box.x1; x++) {
      ink += fg[row + x];
    }
    if (ink <= maxRowInk) {
      gStart ??= y;
    } else if (gStart != null) {
      if (y - gStart >= 3 && gStart > box.y0 + 12 && y < box.y1 - 12) {
        hGutters.add(_Span(gStart, y));
      }
      gStart = null;
    }
  }

  // Vertical gutter scan (column projection)
  final vGutters = <_Span>[];
  final maxColInk = math.max(1, (box.h * 0.022).round());
  gStart = null;
  for (int x = box.x0; x < box.x1; x++) {
    int ink = 0;
    for (int y = box.y0; y < box.y1; y++) {
      ink += fg[y * imgW + x];
    }
    if (ink <= maxColInk) {
      gStart ??= x;
    } else if (gStart != null) {
      if (x - gStart >= 3 && gStart > box.x0 + 12 && x < box.x1 - 12) {
        vGutters.add(_Span(gStart, x));
      }
      gStart = null;
    }
  }

  if (hGutters.isEmpty && vGutters.isEmpty) {
    out.add(box);
    return;
  }

  // Prefer horizontal splits first (rows of manga panels), unless only vertical gutters exist
  // or a vertical gutter is significantly wider than any horizontal gutter.
  final bestH = hGutters.isEmpty
      ? 0
      : hGutters.map((g) => g.len).reduce(math.max);
  final bestV = vGutters.isEmpty
      ? 0
      : vGutters.map((g) => g.len).reduce(math.max);

  final splitHorizontal = hGutters.isNotEmpty && (vGutters.isEmpty || bestH >= bestV - 2);

  if (splitHorizontal) {
    int curY = box.y0;
    final cuts = [...hGutters, _Span(box.y1, box.y1)];
    for (final g in cuts) {
      if (g.start > curY + 12) {
        final sub = _tightBox(fg, imgW, box.x0, curY, box.x1, g.start);
        if (sub != null) {
          _xyCut(fg, imgW, imgH, sub, out, depth: depth + 1);
        }
      }
      curY = g.end;
    }
  } else {
    int curX = box.x0;
    final cuts = [...vGutters, _Span(box.x1, box.x1)];
    for (final g in cuts) {
      if (g.start > curX + 12) {
        final sub = _tightBox(fg, imgW, curX, box.y0, g.start, box.y1);
        if (sub != null) {
          _xyCut(fg, imgW, imgH, sub, out, depth: depth + 1);
        }
      }
      curX = g.end;
    }
  }
}

class _Span {
  final int start, end;
  const _Span(this.start, this.end);
  int get len => end - start;
}

List<_Box> _sortReadingOrder(List<_Box> boxes, {required bool rtl}) {
  final sorted = [...boxes]..sort((a, b) => a.y0.compareTo(b.y0));
  final rows = <List<_Box>>[];

  for (final b in sorted) {
    bool placed = false;
    for (final row in rows) {
      // Check vertical overlap with row's vertical band
      final rowTop = row.map((e) => e.y0).reduce(math.min);
      final rowBot = row.map((e) => e.y1).reduce(math.max);
      final overlap = math.min(rowBot, b.y1) - math.max(rowTop, b.y0);
      final minH = math.min(rowBot - rowTop, b.h);
      if (overlap > minH * 0.35) {
        row.add(b);
        placed = true;
        break;
      }
    }
    if (!placed) {
      rows.add([b]);
    }
  }

  final result = <_Box>[];
  for (final row in rows) {
    row.sort((a, b) => rtl ? b.x1.compareTo(a.x1) : a.x0.compareTo(b.x0));
    result.addAll(row);
  }
  return result;
}
