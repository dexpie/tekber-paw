import 'photo_provider.dart';

import 'package:flutter/material.dart';

import 'cat_mascot.dart';
import 'models.dart';

/// A community journal of the currently loaded sightings.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({
    super.key,
    required this.cats,
    required this.onCatTap,
    required this.onExplore,
    this.favoriteIds = const {},
    this.isSignedIn = false,
    this.onSignIn,
    this.onStartMission,
    this.missionMessage,
    this.missionAction = 'Mulai misi di peta',
  });

  final List<Cat> cats;
  final ValueChanged<Cat> onCatTap;
  final VoidCallback onExplore;
  final Set<String> favoriteIds;
  final bool isSignedIn;
  final VoidCallback? onSignIn;
  final VoidCallback? onStartMission;
  final String? missionMessage;
  final String missionAction;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  bool _favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final visibleCats = _favoritesOnly
        ? widget.cats
              .where(
                (cat) =>
                    widget.isSignedIn && widget.favoriteIds.contains(cat.id),
              )
              .toList()
        : widget.cats;
    final entries = [
      for (final cat in visibleCats)
        for (final sighting in cat.sightings) _Entry(cat, sighting),
    ]..sort((a, b) => b.sighting.seenAt.compareTo(a.sighting.seenAt));
    final totalSightings = visibleCats.fold<int>(
      0,
      (total, cat) => total + cat.sightingCount,
    );
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 32),
            itemCount: entries.isEmpty ? 2 : entries.length + 1,
            itemBuilder: (context, index) {
              if (index > 0) {
                if (entries.isEmpty) {
                  if (_favoritesOnly) {
                    return _FavoriteNewsEmpty(
                      isSignedIn: widget.isSignedIn,
                      hasFavorites: widget.favoriteIds.isNotEmpty,
                      onSignIn: widget.onSignIn,
                      onExplore: widget.onExplore,
                    );
                  }
                  return _EmptyState(
                    onExplore: widget.onExplore,
                    hasRecordedSightings: totalSightings > 0,
                  );
                }
                final entry = entries[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SightingCard(
                    entry: entry,
                    onTap: () => widget.onCatTap(entry.cat),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kabar',
                              style: text.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xff183d37),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Cerita kecil dari teman berbulu.',
                              style: text.bodyMedium?.copyWith(
                                color: const Color(0xff526861),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const CatMascot(size: 66),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (widget.onStartMission != null) ...[
                    Card(
                      color: const Color(0xffffedc5),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Misi Kenali Kucing Sekitar',
                              style: text.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.missionMessage ??
                                  'Pilih kampus, taman, atau area dekatmu di peta. Kenali satu kucing yang sudah terdaftar dan bagikan penampakan terbarunya.',
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: widget.onStartMission,
                              icon: const Icon(Icons.explore_outlined),
                              label: Text(widget.missionAction),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: false,
                        label: Text('Semua'),
                        icon: Icon(Icons.explore_outlined),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text('Favorit'),
                        icon: Icon(Icons.favorite_outline_rounded),
                      ),
                    ],
                    selected: {_favoritesOnly},
                    onSelectionChanged: (value) =>
                        setState(() => _favoritesOnly = value.single),
                    style: const ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xffe4f0e8),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.bookmark_outline_rounded,
                              color: colors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _favoritesOnly
                                    ? 'Kabar dari favoritmu'
                                    : 'Jejak komunitas',
                                style: text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xff285f55),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Text(
                          _favoritesOnly
                              ? 'Penampakan dari kucing yang kamu simpan.'
                              : 'Kabar penampakan yang dibagikan lewat PawMap.',
                          style: text.bodySmall?.copyWith(
                            color: const Color(0xff526861),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _CountChip(
                              label: '${visibleCats.length} kucing',
                              icon: Icons.pets_rounded,
                            ),
                            _CountChip(
                              label: '$totalSightings penampakan',
                              icon: Icons.location_on_outlined,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Penampakan terbaru',
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xff183d37),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Penampakan terbaru yang telah dimuat dari kucing yang ditampilkan.',
                    style: text.bodySmall?.copyWith(
                      color: const Color(0xff526861),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Entry {
  const _Entry(this.cat, this.sighting);
  final Cat cat;
  final Sighting sighting;
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .8),
      borderRadius: BorderRadius.circular(100),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xff28685e)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xff285f55),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.onExplore,
    required this.hasRecordedSightings,
  });
  final VoidCallback onExplore;
  final bool hasRecordedSightings;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xffdcebe2)),
    ),
    child: Column(
      children: [
        const CatMascot(size: 102),
        const SizedBox(height: 10),
        Text(
          hasRecordedSightings
              ? 'Kabar belum dapat ditampilkan'
              : 'Belum ada kabar kucing',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff183d37),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          hasRecordedSightings
              ? 'Lihat profil kucing di peta untuk melihat detailnya.'
              : 'Temukan dan catat kucing pertamamu lewat peta.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: const Color(0xff526861)),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onExplore,
          icon: const Icon(Icons.map_outlined),
          label: const Text('Buka peta'),
        ),
      ],
    ),
  );
}

