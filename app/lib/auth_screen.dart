import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_messages.dart';
import 'auth_flow_frame.dart';
import 'email_code_screen.dart';
import 'password_recovery_screen.dart';

/// Email sign in and registration. The caller owns the Supabase client.
class SupabaseAuthScreen extends StatefulWidget {
  const SupabaseAuthScreen({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<SupabaseAuthScreen> createState() => _SupabaseAuthScreenState();
}

class _SupabaseAuthScreenState extends State<SupabaseAuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  StreamSubscription<AuthState>? _authSubscription;
  bool _googlePending = false;
  bool _register = false;
  bool _busy = false;
  bool _completed = false;
  bool _showPassword = false;
  bool _checkEmail = false;
  bool _needsConfirmation = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _authSubscription = widget.client.auth.onAuthStateChange.listen(
      (state) {
        if (_googlePending &&
            state.event == AuthChangeEvent.signedIn &&
            state.session != null) {
          _finishSignIn();
        }
      },
      onError: (_) {
        if (mounted && _googlePending) {
          setState(() {
            _googlePending = false;
            _busy = false;
            _error =
                'Masuk Google belum berhasil. Coba lagi atau gunakan email.';
          });
        }
      },
    );
  }

  void _finishSignIn() {
    if (!mounted || _completed) return;
    setState(() {
      _completed = true;
      _busy = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  Future<void> _signInGoogle() async {
    if (_busy || _googlePending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _googlePending = true;
      _error = null;
    });
    try {
      final launched = await widget.client.auth
          .signInWithOAuth(
            OAuthProvider.google,
            redirectTo: kIsWeb
                ? Uri.base.origin
                : 'app.pawmap.mobile://login-callback',
            authScreenLaunchMode: LaunchMode.externalApplication,
            queryParams: const {'prompt': 'select_account'},
          )
          .timeout(const Duration(seconds: 20));
      if (!launched) throw StateError('Browser unavailable');
    } catch (_) {
      if (mounted && !_completed) {
        setState(() {
          _googlePending = false;
          _error =
              'Belum bisa membuka Google. Coba lagi atau masuk dengan email.';
        });
      }
    } finally {
      if (mounted && !_completed) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  void _changeMode(bool register) {
    if (_busy || _googlePending) return;
    final email = _email.text;
    setState(() {
      _register = register;
      _checkEmail = false;
      _needsConfirmation = false;
      _error = null;
      _password.clear();
      _form.currentState?.reset();
      _email.text = email;
    });
  }

  Future<void> _submit() async {
    if (_busy || _googlePending || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = _register
          ? await widget.client.auth
                .signUp(
                  email: _email.text.trim(),
                  password: _password.text,
                  data: {'display_name': _name.text.trim()},
                )
                .timeout(const Duration(seconds: 20))
          : await widget.client.auth
                .signInWithPassword(
                  email: _email.text.trim(),
                  password: _password.text,
                )
                .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.session != null) {
        setState(() => _completed = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop(true);
        });
      } else if (_register) {
        setState(() {
          _checkEmail = true;
          _busy = false;
          _password.clear();
        });
      } else {
        setState(() {
          _busy = false;
          _error =
              'Belum bisa masuk. Periksa email dan kata sandi, lalu coba lagi.';
        });
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsConfirmation = error.code == 'email_not_confirmed';
        _error = authMessage(error.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            'Tidak dapat terhubung. Periksa koneksi internet dan coba lagi.';
      });
    }
  }

  Future<void> _verifyEmail({bool sendFirst = false}) async {
    if (_busy || _googlePending) return;
    setState(() => _busy = true);
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EmailCodeScreen(
          client: widget.client,
          email: _email.text.trim(),
          sendFirst: sendFirst,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _completed = verified == true;
    });
    if (_completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_busy || _completed,
      child: AuthFlowFrame(
        eyebrow: _checkEmail
            ? 'KONFIRMASI EMAIL'
            : _register
            ? 'BERGABUNG DENGAN PAWMAP'
            : 'SELAMAT DATANG',
        step: _checkEmail
            ? 2
            : _register
            ? 1
            : null,
        title: _checkEmail
            ? 'Cek emailmu.'
            : _register
            ? 'Cerita baru dimulai.'
            : 'Senang bertemu lagi.',
        description: _checkEmail
            ? 'Jika pendaftaran berhasil, kode konfirmasi dikirim ke ${_email.text.trim()}. Masukkan kode dari email untuk mengaktifkan akunmu.'
            : _register
            ? 'Beri nama pada pertemuanmu. Simpan dan bagikan kabar kucing di sekitarmu.'
            : 'Masuk untuk menyimpan pertemuan dan berbagi kabar teman berbulu.',
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_checkEmail) ...[
                  OutlinedButton.icon(
                    onPressed: _busy || _googlePending ? null : _signInGoogle,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      side: const BorderSide(color: Color(0xffd7e2d1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Image.asset(
                      'assets/branding/google-g.png',
                      width: 18,
                      height: 18,
                      excludeFromSemantics: true,
                    ),
                    label: const Text('Lanjutkan dengan Google'),
                  ),
                  if (_googlePending) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Selesaikan masuk di browser, lalu kembali ke PawMap.',
                      ),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _googlePending = false),
                      child: const Text('Batal masuk Google'),
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'atau dengan email',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                if (!_checkEmail) ...[
                  if (_register) ...[
                    TextFormField(
                      enabled: !_busy && !_googlePending,
                      controller: _name,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      decoration: const InputDecoration(
                        labelText: 'Nama panggilan',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Isi nama panggilanmu.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    enabled: !_busy && !_googlePending,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                    ),
                    validator: (value) {
                      return validateEmail(value);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    enabled: !_busy && !_googlePending,
                    controller: _password,
                    obscureText: !_showPassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    autofillHints: [
                      _register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: InputDecoration(
                      labelText: 'Kata sandi',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Sembunyikan kata sandi'
                            : 'Tampilkan kata sandi',
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Isi kata sandi.';
                      }
                      if (_register && value.length < 8) {
                        return 'Gunakan setidaknya 8 karakter.';
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: text.bodyMedium?.copyWith(color: colors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _busy || _googlePending ? null : _submit,
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.pets_rounded),
                    label: Text(
                      _busy
                          ? 'Tunggu sebentar…'
                          : _register
                          ? 'Buat akun'
                          : 'Masuk',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                    ),
                  ),
                  if (_needsConfirmation)
                    TextButton(
                      onPressed: _busy || _googlePending
                          ? null
                          : () => _verifyEmail(sendFirst: true),
                      child: const Text('Konfirmasi email / kirim kode'),
                    ),
                  if (!_register)
                    TextButton(
                      onPressed: _busy || _googlePending
                          ? null
                          : () async {
                              final changed = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PasswordRecoveryScreen(
                                    initialEmail: _email.text.trim(),
                                  ),
                                ),
                              );
                              if (mounted && changed == true) {
                                setState(() {
                                  _password.clear();
                                  _error = null;
                                });
                              }
                            },
                      child: const Text('Lupa kata sandi?'),
                    ),
                ] else
                  FilledButton(
                    onPressed: _busy ? null : _verifyEmail,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                    ),
                    child: const Text('Masukkan kode konfirmasi'),
                  ),
                if (_checkEmail)
                  TextButton(
                    onPressed: _busy ? null : () => _changeMode(false),
                    child: const Text('Kembali / ganti email'),
                  ),
                const SizedBox(height: 12),
                if (!_checkEmail)
                  TextButton(
                    onPressed: _busy || _googlePending
                        ? null
                        : () => _changeMode(!_register),
                    child: Text(
                      _register
                          ? 'Sudah punya akun? Masuk'
                          : 'Belum punya akun? Daftar',
                    ),
                  ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Lanjut jelajah tanpa masuk'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
