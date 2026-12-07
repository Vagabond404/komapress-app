import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/app_settings.dart';
import '../services/kavita_api.dart';
import '../theme/eink_theme.dart';

class LoginScreen extends StatefulWidget {
  final KavitaApi api;
  final AppSettings settings;
  final VoidCallback onLoggedIn;

  const LoginScreen({
    super.key,
    required this.api,
    required this.settings,
    required this.onLoggedIn,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _serverCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _apiKeyCtrl = TextEditingController();

  bool _useApiKey = false;
  bool _loading = false;
  String? _error;

  Future<void> _enterLocalMode() async {
    setState(() => _loading = true);
    await widget.api.activateLocalProfile(_userCtrl.text.trim().isEmpty ? 'Local Reader' : _userCtrl.text.trim());
    if (mounted) {
      setState(() => _loading = false);
      widget.onLoggedIn();
    }
  }

  Future<void> _submit() async {
    if (_serverCtrl.text.trim().isEmpty) {
      setState(() => _error = widget.settings.locale == 'fr'
          ? 'Veuillez saisir l’adresse de votre serveur Kavita.'
          : 'Please enter your Kavita server URL.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_useApiKey) {
        await widget.api.loginWithApiKey(
          serverUrl: _serverCtrl.text,
          apiKey: _apiKeyCtrl.text,
        );
      } else {
        await widget.api.loginWithPassword(
          serverUrl: _serverCtrl.text,
          username: _userCtrl.text,
          password: _passCtrl.text,
        );
      }
      widget.onLoggedIn();
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final s = S(widget.settings.locale);

    return Scaffold(
      backgroundColor: p.paper,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: p.paperBright,
                  border: Border.all(color: p.ink, width: 1.5),
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [
                    BoxShadow(color: p.paperDeep, offset: const Offset(4, 4), blurRadius: 0),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.ink,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Icon(Icons.menu_book_rounded, color: p.paperBright, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.appTitle,
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                s.subtitle,
                                style: TextStyle(
                                  color: p.inkMuted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Quick EN / FR toggle
                        OutlinedButton(
                          onPressed: () {
                            widget.settings.setLocale(widget.settings.locale == 'en' ? 'fr' : 'en');
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                          ),
                          child: Text(widget.settings.locale.toUpperCase()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _serverCtrl,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: s.serverUrl,
                        hintText: s.serverHint,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _useApiKey = false),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: !_useApiKey ? p.ink : p.paperBright,
                              foregroundColor: !_useApiKey ? p.paperBright : p.ink,
                            ),
                            child: Text(s.credentialsTab),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _useApiKey = true),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _useApiKey ? p.ink : p.paperBright,
                              foregroundColor: _useApiKey ? p.paperBright : p.ink,
                            ),
                            child: Text(s.apiKeyTab),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!_useApiKey) ...[
                      TextField(
                        controller: _userCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(labelText: s.username),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(labelText: s.password),
                      ),
                    ] else
                      TextField(
                        controller: _apiKeyCtrl,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: s.apiKeyLabel,
                          hintText: s.apiKeyHint,
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.paperDim,
                          border: Border.all(color: p.stampRed, width: 1),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(color: p.stampRed, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: p.paperBright),
                            )
                          : Text(s.signIn),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _enterLocalMode,
                      icon: const Icon(Icons.folder_open_outlined, size: 18),
                      label: Text(s.localModeTitle),
                    ),
                    if (widget.api.accounts.accounts.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        s.savedAccounts,
                        style: TextStyle(color: p.inkMuted, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: widget.api.accounts.accounts.map((acc) {
                          return ActionChip(
                            backgroundColor: p.paperBright,
                            side: BorderSide(color: p.ink),
                            label: Text(
                              '${acc.displayName} (${acc.isLocal ? s.localBadge : s.serverBadge})',
                              style: TextStyle(color: p.ink, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            onPressed: _loading
                                ? null
                                : () async {
                                    await widget.api.switchAccount(acc.id);
                                    widget.onLoggedIn();
                                  },
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
