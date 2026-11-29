import 'package:supabase_flutter/supabase_flutter.dart';

/// Aggregate-only admin API. Authorization is checked again inside each RPC.
class AdminService {
  AdminService(this.client);

  final SupabaseClient client;
  static const _timeout = Duration(seconds: 20);
  static const statKeys = {
    'signups_total',
    'signups_confirmed',
    'signups_today',
    'signups_7d',
    'cats_total',
    'sightings_total',
    'reports_total',
    'reports_open',
  };

  Future<bool> isAdmin() async {
    final identity = client.auth.currentUser?.id;
    if (identity == null) return false;
    final result = await client.rpc('is_pawmap_admin').timeout(_timeout);
    if (client.auth.currentUser?.id != identity) return false;
    if (result is! bool) {
      throw const FormatException('Respons akses admin belum valid.');
    }
    return result;
  }

  Future<Map<String, int>> loadStats() async {
    final identity = client.auth.currentUser?.id;
    if (identity == null) {
      throw StateError('Masuk untuk membuka ringkasan admin.');
    }
    final result = await client.rpc('get_pawmap_admin_stats').timeout(_timeout);
    if (client.auth.currentUser?.id != identity) {
      throw StateError('Sesi berubah. Buka kembali ringkasan admin.');
    }
    if (result is! Map) {
      throw const FormatException('Ringkasan admin belum valid.');
    }
    final stats = <String, int>{};
    for (final key in statKeys) {
      final value = result[key];
      if (value is! num ||
          !value.isFinite ||
          value < 0 ||
          value != value.toInt()) {
        throw const FormatException('Ringkasan admin belum valid.');
      }
      stats[key] = value.toInt();
    }
    return Map.unmodifiable(stats);
  }

  Future<String> enqueueNotification({
    required String title,
    required String body,
    String audience = 'self',
  }) async {
    final identity = client.auth.currentUser?.id;
    if (identity == null) {
      throw StateError('Masuk untuk mengantrekan notifikasi.');
    }
    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    if (cleanTitle.isEmpty ||
        cleanTitle.runes.length > 80 ||
        cleanBody.isEmpty ||
        cleanBody.runes.length > 500 ||
        !const {'self', 'all'}.contains(audience)) {
      throw const FormatException(
        'Periksa judul, pesan, dan tujuan notifikasi.',
      );
    }
    final result = await client
        .rpc(
          'enqueue_admin_notification',
          params: {
            'title': cleanTitle,
            'body': cleanBody,
            'audience': audience,
          },
        )
        .timeout(_timeout);
    if (client.auth.currentUser?.id != identity) {
      throw StateError('Sesi berubah. Periksa riwayat sebelum mencoba lagi.');
    }
    if (result is! String || result.isEmpty) {
      throw const FormatException('Respons antrean belum valid.');
    }
    return result;
  }

  Future<List<AdminBroadcast>> loadBroadcasts() async {
    final identity = client.auth.currentUser?.id;
    if (identity == null) throw StateError('Masuk untuk membaca riwayat.');
    final result = await client
        .rpc('list_pawmap_admin_broadcasts')
        .timeout(_timeout);
    if (client.auth.currentUser?.id != identity) {
      throw StateError('Sesi berubah. Buka kembali ringkasan admin.');
    }
    if (result is! List) throw const FormatException('Riwayat belum valid.');
    return List.unmodifiable(
      result.map((row) => AdminBroadcast.fromJson(row as Map)),
    );
  }
}

class AdminBroadcast {
  const AdminBroadcast({
    required this.title,
    required this.body,
    required this.audience,
    required this.status,
    required this.createdAt,
    required this.recipients,
    required this.sent,
    required this.failed,
  });

  final String title, body, audience, status;
  final DateTime createdAt;
  final int recipients, sent, failed;

  factory AdminBroadcast.fromJson(Map row) => AdminBroadcast(
    title: row['title'] as String,
    body: row['body'] as String,
    audience: row['audience'] as String,
    status: row['status'] as String,
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    recipients: (row['recipients_count'] as num).toInt(),
    sent: (row['sent_count'] as num).toInt(),
    failed: (row['failed_count'] as num).toInt(),
  );
}
