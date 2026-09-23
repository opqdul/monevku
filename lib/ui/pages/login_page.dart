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

enum _LoginPhase { form, loading, browser, error }

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _remember = true;
  bool _hasSavedCredentials = false;
  bool _obscure = true;

  _LoginPhase _phase = _LoginPhase.form;
  String? _errorMessage;
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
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

  Future<void> _start() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _phase = _LoginPhase.error;
        _errorMessage = 'Isi nomor handphone atau email dan password dulu.';
      });
      return;
    }

    if (_remember) {
      await CredentialsStore.instance.save(username, password);
    } else {
      await CredentialsStore.instance.clear();
    }

    setState(() => _phase = _LoginPhase.loading);
    final ok = await ref
        .read(sessionProvider.notifier)
        .loginWithCredentials(username, password);

    if (!ok && mounted) {
      setState(() {
        _phase = _LoginPhase.error;
        _errorMessage = 'Login gagal. Periksa nomor handphone dan password, '
            'lalu coba lagi atau masuk lewat browser.';
      });
    }
  }

  /// Jalur cadangan: buka halaman otorisasi SIAPkerja di WebView.
  Future<void> _startBrowser() async {
    setState(() => _phase = _LoginPhase.loading);
    try {
      final services = await ref.read(appServicesProvider.future);
      final url = await services.auth.startLogin();
      final controller = WebViewController();
      controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      controller.setBackgroundColor(Colors.transparent);
      controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (isMonevCallbackUrl(request.url)) {
              _handleCallback(request.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (url) => _autofillIfLoginPage(controller, url),
        ),
      );
      await controller.loadRequest(Uri.parse(url));
      setState(() {
        _controller = controller;
        _phase = _LoginPhase.browser;
      });
    } catch (error) {
      setState(() {
        _phase = _LoginPhase.error;
        _errorMessage =
            'Tidak bisa membuka halaman masuk. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  /// Mengisi formulir login resmi secara otomatis memakai kredensial tersimpan.
  /// Aplikasi tidak mengirim kredensial ke API mana pun, pengiriman tetap
  /// dilakukan oleh halaman resmi Kemnaker.
  Future<void> _autofillIfLoginPage(WebViewController controller, String url) async {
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
    } catch (_) {
      // halaman belum siap, pengguna bisa mengisi manual
    }
  }

  Future<void> _handleCallback(String url) async {
    setState(() => _phase = _LoginPhase.loading);
    final uri = Uri.parse(url);
    final code = uri.queryParameters['code'];
    final state = uri.queryParameters['state'];
    if (code == null || state == null) {
      setState(() {
        _phase = _LoginPhase.error;
        _errorMessage = 'Parameter login tidak lengkap.';
      });
      return;
    }
    try {
      final ok =
          await ref.read(sessionProvider.notifier).completeLogin(code, state);
      if (!ok && mounted) {
        setState(() {
          _phase = _LoginPhase.error;
          _errorMessage = 'Token masuk tidak diterima.';
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _phase = _LoginPhase.error;
        _errorMessage = 'Gagal menyelesaikan proses masuk.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _LoginPhase.browser:
        return _WebViewPane(
          controller: _controller!,
          onCancel: () => setState(() => _phase = _LoginPhase.form),
        );
      case _LoginPhase.loading:
        return const _CenteredProgress();
      case _LoginPhase.error:
        return _ErrorPane(
          message: _errorMessage ?? 'Terjadi kesalahan.',
          onRetry: () => setState(() => _phase = _LoginPhase.form),
          onUseBrowser: _startBrowser,
        );
      case _LoginPhase.form:
        return _FormPane(
          usernameController: _usernameController,
          passwordController: _passwordController,
          remember: _remember,
          obscure: _obscure,
          hasSavedCredentials: _hasSavedCredentials,
          onRememberChanged: (value) => setState(() => _remember = value),
          onToggleObscure: () => setState(() => _obscure = !_obscure),
          onStart: _start,
        );
    }
  }
}

class _FormPane extends StatelessWidget {
  const _FormPane({
    required this.usernameController,
    required this.passwordController,
    required this.remember,
    required this.obscure,
    required this.hasSavedCredentials,
    required this.onRememberChanged,
    required this.onToggleObscure,
    required this.onStart,
  });

  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool remember;
  final bool obscure;
  final bool hasSavedCredentials;
  final ValueChanged<bool> onRememberChanged;
  final VoidCallback onToggleObscure;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              Icons.insights_rounded,
              size: 36,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 18),
          Text('MonevKu', style: text.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Pantau logbook, kehadiran, jatah izin, dan estimasi uang saku magang kamu.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 22),
          SoftCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Akun SIAPkerja', style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  hasSavedCredentials
                      ? 'Kredensial tersimpan di perangkat, kolom sudah terisi otomatis.'
                      : 'Diisi sekali saja, dipakai untuk mengisi formulir login resmi secara otomatis.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: usernameController,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Nomor handphone atau email',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  obscureText: obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      onPressed: onToggleObscure,
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  value: remember,
                  onChanged: onRememberChanged,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Simpan kredensial', style: text.bodyMedium),
                  subtitle: Text(
                    'Tersimpan terenkripsi di perangkat ini saja, tidak dikirim ke mana pun.',
                    style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Masuk dengan SIAPkerja ID'),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Aplikasi tidak resmi buatan peserta magang. Tidak berafiliasi dengan Kemnaker '
            'atau MagangHub. Hanya membaca data akun sendiri, dan data hanya tersimpan di perangkat ini.',
            textAlign: TextAlign.center,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _WebViewPane extends StatelessWidget {
  const _WebViewPane({required this.controller, required this.onCancel});

  final WebViewController controller;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Masuk SIAPkerja ID'),
        leading: IconButton(
          onPressed: onCancel,
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Batal',
        ),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}

class _CenteredProgress extends StatelessWidget {
  const _CenteredProgress();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({
    required this.message,
    required this.onRetry,
    required this.onUseBrowser,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onUseBrowser;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: SoftCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline_rounded, size: 32, color: context.status.warning),
                const SizedBox(height: AppSpacing.md),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onRetry,
                    child: const Text('Kembali'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onUseBrowser,
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('Masuk lewat browser'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
