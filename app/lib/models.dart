class Cat {
  Cat({
    required this.id,
    required this.name,
    required this.description,
    required this.behavior,
    this.photoPath,
    required this.sightings,
    this.totalSightings,
  });
  final String id, name, description, behavior;
  final String? photoPath;
  final List<Sighting> sightings;
  final int? totalSightings;
  int get sightingCount => totalSightings ?? sightings.length;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'behavior': behavior,
    'photoPath': photoPath,
    'totalSightings': totalSightings,
    'sightings': sightings.map((s) => s.toJson()).toList(),
  };
  factory Cat.fromJson(Map<String, dynamic> json) => Cat(
    totalSightings: json['totalSightings'] as int?,
    id: json['id'],
    name: json['name'],
    description: json['description'],
    behavior: json['behavior'],
    photoPath: json['photoPath'],
    sightings: (json['sightings'] as List)
        .map((s) => Sighting.fromJson(s as Map<String, dynamic>))
        .toList(),
  );
}

class Sighting {
  Sighting({
    required this.latitude,
    required this.longitude,
    required this.seenAt,
    required this.note,
    this.photoPath,
  });
  final double latitude, longitude;
  final DateTime seenAt;
  final String note;
  final String? photoPath;
  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'seenAt': seenAt.toIso8601String(),
    'note': note,
    'photoPath': photoPath,
  };
  factory Sighting.fromJson(Map<String, dynamic> json) => Sighting(
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    seenAt: DateTime.parse(json['seenAt']),
    note: json['note'],
    photoPath: json['photoPath'],
  );
}
