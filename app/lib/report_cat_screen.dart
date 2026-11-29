import 'package:flutter/material.dart';

/// A community report about a cat profile. The caller submits the report.
class ReportCatScreen extends StatefulWidget {
  const ReportCatScreen({
    super.key,
    required this.catName,
    required this.onSubmit,
    this.isHelp = false,
  });

  final String catName;
  final bool isHelp;
  final Future<void> Function(String reason, String details) onSubmit;

  @override
  State<ReportCatScreen> createState() => _ReportCatScreenState();
}

class _ReportCatScreenState extends State<ReportCatScreen> {
  static const _reasons = <String, String>{
    'location': 'Lokasi kurang tepat',
    'duplicate': 'Profil kucing duplikat',
    'photo': 'Foto tidak sesuai',
    'other': 'Masalah lain',
  };
  final _details = TextEditingController();
  String? _reason;
  bool _saving = false;
  bool _saved = false;
  bool _showReasonError = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final reason = _reason;
    if (reason == null) {
      setState(() => _showReasonError = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(reason, _details.text.trim());
      if (!mounted) return;
      setState(() => _saved = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is FormatException
            ? error.message.toString()
            : 'Laporan belum terkirim. Periksa koneksi dan coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reasons = widget.isHelp
        ? const {'injured': 'Terluka', 'sick': 'Sakit'}
        : _reasons;
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_saving || _saved,
      child: Scaffold(
        backgroundColor: const Color(0xfff7faf7),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.isHelp ? 'Kucing butuh bantuan' : 'Laporkan data'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xffe2f0e8),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.pets_rounded, color: colors.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.isHelp
                                      ? 'Apa yang terjadi pada ${widget.catName}?'
                                      : 'Bantu jaga informasi ${widget.catName}',
                                  style: text.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  widget.isHelp
                                      ? 'Lokasi yang kamu pilih dan catatan ini hanya dibuka untuk pengelola.'
                                      : 'Pilih masalah yang kamu temukan. Laporan akan ditinjau oleh pengelola. Satu laporan dapat dikirim per akun untuk profil ini.',
                                  style: text.bodyMedium?.copyWith(height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    Text(
                      widget.isHelp
                          ? 'Kondisi kucing'
                          : 'Apa yang perlu diperbaiki?',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...reasons.entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: _reason == entry.key
                              ? const Color(0xffe2f0e8)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _saving
                                ? null
                                : () => setState(() {
                                    _reason = entry.key;
                                    _showReasonError = false;
                                  }),
                            child: Semantics(
                              selected: _reason == entry.key,
                              button: true,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _reason == entry.key
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      color: _reason == entry.key
                                          ? colors.primary
                                          : const Color(0xff667972),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        entry.value,
                                        style: text.bodyLarge,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_showReasonError) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Pilih salah satu alasan.',
                          style: text.bodyMedium?.copyWith(color: colors.error),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      enabled: !_saving,
                      controller: _details,
                      maxLength: 1000,
                      minLines: 3,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan tambahan (opsional)',
                        hintText:
                            'Jelaskan masalahnya agar pengelola dapat meninjau.',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: text.bodyMedium?.copyWith(color: colors.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.flag_outlined),
                      label: Text(_saving ? 'Mengirim…' : 'Kirim laporan'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
