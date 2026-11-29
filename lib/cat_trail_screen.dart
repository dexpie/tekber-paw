import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'cat_trail_story.dart';
import 'models.dart';
import 'photo_provider.dart';

class CatTrailScreen extends StatefulWidget {
  const CatTrailScreen({super.key, required this.cat});

  final Cat cat;

  @override
  State<CatTrailScreen> createState() => _CatTrailScreenState();
}

class _CatTrailScreenState extends State<CatTrailScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _sightings = [...widget.cat.sightings]
    ..sort((a, b) => a.seenAt.compareTo(b.seenAt));
  final _map = MapController();
  late final _camera = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  )..addListener(_moveCamera);
  LatLng? _start;
  LatLng? _end;
  Timer? _playback;
  int _index = 0;
  bool _mapReady = false;

  LatLng _point(Sighting sighting) =>
      LatLng(sighting.latitude, sighting.longitude);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _playback != null) {
      setState(_pause);
    }
  }

  void _moveCamera() {
    final start = _start!;
    final end = _end!;
    final progress = Curves.easeInOutCubic.transform(_camera.value);
    _map.move(
      LatLng(
        lerpDouble(start.latitude, end.latitude, progress)!,
        lerpDouble(start.longitude, end.longitude, progress)!,
      ),
      16,
    );
  }

  void _pause() {
    _playback?.cancel();
    _playback = null;
  }

  void _select(int index, {bool manual = true}) {
    setState(() {
      if (manual) _pause();
      _index = index;
    });
    if (!_mapReady) return;
    _camera.stop();
    final start = _map.camera.center;
    final end = _point(_sightings[index]);
    if (MediaQuery.disableAnimationsOf(context) ||
        const Distance().distance(start, end) > 5000 ||
        (start.longitude - end.longitude).abs() > 180) {
      _map.move(end, 16);
      return;
    }
    _start = start;
    _end = end;
    _camera.forward(from: 0);
  }

  void _togglePlayback() {
    if (_playback != null) {
      setState(_pause);
      return;
    }
    if (_index == _sightings.length - 1) _select(0);
    setState(() {
      _playback = Timer.periodic(const Duration(milliseconds: 2800), (_) {
        if (!mounted) return;
        if (ModalRoute.of(context)?.isCurrent != true) {
          setState(_pause);
          return;
        }
        _select(_index + 1, manual: false);
        if (_index == _sightings.length - 1) setState(_pause);
      });
    });
  }

  void _openStory() {
    setState(_pause);
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 7));
    final recent = _sightings
        .where(
          (entry) =>
              !entry.seenAt.isBefore(cutoff) && !entry.seenAt.isAfter(now),
        )
        .toList();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CatTrailStory(
          cat: widget.cat,
          sightings: recent.isEmpty ? _sightings : recent,
          weekly: recent.isNotEmpty,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pause();
    _camera.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_sightings.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Jejak Kucing')),
        body: const Center(child: Text('Belum ada penampakan untuk diputar.')),
      );
    }
    final sighting = _sightings[_index];
    final local = sighting.seenAt.toLocal();
    final date = MaterialLocalizations.of(context).formatShortDate(local);
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: true,
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jejak Kucing'),
        actions: [
          IconButton(
            tooltip: 'Buat kartu story',
            onPressed: _openStory,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              widget.cat.name,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Putar ulang titik penampakan yang dilaporkan komunitas.',
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 245,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter: _point(_sightings.first),
                          initialZoom: 16,
                          onMapReady: () => _mapReady = true,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'app.pawmap.mobile',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _point(sighting),
                                width: 48,
                                height: 48,
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xff28685e),
                                  size: 44,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Positioned(
                      right: 6,
                      bottom: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Color(0xEEFFFFFF)),
                        child: Padding(
                          padding: EdgeInsets.all(4),
                          child: Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_sightings.length > 1)
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: _playback == null ? 'Putar jejak' : 'Jeda jejak',
                    onPressed: _togglePlayback,
                    icon: Icon(
                      _playback == null ? Icons.play_arrow : Icons.pause,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _index.toDouble(),
                      max: (_sightings.length - 1).toDouble(),
                      divisions: _sightings.length - 1,
                      label: '${_index + 1} / ${_sightings.length}',
                      semanticFormatterCallback: (value) =>
                          'Penampakan ${value.round() + 1} dari ${_sightings.length}',
                      onChanged: (value) => _select(value.round()),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: Duration(milliseconds: reduceMotion ? 0 : 200),
              child: Card(
                key: ValueKey(_index),
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Penampakan ${_index + 1} dari ${_sightings.length}',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$date · $time',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('Sumber: laporan komunitas'),
                      if (sighting.photoPath?.isNotEmpty == true) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image(
                            image: pawPhotoProvider(sighting.photoPath!),
                            height: 160,
                            fit: BoxFit.cover,
                            semanticLabel: 'Foto penampakan ${widget.cat.name}',
                            errorBuilder: (_, _, _) =>
                                const Text('Foto belum bisa dimuat.'),
                          ),
                        ),
                      ],
                      if (sighting.note.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(sighting.note),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: _openStory,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Lihat kartu story'),
            ),
          ],
        ),
      ),
    );
  }
}
