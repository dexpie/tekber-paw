import 'dart:io';

import 'package:mime/mime.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'add_cat_screen.dart';
import 'models.dart';

/// Community data stored in Supabase. Storage paths are kept private to this
/// repository and exposed as public image URLs to the existing presentation.
class PawMapRepository {
  PawMapRepository(this.client);

  final SupabaseClient client;
  String? get authenticatedUserId => client.auth.currentUser?.id;
  static const _bucket = 'cat-photos';
  static const _maxPhotoBytes = 5 * 1024 * 1024;
  static const _favoriteTimeout = Duration(seconds: 20);
  static const _select =
      'id,name,description,behavior,photo_path,'
      'sighting_count:sightings(count),'
      'recent_sightings:sightings(latitude,longitude,seen_at,note,photo_path)';

  String? _photoUrl(String? path) =>
      path == null ? null : client.storage.from(_bucket).getPublicUrl(path);

  Cat _cat(Map<String, dynamic> row) => Cat(
    id: row['id'] as String,
    name: row['name'] as String,
    description: row['description'] as String,
    behavior: row['behavior'] as String,
    photoPath: _photoUrl(row['photo_path'] as String?),
    totalSightings: (row['sighting_count'] as List<dynamic>).isEmpty
        ? 0
        : ((row['sighting_count'] as List<dynamic>).first['count'] as num)
              .toInt(),
    sightings: (row['recent_sightings'] as List<dynamic>).map((value) {
      final item = value as Map<String, dynamic>;
      return Sighting(
        latitude: (item['latitude'] as num).toDouble(),
        longitude: (item['longitude'] as num).toDouble(),
        seenAt: DateTime.parse(item['seen_at'] as String),
        note: item['note'] as String,
        photoPath: _photoUrl(item['photo_path'] as String?),
      );
    }).toList(),
  );

