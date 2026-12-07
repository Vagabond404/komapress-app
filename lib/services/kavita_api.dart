import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_profile.dart';
import '../models/kavita_models.dart';
import 'account_manager.dart';
import 'sync_queue_service.dart';

class KavitaApi {
  static const _sessionKey = 'kavita_paper_session_v1';
  static const _credPassKey = 'kavita_paper_saved_pass_v1';
  static const _prefsRtlKey = 'kavita_paper_rtl';
  static const _prefsFilterKey = 'kavita_paper_filter';
  static const _prefsSpreadKey = 'kavita_paper_spread';

  final SyncQueueService syncQueue = SyncQueueService();
  final AccountManager accounts = AccountManager();
  KavitaSession? session;

  bool get isLocalOnly => accounts.activeAccount?.isLocal ?? false;
  String get activeAccountId => accounts.activeAccount?.id ?? 'default';

  String get _base => (session?.serverUrl ?? '').replaceAll(RegExp(r'/+$'), '');

  Map<String, String> get authHeaders => {
        'Authorization': 'Bearer ${session?.token ?? ''}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Future<bool> loadSavedSession() async {
    await accounts.load();
    final active = accounts.activeAccount;
    if (active != null) {
      if (active.isLocal) {
        session = KavitaSession(
          serverUrl: 'local://device',
          username: active.displayName,
          token: 'local',
          apiKey: '',
        );
        return true;
      }
      session = KavitaSession(
        serverUrl: active.serverUrl,
        username: active.username,
        token: active.token,
        apiKey: active.apiKey,
      );
      return active.token.isNotEmpty && active.serverUrl.isNotEmpty;
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return false;
    try {
      session = KavitaSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (session!.token.isNotEmpty && session!.serverUrl.isNotEmpty) {
        await accounts.upsertAndActivate(AccountProfile(
          id: 'srv_${session!.serverUrl.hashCode}_${session!.username}',
          displayName: session!.username,
          type: AccountType.server,
          serverUrl: session!.serverUrl,
          username: session!.username,
          token: session!.token,
          apiKey: session!.apiKey,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ));
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> activateLocalProfile(String name) async {
    final p = await accounts.createLocalAccount(name);
    session = KavitaSession(
      serverUrl: 'local://device',
      username: p.displayName,
      token: 'local',
      apiKey: '',
    );
  }

  Future<void> switchAccount(String id) async {
    await accounts.switchAccount(id);
    await loadSavedSession();
  }

  Future<void> saveSession(KavitaSession s) async {
    session = s;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(s.toJson()));
    await accounts.upsertAndActivate(AccountProfile(
      id: 'srv_${s.serverUrl.hashCode}_${s.username}',
      displayName: s.username,
      type: AccountType.server,
      serverUrl: s.serverUrl,
      username: s.username,
      token: s.token,
      apiKey: s.apiKey,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> logout() async {
    session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  Future<bool> getDefaultRtl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsRtlKey) ?? true;
  }

  Future<void> setDefaultRtl(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsRtlKey, v);
  }

  Future<int> getDefaultFilter() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefsFilterKey) ?? 1; // 1 = Papier Chaud by default
  }

  Future<void> setDefaultFilter(int v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsFilterKey, v);
  }

  Future<bool> getDefaultSpread() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsSpreadKey) ?? false;
  }

  Future<void> setDefaultSpread(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsSpreadKey, v);
  }

  String _cleanUrl(String url) {
    var u = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'https://$u';
    }
    return u;
  }

  Future<KavitaSession> loginWithPassword({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final base = _cleanUrl(serverUrl);
    final res = await http
        .post(
          Uri.parse('$base/api/account/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'username': username.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw Exception('Connexion refusée (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final s = KavitaSession(
      serverUrl: base,
      username: data['username'] as String? ?? username,
      token: data['token'] as String? ?? '',
      apiKey: data['apiKey'] as String? ?? '',
    );
    await saveSession(s);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_credPassKey, password);
    return s;
  }

  Future<bool> trySilentReauth() async {
    final s = session;
    if (s == null) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPass = prefs.getString(_credPassKey);
      if (savedPass != null && savedPass.isNotEmpty) {
        await loginWithPassword(serverUrl: s.serverUrl, username: s.username, password: savedPass);
        return true;
      }
      if (s.apiKey.isNotEmpty) {
        await loginWithApiKey(serverUrl: s.serverUrl, apiKey: s.apiKey);
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<KavitaSession> loginWithApiKey({
    required String serverUrl,
    required String apiKey,
  }) async {
    final base = _cleanUrl(serverUrl);
    final uri = Uri.parse(
      '$base/api/plugin/authenticate?apiKey=${Uri.encodeComponent(apiKey.trim())}&pluginName=KomaPress',
    );
    final res = await http.post(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('Clé API invalide (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final s = KavitaSession(
      serverUrl: base,
      username: data['username'] as String? ?? 'Lecteur',
      token: data['token'] as String? ?? '',
      apiKey: apiKey.trim(),
    );
    await saveSession(s);
    return s;
  }

  String seriesCoverUrl(int seriesId) =>
      '$_base/api/image/series-cover?seriesId=$seriesId&apiKey=${session?.apiKey ?? ''}';

  String volumeCoverUrl(int volumeId) =>
      '$_base/api/image/volume-cover?volumeId=$volumeId&apiKey=${session?.apiKey ?? ''}';

  String chapterCoverUrl(int chapterId) =>
      '$_base/api/image/chapter-cover?chapterId=$chapterId&apiKey=${session?.apiKey ?? ''}';

  String readerPageUrl(int chapterId, int page, {bool extractPdf = true}) {
    final key = (session?.apiKey.isNotEmpty == true) ? session!.apiKey : 'bearer';
    return '$_base/api/reader/image?chapterId=$chapterId&page=$page&apiKey=${Uri.encodeComponent(key)}${extractPdf ? '&extractPdf=true' : ''}';
  }

  Future<List<KavitaLibrary>> getLibraries() async {
    if (isLocalOnly || _base.isEmpty) return [];
    final res = await http
        .get(Uri.parse('$_base/api/library/libraries'), headers: authHeaders)
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('Erreur bibliothèques (${res.statusCode})');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => KavitaLibrary.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<KavitaSeries>> getOnDeck({int pageSize = 20}) async {
    if (isLocalOnly || _base.isEmpty) return [];
    final res = await http
        .post(
          Uri.parse('$_base/api/series/on-deck?pageNumber=1&pageSize=$pageSize'),
          headers: authHeaders,
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('Erreur On Deck (${res.statusCode})');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<KavitaSeries>> getRecentlyAdded({int pageSize = 20}) async {
    if (isLocalOnly || _base.isEmpty) return [];
    final res = await http
        .post(
          Uri.parse('$_base/api/series/recently-added-v2?pageNumber=1&pageSize=$pageSize'),
          headers: authHeaders,
          body: jsonEncode({}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('Erreur Ajouts récents (${res.statusCode})');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<KavitaSeries>> getAllSeries({int pageNumber = 1, int pageSize = 60, int? libraryId}) async {
    if (isLocalOnly || _base.isEmpty) return [];
    final statements = <Map<String, dynamic>>[];
    if (libraryId != null) {
      statements.add({
        'comparison': 0,
        'field': 19,
        'value': '$libraryId',
      });
    }
    final res = await http
        .post(
          Uri.parse('$_base/api/series/all-v2?pageNumber=$pageNumber&pageSize=$pageSize'),
          headers: authHeaders,
          body: jsonEncode(statements.isEmpty ? {} : {'statements': statements, 'combination': 1}),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('Erreur séries (${res.statusCode})');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<KavitaSeries>> getWantToRead() async {
    if (isLocalOnly || _base.isEmpty) return [];
    final res = await http
        .post(
          Uri.parse('$_base/api/want-to-read/v2?pageNumber=1&pageSize=40'),
          headers: authHeaders,
          body: jsonEncode({}),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return [];
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> setWantToRead(int seriesId, bool add) async {
    final ep = add ? 'add-series' : 'remove-series';
    await http
        .post(
          Uri.parse('$_base/api/want-to-read/$ep'),
          headers: authHeaders,
          body: jsonEncode({'seriesIds': [seriesId]}),
        )
        .timeout(const Duration(seconds: 10));
  }

  Future<List<KavitaSeries>> searchSeries(String query) async {
    if (isLocalOnly || _base.isEmpty) return [];
    final res = await http
        .get(
          Uri.parse('$_base/api/search/search?queryString=${Uri.encodeComponent(query)}'),
          headers: authHeaders,
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['series'] as List<dynamic>? ?? [];
    return raw.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<KavitaSeries> getSeries(int seriesId) async {
    final res = await http
        .get(Uri.parse('$_base/api/series/$seriesId'), headers: authHeaders)
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('Série introuvable');
    return KavitaSeries.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<SeriesDetailData> getSeriesDetail(int seriesId) async {
    final res = await http
        .get(Uri.parse('$_base/api/series/series-detail?seriesId=$seriesId'), headers: authHeaders)
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('Erreur détails série (${res.statusCode})');
    return SeriesDetailData.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<KavitaChapter?> getContinuePoint(int seriesId) async {
    final res = await http
        .get(Uri.parse('$_base/api/reader/continue-point?seriesId=$seriesId'), headers: authHeaders)
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200 || res.body.isEmpty) return null;
    return KavitaChapter.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<int> getChapterProgress(int chapterId) async {
    final res = await http
        .get(Uri.parse('$_base/api/reader/get-progress?chapterId=$chapterId'), headers: authHeaders)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return 0;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['pageNum'] as int? ?? 0;
  }

  Future<void> saveProgress({
    required int volumeId,
    required int chapterId,
    required int pageNum,
    required int seriesId,
    required int libraryId,
  }) async {
    if (isLocalOnly || _base.isEmpty || seriesId < 0) return;
    try {
      final res = await http
          .post(
            Uri.parse('$_base/api/reader/progress'),
            headers: authHeaders,
            body: jsonEncode({
              'volumeId': volumeId,
              'chapterId': chapterId,
              'pageNum': pageNum,
              'seriesId': seriesId,
              'libraryId': libraryId,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        await syncQueue.remove(chapterId);
        return;
      }
      if (res.statusCode == 401 && await trySilentReauth()) {
        await saveProgress(
          volumeId: volumeId,
          chapterId: chapterId,
          pageNum: pageNum,
          seriesId: seriesId,
          libraryId: libraryId,
        );
        return;
      }
    } catch (_) {}
    await syncQueue.enqueue(PendingProgress(
      volumeId: volumeId,
      chapterId: chapterId,
      pageNum: pageNum,
      seriesId: seriesId,
      libraryId: libraryId,
    ));
  }

  Future<int> flushPendingProgress() async {
    if (isLocalOnly || _base.isEmpty) return 0;
    final items = await syncQueue.getAll();
    int synced = 0;
    for (final item in items) {
      try {
        final res = await http
            .post(
              Uri.parse('$_base/api/reader/progress'),
              headers: authHeaders,
              body: jsonEncode(item.toJson()),
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          await syncQueue.remove(item.chapterId);
          synced++;
        }
      } catch (_) {}
    }
    return synced;
  }

  Future<List<KavitaCollection>> getCollections() async {
    if (isLocalOnly || _base.isEmpty) return [];
    try {
      final res = await http
          .get(Uri.parse('$_base/api/collection?ownedOnly=false'), headers: authHeaders)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => KavitaCollection.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<KavitaSeries>> getCollectionSeries(int collectionId) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_base/api/series/all-v2?pageNumber=1&pageSize=60'),
            headers: authHeaders,
            body: jsonEncode({
              'statements': [
                {'comparison': 0, 'field': 18, 'value': '$collectionId'}
              ],
              'combination': 1,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => KavitaSeries.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<KavitaReadingList>> getReadingLists() async {
    if (isLocalOnly || _base.isEmpty) return [];
    try {
      final res = await http
          .post(
            Uri.parse('$_base/api/readinglist/lists?includePromoted=true&pageNumber=1&pageSize=30'),
            headers: authHeaders,
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => KavitaReadingList.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> bookmarkPage({
    required int volumeId,
    required int chapterId,
    required int pageNum,
    required int seriesId,
  }) async {
    if (isLocalOnly || _base.isEmpty || seriesId < 0) return;
    await http
        .post(
          Uri.parse('$_base/api/reader/bookmark'),
          headers: authHeaders,
          body: jsonEncode({
            'volumeId': volumeId,
            'chapterId': chapterId,
            'page': pageNum,
            'seriesId': seriesId,
          }),
        )
        .timeout(const Duration(seconds: 8));
  }
}
