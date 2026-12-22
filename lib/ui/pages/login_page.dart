import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../data/api/monev_api.dart';
import '../../data/local/credentials_store.dart';
import '../../providers.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _remember = true;
  bool _hasSavedCredentials = false;
  bool _obscure = true;
  bool _busy = false;
  String? _errorMessage;
  WebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final saved = await CredentialsStore.instance.read();
    if (saved == null || !mounted) return;
    setState(() {
      _usernameController.text = saved.$1;
      _passwordController.text = saved.$2;
      _hasSavedCredentials = true;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Isi nomor handphone atau email dan password dulu.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    final ok = await ref
        .read(sessionProvider.notifier)
        .loginWithCredentials(username, password);

    if (!mounted) return;
    if (ok) {
      // Kredensial hanya disimpan setelah server SIAPkerja mengonfirmasi login
      // berhasil, supaya salah ketik tidak menimpa kredensial yang valid.
      if (_remember) {
        await CredentialsStore.instance.save(username, password);
      } else {
        await CredentialsStore.instance.clear();
      }
      return;
    }

    setState(() {
      _busy = false;
      _errorMessage =
          'Gagal masuk lewat jalur cepat. Periksa nomor/email dan password, atau masuk lewat browser resmi di bawah.';
    });
  }

  Future<void> _startBrowser() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      final services = await ref.read(appServicesProvider.future);
      final url = await services.auth.startLogin();
      final controller = WebViewController();
      controller
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              if (isMonevCallbackUrl(request.url)) {
                _handleCallback(request.url);
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
            onPageFinished: (loadedUrl) =>
                _autofillIfLoginPage(controller, loadedUrl),
          ),
        );
      await controller.loadRequest(Uri.parse(url));
      if (!mounted) return;
      setState(() {
        _webController = controller;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage =
            'Tidak bisa membuka halaman masuk SIAPkerja. Periksa koneksi internet lalu coba lagi.';
      });
    }
  }

  Future<void> _autofillIfLoginPage(
    WebViewController controller,
    String url,
  ) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.host.endsWith('kemnaker.go.id')) return;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) return;

    final script = '''
      (function() {
        var u = ${jsonEncode(username)};
        var p = ${jsonEncode(password)};
        function setValue(el, value) {
          if (!el) return false;
          if (el.value === value) return true;
          var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
          setter.call(el, value);
          el.dispatchEvent(new Event('input', { bubbles: true }));
          el.dispatchEvent(new Event('change', { bubbles: true }));
          return true;
        }
        function fill() {
          var okUser = false, okPass = false;
          var userSelectors = ['input[name=email]', 'input[type=email]', 'input[name=username]', 'input[id=email]', 'input[type=text]'];
          for (var i = 0; i < userSelectors.length; i++) {
            if (setValue(document.querySelector(userSelectors[i]), u)) { okUser = true; break; }
          }
          var passSelectors = ['input[name=password]', 'input[type=password]'];
          for (var j = 0; j < passSelectors.length; j++) {
            if (setValue(document.querySelector(passSelectors[j]), p)) { okPass = true; break; }
          }
          return okUser && okPass;
        }
        if (fill()) return;
        var tries = 0;
        var timer = setInterval(function() {
          tries++;
          if (fill() || tries >= 12) clearInterval(timer);
        }, 500);
      })();
    ''';
    try {
      await controller.runJavaScript(script);
    } catch (_) {}
  }

  Future<void> _handleCallback(String url) async {
    setState(() {
      _webController = null;
      _busy = true;
      _errorMessage = null;
    });
    final uri = Uri.parse(url);
    final code = uri.queryParameters['code'];
    final state = uri.queryParameters['state'];
    if (code == null || state == null) {
      setState(() {
        _busy = false;
        _errorMessage = 'Parameter login dari SIAPkerja tidak lengkap.';
      });
      return;
    }
    try {
      final ok =
          await ref.read(sessionProvider.notifier).completeLogin(code, state);
      if (!mounted) return;
      if (ok) {
        final u = _usernameController.text.trim();
        final p = _passwordController.text;
        if (_remember && u.isNotEmpty && p.isNotEmpty) {
          await CredentialsStore.instance.save(u, p);
        }
        return;
      }
      setState(() {
        _busy = false;
        _errorMessage = 'Token masuk tidak diterima. Silakan coba lagi.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage = 'Gagal menyelesaikan proses masuk.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final web = _webController;
    if (web != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Masuk SIAPkerja ID'),
          leading: IconButton(
            onPressed: () => setState(() => _webController = null),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Batal',
          ),
        ),
        body: WebViewWidget(controller: web),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: AppBrandMark(size: 52),
                ),
                const SizedBox(height: 16),
                Text('MonevKu', style: text.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  'Pantau logbook harian, kehadiran lintas periode, jatah izin, dan estimasi uang saku MagangHub.',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 22),
                SoftCard(
                  padding: const EdgeInsets.all(18),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Masuk Akun SIAPkerja', style: text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          hasSavedHint,
                          style: text.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _usernameController,
                          enabled: !_busy,
                          autocorrect: false,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          onSubmitted: (_) => _passwordFocus.requestFocus(),
                          decoration: const InputDecoration(
                            labelText: 'Nomor handphone atau email',
                            prefixIcon:
                                Icon(Icons.person_outline_rounded, size: 20),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordController,
                          focusNode: _passwordFocus,
                          enabled: !_busy,
                          obscureText: _obscure,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon:
                                const Icon(Icons.lock_outline_rounded, size: 20),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              tooltip: _obscure
                                  ? 'Tampilkan password'
                                  : 'Sembunyikan password',
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SwitchListTile(
                          value: _remember,
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _remember = value),
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Simpan kredensial di perangkat',
                            style: text.bodyMedium,
                          ),
                          subtitle: Text(
                            'Terenkripsi di Android Keystore untuk pemulihan sesi otomatis; hanya dikirim ke server resmi SIAPkerja Kemnaker.',
                            style: text.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  SoftCard(
                    color: s.dangerTint,
                    borderColor: s.dangerBorder,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: s.danger,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: text.bodySmall?.copyWith(color: s.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _submit,
                    icon: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.login_rounded, size: 18),
                    label: Text(
                      _busy ? 'Memverifikasi akun...' : 'Masuk dengan SIAPkerja ID',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _startBrowser,
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('Masuk lewat browser resmi'),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'MonevKu adalah aplikasi tidak resmi buatan peserta magang dan tidak berafiliasi dengan Kemnaker atau MagangHub. Aplikasi ini hanya membaca data akun sendiri.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get hasSavedHint => _hasSavedCredentials
      ? 'Kredensial tersimpan di Android Keystore telah diisi otomatis.'
      : 'Gunakan nomor HP atau email akun SIAPkerja yang terdaftar di MagangHub.';
}
