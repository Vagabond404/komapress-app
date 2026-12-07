import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class BookmarkEntry {
  final int? id;
  final String accountId;
  final int seriesId;
  final int chapterId;
  final String seriesName;
  final String chapterLabel;
  final int page;
  final String note;
  final int createdAtMs;

  const BookmarkEntry({
    this.id,
    required this.accountId,
    required this.seriesId,
    required this.chapterId,
    required this.seriesName,
    required this.chapterLabel,
    required this.page,
    this.note = '',
    required this.createdAtMs,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'account_id': accountId,
        'series_id': seriesId,
        'chapter_id': chapterId,
        'series_name': seriesName,
        'chapter_label': chapterLabel,
        'page': page,
        'note': note,
        'created_at_ms': createdAtMs,
      };

  factory BookmarkEntry.fromMap(Map<String, dynamic> m) => BookmarkEntry(
        id: m['id'] as int?,
        accountId: m['account_id'] as String? ?? 'default',
        seriesId: m['series_id'] as int? ?? 0,
        chapterId: m['chapter_id'] as int? ?? 0,
        seriesName: m['series_name'] as String? ?? '',
        chapterLabel: m['chapter_label'] as String? ?? '',
        page: m['page'] as int? ?? 0,
        note: m['note'] as String? ?? '',
        createdAtMs: m['created_at_ms'] as int? ?? 0,
      );
}

class ReadingNoteEntry {
  final int? id;
  final String accountId;
  final int seriesId;
  final int chapterId;
  final String seriesName;
  final int page;
  final String quote;
  final String note;
  final int createdAtMs;

  const ReadingNoteEntry({
    this.id,
    required this.accountId,
    required this.seriesId,
    required this.chapterId,
    required this.seriesName,
    required this.page,
    this.quote = '',
    required this.note,
    required this.createdAtMs,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'account_id': accountId,
        'series_id': seriesId,
        'chapter_id': chapterId,
        'series_name': seriesName,
        'page': page,
        'quote': quote,
        'note': note,
        'created_at_ms': createdAtMs,
      };

  factory ReadingNoteEntry.fromMap(Map<String, dynamic> m) => ReadingNoteEntry(
        id: m['id'] as int?,
        accountId: m['account_id'] as String? ?? 'default',
        seriesId: m['series_id'] as int? ?? 0,
        chapterId: m['chapter_id'] as int? ?? 0,
        seriesName: m['series_name'] as String? ?? '',
        page: m['page'] as int? ?? 0,
        quote: m['quote'] as String? ?? '',
        note: m['note'] as String? ?? '',
        createdAtMs: m['created_at_ms'] as int? ?? 0,
      );
}

class LocalDbService {
  static Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, 'komapress.db');
    _db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await _createV1(db);
        await _createV2(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2(db);
        }
      },
    );
    return _db!;
  }

  Future<void> _createV1(Database db) async {
    await db.execute('''
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT NOT NULL,
        series_id INTEGER NOT NULL,
        chapter_id INTEGER NOT NULL,
        series_name TEXT NOT NULL,
        chapter_label TEXT NOT NULL,
        page INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_bookmarks_acc ON bookmarks(account_id, series_id, chapter_id)',
    );
    await db.execute('''
      CREATE TABLE local_books (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT NOT NULL,
        title TEXT NOT NULL,
        file_path TEXT NOT NULL,
        pages INTEGER NOT NULL,
        pages_read INTEGER NOT NULL DEFAULT 0,
        last_read_ms INTEGER NOT NULL DEFAULT 0,
        created_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_local_books_acc ON local_books(account_id)',
    );
  }

  Future<void> _createV2(Database db) async {
    try {
      await db.execute("ALTER TABLE local_books ADD COLUMN author TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
    try {
      await db.execute("ALTER TABLE local_books ADD COLUMN tags TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
    try {
      await db.execute("ALTER TABLE local_books ADD COLUMN cover_path TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
    try {
      await db.execute("ALTER TABLE local_books ADD COLUMN format TEXT NOT NULL DEFAULT 'cbz'");
    } catch (_) {}

    await db.execute('''
      CREATE TABLE IF NOT EXISTS reading_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT NOT NULL,
        series_id INTEGER NOT NULL,
        chapter_id INTEGER NOT NULL,
        series_name TEXT NOT NULL,
        page INTEGER NOT NULL,
        quote TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS watched_folders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT NOT NULL,
        folder_path TEXT NOT NULL,
        last_scan_ms INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reading_daily_stats (
        account_id TEXT NOT NULL,
        date_key TEXT NOT NULL,
        pages_read INTEGER NOT NULL DEFAULT 0,
        seconds_spent INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (account_id, date_key)
      )
    ''');
  }

  Future<int> addBookmark(BookmarkEntry entry) async {
    final d = await db;
    return d.insert('bookmarks', entry.toMap());
  }

  Future<void> deleteBookmark(int id) async {
    final d = await db;
    await d.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<BookmarkEntry>> getBookmarks(String accountId, {int? chapterId}) async {
    final d = await db;
    final rows = chapterId != null
        ? await d.query(
            'bookmarks',
            where: 'account_id = ? AND chapter_id = ?',
            whereArgs: [accountId, chapterId],
            orderBy: 'page ASC',
          )
        : await d.query(
            'bookmarks',
            where: 'account_id = ?',
            whereArgs: [accountId],
            orderBy: 'created_at_ms DESC',
          );
    return rows.map(BookmarkEntry.fromMap).toList();
  }

  Future<int> addReadingNote(ReadingNoteEntry entry) async {
    final d = await db;
    return d.insert('reading_notes', entry.toMap());
  }

  Future<List<ReadingNoteEntry>> getReadingNotes(String accountId, {int? seriesId}) async {
    final d = await db;
    final rows = seriesId != null
        ? await d.query(
            'reading_notes',
            where: 'account_id = ? AND series_id = ?',
            whereArgs: [accountId, seriesId],
            orderBy: 'created_at_ms DESC',
          )
        : await d.query(
            'reading_notes',
            where: 'account_id = ?',
            whereArgs: [accountId],
            orderBy: 'created_at_ms DESC',
          );
    return rows.map(ReadingNoteEntry.fromMap).toList();
  }

  Future<void> deleteReadingNote(int id) async {
    final d = await db;
    await d.delete('reading_notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addWatchedFolder(String accountId, String folderPath) async {
    final d = await db;
    final existing = await d.query(
      'watched_folders',
      where: 'account_id = ? AND folder_path = ?',
      whereArgs: [accountId, folderPath],
    );
    if (existing.isEmpty) {
      await d.insert('watched_folders', {
        'account_id': accountId,
        'folder_path': folderPath,
        'last_scan_ms': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  Future<List<String>> getWatchedFolders(String accountId) async {
    final d = await db;
    final rows = await d.query('watched_folders', where: 'account_id = ?', whereArgs: [accountId]);
    return rows.map((r) => r['folder_path'] as String).toList();
  }

  Future<void> recordDailyProgress(String accountId, {int pages = 0, int seconds = 0}) async {
    final d = await db;
    final now = DateTime.now();
    final key = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final rows = await d.query(
      'reading_daily_stats',
      where: 'account_id = ? AND date_key = ?',
      whereArgs: [accountId, key],
    );
    if (rows.isEmpty) {
      await d.insert('reading_daily_stats', {
        'account_id': accountId,
        'date_key': key,
        'pages_read': pages,
        'seconds_spent': seconds,
      });
    } else {
      final curPages = rows.first['pages_read'] as int? ?? 0;
      final curSecs = rows.first['seconds_spent'] as int? ?? 0;
      await d.update(
        'reading_daily_stats',
        {'pages_read': curPages + pages, 'seconds_spent': curSecs + seconds},
        where: 'account_id = ? AND date_key = ?',
        whereArgs: [accountId, key],
      );
    }
  }

  Future<Map<String, Map<String, int>>> getDailyHeatmap(String accountId) async {
    final d = await db;
    final rows = await d.query('reading_daily_stats', where: 'account_id = ?', whereArgs: [accountId]);
    final out = <String, Map<String, int>>{};
    for (final r in rows) {
      out[r['date_key'] as String] = {
        'pages': r['pages_read'] as int? ?? 0,
        'seconds': r['seconds_spent'] as int? ?? 0,
      };
    }
    return out;
  }

  Future<int> insertLocalBook({
    required String accountId,
    required String title,
    required String filePath,
    required int pages,
    String format = 'cbz',
    String author = '',
    String tags = '',
  }) async {
    final d = await db;
    return d.insert('local_books', {
      'account_id': accountId,
      'title': title,
      'file_path': filePath,
      'pages': pages,
      'pages_read': 0,
      'last_read_ms': 0,
      'created_at_ms': DateTime.now().millisecondsSinceEpoch,
      'format': format,
      'author': author,
      'tags': tags,
      'cover_path': '',
    });
  }

  Future<void> updateLocalBookMetadata({
    required int bookId,
    required String title,
    String? author,
    String? tags,
    String? coverPath,
  }) async {
    final d = await db;
    await d.update(
      'local_books',
      {
        'title': title,
        if (author != null) 'author': author,
        if (tags != null) 'tags': tags,
        if (coverPath != null) 'cover_path': coverPath,
      },
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  Future<List<Map<String, dynamic>>> getLocalBooks(String accountId) async {
    final d = await db;
    return d.query(
      'local_books',
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'last_read_ms DESC, created_at_ms DESC',
    );
  }

  Future<void> updateLocalBookProgress(int bookId, int pagesRead) async {
    final d = await db;
    await d.update(
      'local_books',
      {
        'pages_read': pagesRead,
        'last_read_ms': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  Future<void> deleteLocalBook(int bookId) async {
    final d = await db;
    await d.delete('local_books', where: 'id = ?', whereArgs: [bookId]);
  }
}
