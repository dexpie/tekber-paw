import 'package:flutter/material.dart';

import 'contribution_service.dart';

class EditContributionScreen extends StatefulWidget {
  const EditContributionScreen({
    super.key,
    required this.contribution,
    required this.service,
  });

  final Contribution contribution;
  final ContributionService service;

  @override
  State<EditContributionScreen> createState() => _EditContributionScreenState();
}

class _EditContributionScreenState extends State<EditContributionScreen> {
  late final _note = TextEditingController(text: widget.contribution.note);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _note.text.trim();
    if (_saving || value == widget.contribution.note) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.updateNote(widget.contribution.id, value);
      if (mounted) Navigator.pop(context, true);
    } on ContributionAccessDenied {
      if (mounted) {
        setState(() => _error = 'Catatan ini sudah tidak bisa kamu ubah.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Catatan belum tersimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit penampakan')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.contribution.catName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                enabled: !_saving,
                minLines: 3,
                maxLines: 6,
                maxLength: ContributionService.noteLimit,
                decoration: InputDecoration(
                  labelText: 'Keterangan',
                  helperText: 'Boleh dikosongkan.',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed:
                    _saving || _note.text.trim() == widget.contribution.note
                    ? null
                    : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan perubahan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
