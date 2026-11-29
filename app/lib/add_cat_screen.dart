import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'cat_mascot.dart';
import 'models.dart';
import 'photo_provider.dart';

class CatDraft {
  const CatDraft({
    required this.name,
    required this.description,
    required this.behavior,
    required this.latitude,
    required this.longitude,
    this.imagePath,
  });
  final String name;
  final String description;
  final String behavior;
  final double latitude;
  final double longitude;
  final String? imagePath;
}

class SightingDraft {
  const SightingDraft({
    required this.note,
    required this.latitude,
    required this.longitude,
    required this.seenAt,
    this.imagePath,
  });
  final String note;
  final double latitude;
  final double longitude;
  final DateTime seenAt;
  final String? imagePath;
}

class AddCatScreen extends StatefulWidget {
  const AddCatScreen({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.onSave,
    this.nearby = const [],
  });
  final double latitude;
  final double longitude;
  final Future<void> Function(CatDraft) onSave;
  final List<({Cat cat, int meters})> nearby;

  @override
  State<AddCatScreen> createState() => _AddCatScreenState();
}

class _AddCatScreenState extends State<AddCatScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _behavior = TextEditingController();
  String? _imagePath;
  bool _saving = false;
  bool _saved = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _behavior.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        CatDraft(
          name: _name.text.trim(),
          description: _description.text.trim(),
          behavior: _behavior.text.trim(),
          latitude: widget.latitude,
          longitude: widget.longitude,
          imagePath: _imagePath,
        ),
      );
      if (mounted) {
        setState(() => _saved = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, true);
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(
              error is FormatException
                  ? error.message.toString()
                  : 'Belum bisa memastikan penyimpanan. Periksa koneksi lalu coba lagi.',
            ),
          ),
        );
      }
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving || _saved,
      child: Scaffold(
        appBar: AppBar(title: const Text('Kucing baru')),
        body: SafeArea(
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FormIntro(
                    title: 'Kenalan dengan teman baru',
                    description:
                        'Bagikan ciri kucing yang kamu temukan agar mudah dikenali.',
                  ),
                  const SizedBox(height: 24),
                  if (widget.nearby.isNotEmpty) ...[
                    Text(
                      'Sudah ada di PawMap?',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text(
                      'Bandingkan foto dan cirinya. Kalau sama, catat penampakan di profil yang sudah ada.',
                    ),
                    const SizedBox(height: 8),
                    for (final match in widget.nearby)
                      Card(
                        child: ListTile(
                          leading: ClipOval(
                            child: SizedBox.square(
                              dimension: 44,
                              child: match.cat.photoPath == null
                                  ? const Icon(Icons.pets)
                                  : Image(
                                      image: pawPhotoProvider(
                                        match.cat.photoPath!,
                                      ),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const Icon(Icons.pets),
                                    ),
                            ),
                          ),
                          title: Text(match.cat.name),
                          subtitle: Text(
                            '${match.meters} m dari pin · ${match.cat.description.trim().isEmpty ? "Belum ada ciri tercatat" : match.cat.description}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _saving
                              ? null
                              : () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text('Ini ${match.cat.name}?'),
                                      content: const Text(
                                        'Buka formulir penampakan untuk profil ini. Isian profil baru akan dilepas jika kamu melanjutkan.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: const Text('Kembali'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text('Catat penampakan'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true && context.mounted) {
                                    Navigator.pop(context, match.cat);
                                  }
                                },
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Atau buat profil baru',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _PhotoPicker(
                    path: _imagePath,
                    enabled: !_saving,
                    onChanged: (path) => setState(() => _imagePath = path),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    enabled: !_saving,
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Nama atau julukan *',
                      hintText: 'Misalnya, Oyen Kantin',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Isi nama atau julukan kucing.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    enabled: !_saving,
                    controller: _description,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 300,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Ciri-ciri',
                      hintText: 'Warna bulu, tanda khas, atau ukuran tubuh',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    enabled: !_saving,
                    controller: _behavior,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 200,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Perilaku',
                      hintText: 'Misalnya, ramah atau pemalu',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LocationNotice(
                    latitude: widget.latitude,
                    longitude: widget.longitude,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.pets),
                    label: Text(_saving ? 'Menyimpan…' : 'Simpan kucing'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AddSightingScreen extends StatefulWidget {
  const AddSightingScreen({
    super.key,
    required this.catName,
    required this.latitude,
    required this.longitude,
    required this.onSave,
  });
  final String catName;
  final double latitude;
  final double longitude;
  final Future<void> Function(SightingDraft) onSave;

  @override
  State<AddSightingScreen> createState() => _AddSightingScreenState();
}

class _AddSightingScreenState extends State<AddSightingScreen> {
  final _note = TextEditingController();
  String? _imagePath;
  bool _saving = false;
  bool _saved = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        SightingDraft(
          note: _note.text.trim(),
          latitude: widget.latitude,
          longitude: widget.longitude,
          seenAt: DateTime.now(),
          imagePath: _imagePath,
        ),
      );
      if (mounted) {
        setState(() => _saved = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, true);
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(
              error is FormatException
                  ? error.message.toString()
                  : 'Belum bisa memastikan penyimpanan. Periksa koneksi lalu coba lagi.',
            ),
          ),
        );
      }
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving || _saved,
      child: Scaffold(
        appBar: AppBar(title: const Text('Lapor penampakan')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              _FormIntro(
                title: 'Ketemu ${widget.catName}?',
                description: 'Bagikan kabar terbaru tentang kucing ini.',
              ),
              const SizedBox(height: 24),
              _PhotoPicker(
                path: _imagePath,
                enabled: !_saving,
                onChanged: (path) => setState(() => _imagePath = path),
              ),
              const SizedBox(height: 24),
              TextField(
                enabled: !_saving,
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 300,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Catatan',
                  hintText: 'Bagaimana kondisi atau perilakunya?',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _LocationNotice(
                latitude: widget.latitude,
                longitude: widget.longitude,
              ),
              const SizedBox(height: 12),
              const Text(
                'Waktu penampakan akan dicatat saat laporan disimpan.',
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.pets),
                label: Text(_saving ? 'Menyimpan…' : 'Simpan laporan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationNotice extends StatelessWidget {
  const _LocationNotice({required this.latitude, required this.longitude});
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lokasi penampakan',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPicker extends StatefulWidget {
  const _PhotoPicker({
    required this.path,
    required this.onChanged,
    required this.enabled,
  });
  final String? path;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  State<_PhotoPicker> createState() => _PhotoPickerState();
}

class _PhotoPickerState extends State<_PhotoPicker> {
  bool _picking = false;

  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (mounted && widget.enabled && image != null) {
        widget.onChanged(image.path);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto tidak bisa dibuka. Coba pilih lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Foto kucing', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: widget.path == null
              ? 'Pilih foto kucing dari galeri, opsional'
              : 'Ganti foto kucing',
          child: InkWell(
            onTap: _picking || !widget.enabled ? null : _pick,
            borderRadius: BorderRadius.circular(20),
            child: Ink(
              height: 156,
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.secondaryContainer.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: widget.path == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              size: 32,
                              color: colors.primary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _picking
                                  ? 'Membuka galeri…'
                                  : 'Pilih foto dari galeri',
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Opsional',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        )
                      : Image.file(
                          File(widget.path!),
                          fit: BoxFit.cover,
                          semanticLabel: 'Foto kucing yang dipilih',
                          errorBuilder: (_, _, _) => const Center(
                            child: Text('Foto tidak dapat ditampilkan'),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
        if (widget.path != null)
          TextButton.icon(
            onPressed: widget.enabled ? () => widget.onChanged(null) : null,
            icon: const Icon(Icons.close),
            label: const Text('Hapus foto'),
          ),
      ],
    );
  }
}

class _FormIntro extends StatelessWidget {
  const _FormIntro({required this.title, required this.description});
  final String title, description;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: Duration(milliseconds: reduced ? 0 : 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, 8 * (1 - value)),
        child: Opacity(opacity: value, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xffe2f0e8),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xff18332f),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(height: 1.35),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const CatMascot(size: 72),
          ],
        ),
      ),
    );
  }
}
