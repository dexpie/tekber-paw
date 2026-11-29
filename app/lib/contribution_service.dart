import 'package:supabase_flutter/supabase_flutter.dart';

class Contribution {
  const Contribution({
    required this.id,
    required this.catName,
    required this.seenAt,
    required this.note,
  });

  factory Contribution.fromRow(Map<String, dynamic> row) {
    final cat = row['cats'] as Map<String, dynamic>;
    return Contribution(
      id: row['id'] as String,
      catName: cat['name'] as String,
      seenAt: DateTime.parse(row['seen_at'] as String),
      note: row['note'] as String,
    );
  }

  final String id;
  final String catName;
  final DateTime seenAt;
  final String note;
}

class ContributionService {
  const ContributionService(this._client, this.ownerId);

  static const pageSize = 30;
  static const noteLimit = 300;
  final SupabaseClient _client;
  final String ownerId;

  Future<List<Contribution>> load({required int offset}) async {
    _requireOwnerSession();
    final rows = await _client
        .from('sightings')
        .select('id, seen_at, note, cats!inner(name)')
        .eq('reported_by', ownerId)
        .order('seen_at', ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + pageSize - 1);
    _requireOwnerSession();
    return rows.map(Contribution.fromRow).toList();
  }

  Future<void> updateNote(String id, String note) async {
    _requireOwnerSession();
    final value = note.trim();
    if (value.runes.length > noteLimit) {
      throw ArgumentError.value(note, 'note', 'Catatan terlalu panjang.');
    }
    final row = await _client
        .from('sightings')
        .update({'note': value})
        .eq('id', id)
        .eq('reported_by', ownerId)
        .select('id')
        .maybeSingle();
    _requireChangedRow(row);
  }

  Future<void> delete(String id) async {
    _requireOwnerSession();
    final row = await _client
        .from('sightings')
        .delete()
        .eq('id', id)
        .eq('reported_by', ownerId)
        .select('id')
        .maybeSingle();
    _requireChangedRow(row);
  }

  void _requireOwnerSession() {
    if (_client.auth.currentUser?.id != ownerId) {
      throw const ContributionAccessDenied();
    }
  }

  void _requireChangedRow(Map<String, dynamic>? row) {
    _requireOwnerSession();
    if (row == null) throw const ContributionAccessDenied();
  }
}

class ContributionAccessDenied implements Exception {
  const ContributionAccessDenied();
}
