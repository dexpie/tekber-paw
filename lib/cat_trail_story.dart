import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'brand_mark.dart';
import 'models.dart';
import 'photo_provider.dart';

class CatTrailStory extends StatefulWidget {
  const CatTrailStory({
    super.key,
    required this.cat,
    required this.sightings,
    required this.weekly,
  });

  final Cat cat;
  final List<Sighting> sightings;
  final bool weekly;

  @override
  State<CatTrailStory> createState() => _CatTrailStoryState();
}

class _CatTrailStoryState extends State<CatTrailStory> {
  final _artwork = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary = _artwork.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw StateError('Preview unavailable');
      }
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final bytes = await image
          .toByteData(format: ui.ImageByteFormat.png)
          .whenComplete(image.dispose);
      if (!mounted) return;
      if (bytes == null) throw StateError('PNG unavailable');
      await const MethodChannel('app.pawmap.mobile/story').invokeMethod<void>(
        'share',
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kartu belum bisa dibagikan. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.sightings.reversed
        .map((sighting) => sighting.photoPath)
        .whereType<String>()
        .where((path) => path.isNotEmpty);
    final photo = photos.firstOrNull ?? widget.cat.photoPath;
    final spots = widget.sightings
        .map((sighting) => (sighting.latitude, sighting.longitude))
        .toSet()
        .length;
    return Scaffold(
      appBar: AppBar(title: const Text('Kartu story')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: RepaintBoundary(
                  key: _artwork,
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        return MediaQuery.withNoTextScaling(
                          child: ColoredBox(
                            color: const Color(0xff173c34),
                            child: Padding(
                              padding: EdgeInsets.all(width * .075),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      BrandMark(size: width * .10),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'PAWMAP / JEJAK KUCING',
                                            style: TextStyle(
                                              color: const Color(0xffcae0cd),
                                              fontSize: width * .036,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: width * .06),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        width * .05,
                                      ),
                                      child: _StoryPhoto(path: photo),
                                    ),
                                  ),
                                  SizedBox(height: width * .06),
                                  Text(
                                    widget.weekly
                                        ? '7 HARI TERAKHIR'
                                        : 'RIWAYAT PENAMPAKAN',
                                    style: TextStyle(
                                      color: const Color(0xfff5d38b),
                                      fontSize: width * .039,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    widget.cat.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: width * .13,
                                      height: 1.03,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  SizedBox(height: width * .04),
                                  Text(
                                    '${widget.sightings.length} penampakan · $spots titik tercatat',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: width * .049,
                                    ),
                                  ),
                                  SizedBox(height: width * .06),
                                  Text(
                                    'pawmap.web.id',
                                    style: TextStyle(
                                      color: const Color(0xffcae0cd),
                                      fontSize: width * .043,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
              FilledButton.icon(
                onPressed: _sharing ? null : _share,
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(_sharing ? 'Menyiapkan gambar…' : 'Bagikan kartu'),
              ),
          ],
        ),
      ),
    );
  }
}

class _StoryPhoto extends StatelessWidget {
  const _StoryPhoto({this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: Color(0xffdcece1),
      child: Center(
        child: Icon(Icons.pets_rounded, size: 48, color: Color(0xff28685e)),
      ),
    );
    final photo = path;
    if (photo == null || photo.isEmpty) return fallback;
    return Image(
      image: pawPhotoProvider(photo),
      fit: BoxFit.cover,
      semanticLabel: 'Foto kucing',
      frameBuilder: (_, child, frame, loaded) =>
          loaded || frame != null ? child : fallback,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
