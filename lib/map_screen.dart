import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'models.dart';
import 'map_filters.dart';
import 'brand_mark.dart';

/// A map of the most recent sighting for each cat.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.cats,
    required this.onCatTap,
    required this.onAdd,
    this.sightingCatName,
    this.pickingHelpLocation = false,
    this.missionActive = false,
    this.controlsHidden = false,
    this.onControlsChanged,
    this.onCancelSelection,
    this.favoriteIds = const {},
  });

  final List<Cat> cats;
  final ValueChanged<Cat> onCatTap;
  final void Function(double latitude, double longitude) onAdd;
  final String? sightingCatName;
  final bool pickingHelpLocation;
  final bool missionActive;
  final bool controlsHidden;
  final ValueChanged<bool>? onControlsChanged;
  final VoidCallback? onCancelSelection;
  final Set<String> favoriteIds;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _initialCenter = LatLng(-7.2793, 112.7961);
  final MapController _controller = MapController();
  bool _mapReady = false;
  bool _locating = false;
  bool _tileError = false;
  bool _tilesLoaded = false;
  Timer? _tileTimeout;
  int _tileGeneration = 0;
  final _search = TextEditingController();
  MapFilters _filters = const MapFilters();
  DateTime _filterTime = DateTime.now();

  void _clearFilters() {
    _search.clear();
    setState(() {
      _filters = const MapFilters();
      _filterTime = DateTime.now();
    });
  }

  void _searchHere() {
    if (!_mapReady) return;
    setState(() {
      _filters = MapFilters(
        query: _filters.query,
        window: _filters.window,
        favoritesOnly: _filters.favoritesOnly,
        radiusKm: _filters.radiusKm ?? 3,
        center: _controller.camera.center,
      );
      _filterTime = DateTime.now();
    });
  }

  Future<void> _showFilters() async {
    var window = _filters.window;
    var radius = _filters.radiusKm;
    var favorites = _filters.favoritesOnly;
    final result = await showModalBottomSheet<MapFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cari teman kecilmu',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Filter berlaku pada kucing yang sudah dimuat. Lokasi adalah laporan terakhir, bukan posisi langsung.',
              ),
              const SizedBox(height: 24),
              Text(
                'Terakhir terlihat',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final item in SightingWindow.values)
                    ChoiceChip(
                      label: Text(switch (item) {
                        SightingWindow.all => 'Kapan saja',
                        SightingWindow.day => '24 jam',
                        SightingWindow.week => '7 hari',
                      }),
                      selected: window == item,
                      onSelected: (_) => update(() => window = item),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Radius area',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final km in <double?>[null, 1, 3, 5])
                    ChoiceChip(
                      label: Text(
                        km == null ? 'Semua jarak' : '${km.toInt()} km',
                      ),
                      selected: radius == km,
                      onSelected: (_) => update(() => radius = km),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Dari pusat area pencarian. Saat diterapkan, pusat area memakai titik tengah peta saat ini. Tidak memerlukan GPS.',
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hanya favorit'),
                subtitle: const Text('Kucing yang kamu simpan di akunmu.'),
                value: favorites,
                onChanged: (value) => update(() => favorites = value),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(
                  sheetContext,
                  MapFilters(
                    query: _search.text,
                    window: window,
                    favoritesOnly: favorites,
                    radiusKm: radius,
                    center: radius == null
                        ? null
                        : (_mapReady
                              ? _controller.camera.center
                              : _initialCenter),
                  ),
                ),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
                child: const Text('Terapkan filter'),
              ),
              TextButton(
                onPressed: () {
                  _search.clear();
                  Navigator.pop(sheetContext, const MapFilters());
                },
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Reset semua filter'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _filters = result;
        _filterTime = DateTime.now();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _watchTiles();
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cats, widget.cats)) {
      _filterTime = DateTime.now();
    }
  }

  void _watchTiles() {
    _tileTimeout?.cancel();
    _tileTimeout = Timer(const Duration(seconds: 15), () {
      if (mounted && !_tilesLoaded) setState(() => _tileError = true);
    });
  }

  void _onTileRendered(int generation) {
    if (_tilesLoaded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _tileGeneration && !_tilesLoaded) {
        _tileTimeout?.cancel();
        setState(() {
          _tilesLoaded = true;
          _tileError = false;
        });
      }
    });
  }

  Future<void> _goToCurrentLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _message(
          'Aktifkan layanan lokasi di pengaturan perangkat, lalu coba lagi.',
        );
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _message(
          'Izin lokasi ditolak permanen. Aktifkan izin PawMap di pengaturan aplikasi.',
        );
        return;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        _message('Izinkan akses lokasi untuk melihat posisimu di peta.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted) {
        _controller.move(LatLng(position.latitude, position.longitude), 16);
      }
    } catch (_) {
      _message('Lokasi belum bisa ditemukan. Periksa GPS lalu coba lagi.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _onTileError(int generation) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _tileGeneration && !_tileError) {
        setState(() => _tileError = true);
      }
    });
  }

  void _retryTiles() => setState(() {
    _tileGeneration++;
    _tileError = false;
    _tilesLoaded = false;
    _watchTiles();
  });

  Sighting? _latest(Cat cat) {
    if (cat.sightings.isEmpty) return null;
    return cat.sightings.reduce((a, b) => a.seenAt.isAfter(b.seenAt) ? a : b);
  }

  @override
  void dispose() {
    _tileTimeout?.cancel();
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final compact =
        MediaQuery.sizeOf(context).height < 650 &&
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final controlsHidden =
        widget.controlsHidden && widget.sightingCatName == null;
    final tileGeneration = _tileGeneration;
    final visibleCats = _filters.apply(
      widget.cats,
      now: _filterTime,
      favoriteIds: widget.favoriteIds,
    );

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: 15,
                minZoom: 3,
                maxZoom: 19,
                onTap: (_, _) {
                  FocusScope.of(context).unfocus();
                  if (widget.sightingCatName == null && !controlsHidden) {
                    widget.onControlsChanged?.call(true);
                  }
                },
                onMapReady: () => setState(() => _mapReady = true),
              ),
              children: [
                TileLayer(
                  key: ValueKey(_tileGeneration),
                  tileBuilder: (context, tileWidget, tile) {
                    if (tile.imageInfo != null && !tile.loadError) {
                      _onTileRendered(tileGeneration);
                    }
                    return tileWidget;
                  },
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  errorTileCallback: (_, _, _) => _onTileError(tileGeneration),
                  userAgentPackageName: 'app.pawmap.mobile',
                ),
                MarkerLayer(
                  markers: visibleCats.map((cat) {
                    final sighting = _latest(cat)!;
                    return Marker(
                      point: LatLng(sighting.latitude, sighting.longitude),
                      width: 64,
                      height: 70,
                      alignment: Alignment.topCenter,
                      child: _CatMarker(
                        label: cat.name,
                        onTap: () => widget.onCatTap(cat),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          if (!_tilesLoaded && !_tileError)
            const Center(
              child: IgnorePointer(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Flexible(child: Text('Memuat peta…')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // The reticle makes it clear which coordinate the add button uses.
          if (!controlsHidden)
            const Center(
              child: IgnorePointer(
                child: Icon(Icons.add, color: Color(0xBB18332F), size: 23),
              ),
            ),
          if (controlsHidden)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: IconButton.filledTonal(
                    tooltip: 'Tampilkan kontrol peta',
                    onPressed: () => widget.onControlsChanged?.call(false),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: const Color(0xF2F9FCF9),
                    ),
                    icon: Badge(
                      isLabelVisible: _filters.isActive,
                      child: const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
              ),
            )
          else
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Material(
                          color: const Color(0xF2F9FCF9),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const BrandMark(size: 30),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _search,
                                        onChanged: (query) => setState(
                                          () => _filters = _filters.copyWith(
                                            query: query,
                                          ),
                                        ),
                                        textInputAction: TextInputAction.search,
                                        onSubmitted: (_) =>
                                            FocusScope.of(context).unfocus(),
                                        decoration: InputDecoration(
                                          hintText: 'Nama atau ciri kucing',
                                          labelText: 'Cari kucing',
                                          isDense: true,
                                          border: InputBorder.none,
                                          suffixIcon: _search.text.isEmpty
                                              ? null
                                              : IconButton(
                                                  tooltip: 'Hapus pencarian',
                                                  onPressed: () {
                                                    _search.clear();
                                                    setState(
                                                      () => _filters = _filters
                                                          .copyWith(query: ''),
                                                    );
                                                  },
                                                  icon: const Icon(Icons.close),
                                                ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Filter peta',
                                      onPressed: _showFilters,
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                        minWidth: 48,
                                      ),
                                      icon: Badge(
                                        isLabelVisible: _filters.isActive,
                                        child: const Icon(Icons.tune_rounded),
                                      ),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 0,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    FilterChip(
                                      label: const Text('Favorit'),
                                      avatar: const Icon(
                                        Icons.favorite_outline_rounded,
                                        size: 18,
                                      ),
                                      selected: _filters.favoritesOnly,
                                      onSelected: (selected) => setState(
                                        () => _filters = _filters.copyWith(
                                          favoritesOnly: selected,
                                        ),
                                      ),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.padded,
                                    ),
                                    TextButton.icon(
                                      onPressed: !_mapReady
                                          ? null
                                          : () {
                                              _searchHere();
                                              if (widget.sightingCatName ==
                                                  null) {
                                                widget.onControlsChanged?.call(
                                                  true,
                                                );
                                              }
                                            },
                                      icon: const Icon(
                                        Icons.center_focus_strong_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Cari di area ini'),
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_filters.radiusKm != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '${_filters.radiusKm!.toInt()} km dari pusat area pencarian',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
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
              ),
            ),
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_tileError)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Material(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.wifi_off_rounded,
                                      color: colors.onErrorContainer,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Sebagian peta belum termuat. Periksa koneksi.',
                                        style: TextStyle(
                                          color: colors.onErrorContainer,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _retryTiles,
                                      child: const Text('Coba lagi'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Material(
                            color: Colors.white,
                            elevation: 2,
                            borderRadius: BorderRadius.circular(16),
                            child: IconButton(
                              tooltip: 'Lihat lokasi saya',
                              onPressed: _mapReady && !_locating
                                  ? _goToCurrentLocation
                                  : null,
                              icon: _locating
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.my_location_rounded),
                            ),
                          ),
                        ),
                        if (!controlsHidden) const SizedBox(height: 12),
                        if (!controlsHidden)
                          Material(
                            elevation: 4,
                            shadowColor: colors.shadow.withValues(alpha: 0.18),
                            color: const Color(0xFFF9FCF9),
                            borderRadius: BorderRadius.circular(24),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.pets_rounded,
                                        size: 18,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${visibleCats.length} kucing ditampilkan',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (visibleCats.isEmpty &&
                                      _filters.isActive) ...[
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Belum ada kucing yang cocok pada data yang dimuat.',
                                    ),
                                    TextButton(
                                      onPressed: _clearFilters,
                                      child: const Text(
                                        'Hapus filter pencarian',
                                      ),
                                    ),
                                  ],
                                  if (widget.missionActive &&
                                      widget.sightingCatName == null)
                                    const Text(
                                      'Misi sekitar: pilih pin kucing, lalu laporkan penampakannya.',
                                    ),
                                  if (!compact ||
                                      widget.sightingCatName != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      widget.sightingCatName == null
                                          ? 'Geser peta untuk memilih lokasi pada tanda +.'
                                          : widget.pickingHelpLocation
                                          ? 'Geser peta ke tempat ${widget.sightingCatName} membutuhkan bantuan.'
                                          : 'Geser peta ke lokasi terakhir ${widget.sightingCatName} terlihat.',
                                      style: TextStyle(
                                        color: Color(0xFF526861),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: !_mapReady || !_tilesLoaded
                                        ? null
                                        : () {
                                            final center =
                                                _controller.camera.center;
                                            widget.onAdd(
                                              center.latitude,
                                              center.longitude,
                                            );
                                          },
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(
                                      widget.sightingCatName == null
                                          ? 'Tambah kucing di sini'
                                          : widget.pickingHelpLocation
                                          ? 'Pilih lokasi bantuan'
                                          : 'Pilih lokasi penampakan',
                                    ),
                                    style: FilledButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      disabledForegroundColor: Color(
                                        0xFF526861,
                                      ),
                                      minimumSize: const Size.fromHeight(52),
                                      animationDuration: reducedMotion
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                    ),
                                  ),
                                  if (widget.sightingCatName != null &&
                                      widget.onCancelSelection != null)
                                    TextButton(
                                      onPressed: widget.onCancelSelection,
                                      child: const Text('Batal memilih lokasi'),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 7),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0xDFFFFFFF),
                              borderRadius: BorderRadius.all(
                                Radius.circular(4),
                              ),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              child: Text(
                                '© OpenStreetMap contributors',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF18332F),
                                ),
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
    );
  }
}

class _CatMarker extends StatefulWidget {
  const _CatMarker({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_CatMarker> createState() => _CatMarkerState();
}

class _CatMarkerState extends State<_CatMarker> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: 'Lihat profil ${widget.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedScale(
            scale: _pressed ? 0.92 : 1,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: const Size(48, 48),
                  painter: _CatFacePainter(),
                ),
                Container(
                  constraints: const BoxConstraints(maxWidth: 64),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF18332F),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CatFacePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final outline = Paint()..color = const Color(0xFFFFFFFF);
    final fill = Paint()..color = const Color(0xFF28685E);
    final face = Path()
      ..moveTo(3, 5)
      ..lineTo(14, 9)
      ..quadraticBezierTo(24, 5, 34, 9)
      ..lineTo(45, 5)
      ..lineTo(42, 21)
      ..quadraticBezierTo(44, 39, 24, 43)
      ..quadraticBezierTo(4, 39, 6, 21)
      ..close();
    canvas.drawPath(
      face,
      outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(face, fill);
    final detail = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(17, 23), 2, detail);
    canvas.drawCircle(const Offset(31, 23), 2, detail);
    canvas.drawCircle(const Offset(24, 29), 1.5, detail);
    canvas.drawLine(const Offset(21, 32), const Offset(24, 34), detail);
    canvas.drawLine(const Offset(24, 34), const Offset(27, 32), detail);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
