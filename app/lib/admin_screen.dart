import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_service.dart';
import 'help_queue_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.service});

  final AdminService service;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  StreamSubscription<AuthState>? _authSubscription;
  Map<String, int>? _stats;
  String? _identity;
  String? _error;
  DateTime? _loadedAt;
  bool _loading = true;
  bool _denied = false;
  int _generation = 0;
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _audience = 'self';
  bool _sending = false;
  String? _sendStatus;
  bool _sendFailed = false;
  List<AdminBroadcast> _broadcasts = [];
  String? _historyError;

  @override
  void initState() {
    super.initState();
    _identity = widget.service.client.auth.currentUser?.id;
    _authSubscription = widget.service.client.auth.onAuthStateChange.listen((
      _,
    ) {
      final identity = widget.service.client.auth.currentUser?.id;
      if (identity == _identity) return;
      _identity = identity;
      _generation++;
      // Remove private counters immediately, before another network request.
      setState(() {
        _stats = null;
        _loadedAt = null;
        _error = null;
        _denied = false;
        _loading = true;
        _broadcasts = [];
        _title.clear();
        _body.clear();
        _audience = 'self';
        _sendStatus = null;
        _sending = false;
      });
      unawaited(_load());
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final identity = widget.service.client.auth.currentUser?.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final allowed = await widget.service.isAdmin();
      if (!_current(generation, identity)) return;
      if (!allowed) {
        setState(() {
          _stats = null;
          _denied = true;
        });
        return;
      }
      final stats = await widget.service.loadStats();
      if (!_current(generation, identity)) return;
      setState(() {
        _stats = stats;
        _loadedAt = DateTime.now();
        _denied = false;
      });
      try {
        final broadcasts = await widget.service.loadBroadcasts();
        if (!_current(generation, identity)) return;
        setState(() {
          _broadcasts = broadcasts;
          _historyError = null;
        });
      } catch (_) {
        if (_current(generation, identity)) {
          setState(() => _historyError = 'Riwayat belum berhasil diperbarui.');
        }
      }
    } catch (error) {
      if (!_current(generation, identity)) return;
      setState(() {
        if (error is PostgrestException && error.code == '42501') {
          _stats = null;
          _denied = true;
        } else {
          _error =
              'Ringkasan belum berhasil dimuat. Periksa koneksi lalu coba lagi.';
        }
      });
    } finally {
      if (_current(generation, identity)) setState(() => _loading = false);
    }
  }

  bool _current(int generation, String? identity) =>
      mounted &&
      generation == _generation &&
      widget.service.client.auth.currentUser?.id == identity;

  @override
  void dispose() {
    _generation++;
    _authSubscription?.cancel();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _queueNotification() async {
    if (_sending || !_formKey.currentState!.validate()) return;
    final identity = widget.service.client.auth.currentUser?.id;
    final generation = _generation;
    setState(() {
      _sending = true;
      _sendStatus = null;
    });
    if (_audience == 'all') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Antrekan untuk semua perangkat?'),
          content: Text(
            'Notifikasi “${_title.text.trim()}” akan diproses server untuk perangkat yang memenuhi syarat dan mengizinkan notifikasi. Periksa pratinjau sebelum melanjutkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Periksa lagi'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Antrekan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !_current(generation, identity)) {
        if (_current(generation, identity)) setState(() => _sending = false);
        return;
      }
    }
    setState(() {
      _sending = true;
      _sendStatus = null;
    });
    try {
      await widget.service.enqueueNotification(
        title: _title.text,
        body: _body.text,
        audience: _audience,
      );
      if (!_current(generation, identity)) {
        return;
      }
      setState(() {
        _sendFailed = false;
        _sendStatus =
            'Notifikasi masuk antrean server. Ini belum berarti pesan sudah diterima perangkat.';
      });
      try {
        final history = await widget.service.loadBroadcasts();
        if (_current(generation, identity)) {
          setState(() {
            _broadcasts = history;
            _historyError = null;
          });
        }
      } catch (_) {
        if (_current(generation, identity)) {
          setState(() => _historyError = 'Riwayat belum berhasil diperbarui.');
        }
      }
    } catch (error) {
      if (!_current(generation, identity)) {
        return;
      }
      setState(() {
        _sendFailed = true;
        _sendStatus = error is PostgrestException && error.code == 'P0001'
            ? 'Tunggu 60 detik sebelum mengantrekan notifikasi berikutnya.'
            : 'Antrean belum dapat dipastikan. Muat ulang riwayat sebelum mencoba lagi agar pesan tidak terkirim dua kali.';
      });
    } finally {
      if (_current(generation, identity)) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final identityMatches =
        widget.service.client.auth.currentUser?.id == _identity;
    final stats = identityMatches ? _stats : null;
    final loadedAt = _loadedAt;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ringkasan PawMap'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang ringkasan',
            onPressed: _loading || _sending ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: () async {
                if (!_sending) await _load();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                children: [
                  Text(
                    'Kabar komunitas,\ndalam angka.',
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Ringkasan khusus pengelola. Hanya jumlah agregat yang ditampilkan; data pribadi pengguna tidak dibuka di sini.',
                    style: text.bodyLarge,
                  ),
                  const SizedBox(height: 28),
                  if (_loading) ...[
                    const LinearProgressIndicator(
                      semanticsLabel: 'Memuat ringkasan admin',
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (_denied || !identityMatches)
                    _Notice(
                      icon: Icons.lock_outline_rounded,
                      title: 'Akses khusus pengelola',
                      message:
                          'Akun ini belum memiliki akses admin. Masuk dengan akun pengelola yang sudah diberi izin.',
                      onRetry: _loading ? null : _load,
                    )
                  else ...[
                    if (_error != null) ...[
                      _Notice(
                        icon: Icons.cloud_off_rounded,
                        title: stats == null
                            ? 'Belum bisa memuat ringkasan'
                            : 'Pembaruan belum berhasil',
                        message: _error!,
                        onRetry: _loading ? null : _load,
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (stats != null) ...[
                      _SectionTitle(
                        title: 'Akun pengguna',
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      _StatsGrid(
                        items: [
                          (
                            'Akun terdaftar',
                            stats['signups_total']!,
                            Icons.people_outline_rounded,
                          ),
                          (
                            'Email terkonfirmasi',
                            stats['signups_confirmed']!,
                            Icons.mark_email_read_outlined,
                          ),
                          (
                            'Daftar hari ini',
                            stats['signups_today']!,
                            Icons.today_outlined,
                          ),
                          (
                            'Daftar 7 hari terakhir',
                            stats['signups_7d']!,
                            Icons.date_range_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Akun terdaftar mencakup akun yang emailnya belum dikonfirmasi. Akun tamu anonim dan akun yang sudah dihapus tidak dihitung. Hari ini mengikuti WIB; 7 hari terakhir adalah 168 jam berjalan.',
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 32),
                      _SectionTitle(
                        title: 'Cerita dan kontribusi',
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      _StatsGrid(
                        items: [
                          (
                            'Profil kucing',
                            stats['cats_total']!,
                            Icons.pets_outlined,
                          ),
                          (
                            'Penampakan',
                            stats['sightings_total']!,
                            Icons.place_outlined,
                          ),
                          (
                            'Laporan terkirim',
                            stats['reports_total']!,
                            Icons.flag_outlined,
                          ),
                          (
                            'Laporan terbuka',
                            stats['reports_open']!,
                            Icons.inbox_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Laporan terbuka berstatus open. Laporan bantuan punya antrean penanganan tersendiri.',
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (loadedAt != null) ...[
                        const SizedBox(height: 28),
                        Text(
                          'Terakhir dimuat ${loadedAt.hour.toString().padLeft(2, '0')}:${loadedAt.minute.toString().padLeft(2, '0')} waktu perangkat. Tarik ke bawah untuk memperbarui.',
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 36),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                HelpQueueScreen(service: widget.service),
                          ),
                        ),
                        icon: const Icon(Icons.volunteer_activism_outlined),
                        label: const Text('Buka laporan bantuan'),
                      ),
                      const SizedBox(height: 20),
                      _notificationComposer(context),
                      const SizedBox(height: 32),
                      _SectionTitle(
                        title: 'Riwayat notifikasi',
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      if (_historyError != null)
                        Text(_historyError!, style: text.bodyMedium),
                      if (_broadcasts.isEmpty)
                        const Text(
                          'Belum ada notifikasi dalam riwayat yang dimuat.',
                        ),
                      for (final broadcast in _broadcasts)
                        _BroadcastTile(broadcast: broadcast),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notificationComposer(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: 'Kirim kabar dari PawMap',
            style: text.titleLarge,
          ),
          const SizedBox(height: 10),
          const Text(
            'Mulai dengan uji ke perangkatmu sendiri. Pengiriman diproses server; perangkat perlu terdaftar dan mengizinkan notifikasi.',
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: _audience,
            isExpanded: true,
            selectedItemBuilder: (context) => const [
              Text(
                'Uji ke akun ini',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Semua perangkat',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            decoration: const InputDecoration(labelText: 'Tujuan'),
            items: const [
              DropdownMenuItem(
                value: 'self',
                child: Text('Perangkat akun ini (uji)'),
              ),
              DropdownMenuItem(
                value: 'all',
                child: Text('Semua perangkat yang memenuhi syarat'),
              ),
            ],
            onChanged: _sending
                ? null
                : (value) => setState(() => _audience = value ?? 'self'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _title,
            enabled: !_sending,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Judul notifikasi',
              hintText: 'Ada kabar baru di PawMap',
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Isi judul notifikasi.'
                : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _body,
            enabled: !_sending,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Pesan',
              hintText: 'Tulis kabar yang ingin kamu bagikan.',
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Isi pesan notifikasi.'
                : null,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xffe7f0e7),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PRATINJAU', style: text.labelSmall),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.pets_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text('PawMap', style: text.labelLarge),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _title.text.trim().isEmpty
                      ? 'Judul notifikasi'
                      : _title.text.trim(),
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _body.text.trim().isEmpty
                      ? 'Pesanmu akan tampil di sini.'
                      : _body.text.trim(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _sending || _loading ? null : _queueNotification,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(
              _sending
                  ? 'Mengantrekan…'
                  : _audience == 'self'
                  ? 'Antrekan uji ke akun ini'
                  : 'Antrekan notifikasi',
            ),
          ),
          if (_sendStatus != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _sendStatus!,
                style: text.bodyMedium?.copyWith(
                  color: _sendFailed
                      ? Theme.of(context).colorScheme.error
                      : const Color(0xff28685e),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Jeda antar-antrean minimal 60 detik. Status berhasil dari layanan push berarti diterima penyedia push, bukan bukti dibaca pengguna.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BroadcastTile extends StatelessWidget {
  const _BroadcastTile({required this.broadcast});
  final AdminBroadcast broadcast;
  @override
  Widget build(BuildContext context) {
    final status = switch (broadcast.status) {
      'processing' => 'Sedang diproses',
      'completed' => 'Pemrosesan selesai',
      'failed' => 'Pemrosesan gagal',
      _ => 'Dalam antrean',
    };
    final at = broadcast.createdAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            broadcast.title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(broadcast.body),
          const SizedBox(height: 8),
          Text(
            '${broadcast.audience == 'self' ? 'Uji ke akun pengirim' : 'Semua perangkat yang memenuhi syarat'} · $status',
          ),
          const SizedBox(height: 4),
          Text(
            '${at.day}/${at.month}/${at.year} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')} · ${broadcast.recipients} tujuan · ${broadcast.sent} diterima penyedia push · ${broadcast.failed} gagal',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.style});
  final String title;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) =>
      Text(title, style: style?.copyWith(fontWeight: FontWeight.w800));
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.items});
  final List<(String, int, IconData)> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth < 340 ||
              MediaQuery.textScalerOf(context).scale(16) > 23
          ? 1
          : 2;
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final item in items)
            SizedBox(
              width: width,
              child: Semantics(
                label: '${item.$1}: ${item.$2}',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xffe7f0e7),
                    border: Border.all(color: const Color(0xffd8e4d8)),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.$3, color: const Color(0xff28685e)),
                      const SizedBox(height: 16),
                      Text(
                        '${item.$2}',
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.$1,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });
  final IconData icon;
  final String title, message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 32),
        const SizedBox(height: 16),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(message),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}
