import 'photo_provider.dart';

import 'package:flutter/material.dart';

import 'cat_mascot.dart';
import 'models.dart';

/// Public cats and the signed-in user's private favorites. Selection and navigation belong to the caller.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.cats,
    required this.onCatTap,
    required this.onExplore,
    this.favoriteIds = const {},
    this.favoriteCats = const [],
    this.busyFavoriteIds = const {},
    this.favoritesLoading = false,
    this.favoritesError,
    this.isSignedIn = false,
    this.onToggleFavorite,
    this.onSignIn,
    this.onRetryFavorites,
  });

  final List<Cat> cats;
  final ValueChanged<Cat> onCatTap;
  final VoidCallback onExplore;
  final Set<String> favoriteIds;
  final List<Cat> favoriteCats;
  final Set<String> busyFavoriteIds;
  final bool favoritesLoading;
  final String? favoritesError;
  final bool isSignedIn;
  final ValueChanged<Cat>? onToggleFavorite;
  final VoidCallback? onSignIn;
  final VoidCallback? onRetryFavorites;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  final _search = TextEditingController();
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final source = _favoritesOnly
        ? (widget.isSignedIn ? widget.favoriteCats : <Cat>[])
        : widget.cats;
    final matches = source.where((cat) {
      return cat.name.toLowerCase().contains(query) ||
          cat.description.toLowerCase().contains(query);
    }).toList();
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kucing',
                                  style: text.headlineMedium?.copyWith(
                                    color: const Color(0xff18332f),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Kenali kucing dan cerita penampakannya.',
                                  style: text.bodyMedium?.copyWith(
                                    color: const Color(0xff526861),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          const CatMascot(size: 64, animate: false),
                        ],
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          labelText: 'Cari kucing',
                          hintText: 'Nama atau ciri-ciri',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Hapus pencarian',
                                  onPressed: () => setState(_search.clear),
                                  icon: const Icon(Icons.close),
                                ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: Color(0xffdce8dd),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: Color(0xffdce8dd),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: false,
                              label: Text('Semua'),
                              icon: Icon(Icons.pets_outlined),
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
                      ),
                      const SizedBox(height: 20),
                      if (_favoritesOnly &&
                          widget.isSignedIn &&
                          widget.favoritesLoading &&
                          source.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                      if (_favoritesOnly &&
                          widget.isSignedIn &&
                          widget.favoritesError != null &&
                          source.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _FavoriteNotice(
                            title: 'Favorit belum diperbarui',
                            message: widget.favoritesError!,
                            action: 'Coba lagi',
                            onAction: widget.onRetryFavorites,
                          ),
                        ),
                      if (source.isNotEmpty)
                        Text(
                          query.isEmpty
                              ? (_favoritesOnly
                                    ? '${source.length} kucing favorit'
                                    : '${source.length} kucing ditampilkan')
                              : '${matches.length} hasil ditemukan',
                          style: text.titleSmall?.copyWith(
                            color: const Color(0xff526861),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_favoritesOnly && !widget.isSignedIn)
                SliverToBoxAdapter(
                  child: _FavoriteNotice(
                    title: 'Simpan teman kecilmu',
                    message:
                        'Masuk untuk menyimpan kucing favorit dan membuka kabarnya lagi, di perangkat mana pun.',
                    action: 'Masuk untuk menyimpan',
                    onAction: widget.onSignIn,
                    mascot: true,
                  ),
                )
              else if (_favoritesOnly &&
                  widget.favoritesLoading &&
                  source.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(48),
                    child: Center(
                      child: Semantics(
                        label: 'Memuat favorit',
                        child: const CircularProgressIndicator(),
                      ),
                    ),
                  ),
                )
              else if (_favoritesOnly &&
                  widget.favoritesError != null &&
                  source.isEmpty)
                SliverToBoxAdapter(
                  child: _FavoriteNotice(
                    title: 'Favorit belum bisa dimuat',
                    message: widget.favoritesError!,
                    action: 'Coba lagi',
                    onAction: widget.onRetryFavorites,
                  ),
                )
              else if (_favoritesOnly && source.isEmpty)
                SliverToBoxAdapter(
                  child: _FavoriteNotice(
                    title: 'Belum ada kucing favorit',
                    message:
                        'Tekan hati pada kucing yang ingin kamu ikuti. Profilnya akan tersimpan di sini, dan kabarnya bisa disaring lewat menu Kabar.',
                    action: 'Kenalan dengan kucing',
                    onAction: () => setState(() => _favoritesOnly = false),
                    mascot: true,
                  ),
                )
              else if (source.isEmpty)
                SliverToBoxAdapter(
                  child: _EmptyCollection(onExplore: widget.onExplore),
                )
              else if (matches.isEmpty)
                SliverToBoxAdapter(
                  child: _NoResults(onClear: () => setState(_search.clear)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  sliver: SliverList.separated(
                    itemCount: matches.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) => _CatCard(
                      cat: matches[index],
                      onTap: () => widget.onCatTap(matches[index]),
                      isFavorite:
                          widget.isSignedIn &&
                          widget.favoriteIds.contains(matches[index].id),
                      isBusy:
                          widget.favoritesLoading ||
                          widget.busyFavoriteIds.contains(matches[index].id),
                      onToggleFavorite: widget.onToggleFavorite == null
                          ? null
                          : () => widget.onToggleFavorite!(matches[index]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatCard extends StatelessWidget {
  const _CatCard({
    required this.cat,
    required this.onTap,
    this.isFavorite = false,
    this.isBusy = false,
    this.onToggleFavorite,
  });
  final Cat cat;
  final VoidCallback onTap;
  final bool isFavorite;
  final bool isBusy;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final latest = cat.sightings.fold<DateTime?>(null, (current, sighting) {
      return current == null || sighting.seenAt.isAfter(current)
          ? sighting.seenAt
          : current;
    });
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xffdce8dd)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox.square(
                  dimension: 88,
                  child: _Photo(path: cat.photoPath),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.name,
                      style: text.titleMedium?.copyWith(
                        color: const Color(0xff18332f),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      cat.description.trim().isEmpty
                          ? 'Belum ada deskripsi'
                          : cat.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: const Color(0xff526861),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _Meta(
                          icon: Icons.pets,
                          text: '${cat.sightingCount} penampakan',
                        ),
                        _Meta(
                          icon: Icons.schedule,
                          text: latest == null
                              ? 'Belum terlihat'
                              : _date(latest),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (onToggleFavorite != null)
                Semantics(
                  toggled: isFavorite,
                  child: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    tooltip: isBusy
                        ? 'Menyimpan favorit'
                        : isFavorite
                        ? 'Hapus ${cat.name} dari favorit'
                        : 'Simpan ${cat.name} ke favorit',
                    onPressed: isBusy ? null : onToggleFavorite,
                    color: const Color(0xff28685e),
                    icon: AnimatedSwitcher(
                      duration: Duration(
                        milliseconds: MediaQuery.disableAnimationsOf(context)
                            ? 0
                            : 180,
                      ),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: isBusy
                          ? const SizedBox.square(
                              key: ValueKey('busy'),
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_outline_rounded,
                              key: ValueKey(isFavorite),
                            ),
                    ),
                  ),
                )
              else
                const Icon(Icons.chevron_right, color: Color(0xff526861)),
            ],
          ),
        ),
      ),
    );
  }
}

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
  return 'Terakhir ${local.day} ${months[local.month - 1]} ${local.year}';
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: const Color(0xff28685e)),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: const Color(0xff526861)),
        ),
      ),
    ],
  );
}

