import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'models.dart';

typedef Hangout = ({LatLng center, int hour, int reports, int days});

const _radiusMeters = 150.0;

Hangout? findHangout(List<Sighting> sightings, DateTime now) {
  final cutoff = now.subtract(const Duration(days: 60));
  final recent = [
    for (final sighting in sightings)
      if (!sighting.seenAt.isBefore(cutoff) && !sighting.seenAt.isAfter(now))
        (
          time: sighting.seenAt.toLocal(),
          point: LatLng(sighting.latitude, sighting.longitude),
        ),
  ]..sort((a, b) => b.time.compareTo(a.time));

  const distance = Distance(roundResult: false);
  Hangout? best;
  for (final anchor in recent) {
    final nearby = recent
        .where(
          (entry) =>
              distance.distance(anchor.point, entry.point) <= _radiusMeters,
        )
        .toList();
    for (final hour in [anchor.time.hour, (anchor.time.hour - 1) % 24]) {
      final matches = nearby.where(
        (entry) => (entry.time.hour - hour) % 24 < 2,
      );
      final days = matches
          .map((entry) => DateUtils.dateOnly(entry.time))
          .toSet();
      if (days.length < 3) continue;
      final reports = matches.length;
      if (best == null ||
          days.length > best.days ||
          (days.length == best.days && reports > best.reports)) {
        best = (
          center: anchor.point,
          hour: hour,
          reports: reports,
          days: days.length,
        );
      }
    }
  }
  return best;
}

class CatHangoutCard extends StatelessWidget {
  const CatHangoutCard({super.key, required this.sightings});

  final List<Sighting> sightings;

  @override
  Widget build(BuildContext context) {
    final hangout = findHangout(sightings, DateTime.now());
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final text = theme.textTheme;
    final time = hangout == null
        ? null
        : '${_hour(hangout.hour)}–${_hour((hangout.hour + 2) % 24)}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pets, color: color.onPrimaryContainer),
                const SizedBox(width: 10),
                Expanded(child: Text('Jam Nongkrong', style: text.titleMedium)),
              ],
            ),
            const SizedBox(height: 8),
            if (hangout == null)
              const Text(
                'Pola muncul setelah ada laporan di area dan jam yang mirip '
                'pada 3 hari berbeda dalam 60 hari terakhir.',
              )
            else ...[
              Text(time!, style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${hangout.reports} laporan · ${hangout.days} hari berbeda\n'
                'Dari laporan terbaru dalam 60 hari terakhir, waktu perangkat.',
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () => _showArea(context, hangout, time),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Lihat area di peta'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _hour(int hour) => '${hour.toString().padLeft(2, '0')}.00';

  void _showArea(BuildContext context, Hangout hangout, String time) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final color = Theme.of(context).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Area nongkrong',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text('$time · ${hangout.reports} laporan'),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 220,
                    child: Stack(
                      children: [
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: hangout.center,
                            initialZoom: 16,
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
                            CircleLayer(
                              circles: [
                                CircleMarker(
                                  point: hangout.center,
                                  radius: _radiusMeters,
                                  useRadiusInMeter: true,
                                  color: color.primary.withValues(alpha: .2),
                                  borderColor: color.primary,
                                  borderStrokeWidth: 2,
                                ),
                              ],
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: hangout.center,
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: .55, end: 1),
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 360),
                                    curve: Curves.easeOutBack,
                                    builder: (_, scale, child) =>
                                        Transform.scale(
                                          scale: scale,
                                          child: child,
                                        ),
                                    child: Icon(
                                      Icons.pets,
                                      color: color.primary,
                                      size: 30,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Positioned(
                          right: 6,
                          bottom: 6,
                          child: ColoredBox(
                            color: Color(0xEEFFFFFF),
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Text(
                                '© OpenStreetMap contributors',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Lingkaran menunjukkan area dari laporan sebelumnya.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
