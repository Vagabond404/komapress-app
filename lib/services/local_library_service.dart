import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/kavita_models.dart';
import 'local_db_service.dart';

class _ExtractArgs {
  final String archivePath;
  final String outDir;
  const _ExtractArgs(this.archivePath, this.outDir);
}

class EpubChapter {
  final String title;
  final String body;
  const EpubChapter({required this.title, required this.body});
}

int _extractCbz(_ExtractArgs args) {
  final bytes = File(args.archivePath).readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(bytes);
  final imageFiles = archive.where((f) {
    if (!f.isFile) return false;
    final lower = f.name.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif');
  }).toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  final dir = Directory(args.outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);

  var index = 0;
  for (final file in imageFiles) {
    final ext = p.extension(file.name).isEmpty ? '.jpg' : p.extension(file.name);
    final outPath = p.join(args.outDir, 'page_${index.toString().padLeft(5, '0')}$ext');
    File(outPath).writeAsBytesSync(file.content as List<int>);
    index++;
  }
  return index;
}

String _stripHtml(String html) {
  var s = html
      .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<(p|div|br|h[1-6]|li|tr)[^>]*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  return s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

List<EpubChapter> _parseEpub(String path) {
  final bytes = File(path).readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(bytes);
  final htmlFiles = archive.where((f) {
    if (!f.isFile) return false;
    final lower = f.name.toLowerCase();
    return (lower.endsWith('.xhtml') || lower.endsWith('.html') || lower.endsWith('.htm')) &&
        !lower.contains('nav.') &&
        !lower.contains('toc.');
  }).toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  final chapters = <EpubChapter>[];
  for (var i = 0; i < htmlFiles.length; i++) {
    final raw = utf8.decode(htmlFiles[i].content as List<int>, allowMalformed: true);
    final titleMatch = RegExp(r'<h[1-3][^>]*>(.*?)</h[1-3]>', caseSensitive: false, dotAll: true).firstMatch(raw);
    final chTitle = titleMatch != null ? _stripHtml(titleMatch.group(1) ?? '') : 'Chapter ${i + 1}';
    final body = _stripHtml(raw);
    if (body.length > 20) {
      chapters.add(EpubChapter(title: chTitle.isEmpty ? 'Chapter ${i + 1}' : chTitle, body: body));
    }
  }
  return chapters;
}

class LocalLibraryService {
  final LocalDbService db;
  LocalLibraryService(this.db);

  Future<Directory> _bookDir(String accountId, int bookId) async {
    final root = await getApplicationDocumentsDirectory();
    return Directory(p.join(root.path, 'komapress_local', accountId, 'book_$bookId'));
  }

  Future<int> importArchive({
    required String accountId,
    required String sourcePath,
    String? customTitle,
  }) async {
    final ext = p.extension(sourcePath).toLowerCase();
    final title = (customTitle?.trim().isNotEmpty == true)
        ? customTitle!.trim()
        : p.basenameWithoutExtension(sourcePath);

    if (ext == '.epub') {
      final chapters = await compute(_parseEpub, sourcePath);
      if (chapters.isEmpty) {
        throw Exception('No readable text chapters found in EPUB');
      }
      return db.insertLocalBook(
        accountId: accountId,
        title: title,
        filePath: sourcePath,
        pages: chapters.length,
        format: 'epub',
      );
    }

    if (ext == '.cbr' || ext == '.cb7') {
      // Many .cbr files are ZIP-packed; attempt ZipDecoder first, otherwise explain RAR5 limitation cleanly.
      try {
        return await _importZipImages(accountId: accountId, sourcePath: sourcePath, title: title, format: ext.substring(1));
      } catch (_) {
        throw Exception('Solid RAR/7z archives require repackaging to .cbz for mobile offline decoding.');
      }
    }

    return _importZipImages(accountId: accountId, sourcePath: sourcePath, title: title, format: 'cbz');
  }

  Future<int> _importZipImages({
    required String accountId,
    required String sourcePath,
    required String title,
    required String format,
  }) async {
    final tempId = DateTime.now().millisecondsSinceEpoch;
    final root = await getApplicationDocumentsDirectory();
    final outDir = p.join(root.path, 'komapress_local', accountId, 'tmp_$tempId');
    final pageCount = await compute(_extractCbz, _ExtractArgs(sourcePath, outDir));
    if (pageCount == 0) {
      final d = Directory(outDir);
      if (d.existsSync()) await d.delete(recursive: true);
      throw Exception('No readable images found in archive');
    }
    final bookId = await db.insertLocalBook(
      accountId: accountId,
      title: title,
      filePath: sourcePath,
      pages: pageCount,
      format: format,
    );
    final finalDir = await _bookDir(accountId, bookId);
    if (finalDir.existsSync()) await finalDir.delete(recursive: true);
    await Directory(outDir).rename(finalDir.path);
    return bookId;
  }

  Future<int> importCbz({
    required String accountId,
    required String sourcePath,
    String? customTitle,
  }) =>
      importArchive(accountId: accountId, sourcePath: sourcePath, customTitle: customTitle);

  Future<int> importFolder({
    required String accountId,
    required String folderPath,
  }) async {
    await db.addWatchedFolder(accountId, folderPath);
    final existing = await db.getLocalBooks(accountId);
    final existingPaths = existing.map((r) => r['file_path'] as String).toSet();

    final dir = Directory(folderPath);
    if (!dir.existsSync()) return 0;

    int imported = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final ext = p.extension(entity.path).toLowerCase();
      if (ext == '.cbz' || ext == '.zip' || ext == '.epub') {
        if (existingPaths.contains(entity.path)) continue;
        try {
          await importArchive(accountId: accountId, sourcePath: entity.path);
          imported++;
        } catch (_) {}
      }
    }
    return imported;
  }

  Future<int> scanWatchedFolders(String accountId) async {
    final folders = await db.getWatchedFolders(accountId);
    int total = 0;
    for (final f in folders) {
      total += await importFolder(accountId: accountId, folderPath: f);
    }
    return total;
  }

  Future<List<EpubChapter>> loadEpubChapters(String filePath) => compute(_parseEpub, filePath);

  Future<List<KavitaSeries>> listAsSeries(String accountId) async {
    final rows = await db.getLocalBooks(accountId);
    return rows.map((r) {
      final id = -(r['id'] as int);
      final fmt = (r['format'] as String? ?? 'cbz') == 'epub' ? 4 : 1;
      final author = r['author'] as String? ?? '';
      final tags = r['tags'] as String? ?? '';
      final metaParts = <String>[
        if (author.isNotEmpty) 'Author: $author',
        if (tags.isNotEmpty) 'Tags: $tags',
        'Format: ${(r['format'] as String? ?? 'cbz').toUpperCase()}',
      ];
      return KavitaSeries(
        id: id,
        name: r['title'] as String? ?? 'Local Book',
        localizedName: r['title'] as String? ?? 'Local Book',
        pages: r['pages'] as int? ?? 0,
        pagesRead: r['pages_read'] as int? ?? 0,
        libraryId: -1,
        format: fmt,
        summary: metaParts.join(' · '),
      );
    }).toList();
  }

  Future<Map<String, dynamic>?> getLocalBookRow(String accountId, int localId) async {
    final rows = await db.getLocalBooks(accountId);
    final absId = localId.abs();
    for (final r in rows) {
      if ((r['id'] as int) == absId) return r;
    }
    return null;
  }

  Future<List<File>> getPageFiles(String accountId, int localBookId) async {
    final absId = localBookId.abs();
    final dir = await _bookDir(accountId, absId);
    if (!dir.existsSync()) return [];
    final files = dir.listSync().whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<void> deleteBook(String accountId, int localBookId) async {
    final absId = localBookId.abs();
    final dir = await _bookDir(accountId, absId);
    if (dir.existsSync()) await dir.delete(recursive: true);
    await db.deleteLocalBook(absId);
  }
}
