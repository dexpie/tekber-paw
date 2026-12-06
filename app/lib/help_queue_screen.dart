import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_service.dart';

class HelpQueueScreen extends StatefulWidget {
  const HelpQueueScreen({super.key, required this.service});

  final AdminService service;

  @override
  State<HelpQueueScreen> createState() => _HelpQueueScreenState();
}

class _HelpQueueScreenState extends State<HelpQueueScreen> {
  static const _timeout = Duration(seconds: 20);
  late final String? _owner = widget.service.client.auth.currentUser?.id;
  late Future<List<Map<String, dynamic>>> _reports = _load();
  bool _updating = false;
  bool _showResolved = false;
  bool get _sameAccount =>
      _owner != null && widget.service.client.auth.currentUser?.id == _owner;

  Future<List<Map<String, dynamic>>> _load() async {
    if (!_sameAccount || !await widget.service.isAdmin() || !_sameAccount) {
      throw StateError('Akses pengelola diperlukan.');
    }
    final query = widget.service.client
        .from('cat_help_requests')
        .select('id,condition,details,latitude,longitude,status,cats(name)');
    return await (_showResolved
            ? query.eq('status', 'resolved')
            : query.neq('status', 'resolved'))
        .order('created_at', ascending: false)
        .limit(50)
        .timeout(_timeout);
  }

  void _reload() => setState(() => _reports = _load());

  Future<void> _update(String id, String previous, String status) async {
    if (_updating || !_sameAccount) return;
    setState(() => _updating = true);
    try {
      final updated = await widget.service.client
          .from('cat_help_requests')
          .update({'status': status})
          .eq('id', id)
          .eq('status', previous)
          .select('id')
          .timeout(_timeout);
      if (!mounted || !_sameAccount) return;
      if (updated.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Status sudah berubah. Daftar dimuat ulang.'),
          ),
        );
      }
      _reload();
    } catch (_) {
      if (mounted && _sameAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Status belum bisa diperbarui. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Laporan bantuan'),
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: _updating ? null : _reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: StreamBuilder<AuthState>(
      stream: widget.service.client.auth.onAuthStateChange,
      builder: (context, _) => !_sameAccount
          ? const Center(child: Text('Buka kembali dengan akun pengelola.'))
          : FutureBuilder(
              future: _reports,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Laporan belum bisa dimuat.'),
                  );
                }
                final rows = snapshot.data!;
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Lokasi dan catatan hanya tersedia untuk pengelola.',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tampilkan laporan selesai'),
                      value: _showResolved,
                      onChanged: _updating
                          ? null
                          : (value) {
                              setState(() {
                                _showResolved = value;
                                _reports = _load();
                              });
                            },
                    ),
                    if (rows.isEmpty)
                      const Text('Belum ada laporan di daftar ini.'),
                    for (final row in rows) _reportCard(row),
                  ],
                );
              },
            ),
    ),
  );

  Widget _reportCard(Map<String, dynamic> row) {
    final status = row['status'] as String;
    final cat = row['cats'] as Map?;
    final condition = row['condition'] == 'injured' ? 'Terluka' : 'Sakit';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${cat?['name'] ?? 'Kucing'} · $condition',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(switch (status) {
              'resolved' => 'Selesai',
              'reviewing' => 'Sedang ditangani',
              _ => 'Menunggu penanganan',
            }),
            const SizedBox(height: 8),
            SelectableText('${row['latitude']}, ${row['longitude']}'),
            if ((row['details'] as String).isNotEmpty)
              Text(row['details'] as String),
            if (status != 'resolved')
              TextButton(
                onPressed: _updating
                    ? null
                    : () => _update(
                        row['id'] as String,
                        status,
                        status == 'open' ? 'reviewing' : 'resolved',
                      ),
                child: Text(
                  status == 'open' ? 'Mulai tangani' : 'Tandai selesai',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
