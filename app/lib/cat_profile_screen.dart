import 'photo_provider.dart';

import 'package:flutter/material.dart';

import 'models.dart';
import 'cat_hangout.dart';
import 'cat_mascot.dart';
import 'cat_trail_screen.dart';

/// A community cat profile and recent sightings.
class CatProfileScreen extends StatelessWidget {
  const CatProfileScreen({
    super.key,
    required this.cat,
    required this.onAddSighting,
    this.onReport,
    this.onHelp,
    this.isFavorite = false,
    this.favoriteBusy = false,
    this.onToggleFavorite,
  });

  final Cat cat;
  final VoidCallback onAddSighting;
  final VoidCallback? onReport;
  final VoidCallback? onHelp;
  final bool isFavorite;
  final bool favoriteBusy;
  final VoidCallback? onToggleFavorite;

  String _date(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = date.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}, '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final sightings = [...cat.sightings]
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: const Color(0xfff7faf7),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: const Color(0xfff7faf7),
              title: const Text('Profil kucing'),
              actions: [
                if (onToggleFavorite != null)
                  Semantics(
                    toggled: isFavorite,
                    child: IconButton(
                      tooltip: favoriteBusy
                          ? 'Menyimpan favorit'
                          : isFavorite
                          ? 'Hapus dari favorit'
                          : 'Simpan ke favorit',
                      onPressed: favoriteBusy ? null : onToggleFavorite,
                      icon: favoriteBusy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : AnimatedSwitcher(
                              duration: Duration(
                                milliseconds: reduceMotion ? 0 : 180,
                              ),
                              child: Icon(
                                isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                key: ValueKey(isFavorite),
                                color: color.primary,
                              ),
                            ),
                    ),
                  ),
                const SizedBox(width: 8),
              ],
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: reduceMotion ? 1 : .96, end: 1),
                          duration: Duration(
                            milliseconds: reduceMotion ? 0 : 260,
                          ),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) =>
                              Transform.scale(scale: value, child: child),
                          child: _CatPhoto(path: cat.photoPath, name: cat.name),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          cat.name,
                          style: text.headlineMedium?.copyWith(
                            color: const Color(0xff18332f),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 19,
                              color: color.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                sightings.isEmpty
                                    ? 'Belum ada penampakan'
                                    : 'Terakhir terlihat ${_date(sightings.first.seenAt)}',
                                style: text.bodyMedium?.copyWith(
                                  color: const Color(0xff526861),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Tentang ${cat.name}',
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          cat.description.trim().isEmpty
                              ? 'Belum ada deskripsi.'
                              : cat.description,
                          style: text.bodyLarge?.copyWith(height: 1.5),
                        ),
                        if (cat.behavior.trim().isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xffe8f1e9),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.pets,
                                  color: color.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Sifat & perilaku',
                                        style: text.labelLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        cat.behavior,
                                        style: text.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onAddSighting,
                            icon: const Icon(Icons.add_location_alt_outlined),
                            label: const Text('Laporkan penampakan'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 52),
                            ),
                          ),
                        ),
                        if (onHelp != null) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: onHelp,
                              icon: const Icon(
                                Icons.volunteer_activism_outlined,
                              ),
                              label: const Text(
                                'Laporkan kucing butuh bantuan',
                                textAlign: TextAlign.center,
                              ),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 52),
                              ),
                            ),
                          ),
                        ],
                        if (onReport != null) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: onReport,
                              icon: const Icon(Icons.flag_outlined),
                              label: const Text('Laporkan data'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 52),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        CatHangoutCard(sightings: sightings),
                        const SizedBox(height: 32),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Jurnal ${cat.name}',
                                style: text.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${sightings.length}',
                              style: text.labelLarge?.copyWith(
                                color: color.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Foto dan catatan komunitas, dari penampakan terbaru. Lokasi mengikuti setiap laporan.',
                          style: text.bodySmall?.copyWith(
                            color: const Color(0xff526861),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (sightings.isNotEmpty)
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CatTrailScreen(cat: cat),
                              ),
                            ),
                            icon: const Icon(Icons.play_circle_outline_rounded),
                            label: const Text('Putar jejak'),
                          ),
                        if (sightings.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'Belum ada laporan. Bagikan penampakan pertamamu.',
                            ),
                          )
                        else
                          ...sightings.map(
                            (sighting) => Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xffdce8dd),
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: const BoxDecoration(
                                        color: Color(0xffffedc5),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.pets,
                                        size: 19,
                                        color: Color(0xff715018),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _date(sighting.seenAt),
                                            style: text.titleSmall?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${sighting.latitude.toStringAsFixed(5)}, ${sighting.longitude.toStringAsFixed(5)}',
                                            style: text.bodySmall?.copyWith(
                                              color: const Color(0xff526861),
                                            ),
                                          ),
                                          if (sighting.photoPath != null &&
                                              sighting
                                                  .photoPath!
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: Image(
                                                image: pawPhotoProvider(
                                                  sighting.photoPath!,
                                                ),
                                                width: double.infinity,
                                                height: 140,
                                                fit: BoxFit.cover,
                                                semanticLabel:
                                                    'Foto penampakan ${cat.name}',
                                                errorBuilder: (_, _, _) =>
                                                    const Text(
                                                      'Foto tidak dapat ditampilkan.',
                                                    ),
                                              ),
                                            ),
                                          ],
                                          if (sighting.note
                                              .trim()
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              sighting.note,
                                              style: text.bodyMedium,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatPhoto extends StatelessWidget {
  const _CatPhoto({required this.path, required this.name});
  final String? path;
  final String name;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: const Color(0xffc9dfce),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CatMascot(size: 88),
            const SizedBox(height: 12),
            Text(
              'Belum ada foto',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: const Color(0xff18332f)),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      image: true,
      label: path == null ? 'Belum ada foto $name' : 'Foto $name',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AspectRatio(
          aspectRatio: 1.5,
          child: path == null || path!.isEmpty
              ? placeholder
              : Image(
                  image: pawPhotoProvider(path!),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => placeholder,
                ),
        ),
      ),
    );
  }
}
