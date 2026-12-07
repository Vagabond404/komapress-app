import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Persistent 500 MB LRU disk cache for manga/PDF pages.
class PageCacheService {
  static const int maxBytes = 500 * 1024 * 1024; // 500 MB
  Directory? _dir;

  Future<Directory> _getDir() async {
    if (_dir != null) return _dir!;
    final base = await getTemporaryDirectory();
    final d = Directory('${base.path}/kavita_page_lru');
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    _dir = d;
    return d;
  }

  String _key(int chapterId, int page) => 'c${chapterId}_p$page.img';

  Future<File?> getCachedPage(int chapterId, int page) async {
    final d = await _getDir();
    final f = File('${d.path}/${_key(chapterId, page)}');
    if (await f.exists()) {
      // Touch mtime for LRU
      try {
        await f.setLastModified(DateTime.now());
      } catch (_) {}
      return f;
    }
    return null;
  }

  Future<File?> fetchAndCache({
    required int chapterId,
    required int page,
    required String url,
    required Map<String, String> headers,
  }) async {
    final existing = await getCachedPage(chapterId, page);
    if (existing != null) return existing;

    final res = await http
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw HttpException('HTTP ${res.statusCode}');
    }

    final d = await _getDir();
    final f = File('${d.path}/${_key(chapterId, page)}');
    await f.writeAsBytes(res.bodyBytes);
    _evictIfNeeded();
    return f;
  }

  Future<void> _evictIfNeeded() async {
    try {
      final d = await _getDir();
      final files = <File>[];
      int total = 0;
      await for (final e in d.list()) {
        if (e is File) {
          final st = await e.stat();
          total += st.size;
          files.add(e);
        }
      }
      if (total <= maxBytes) return;

      files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
      for (final f in files) {
        if (total <= (maxBytes * 0.85).round()) break;
        final sz = f.lengthSync();
        await f.delete();
        total -= sz;
      }
    } catch (_) {}
  }

  Future<int> currentSizeBytes() async {
    final d = await _getDir();
    int total = 0;
    await for (final e in d.list()) {
      if (e is File) {
        total += (await e.stat()).size;
      }
    }
    return total;
  }

  Future<void> clear() async {
    final d = await _getDir();
    if (await d.exists()) {
      await d.delete(recursive: true);
      await d.create(recursive: true);
    }
  }
}
