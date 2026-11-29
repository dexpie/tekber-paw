import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update_service.dart';

bool get _supported =>
    const bool.fromEnvironment('PAWMAP_APP_UPDATES') &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android;

class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({super.key, required this.child});
  final Widget child;

  static Future<void> check(BuildContext context) async {
    await context.findAncestorStateOfType<_AppUpdateGateState>()?._check(
      manual: true,
    );
  }

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  static const _cacheKey = 'pawmap_release_v1';
  final _service = AppUpdateService();
  bool _checking = false, _showing = false;
  DateTime? _lastCheck;
  int? _offeredVersion;
  Timer? _startup;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_supported) _startup = Timer(const Duration(seconds: 3), _check);
  }

  @override
  void dispose() {
    _startup?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_supported &&
        state == AppLifecycleState.resumed &&
        (_lastCheck == null ||
            DateTime.now().difference(_lastCheck!).inHours >= 6)) {
      unawaited(_check());
    }
  }

  Future<void> _check({bool manual = false}) async {
    if (!_supported || _checking || _showing) return;
    _checking = true;
    try {
      final installedCode = await _service.installedVersionCode();
      final prefs = await SharedPreferences.getInstance();
      PawMapRelease? release;
      try {
        release = await _service.fetchRelease();
        await prefs.setString(_cacheKey, jsonEncode(release.toJson()));
        _lastCheck = DateTime.now();
      } catch (_) {
        try {
          final cached = prefs.getString(_cacheKey);
          if (cached != null) {
            final previous = PawMapRelease.fromJson(
              jsonDecode(cached) as Map<String, dynamic>,
            );
            if (previous.isRequiredFor(installedCode)) release = previous;
          }
        } catch (_) {
          /* Ignore a damaged local cache. */
        }
        if (release == null) rethrow;
      }
      if (!mounted) return;
      if (!release.isNewerThan(installedCode)) {
        if (manual) _message('PawMap di perangkatmu sudah versi terbaru.');
        return;
      }
      final required = release.isRequiredFor(installedCode);
      if (!manual && !required && _offeredVersion == release.versionCode) {
        return;
      }
      _offeredVersion = release.versionCode;
      _showing = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: !required,
        builder: (_) => AppUpdateDialog(release: release!, required: required),
      );
    } catch (_) {
      if (manual && mounted) {
        _message(
          'Belum bisa memeriksa pembaruan. Periksa koneksi dan coba lagi.',
        );
      }
    } finally {
      _checking = false;
      _showing = false;
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Place in the profile's settings list; every Android user can check updates.
class AppUpdateTile extends StatelessWidget {
  const AppUpdateTile({super.key});

  @override
  Widget build(BuildContext context) => !_supported
      ? const SizedBox.shrink()
      : ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.system_update_rounded),
          title: const Text('Pembaruan aplikasi'),
          subtitle: const Text('Periksa versi terbaru PawMap'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => AppUpdateGate.check(context),
        );
}

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({
    super.key,
    required this.release,
    required this.required,
    this.service,
  });
  final PawMapRelease release;
  final bool required;
  final AppUpdateService? service;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  late final _service = widget.service ?? AppUpdateService();
  File? _ready;
  bool _busy = false, _installing = false;
  double _progress = 0;
  String? _message;

  @override
  void dispose() {
    _service.cancelDownload();
    super.dispose();
  }

  Future<void> _update() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _progress = 0;
    });
    try {
      _ready ??= await _service.download(
        widget.release,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      setState(() => _installing = true);
      final result = await _service.install(_ready!, widget.release);
      if (mounted) {
        setState(
          () => _message = result == 'permissionRequired'
              ? 'Izinkan PawMap memasang pembaruan di pengaturan Android, lalu tekan Pasang pembaruan.'
              : 'Selesaikan pemasangan di layar Android. Jika dibatalkan, kamu bisa memasangnya lagi.',
        );
      }
    } on UpdateCancelled {
      if (mounted) {
        setState(
          () => _message = 'Unduhan dibatalkan. Kamu bisa mencoba lagi.',
        );
      }
    } on UpdateDownloadException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } on PlatformException catch (error) {
      if (error.code == 'invalid_update') _ready = null;
      if (mounted) {
        setState(
          () => _message = error.code == 'invalid_update'
              ? 'File pembaruan tidak dapat diverifikasi. Unduh ulang dari rilis resmi PawMap.'
              : 'Pemasang Android belum bisa dibuka. Coba pasang pembaruan lagi.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = _ready == null
              ? 'Unduhan belum berhasil. Periksa koneksi atau ruang penyimpanan, lalu coba lagi.'
              : 'Pembaruan belum bisa dipasang. Coba lagi; jika tetap gagal, unduh rilis resmi dari situs PawMap.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _installing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.required && !_busy,
    child: Dialog(
      backgroundColor: const Color(0xfff7faf5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/branding/pawmap-icon.png',
                    width: 60,
                    height: 60,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                widget.required
                    ? 'Saatnya memperbarui PawMap'
                    : 'Ada cerita baru di PawMap',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xff183c33),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Versi ${widget.release.version} · ${(widget.release.bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
              ),
              const SizedBox(height: 16),
              if (widget.release.notes.isNotEmpty)
                Text(widget.release.notes, style: const TextStyle(height: 1.5)),
              if (widget.required) ...[
                const SizedBox(height: 12),
                const Text(
                  'Versi ini perlu diperbarui sebelum kamu melanjutkan. Akun dan data di perangkat tetap tersimpan.',
                ),
              ],
              const SizedBox(height: 20),
              if (_busy) ...[
                LinearProgressIndicator(value: _installing ? null : _progress),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _installing
                        ? 'Menyiapkan pemasangan…'
                        : 'Mengunduh ${(_progress * 100).round()}%…',
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_message != null) ...[
                Semantics(liveRegion: true, child: Text(_message!)),
                const SizedBox(height: 16),
              ],
              FilledButton(
                onPressed: _busy ? null : _update,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(
                  _ready == null ? 'Unduh pembaruan' : 'Pasang pembaruan',
                ),
              ),
              if (_busy && !_installing)
                TextButton(
                  onPressed: _service.cancelDownload,
                  child: const Text('Batalkan unduhan'),
                ),
              if (!widget.required && !_busy)
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Nanti saja'),
                ),
              const SizedBox(height: 12),
              const Text(
                'Android akan meminta izin pemasangan. Kamu tidak perlu menghapus aplikasi.',
                style: TextStyle(fontSize: 12, color: Color(0xff52665e)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
