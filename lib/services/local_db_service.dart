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

class LocalDbService {
  static Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, 'komapress.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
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
      },
    );
    return _db!;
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

  Future<int> insertLocalBook({
    required String accountId,
    required String title,
    required String filePath,
    required int pages,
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
    });
  }

  Future<List<Map<String, dynamic>>> getLocalBooks(String accountId) async {
    final d = await db;
    return d.query(
      'local_books',
      where: 'account_id = ?',
      whereArgs: [account_id_fix(accountId)],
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

  String account_id_fix(String accountId) => accountId;
}
