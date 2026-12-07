class S {
  final String lang;
  const S(this.lang);

  bool get fr => lang == 'fr';

  String get appTitle => 'KomaPress';
  String get subtitle => fr ? 'LECTEUR E-INK & MANGA' : 'E-INK & MANGA READER';
  String get serverUrl => fr ? 'Adresse du serveur KomaPress / Kavita' : 'KomaPress / Kavita Server URL';
  String get serverHint => 'https://komapress.example.com';
  String get credentialsTab => fr ? 'Identifiant' : 'Credentials';
  String get apiKeyTab => fr ? 'Clé API (OPDS)' : 'API Key (OPDS)';
  String get username => fr ? 'Nom d’utilisateur' : 'Username';
  String get password => fr ? 'Mot de passe' : 'Password';
  String get apiKeyLabel => fr ? 'Clé API Kavita (Auth Key)' : 'Kavita API Key (Auth Key)';
  String get apiKeyHint => fr ? 'Paramètres -> Auth Keys' : 'Settings -> Auth Keys';
  String get signIn => fr ? 'Se connecter' : 'Sign in';

  String get tabHome => fr ? 'Accueil' : 'Home';
  String get tabLibrary => fr ? 'Séries' : 'Library';
  String get tabOffline => fr ? 'Hors-ligne' : 'Offline';
  String get tabSettings => fr ? 'Réglages' : 'Settings';

  String get continueReading => fr ? 'CONTINUER LA LECTURE' : 'CONTINUE READING';
  String get resume => fr ? 'Reprendre' : 'Resume';
  String get volumesBtn => fr ? 'Tomes' : 'Volumes';
  String get onDeck => fr ? 'En cours de lecture' : 'On Deck';
  String get wantToRead => fr ? 'Liste À lire ★' : 'Want To Read ★';
  String get recentlyAdded => fr ? 'Ajouts récents' : 'Recently Added';
  String get seeAll => fr ? 'Tout voir' : 'See all';
  String get retry => fr ? 'Réessayer' : 'Retry';
  String get newBadge => fr ? 'NOUVEAU' : 'NEW';
  String get pagesLabel => fr ? 'pages' : 'pages';
  String get readLabel => fr ? 'lu' : 'read';

  String get today => fr ? "AUJOURD'HUI" : 'TODAY';
  String get time => fr ? 'TEMPS' : 'TIME';
  String get streak => fr ? 'SÉRIE' : 'STREAK';
  String get total => fr ? 'TOTAL' : 'TOTAL';

  String get searchHint => fr ? 'Rechercher un manga ou livre...' : 'Search manga or books...';
  String get seriesTab => fr ? 'Séries' : 'Series';
  String get collectionsTab => fr ? 'Collections' : 'Collections';
  String get readingListsTab => fr ? 'Listes de lecture' : 'Reading Lists';
  String get noSeries => fr ? 'Aucune série trouvée.' : 'No series found.';
  String get noCollections => fr ? 'Aucune collection trouvée.' : 'No collections found.';
  String get noReadingLists => fr ? 'Aucune liste de lecture trouvée.' : 'No reading lists found.';

  String get offlineEmptyTitle => fr ? 'Aucun tome hors-ligne' : 'No offline volumes';
  String get offlineEmptyDesc => fr
      ? 'Ouvre une série et appuie sur l’icône de téléchargement (ou Sélection multiple) pour lire sans connexion.'
      : 'Open a series and tap the download icon (or Multi-select) to read offline.';

  String get accountServer => fr ? 'COMPTE & SERVEUR' : 'ACCOUNT & SERVER';
  String get readingStats => fr ? 'STATISTIQUES DE LECTURE' : 'READING STATISTICS';
  String get languageLabel => fr ? 'Langue de l’application' : 'App Language';
  String get nightMode => fr ? 'Mode Nuit E-Ink' : 'E-Ink Night Mode';
  String get nightModeDesc => fr ? 'Encre claire sur papier ardoise' : 'Light ink on slate paper';
  String get invertPages => fr ? 'Inverser les pages manga la nuit' : 'Invert manga pages in night mode';
  String get paperWarmth => fr ? 'Teinte du papier (chaleur)' : 'Paper Tone (Warmth)';
  String get pureWhite => fr ? 'Blanc pur' : 'Pure white';
  String get defaultWarmth => fr ? 'Défaut (15%)' : 'Default (15%)';
  String get warmSepia => fr ? 'Sépia chaud' : 'Warm sepia';
  String get defaultViewMode => fr ? 'Mode de lecture par défaut' : 'Default Reading Mode';
  String get tapGestures => fr ? 'Gestes de tap (tourner les pages)' : 'Tap Gestures (Page Turn)';
  String get gestureManga => fr ? 'Gauche = Suivant' : 'Left = Next';
  String get gestureBook => fr ? 'Droite = Suivant' : 'Right = Next';
  String get gestureOneHand => fr ? '1 Main (Tout = Suivant)' : '1-Hand (Any = Next)';
  String get spreadMode => fr ? 'Mode Double Page (Tablette)' : '2-Page Spread (Tablet)';
  String get autoDownload => fr ? 'Téléchargement auto du tome suivant' : 'Auto-download next volume';
  String get autoDownloadDesc => fr ? 'Prépare le tome suivant à 80% de lecture' : 'Queues next volume at 80% progress';
  String get clearCache => fr ? 'Vider le cache pages' : 'Clear page cache';
  String get cacheCleared => fr ? 'Cache disque (500 Mo LRU) vidé.' : 'Disk cache (500 MB LRU) cleared.';
  String get logout => fr ? 'Se déconnecter' : 'Sign out';

  String get multiSelect => fr ? 'Sélection multiple' : 'Multi-select';
  String get cancel => fr ? 'Annuler' : 'Cancel';
  String get selectAll => fr ? 'Tout cocher' : 'Select all';
  String get unselectAll => fr ? 'Tout décocher' : 'Unselect all';
  String get download => fr ? 'Télécharger' : 'Download';

  String get localModeTitle => fr ? 'Continuer en mode Local (sans serveur)' : 'Continue in Local Mode (No Server)';
  String get savedAccounts => fr ? 'COMPTES ENREGISTRÉS' : 'SAVED ACCOUNTS';
  String get switchAccount => fr ? 'Changer de compte' : 'Switch account';
  String get addAccount => fr ? 'Ajouter un compte' : 'Add account';
  String get localBadge => fr ? 'LOCAL' : 'LOCAL';
  String get serverBadge => fr ? 'SERVEUR' : 'SERVER';
  String get importCbz => fr ? 'Importer CBZ / ZIP' : 'Import CBZ / ZIP';
  String get exportBackup => fr ? 'Exporter synchro locale (.json)' : 'Export local sync (.json)';
  String get importBackup => fr ? 'Importer synchro locale (.json)' : 'Import local sync (.json)';
  String get autoCrop => fr ? 'Recadrage auto des marges' : 'Auto-crop white margins';
  String get autoCropDesc => fr ? 'Zoom léger pour supprimer les bords blancs' : 'Subtle crop to trim white page borders';
  String get bookmarksTitle => fr ? 'Marque-pages' : 'Bookmarks';
  String get addBookmark => fr ? 'Ajouter un marque-page' : 'Add bookmark';
  String get pageUnavailable => fr ? 'Page indisponible' : 'Page unavailable';
  String get offlineLabel => fr ? 'hors-ligne' : 'offline';
  String get endOfSeries => fr ? 'Fin de la série atteinte.' : 'Reached end of series.';
  String get startOfSeries => fr ? 'Début de la série.' : 'Start of series.';
  String get bookLtrLabel => fr ? 'Livre LTR' : 'Book LTR';
  String get rotAutoLabel => fr ? 'Rot. Auto' : 'Auto Rot.';
  String get landscapeLabel => fr ? 'Paysage' : 'Landscape';
  String get noteSaved => fr ? 'Note enregistrée dans SQLite' : 'Note saved to SQLite';
  String get readBtn => fr ? 'Lire' : 'Read';
  String get resumeBtn => fr ? 'Reprendre' : 'Resume';
  String get volumesAndChapters => fr ? 'Tomes & Chapitres' : 'Volumes & Chapters';

  String get bookmarkAdded => fr ? 'Page ajoutée aux marque-pages' : 'Bookmark saved';
  String get endOfSeries => fr ? 'Fin de la série atteinte.' : 'End of series reached.';
  String get startOfSeries => fr ? 'Début de la série.' : 'Start of series.';
  String get pageUnavailable => fr ? 'Page indisponible' : 'Page unavailable';
}
