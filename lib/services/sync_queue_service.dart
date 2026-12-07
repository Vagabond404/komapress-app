import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PendingProgress {
  final int volumeId;
  final int chapterId;
  final int pageNum;
  final int seriesId;
  final int libraryId;

  const PendingProgress({
    required this.volumeId,
    required this.chapterId,
    required this.pageNum,
    required this.seriesId,
    required this.libraryId,
  });

  Map<String, dynamic> toJson() => {
        'volumeId': volumeId,
        'chapterId': chapterId,
        'pageNum': pageNum,
        'seriesId': seriesId,
        'libraryId': libraryId,
      };

  factory PendingProgress.fromJson(Map<String, dynamic> j) => PendingProgress(
        volumeId: j['volumeId'] as int? ?? 0,
        chapterId: j['chapterId'] as int,
        pageNum: j['pageNum'] as int? ?? 0,
        seriesId: j['seriesId'] as int? ?? 0,
        libraryId: j['libraryId'] as int? ?? 0,
      );
}

class SyncQueueService {
  static const _key = 'kp_pending_progress_v1';

  Future<void> enqueue(PendingProgress item) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getAll();
    list.removeWhere((x) => x.chapterId == item.chapterId);
    list.add(item);
    await prefs.setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  Future<List<PendingProgress>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => PendingProgress.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> remove(int chapterId) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getAll();
    list.removeWhere((x) => x.chapterId == chapterId);
    await prefs.setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }
}
