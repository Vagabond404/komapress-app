import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReaderViewMode { rtl, ltr, webtoon }
enum TapGestureMode { manga, book, oneHand }
enum OrientationLockMode { auto, portrait, landscape }

class AppSettings extends ChangeNotifier {
  static const _kNight = 'kp_night_mode';
  static const _kWarmth = 'kp_paper_warmth';
  static const _kViewMode = 'kp_view_mode';
  static const _kSpread = 'kp_spread_mode';
  static const _kGesture = 'kp_gesture_mode';
  static const _kAutoNext = 'kp_auto_download_next';
  static const _kInvertNight = 'kp_invert_pages_night';
  static const _kBrightness = 'kp_reader_brightness';
  static const _kOrient = 'kp_orientation_lock';
  static const _kLocale = 'kp_locale';
  static const _kAutoCrop = 'kp_auto_crop_margins';
  static const _kContrast = 'kp_eink_contrast';
  static const _kVolumePaging = 'kp_volume_paging';
  static const _kKomaZoom = 'kp_koma_panel_zoom';
  static const _kZeroFlash = 'kp_zero_flash_eink';
  static const _kAutoSpread = 'kp_auto_spread_detect';
  static const _kEpubSize = 'kp_epub_font_size';
  static const _kEpubSerif = 'kp_epub_serif';
  static const _kEpubLineHeight = 'kp_epub_line_height';

  String locale = 'en';
  bool nightMode = false;
  double paperWarmth = 0.15;
  ReaderViewMode viewMode = ReaderViewMode.rtl;
  bool spreadMode = false;
  TapGestureMode gestureMode = TapGestureMode.manga;
  bool autoDownloadNext = true;
  bool invertPagesInNight = true;
  double readerBrightness = 1.0;
  OrientationLockMode orientationLock = OrientationLockMode.auto;
  bool autoCropMargins = false;

  // New KomaPress v1.1 settings
  double einkContrast = 1.0; // 0.8 .. 1.8
  bool volumeKeyPaging = true;
  bool komaPanelZoom = false;
  bool zeroFlashEink = false;
  bool autoSpreadDetect = true;
  double epubFontSize = 17.5;
  bool epubSerif = true;
  double epubLineHeight = 1.55;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    nightMode = p.getBool(_kNight) ?? false;
    paperWarmth = (p.getDouble(_kWarmth) ?? 0.15).clamp(0.0, 1.0);
    viewMode = ReaderViewMode.values[(p.getInt(_kViewMode) ?? 0).clamp(0, 2)];
    spreadMode = p.getBool(_kSpread) ?? false;
    gestureMode = TapGestureMode.values[(p.getInt(_kGesture) ?? 0).clamp(0, 2)];
    autoDownloadNext = p.getBool(_kAutoNext) ?? true;
    invertPagesInNight = p.getBool(_kInvertNight) ?? true;
    readerBrightness = (p.getDouble(_kBrightness) ?? 1.0).clamp(0.35, 1.0);
    orientationLock = OrientationLockMode.values[(p.getInt(_kOrient) ?? 0).clamp(0, 2)];
    locale = p.getString(_kLocale) ?? 'en';
    autoCropMargins = p.getBool(_kAutoCrop) ?? false;
    einkContrast = (p.getDouble(_kContrast) ?? 1.0).clamp(0.8, 1.8);
    volumeKeyPaging = p.getBool(_kVolumePaging) ?? true;
    komaPanelZoom = p.getBool(_kKomaZoom) ?? false;
    zeroFlashEink = p.getBool(_kZeroFlash) ?? false;
    autoSpreadDetect = p.getBool(_kAutoSpread) ?? true;
    epubFontSize = (p.getDouble(_kEpubSize) ?? 17.5).clamp(13.0, 28.0);
    epubSerif = p.getBool(_kEpubSerif) ?? true;
    epubLineHeight = (p.getDouble(_kEpubLineHeight) ?? 1.55).clamp(1.2, 2.0);
    notifyListeners();
  }

  Future<void> setLocale(String v) async {
    locale = (v == 'fr') ? 'fr' : 'en';
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLocale, locale);
  }

  Future<void> setNightMode(bool v) async {
    nightMode = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kNight, v);
  }

  Future<void> setPaperWarmth(double v) async {
    paperWarmth = v.clamp(0.0, 1.0);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kWarmth, paperWarmth);
  }

  Future<void> setViewMode(ReaderViewMode v) async {
    viewMode = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kViewMode, v.index);
  }

  Future<void> setSpreadMode(bool v) async {
    spreadMode = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSpread, v);
  }

  Future<void> setGestureMode(TapGestureMode v) async {
    gestureMode = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kGesture, v.index);
  }

  Future<void> setAutoDownloadNext(bool v) async {
    autoDownloadNext = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAutoNext, v);
  }

  Future<void> setInvertPagesInNight(bool v) async {
    invertPagesInNight = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kInvertNight, v);
  }

  Future<void> setReaderBrightness(double v) async {
    readerBrightness = v.clamp(0.35, 1.0);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kBrightness, readerBrightness);
  }

  Future<void> setOrientationLock(OrientationLockMode v) async {
    orientationLock = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kOrient, v.index);
  }

  Future<void> setAutoCropMargins(bool v) async {
    autoCropMargins = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAutoCrop, v);
  }

  Future<void> setEinkContrast(double v) async {
    einkContrast = v.clamp(0.8, 1.8);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kContrast, einkContrast);
  }

  Future<void> setVolumeKeyPaging(bool v) async {
    volumeKeyPaging = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kVolumePaging, v);
  }

  Future<void> setKomaPanelZoom(bool v) async {
    komaPanelZoom = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kKomaZoom, v);
  }

  Future<void> setZeroFlashEink(bool v) async {
    zeroFlashEink = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kZeroFlash, v);
  }

  Future<void> setAutoSpreadDetect(bool v) async {
    autoSpreadDetect = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAutoSpread, v);
  }

  Future<void> setEpubFontSize(double v) async {
    epubFontSize = v.clamp(13.0, 28.0);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kEpubSize, epubFontSize);
  }

  Future<void> setEpubSerif(bool v) async {
    epubSerif = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kEpubSerif, v);
  }

  Future<void> setEpubLineHeight(double v) async {
    epubLineHeight = v.clamp(1.2, 2.0);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kEpubLineHeight, epubLineHeight);
  }
}
