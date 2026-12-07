import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/account_profile.dart';
import 'local_db_service.dart';
import 'sync_queue_service.dart';

class BackupSyncService {
  final LocalDbService db;
  final SyncQueueService syncQueue;

  BackupSyncService({required this.db, required this.syncQueue});

  Future<File> exportAccountBundle(AccountProfile account) async {
    final bookmarks = await db.getBookmarks(account.id);
    final pending = await syncQueue.getAll();
    final localBooks = await db.getLocalBooks(account.id);

    final payload = {
      'app': 'KomaPress',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'account': {
        'id': account.id,
        'displayName': account.displayName,
        'type': account.type.name,
        'serverUrl': account.serverUrl,
        'username': account.username,
      },
      'bookmarks': bookmarks.map((b) => b.toMap()).toList(),
      'pendingProgress': pending.map((e) => e.toJson()).toList(),
      'localProgress': localBooks
          .map((b) => {
                'title': b['title'],
                'pages': b['pages'],
                'pagesRead': b['pages_read'],
                'lastReadMs': b['last_read_ms'],
              })
          .toList(),
    };

    final dir = await getApplicationDocumentsDirectory();
    final safeName = account.displayName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(dir.path, 'komapress_sync_${safeName}.json'));
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    return file;
  }

  Future<int> importAccountBundle(AccountProfile account, File jsonFile) async {
    final raw = await jsonFile.readAsString();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (map['app'] != 'KomaPress') {
      throw Exception('Invalid KomaPress sync bundle');
    }

    int imported = 0;
    final existing = await db.getBookmarks(account.id);
    final bList = map['bookmarks'] as List<dynamic>? ?? [];
    for (final rawB in bList) {
      final m = rawB as Map<String, dynamic>;
      final dup = existing.any(
        (e) => e.chapterId == (m['chapter_id'] as int? ?? 0) && e.page == (m['page'] as int? ?? 0),
      );
      if (!dup) {
        await db.addBookmark(BookmarkEntry(
          accountId: account.id,
          seriesId: m['series_id'] as int? ?? 0,
          chapterId: m['chapter_id'] as int? ?? 0,
          seriesName: m['series_name'] as String? ?? '',
          chapterLabel: m['chapter_label'] as String? ?? '',
          page: m['page'] as int? ?? 0,
          note: m['note'] as String? ?? '',
          createdAtMs: m['created_at_ms'] as int? ?? DateTime.now().millisecondsSinceEpoch,
        ));
        imported++;
      }
    }

    final pList = map['pendingProgress'] as List<dynamic>? ?? [];
    for (final rawP in pList) {
      await syncQueue.enqueue(PendingProgress.fromJson(rawP as Map<String, dynamic>));
      imported++;
    }
    return imported;
  }
}
