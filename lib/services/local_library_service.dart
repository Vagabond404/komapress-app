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

class LocalLibraryService {
  final LocalDbService db;
  LocalLibraryService(this.db);

  Future<Directory> _bookDir(String accountId, int bookId) async {
    final root = await getApplicationDocumentsDirectory();
    return Directory(p.join(root.path, 'komapress_local', accountId, 'book_$bookId'));
  }

  Future<int> importCbz({
    required String accountId,
    required String sourcePath,
    String? customTitle,
  }) async {
    final title = (customTitle?.trim().isNotEmpty == true)
        ? customTitle!.trim()
        : p.basenameWithoutExtension(sourcePath);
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
    );
    final finalDir = await _bookDir(accountId, bookId);
    if (finalDir.existsSync()) await finalDir.delete(recursive: true);
    await Directory(outDir).rename(finalDir.path);
    return bookId;
  }

  Future<List<KavitaSeries>> listAsSeries(String accountId) async {
    final rows = await db.getLocalBooks(accountId);
    return rows.map((r) {
      final id = -(r['id'] as int); // Negative IDs cleanly distinguish local books
      return KavitaSeries(
        id: id,
        name: r['title'] as String? ?? 'Local Manga',
        localizedName: r['title'] as String? ?? 'Local Manga',
        pages: r['pages'] as int? ?? 0,
        pagesRead: r['pages_read'] as int? ?? 0,
        libraryId: -1,
        format: 1,
        summary: 'Local CBZ/ZIP archive stored on device',
      );
    }).toList();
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
