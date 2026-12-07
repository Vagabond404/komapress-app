class KavitaSession {
  final String serverUrl;
  final String username;
  final String token;
  final String apiKey;

  const KavitaSession({
    required this.serverUrl,
    required this.username,
    required this.token,
    required this.apiKey,
  });

  Map<String, dynamic> toJson() => {
        'serverUrl': serverUrl,
        'username': username,
        'token': token,
        'apiKey': apiKey,
      };

  factory KavitaSession.fromJson(Map<String, dynamic> json) => KavitaSession(
        serverUrl: json['serverUrl'] as String? ?? '',
        username: json['username'] as String? ?? '',
        token: json['token'] as String? ?? '',
        apiKey: json['apiKey'] as String? ?? '',
      );
}

class KavitaLibrary {
  final int id;
  final String name;
  final int type;

  const KavitaLibrary({
    required this.id,
    required this.name,
    required this.type,
  });

  factory KavitaLibrary.fromJson(Map<String, dynamic> json) => KavitaLibrary(
        id: json['id'] as int,
        name: json['name'] as String? ?? 'Bibliothèque',
        type: json['type'] as int? ?? 0,
      );
}

class KavitaSeries {
  final int id;
  final String name;
  final String localizedName;
  final int pages;
  final int pagesRead;
  final int libraryId;
  final int format;
  final String summary;

  const KavitaSeries({
    required this.id,
    required this.name,
    required this.localizedName,
    required this.pages,
    required this.pagesRead,
    required this.libraryId,
    required this.format,
    required this.summary,
  });

  String get displayTitle =>
      localizedName.trim().isNotEmpty ? localizedName : name;

  double get progress =>
      pages > 0 ? (pagesRead / pages).clamp(0.0, 1.0) : 0.0;

  factory KavitaSeries.fromJson(Map<String, dynamic> json) => KavitaSeries(
        id: (json['id'] ?? json['seriesId']) as int,
        name: json['name'] as String? ?? 'Sans titre',
        localizedName: json['localizedName'] as String? ?? '',
        pages: json['pages'] as int? ?? 0,
        pagesRead: json['pagesRead'] as int? ?? 0,
        libraryId: json['libraryId'] as int? ?? 0,
        format: json['format'] as int? ?? 0,
        summary: json['summary'] as String? ?? '',
      );
}

class KavitaChapter {
  final int id;
  final int volumeId;
  final String range;
  final String number;
  final String title;
  final int pages;
  final int pagesRead;
  final bool isSpecial;
  final String fileName;

  const KavitaChapter({
    required this.id,
    required this.volumeId,
    required this.range,
    required this.number,
    required this.title,
    required this.pages,
    required this.pagesRead,
    required this.isSpecial,
    required this.fileName,
  });

  String get displayLabel {
    if (title.isNotEmpty && title != '-100000') return title;
    if (range.isNotEmpty && range != '-100000') return 'Chapitre $range';
    if (fileName.isNotEmpty) return fileName;
    return 'Chapitre $number';
  }

  factory KavitaChapter.fromJson(Map<String, dynamic> json) {
    final files = json['files'] as List<dynamic>?;
    String fName = '';
    if (files != null && files.isNotEmpty) {
      final path = (files.first as Map<String, dynamic>)['filePath'] as String? ?? '';
      fName = path.split('/').last;
    }
    return KavitaChapter(
      id: json['id'] as int,
      volumeId: json['volumeId'] as int? ?? 0,
      range: json['range']?.toString() ?? '',
      number: json['number']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      pages: json['pages'] as int? ?? 0,
      pagesRead: json['pagesRead'] as int? ?? 0,
      isSpecial: json['isSpecial'] as bool? ?? false,
      fileName: fName,
    );
  }
}

class KavitaVolume {
  final int id;
  final String name;
  final int number;
  final int pages;
  final int pagesRead;
  final List<KavitaChapter> chapters;

  const KavitaVolume({
    required this.id,
    required this.name,
    required this.number,
    required this.pages,
    required this.pagesRead,
    required this.chapters,
  });

