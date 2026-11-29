import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_messages.dart';
import 'auth_flow_frame.dart';

class EmailCodeScreen extends StatefulWidget {
  const EmailCodeScreen({
    super.key,
    required this.client,
    required this.email,
    this.recovery = false,
    this.sendFirst = false,
  });
  final SupabaseClient client;
  final String email;
  final bool recovery, sendFirst;

  @override
  State<EmailCodeScreen> createState() => _EmailCodeScreenState();
}

class _EmailCodeScreenState extends State<EmailCodeScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  int _seconds = 60;
  bool _busy = false, _completed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    if (widget.sendFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send();
      });
    }
  }

  void _startCooldown() {
    _timer?.cancel();
    _seconds = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _seconds = (60 - timer.tick).clamp(0, 60));
      if (_seconds == 0) timer.cancel();
    });
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.recovery) {
        await widget.client.auth
            .resetPasswordForEmail(widget.email)
            .timeout(const Duration(seconds: 20));
      } else {
        await widget.client.auth
            .resend(email: widget.email, type: OtpType.signup)
            .timeout(const Duration(seconds: 20));
      }
      if (!mounted) return;
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jika alamat email sesuai, kode baru akan dikirim. Periksa juga folder spam.',
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authMessage(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = authConnectionMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await widget.client.auth
          .verifyOTP(
            email: widget.email,
            token: _code.text.trim(),
            type: widget.recovery ? OtpType.recovery : OtpType.email,
          )
          .timeout(const Duration(seconds: 20));
      if (response.session == null) throw const AuthException('No session');
      if (!mounted) return;
      setState(() => _completed = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, true);
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authMessage(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = authConnectionMessage);
    } finally {
      if (mounted && !_completed) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy || _completed,
    child: AuthFlowFrame(
      eyebrow: widget.recovery ? 'PULIHKAN AKUN' : 'KONFIRMASI EMAIL',
      step: 2,
      title: 'Cek emailmu.',
      description: widget.recovery
          ? 'Jika akun terdaftar, kode pemulihan dikirim ke ${widget.email}. Masukkan kode dari email untuk melanjutkan.'
          : 'Masukkan kode yang dikirim ke ${widget.email}. Setelah ini, ceritamu di PawMap bisa dimulai.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final base = Theme.of(context).textTheme.bodyLarge!.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                );
                final measure = TextPainter(
                  text: TextSpan(text: '00000000', style: base),
                  textDirection: TextDirection.ltr,
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();
                final fit = ((constraints.maxWidth - 40) / measure.width).clamp(
                  .1,
                  1.0,
                );
                measure.dispose();
                return TextFormField(
                  controller: _code,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: base.copyWith(
                    fontSize: 24 * fit,
                    letterSpacing: 3 * fit,
                  ),
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 8,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Kode verifikasi',
                    hintText: '00000000',
                    counterText: '',
                  ),
                  validator: (value) =>
                      RegExp(r'^\d{8}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Masukkan kode 8 digit dari email.',
                  onFieldSubmitted: (_) => _verify(),
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum masuk? Periksa juga folder spam.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xff52665e),
                height: 1.5,
              ),
            ),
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
              onPressed: _busy ? null : _verify,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verifikasi kode'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy || _seconds > 0 ? null : _send,
              child: Text(
                _seconds > 0
                    ? 'Kirim ulang dalam $_seconds detik'
                    : 'Kirim ulang kode',
              ),
            ),
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Kembali / ganti email'),
            ),
          ],
        ),
      ),
    ),
  );
}