class _SightingCard extends StatelessWidget {
  const _SightingCard({required this.entry, required this.onTap});
  final _Entry entry;
  final VoidCallback onTap;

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
    return '${local.day} ${months[local.month - 1]} ${local.year} • ${local.hour.toString().padLeft(2, '0')}.${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final sighting = entry.sighting;
    final photo = sighting.photoPath ?? entry.cat.photoPath;
    final text = Theme.of(context).textTheme;
    final note = sighting.note.trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xffe4eee8)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox.square(
                  dimension: 64,
                  child: photo == null
                      ? const _PhotoFallback()
                      : Image(
                          image: pawPhotoProvider(photo),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const _PhotoFallback(),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.cat.name,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xff183d37),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _date(sighting.seenAt),
                      style: text.bodySmall?.copyWith(
                        color: const Color(0xff526861),
                      ),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        note,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xff344b45),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Lihat profil',
                      style: text.labelLarge?.copyWith(
                        color: const Color(0xff28685e),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xff6f8a80)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xffe4f0e8),
    child: Center(
      child: Icon(Icons.pets_rounded, color: Color(0xff28685e), size: 26),
    ),
  );
}

class _FavoriteNewsEmpty extends StatelessWidget {
  const _FavoriteNewsEmpty({
    required this.isSignedIn,
    required this.hasFavorites,
    required this.onExplore,
    this.onSignIn,
  });
  final bool isSignedIn, hasFavorites;
  final VoidCallback onExplore;
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xffdcebe2)),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        const CatMascot(size: 96, animate: false),
        const SizedBox(height: 18),
        Text(
          !isSignedIn
              ? 'Kabar untuk teman favoritmu'
              : hasFavorites
              ? 'Belum ada kabar yang dimuat'
              : 'Ikuti kucing yang kamu kenal',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff18332f),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          !isSignedIn
              ? 'Masuk dan simpan kucing favorit agar kabarnya mudah ditemukan lagi.'
              : hasFavorites
              ? 'Penampakan terbaru dari kucing favoritmu akan muncul di sini setelah dimuat. Tarik halaman untuk memperbarui kabar.'
              : 'Tekan hati pada daftar atau profil kucing. Kabar dari kucing itu bisa kamu lihat di sini.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xff526861),
            height: 1.5,
          ),
        ),
        const SizedBox(height: 20),
        if (!isSignedIn && onSignIn != null)
          FilledButton(
            onPressed: onSignIn,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Masuk untuk mengikuti'),
          )
        else if (isSignedIn)
          FilledButton.icon(
            onPressed: onExplore,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Kenalan lewat peta'),
          ),
      ],
    ),
  );
}