class _Photo extends StatelessWidget {
  const _Photo({required this.path});
  final String? path;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: Color(0xffe8f1e9),
      child: Center(child: CatMascot(size: 64, animate: false)),
    );
    if (path == null || path!.isEmpty) return fallback;
    return Image(
      image: pawPhotoProvider(path!),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}

class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 40),
    child: Column(
      children: [
        const CatMascot(size: 120),
        const SizedBox(height: 20),
        Text(
          'Belum ada kucing di sini',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Temukan kucing di sekitarmu dan tambahkan penampakan pertamamu.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onExplore,
          icon: const Icon(Icons.map_outlined),
          label: const Text('Jelajahi peta'),
        ),
      ],
    ),
  );
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
    child: Column(
      children: [
        const Icon(Icons.search_off, size: 48, color: Color(0xff28685e)),
        const SizedBox(height: 16),
        Text(
          'Kucingnya belum ketemu',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Coba cari dengan nama atau ciri yang lain.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        TextButton(onPressed: onClear, child: const Text('Hapus pencarian')),
      ],
    ),
  );
}

class _FavoriteNotice extends StatelessWidget {
  const _FavoriteNotice({
    required this.title,
    required this.message,
    required this.action,
    this.onAction,
    this.mascot = false,
  });
  final String title, message, action;
  final VoidCallback? onAction;
  final bool mascot;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
    child: Column(
      children: [
        if (mascot) ...[
          const CatMascot(size: 104, animate: false),
          const SizedBox(height: 20),
        ],
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff18332f),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xff526861),
            height: 1.5,
          ),
        ),
        if (onAction != null) ...[
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onAction,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(action),
          ),
        ],
      ],
    ),
  );
}