  double get progress =>
      pages > 0 ? (pagesRead / pages).clamp(0.0, 1.0) : 0.0;

  factory KavitaVolume.fromJson(Map<String, dynamic> json) {
    final rawChapters = json['chapters'] as List<dynamic>? ?? [];
    return KavitaVolume(
      id: json['id'] as int,
      name: json['name'] as String? ?? 'Volume ${json['number'] ?? ''}',
      number: (json['number'] as num?)?.toInt() ?? 0,
      pages: json['pages'] as int? ?? 0,
      pagesRead: json['pagesRead'] as int? ?? 0,
      chapters: rawChapters
          .map((e) => KavitaChapter.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SeriesDetailData {
  final List<KavitaVolume> volumes;
  final List<KavitaChapter> chapters;
  final List<KavitaChapter> specials;

  const SeriesDetailData({
    required this.volumes,
    required this.chapters,
    required this.specials,
  });

  List<KavitaChapter> get allReadableChapters {
    final list = <KavitaChapter>[];
    for (final v in volumes) {
      list.addAll(v.chapters);
    }
    list.addAll(chapters);
    list.addAll(specials);
    return list;
  }

  factory SeriesDetailData.fromJson(Map<String, dynamic> json) {
    return SeriesDetailData(
      volumes: (json['volumes'] as List<dynamic>? ?? [])
          .map((e) => KavitaVolume.fromJson(e as Map<String, dynamic>))
          .toList(),
      chapters: (json['chapters'] as List<dynamic>? ?? [])
          .map((e) => KavitaChapter.fromJson(e as Map<String, dynamic>))
          .toList(),
      specials: (json['specials'] as List<dynamic>? ?? [])
          .map((e) => KavitaChapter.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OfflineChapterMeta {
  final int chapterId;
  final int volumeId;
  final int seriesId;
  final int libraryId;
  final String seriesName;
  final String chapterTitle;
  final int pages;
  final int lastPage;
  final DateTime downloadedAt;

  const OfflineChapterMeta({
    required this.chapterId,
    required this.volumeId,
    required this.seriesId,
    required this.libraryId,
    required this.seriesName,
    required this.chapterTitle,
    required this.pages,
    required this.lastPage,
    required this.downloadedAt,
  });

  Map<String, dynamic> toJson() => {
        'chapterId': chapterId,
        'volumeId': volumeId,
        'seriesId': seriesId,
        'libraryId': libraryId,
        'seriesName': seriesName,
        'chapterTitle': chapterTitle,
        'pages': pages,
        'lastPage': lastPage,
        'downloadedAt': downloadedAt.toIso8601String(),
      };

  factory OfflineChapterMeta.fromJson(Map<String, dynamic> json) =>
      OfflineChapterMeta(
        chapterId: json['chapterId'] as int,
        volumeId: json['volumeId'] as int? ?? 0,
        seriesId: json['seriesId'] as int? ?? 0,
        libraryId: json['libraryId'] as int? ?? 0,
        seriesName: json['seriesName'] as String? ?? 'Série',
        chapterTitle: json['chapterTitle'] as String? ?? 'Chapitre',
        pages: json['pages'] as int? ?? 0,
        lastPage: json['lastPage'] as int? ?? 0,
        downloadedAt: DateTime.tryParse(json['downloadedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class KavitaCollection {
  final int id;
  final String title;
  final String summary;

  const KavitaCollection({
    required this.id,
    required this.title,
    required this.summary,
  });

  factory KavitaCollection.fromJson(Map<String, dynamic> j) => KavitaCollection(
        id: j['id'] as int,
        title: j['title'] as String? ?? 'Collection',
        summary: j['summary'] as String? ?? '',
      );
}

class KavitaReadingList {
  final int id;
  final String title;
  final String summary;

  const KavitaReadingList({
    required this.id,
    required this.title,
    required this.summary,
  });

  factory KavitaReadingList.fromJson(Map<String, dynamic> j) => KavitaReadingList(
        id: j['id'] as int,
        title: j['title'] as String? ?? 'Liste de lecture',
        summary: j['summary'] as String? ?? '',
      );
}
