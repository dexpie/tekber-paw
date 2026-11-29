import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_messages.dart';
import 'auth_flow_frame.dart';
import 'backend_config.dart';
import 'email_code_screen.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    super.key,
    this.initialEmail = '',
    this.client,
  });
  final String initialEmail;

  /// A caller-supplied client must also use memory-only auth storage.
  final SupabaseClient? client;
  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController(), _confirm = TextEditingController();
  // The recovery session must never be persisted or adopted by the main client.
  late final _client =
      widget.client ??
      SupabaseClient(
        supabaseUrl,
        supabasePublishableKey,
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
      );
  bool _busy = false, _verified = false, _showPassword = false;
  String? _error;

  Future<void> _request() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _client.auth
          .resetPasswordForEmail(_email.text.trim())
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final verified = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => EmailCodeScreen(
            client: _client,
            email: _email.text.trim(),
            recovery: true,
          ),
        ),
      );
      if (!mounted) return;
      if (verified == true && _client.auth.currentSession != null) {
        setState(() {
          _verified = true;
          _form.currentState?.reset();
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authMessage(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = authConnectionMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || !_verified || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _client.auth
          .updateUser(UserAttributes(password: _password.text))
          .timeout(const Duration(seconds: 20));
      // Revokes refresh sessions after a password change; cached access JWTs may
      // still remain valid until their expiry, as enforced by the auth server.
      try {
        await _client.auth.signOut().timeout(const Duration(seconds: 10));
      } catch (_) {
        // The password was already saved. Discard the memory-only client when
        // this route closes even if network revocation cannot finish now.
      }
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi diperbarui. Masuk dengan kata sandi barumu.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authMessage(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = authConnectionMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    if (widget.client == null) unawaited(_client.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AuthFlowFrame(
      eyebrow: 'PULIHKAN AKUN',
      step: _verified ? 3 : 1,
      title: _verified ? 'Awal yang baru.' : 'Kembali ke ceritamu.',
      description: _verified
          ? 'Buat kata sandi baru dengan minimal 8 karakter. Gunakan yang belum dipakai di akun lain.'
          : 'Lupa kata sandi? Masukkan email akun PawMap. Jika akun terdaftar, kami akan mengirim kode pemulihan.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_verified)
              TextFormField(
                key: const ValueKey('recovery-email'),
                enabled: !_busy,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                validator: validateEmail,
                onFieldSubmitted: (_) => _request(),
              )
            else ...[
              TextFormField(
                key: const ValueKey('new-password'),
                enabled: !_busy,
                controller: _password,
                obscureText: !_showPassword,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Kata sandi baru',
                  suffixIcon: IconButton(
                    tooltip: _showPassword
                        ? 'Sembunyikan kata sandi'
                        : 'Tampilkan kata sandi',
                    onPressed: _busy
                        ? null
                        : () => setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (value) => (value?.length ?? 0) < 8
                    ? 'Gunakan setidaknya 8 karakter.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('confirm-password'),
                enabled: !_busy,
                controller: _confirm,
                obscureText: !_showPassword,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Ulangi kata sandi baru',
                ),
                validator: (value) =>
                    value != _password.text || (value?.isEmpty ?? true)
                    ? 'Kata sandi belum sama.'
                    : null,
                onFieldSubmitted: (_) => _save(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy
                  ? null
                  : _verified
                  ? _save
                  : _request,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _verified ? 'Simpan kata sandi' : 'Kirim kode pemulihan',
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
