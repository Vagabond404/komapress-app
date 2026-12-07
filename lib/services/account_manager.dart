import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_profile.dart';

class AccountManager extends ChangeNotifier {
  static const _accountsKey = 'kp_accounts_v1';
  static const _activeIdKey = 'kp_active_account_id_v1';

  List<AccountProfile> _accounts = [];
  String? _activeId;

  List<AccountProfile> get accounts => List.unmodifiable(_accounts);
  AccountProfile? get activeAccount {
    if (_accounts.isEmpty) return null;
    if (_activeId != null) {
      for (final a in _accounts) {
        if (a.id == _activeId) return a;
      }
    }
    return _accounts.first;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_accountsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _accounts = list
            .map((e) => AccountProfile.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _accounts = [];
      }
    }
    _activeId = prefs.getString(_activeIdKey);
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _accountsKey,
      jsonEncode(_accounts.map((e) => e.toJson()).toList()),
    );
    if (_activeId != null) {
      await prefs.setString(_activeIdKey, _activeId!);
    } else {
      await prefs.remove(_activeIdKey);
    }
  }

  Future<AccountProfile> upsertAndActivate(AccountProfile profile) async {
    final idx = _accounts.indexWhere((a) => a.id == profile.id);
    if (idx >= 0) {
      _accounts[idx] = profile;
    } else {
      _accounts.add(profile);
    }
    _activeId = profile.id;
    await _save();
    notifyListeners();
    return profile;
  }

  Future<AccountProfile> createLocalAccount(String name) async {
    final clean = name.trim().isEmpty ? 'Local Reader' : name.trim();
    final id = 'local_${DateTime.now().millisecondsSinceEpoch}';
    final profile = AccountProfile(
      id: id,
      displayName: clean,
      type: AccountType.local,
      username: clean,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    return upsertAndActivate(profile);
  }

  Future<void> switchAccount(String id) async {
    if (_accounts.any((a) => a.id == id)) {
      _activeId = id;
      await _save();
      notifyListeners();
    }
  }

  Future<void> removeAccount(String id) async {
    _accounts.removeWhere((a) => a.id == id);
    if (_activeId == id) {
      _activeId = _accounts.isNotEmpty ? _accounts.first.id : null;
    }
    await _save();
    notifyListeners();
  }
}