  /// Loads at most 200 newest cats and 30 recent sightings per cat.
  Future<List<Cat>> loadCats({int limit = 200}) async {
    if (limit < 1 || limit > 200) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 200');
    }
    // shortcut: only the latest 30 sightings are loaded; paginate histories
    // when the community grows.
    final rows = await client
        .from('cats')
        .select(_select)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit)
        .order('seen_at', referencedTable: 'recent_sightings', ascending: false)
        .limit(30, referencedTable: 'recent_sightings');
    return rows.map(_cat).toList();
  }

  void _requireFavoriteUser(String userId) {
    if (userId.isEmpty || authenticatedUserId != userId) {
      throw StateError('Masuk untuk mengelola kucing favorit.');
    }
  }

  /// Private IDs, newest save first. Pagination avoids the API's row cap.
  Future<List<String>> loadFavoriteIds(String userId) async {
    _requireFavoriteUser(userId);
    const pageSize = 500;
    final ids = <String>[];
    for (var offset = 0; ; offset += pageSize) {
      _requireFavoriteUser(userId);
      final rows = await client
          .from('cat_favorites')
          .select('cat_id')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .order('cat_id', ascending: true)
          .range(offset, offset + pageSize - 1)
          .timeout(_favoriteTimeout);
      _requireFavoriteUser(userId);
      ids.addAll(rows.map((row) => row['cat_id'] as String));
      if (rows.length < pageSize) break;
    }
    return ids.toSet().toList();
  }

  /// Fetches specific public profiles, including cats older than [loadCats].
  /// Bounded batches avoid long URLs; results retain the requested ID order.
  Future<List<Cat>> loadCatsByIds(Iterable<String> ids) async {
    final requested = ids.toSet().toList();
    final cats = <String, Cat>{};
    const batchSize = 100;
    for (var offset = 0; offset < requested.length; offset += batchSize) {
      final end = (offset + batchSize).clamp(0, requested.length);
      final rows = await client
          .from('cats')
          .select(_select)
          .inFilter('id', requested.sublist(offset, end))
          .order(
            'seen_at',
            referencedTable: 'recent_sightings',
            ascending: false,
          )
          .limit(30, referencedTable: 'recent_sightings')
          .timeout(_favoriteTimeout);
      for (final row in rows) {
        final cat = _cat(row);
        cats[cat.id] = cat;
      }
    }
    return [for (final id in requested) ?cats[id]];
  }

  /// INSERT ... ON CONFLICT DO NOTHING preserves the original save time and
  /// requires no UPDATE privilege. Retrying a completed request is safe.
  Future<void> addFavorite(String userId, String catId) async {
    _requireFavoriteUser(userId);
    await client
        .from('cat_favorites')
        .upsert(
          {'user_id': userId, 'cat_id': catId},
          onConflict: 'user_id,cat_id',
          ignoreDuplicates: true,
        )
        .timeout(_favoriteTimeout);
    _requireFavoriteUser(userId);
  }

  /// The explicit owner filter supplements RLS; repeated deletion is safe.
  Future<void> removeFavorite(String userId, String catId) async {
    _requireFavoriteUser(userId);
    await client
        .from('cat_favorites')
        .delete()
        .eq('user_id', userId)
        .eq('cat_id', catId)
        .timeout(_favoriteTimeout);
    _requireFavoriteUser(userId);
  }

  /// Creates the profile and first sighting in a single database transaction.
  Future<Cat> createCat(CatDraft draft, {String? requestId}) async {
    final idempotencyKey = requestId ?? const Uuid().v4();
    final photo = await _upload(draft.imagePath, idempotencyKey);
    late final String id;
    try {
      id =
          await client.rpc(
                'create_cat_with_sighting',
                params: {
                  'p_name': draft.name.trim(),
                  'p_description': draft.description.trim(),
                  'p_behavior': draft.behavior.trim(),
                  'p_photo_path': photo?.path,
                  'p_latitude': draft.latitude,
                  'p_longitude': draft.longitude,
                  'p_note': '',
                  'p_request_id': idempotencyKey,
                },
              )
              as String;
    } on PostgrestException catch (error) {
      await _cleanupRejected(photo, error);
      rethrow;
    }
    // If the subsequent read fails the write may already be committed: never
    // remove its photo, or retry the insert automatically.
    final row = await client
        .from('cats')
        .select(_select)
        .eq('id', id)
        .order('seen_at', referencedTable: 'recent_sightings', ascending: false)
        .limit(30, referencedTable: 'recent_sightings')
        .single();
    return _cat(row);
  }

  Future<void> addSighting(
    String catId,
    SightingDraft draft, {
    String? requestId,
  }) async {
    final idempotencyKey = requestId ?? const Uuid().v4();
    final photo = await _upload(draft.imagePath, idempotencyKey);
    try {
      await client.from('sightings').insert({
        'id': idempotencyKey,
        'cat_id': catId,
        'latitude': draft.latitude,
        'longitude': draft.longitude,
        'note': draft.note.trim(),
        'photo_path': photo?.path,
      });
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        final user = client.auth.currentUser;
        if (user != null) {
          final existing = await client
              .from('sightings')
              .select('id')
              .eq('id', idempotencyKey)
              .eq('reported_by', user.id)
              .eq('cat_id', catId)
              .maybeSingle();
          if (existing != null) return;
        }
      }
      await _cleanupRejected(photo, error);
      rethrow;
    }
  }

  Future<void> reportCat(String catId, String reason, String details) async {
    if (client.auth.currentUser == null) {
      throw StateError('Masuk untuk melaporkan profil.');
    }
    if (!const {'location', 'duplicate', 'photo', 'other'}.contains(reason)) {
      throw const FormatException('Pilih alasan laporan yang tersedia.');
    }
    final trimmedDetails = details.trim();
    if (trimmedDetails.runes.length > 1000) {
      throw const FormatException('Detail laporan maksimal 1000 karakter.');
    }
    try {
      await client.from('cat_reports').insert({
        'cat_id': catId,
        'reason': reason,
        'details': trimmedDetails,
      });
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        throw const FormatException(
          'Kamu sudah melaporkan profil ini. Laporanmu sudah tercatat.',
        );
      }
      rethrow;
    }
  }

  Future<({String path, bool uploaded})?> _upload(
    String? localPath,
    String requestId,
  ) async {
    if (localPath == null || localPath.isEmpty) return null;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Login diperlukan untuk mengunggah foto.');
    }
    final file = File(localPath);
    if (await file.length() > _maxPhotoBytes) {
      throw const FormatException('Ukuran foto maksimal 5 MB.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > _maxPhotoBytes) {
      throw const FormatException('Ukuran foto harus antara 1 byte dan 5 MB.');
    }
    final mime = lookupMimeType('', headerBytes: bytes);
    final extension = switch (mime) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException('Gunakan foto JPG, PNG, atau WebP.'),
    };
    final path = '${user.id}/$requestId.$extension';
    var uploaded = true;
    try {
      await client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
    } on StorageException catch (error) {
      if (error.statusCode != '409') rethrow;
      uploaded = false;
    }
    return (path: path, uploaded: uploaded);
  }

  Future<void> _cleanupRejected(
    ({String path, bool uploaded})? photo,
    PostgrestException error,
  ) async {
    // An SQLSTATE error means the transaction was rejected. A network failure
    // or gateway error can be ambiguous and must not delete a committed photo.
    if (photo == null ||
        !photo.uploaded ||
        !RegExp(r'^[0-9A-Z]{5}$').hasMatch(error.code ?? '')) {
      return;
    }
    try {
      await client.storage.from(_bucket).remove([photo.path]);
    } catch (_) {
      // Preserve the original database error if storage cleanup fails.
    }
  }
}
