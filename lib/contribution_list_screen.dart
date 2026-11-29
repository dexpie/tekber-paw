import 'package:flutter/material.dart';

import 'contribution_service.dart';
import 'delete_contribution.dart';
import 'edit_contribution_screen.dart';

class ContributionListScreen extends StatefulWidget {
  const ContributionListScreen({
    super.key,
    required this.service,
    required this.onChanged,
  });

  final ContributionService service;
  final Future<void> Function() onChanged;

  @override
  State<ContributionListScreen> createState() => _ContributionListScreenState();
}

class _ContributionListScreenState extends State<ContributionListScreen> {
  List<Contribution> _items = [];
  bool _loading = false;
  bool _working = false;
  bool _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.service.load(offset: more ? _items.length : 0);
      if (!mounted) return;
      setState(() {
        _items = more ? [..._items, ...page] : page;
        _hasMore = page.length == ContributionService.pageSize;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Daftar belum bisa dimuat. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _change(Contribution item, {required bool delete}) async {
    if (_working || _loading) return;
    setState(() => _working = true);
    try {
      final bool? changed;
      if (delete) {
        changed = await confirmContributionDeletion(
          context,
          item,
          widget.service,
        );
      } else {
        changed = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => EditContributionScreen(
              contribution: item,
              service: widget.service,
            ),
          ),
        );
      }
      if (changed != true || !mounted) return;
      if (delete) {
        setState(
          () => _items = _items.where((row) => row.id != item.id).toList(),
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(delete ? 'Catatan dihapus.' : 'Catatan disimpan.'),
        ),
      );
      await Future.wait([_load(), widget.onChanged()]);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _working || _loading;
    return PopScope(
      canPop: !_working,
      child: Scaffold(
        appBar: AppBar(title: const Text('Kontribusi Saya')),
        body: RefreshIndicator(
          onRefresh: () => _working ? Future<void>.value() : _load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (_loading && _items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null) ...[
                Text(_error!),
                TextButton(
                  onPressed: busy ? null : () => _load(),
                  child: const Text('Coba lagi'),
                ),
              ],
              if (_items.isEmpty && !_loading && _error == null)
                const ListTile(
                  leading: Icon(Icons.pets_outlined),
                  title: Text('Belum ada penampakan'),
                  subtitle: Text(
                    'Penampakan yang kamu kirim akan muncul di sini.',
                  ),
                ),
              for (final item in _items)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.pets_outlined),
                    title: Text(item.catName),
                    subtitle: Text(
                      _description(context, item),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: PopupMenuButton<bool>(
                      enabled: !busy,
                      tooltip: 'Kelola penampakan',
                      onSelected: (delete) => _change(item, delete: delete),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: false, child: Text('Edit')),
                        PopupMenuItem(value: true, child: Text('Hapus')),
                      ],
                    ),
                  ),
                ),
              if (_hasMore && _error == null)
                TextButton(
                  onPressed: busy ? null : () => _load(more: true),
                  child: Text(_loading ? 'Memuat…' : 'Muat lebih banyak'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _description(BuildContext context, Contribution contribution) {
    final local = contribution.seenAt.toLocal();
    final date = MaterialLocalizations.of(context);
    final time = TimeOfDay.fromDateTime(local).format(context);
    return [
      '${date.formatMediumDate(local)} · $time',
      if (contribution.note.isNotEmpty) contribution.note,
    ].join('\n');
  }
}
