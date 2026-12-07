import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/app_settings.dart';
import 'services/backup_sync_service.dart';
import 'services/kavita_api.dart';
import 'services/local_db_service.dart';
import 'services/local_library_service.dart';
import 'services/offline_manager.dart';
import 'services/page_cache_service.dart';
import 'services/reading_stats_service.dart';
import 'theme/eink_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KomaPressApp());
}

class KomaPressApp extends StatefulWidget {
  const KomaPressApp({super.key});

  @override
  State<KomaPressApp> createState() => _KomaPressAppState();
}

class _KomaPressAppState extends State<KomaPressApp> {
  final _api = KavitaApi();
  final _offline = OfflineManager();
  final _settings = AppSettings();
  final _pageCache = PageCacheService();
  final _stats = ReadingStatsService();
  final _localDb = LocalDbService();
  late final LocalLibraryService _localLib = LocalLibraryService(_localDb);
  late final BackupSyncService _backupSync = BackupSyncService(
    db: _localDb,
    syncQueue: _api.syncQueue,
  );

  bool _checking = true;
  bool _loggedIn = false;
  int _sessionEpoch = 0;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettings);
    _init();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettings);
    super.dispose();
  }

  Future<void> _init() async {
    await _settings.load();
    final ok = await _api.loadSavedSession();
    if (ok && !_api.isLocalOnly) {
      _api.flushPendingProgress();
    }
    if (mounted) {
      setState(() {
        _loggedIn = ok;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette(night: _settings.nightMode, warmth: _settings.paperWarmth);
    return MaterialApp(
      title: 'KomaPress',
      debugShowCheckedModeBanner: false,
      theme: buildEinkTheme(night: _settings.nightMode, warmth: _settings.paperWarmth),
      home: _checking
          ? Scaffold(
              backgroundColor: p.paper,
              body: Center(
                child: CircularProgressIndicator(color: p.ink, strokeWidth: 2),
              ),
            )
          : _loggedIn
              ? HomeShell(
                  key: ValueKey('shell_$_sessionEpoch'),
                  api: _api,
                  offlineManager: _offline,
                  settings: _settings,
                  pageCache: _pageCache,
                  stats: _stats,
                  localDb: _localDb,
                  localLib: _localLib,
                  backupSync: _backupSync,
                  onAccountChanged: () => setState(() => _sessionEpoch++),
                  onLogout: () => setState(() => _loggedIn = false),
                )
              : LoginScreen(
                  api: _api,
                  settings: _settings,
                  onLoggedIn: () => setState(() {
                    _sessionEpoch++;
                    _loggedIn = true;
                  }),
                ),
    );
  }
}
