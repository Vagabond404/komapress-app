import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/app_settings.dart';
import '../services/backup_sync_service.dart';
import '../services/kavita_api.dart';
import '../services/local_db_service.dart';
import '../services/local_library_service.dart';
import '../services/offline_manager.dart';
import '../services/page_cache_service.dart';
import '../services/reading_stats_service.dart';
import '../theme/eink_theme.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'offline_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  final KavitaApi api;
  final OfflineManager offlineManager;
  final AppSettings settings;
  final PageCacheService pageCache;
  final ReadingStatsService stats;
  final LocalDbService localDb;
  final LocalLibraryService localLib;
  final BackupSyncService backupSync;
  final VoidCallback onAccountChanged;
  final VoidCallback onLogout;

  const HomeShell({
    super.key,
    required this.api,
    required this.offlineManager,
    required this.settings,
    required this.pageCache,
    required this.stats,
    required this.localDb,
    required this.localLib,
    required this.backupSync,
    required this.onAccountChanged,
    required this.onLogout,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final s = S(widget.settings.locale);
    final isTablet = MediaQuery.of(context).size.width >= 700;
    final titles = [s.appTitle, s.tabLibrary, s.tabOffline, s.tabSettings];

    final appBar = AppBar(
      title: Text(titles[_tab]),
      actions: [
        IconButton(
          tooltip: 'Mode Nuit E-Ink',
          icon: Icon(widget.settings.nightMode ? Icons.light_mode : Icons.dark_mode, color: p.ink),
          onPressed: () => widget.settings.setNightMode(!widget.settings.nightMode),
        ),
      ],
    );

    final body = IndexedStack(
      index: _tab,
      children: [
        HomeScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          onOpenLibrary: () => setState(() => _tab = 1),
        ),
        LibraryScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          localLib: widget.localLib,
        ),
        OfflineScreen(
          api: widget.api,
          offlineManager: widget.offlineManager,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
        ),
        SettingsScreen(
          api: widget.api,
          settings: widget.settings,
          pageCache: widget.pageCache,
          stats: widget.stats,
          backupSync: widget.backupSync,
          onAccountChanged: widget.onAccountChanged,
          onLogout: widget.onLogout,
        ),
      ],
    );

    if (isTablet) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: p.paperDim,
                border: Border(right: BorderSide(color: p.ink, width: 1)),
              ),
              child: NavigationRail(
                backgroundColor: p.paperDim,
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                labelType: NavigationRailLabelType.all,
                indicatorColor: p.paperBright,
                selectedIconTheme: IconThemeData(color: p.ink),
                unselectedIconTheme: IconThemeData(color: p.inkMuted),
                selectedLabelTextStyle: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 11),
                unselectedLabelTextStyle: TextStyle(color: p.inkMuted, fontSize: 11),
                destinations: [
                  NavigationRailDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: Text(s.tabHome)),
                  NavigationRailDestination(icon: const Icon(Icons.collections_bookmark_outlined), selectedIcon: const Icon(Icons.collections_bookmark), label: Text(s.tabLibrary)),
                  NavigationRailDestination(icon: const Icon(Icons.offline_pin_outlined), selectedIcon: const Icon(Icons.offline_pin), label: Text(s.tabOffline)),
                  NavigationRailDestination(icon: const Icon(Icons.tune_outlined), selectedIcon: const Icon(Icons.tune), label: Text(s.tabSettings)),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: body,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.ink, width: 1.5)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: p.ink), label: s.tabHome),
            NavigationDestination(icon: const Icon(Icons.collections_bookmark_outlined), selectedIcon: Icon(Icons.collections_bookmark, color: p.ink), label: s.tabLibrary),
            NavigationDestination(icon: const Icon(Icons.offline_pin_outlined), selectedIcon: Icon(Icons.offline_pin, color: p.ink), label: s.tabOffline),
            NavigationDestination(icon: const Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune, color: p.ink), label: s.tabSettings),
          ],
        ),
      ),
    );
  }
}
