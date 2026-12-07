import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ReadingStatsSnapshot {
  final int pagesToday;
  final int minutesToday;
  final int totalPages;
  final int streakDays;
  final Map<String, int> last7DaysPages;

  const ReadingStatsSnapshot({
    required this.pagesToday,
    required this.minutesToday,
    required this.totalPages,
    required this.streakDays,
    required this.last7DaysPages,
  });
}

class ReadingStatsService {
  static const _pagesByDayKey = 'kp_stats_pages_day_v1';
  static const _minsByDayKey = 'kp_stats_mins_day_v1';

  String _dayKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> recordPageRead() async {
    final p = await SharedPreferences.getInstance();
    final map = _decodeMap(p.getString(_pagesByDayKey));
    final k = _dayKey(DateTime.now());
    map[k] = (map[k] ?? 0) + 1;
    await p.setString(_pagesByDayKey, jsonEncode(map));
  }

  Future<void> recordReadingSeconds(int seconds) async {
    if (seconds < 10) return;
    final p = await SharedPreferences.getInstance();
    final map = _decodeMap(p.getString(_minsByDayKey));
    final k = _dayKey(DateTime.now());
    map[k] = (map[k] ?? 0) + (seconds / 60).round().clamp(1, 180);
    await p.setString(_minsByDayKey, jsonEncode(map));
  }

  Map<String, int> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<ReadingStatsSnapshot> getSnapshot() async {
    final p = await SharedPreferences.getInstance();
    final pagesMap = _decodeMap(p.getString(_pagesByDayKey));
    final minsMap = _decodeMap(p.getString(_minsByDayKey));

    final now = DateTime.now();
    final todayKey = _dayKey(now);
    final total = pagesMap.values.fold<int>(0, (a, b) => a + b);

    int streak = 0;
    for (var i = 0; i < 365; i++) {
      final d = _dayKey(now.subtract(Duration(days: i)));
      if ((pagesMap[d] ?? 0) > 0) {
        streak++;
      } else if (i > 0) {
        break;
      }
    }

    final last7 = <String, int>{};
    for (var i = 6; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final k = _dayKey(dt);
      last7['${dt.day}/${dt.month}'] = pagesMap[k] ?? 0;
    }

    return ReadingStatsSnapshot(
      pagesToday: pagesMap[todayKey] ?? 0,
      minutesToday: minsMap[todayKey] ?? 0,
      totalPages: total,
      streakDays: streak,
      last7DaysPages: last7,
    );
  }
}
