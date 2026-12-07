import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/kavita_models.dart';
import 'kavita_api.dart';

class OfflineManager {
  Future<Directory> _rootDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/kavita_paper_offline');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> chapterDir(int chapterId) async {
    final root = await _rootDir();
    return Directory('${root.path}/ch_$chapterId');
  }

  Future<bool> isChapterDownloaded(int chapterId) async {
    final dir = await chapterDir(chapterId);
    final meta = File('${dir.path}/meta.json');
    return meta.exists();
  }

  Future<File?> getLocalPageFile(int chapterId, int page) async {
    final dir = await chapterDir(chapterId);
    final f = File('${dir.path}/page_$page.img');
    if (await f.exists()) return f;
    return null;
  }

  Future<List<OfflineChapterMeta>> listDownloadedChapters() async {
    final root = await _rootDir();
    final entries = await root.list().toList();
    final out = <OfflineChapterMeta>[];
    for (final entity in entries) {
      if (entity is Directory) {
        final metaFile = File('${entity.path}/meta.json');
        if (await metaFile.exists()) {
          try {
            final data = jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
            out.add(OfflineChapterMeta.fromJson(data));
          } catch (_) {}
        }
      }
    }
    out.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    return out;
  }

  Future<void> updateLocalLastPage(int chapterId, int page) async {
    final dir = await chapterDir(chapterId);
    final metaFile = File('${dir.path}/meta.json');
    if (await metaFile.exists()) {
      try {
        final data = jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
        data['lastPage'] = page;
        await metaFile.writeAsString(jsonEncode(data));
      } catch (_) {}
    }
  }

  Future<void> downloadChapter({
    required KavitaApi api,
    required int chapterId,
    required int volumeId,
    required int seriesId,
    required int libraryId,
    required String seriesName,
    required String chapterTitle,
    required int pages,
    required int initialPage,
    required void Function(int done, int total) onProgress,
  }) async {
    final dir = await chapterDir(chapterId);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final client = http.Client();
    try {
      for (var p = 0; p < pages; p++) {
        final outFile = File('${dir.path}/page_$p.img');
        if (!await outFile.exists()) {
          final url = api.readerPageUrl(chapterId, p);
          final res = await client
              .get(Uri.parse(url), headers: api.authHeaders)
              .timeout(const Duration(seconds: 30));
          if (res.statusCode == 200) {
            await outFile.writeAsBytes(res.bodyBytes);
          }
        }
        onProgress(p + 1, pages);
      }
      final meta = OfflineChapterMeta(
        chapterId: chapterId,
        volumeId: volumeId,
        seriesId: seriesId,
        libraryId: libraryId,
        seriesName: seriesName,
        chapterTitle: chapterTitle,
        pages: pages,
        lastPage: initialPage,
        downloadedAt: DateTime.now(),
      );
      await File('${dir.path}/meta.json').writeAsString(jsonEncode(meta.toJson()));
    } finally {
      client.close();
    }
  }

  Future<void> deleteChapter(int chapterId) async {
    final dir = await chapterDir(chapterId);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
