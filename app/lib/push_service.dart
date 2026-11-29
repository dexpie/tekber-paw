import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'push_config.dart';

class PawNotification {
  const PawNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.createdAt,
    this.catId,
    this.readAt,
  });
  final String id, userId, title, body;
  final String? catId;
  final DateTime createdAt;
  final DateTime? readAt;
  bool get isUnread => readAt == null;
  factory PawNotification.fromJson(Map<String, dynamic> row) => PawNotification(
    id: row['id'] as String,
    userId: row['user_id'] as String,
    title: row['title'] as String,
    body: row['body'] as String,
    catId: row['cat_id'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    readAt: row['read_at'] == null
        ? null
        : DateTime.parse(row['read_at'] as String),
  );
  PawNotification asRead(DateTime time) => PawNotification(
    id: id,
    userId: userId,
    title: title,
    body: body,
    catId: catId,
    createdAt: createdAt,
    readAt: readAt ?? time,
  );
}

/// Narrow seams keep permission prompts and private-account races testable.
abstract class PushMessagingGateway {
  Future<bool> initialize();
  Future<bool> permissionGranted();
  Future<bool> requestPermission();
  Future<String?> token();
  Future<Map<String, dynamic>?> initialMessage();
  Stream<String> get tokenChanges;
  Stream<Map<String, dynamic>> get foregroundMessages;
  Stream<Map<String, dynamic>> get openedMessages;
}

class FirebasePushMessaging implements PushMessagingGateway {
  String? _token;
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  @override
  Future<bool> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: pawMapFirebaseOptions);
    }
    return true;
  }

  bool _allowed(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;
  @override
  Future<bool> permissionGranted() async =>
      _allowed(await _messaging.getNotificationSettings());
  @override
  Future<bool> requestPermission() async => _allowed(
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    ),
  );
  @override
  Future<String?> token() async {
    if (_token != null) return _token;
    final registered = _messaging.onRegistered.first.timeout(
      const Duration(seconds: 20),
    );
    final results = await Future.wait<Object?>([
      registered,
      _messaging.register(),
    ], eagerError: true);
    _token = results.first as String;
    return _token;
  }

  @override
  Future<Map<String, dynamic>?> initialMessage() async =>
      (await _messaging.getInitialMessage())?.data;
  @override
  Stream<String> get tokenChanges => _messaging.onRegistered.map((token) {
    _token = token;
    return token;
  });
  @override
  Stream<Map<String, dynamic>> get foregroundMessages =>
      FirebaseMessaging.onMessage.map((message) => message.data);
  @override
  Stream<Map<String, dynamic>> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map((message) => message.data);
}

abstract class PushBackend {
  String? get userId;
  Future<List<PawNotification>> inbox(String userId);
  Future<void> register(String token, String installationId);
  Future<void> detach(String installationId);
  Future<void> touchActivity();
  Future<void> markRead(String id);
  Future<void> markAllRead();
}

class SupabasePushBackend implements PushBackend {
  SupabasePushBackend(this.client);
  final SupabaseClient client;
  @override
  String? get userId => client.auth.currentUser?.id;
  @override
  Future<List<PawNotification>> inbox(String userId) async {
    final rows = await client
        .from('notifications')
        .select('id,user_id,title,body,cat_id,created_at,read_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(100);
    return rows.map(PawNotification.fromJson).toList();
  }

  @override
  Future<void> register(String token, String installationId) async =>
      await client.rpc(
        'register_push_device',
        params: {'p_token': token, 'p_installation_id': installationId},
      );
  @override
  Future<void> detach(String installationId) async => await client.rpc(
    'detach_push_device',
    params: {'p_installation_id': installationId},
  );
  @override
  Future<void> touchActivity() async =>
      await client.rpc('touch_pawmap_activity');
  @override
  Future<void> markRead(String id) async =>
      await client.rpc('mark_notification_read', params: {'p_id': id});
  @override
  Future<void> markAllRead() async =>
      await client.rpc('mark_all_notifications_read');
}

Future<String> _installationId() async {
  final prefs = await SharedPreferences.getInstance();
  const key = 'pawmap_push_installation_v1';
  final current = prefs.getString(key);
  if (current != null && current.isNotEmpty) return current;
  final value = const Uuid().v4();
  if (!await prefs.setString(key, value)) {
    throw StateError('Installation identifier unavailable');
  }
  return value;
}

class PushService extends ChangeNotifier {
  PushService(
    SupabaseClient client, {
    PushMessagingGateway? messaging,
    PushBackend? backend,
    Future<String> Function()? installationId,
  }) : _messaging = messaging ?? FirebasePushMessaging(),
       _backend = backend ?? SupabasePushBackend(client),
       _installation = installationId ?? _installationId;
  final PushMessagingGateway _messaging;
  final PushBackend _backend;
  final Future<String> Function() _installation;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Future<void>? _initializing;
  Future<void> _registration = Future.value();
  String? _userId;
  String? _installId;
  int _generation = 0, _inboxVersion = 0;
  bool _detaching = false;
  bool _enabling = false;
  bool _available = false,
      _enabled = false,
      _loading = false,
      _disposed = false;
  String? _error;
  List<PawNotification> _notifications = [];
  Map<String, dynamic>? _pendingInitial;
  ValueChanged<String?>? onOpenCat;
  bool get available => _available;
  bool get enabled => _currentIdentity && _enabled;
  bool get loading => _loading;
  String? get error => _error;
  List<PawNotification> get notifications => List.unmodifiable(
    _currentIdentity ? _notifications : <PawNotification>[],
  );
  int get unreadCount => notifications.where((item) => item.isUnread).length;
  bool get _currentIdentity =>
      !_disposed && _userId != null && _backend.userId == _userId;
  bool _current(int generation, String user) =>
      _currentIdentity && generation == _generation && user == _userId;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() => _initializing ??= _initialize();
  Future<void> _initialize() async {
    try {
      _installId = await _installation();
      _available = await _messaging.initialize();
      if (_disposed || !_available) return;
      _subscriptions.add(
        _messaging.tokenChanges.listen(
          (_) => unawaited(_syncToken()),
          onError: (_) => _pushError(),
        ),
      );
      _subscriptions.add(
        _messaging.foregroundMessages.listen((data) {
          if (_matchesPayload(data)) unawaited(refreshInbox());
        }, onError: (_) => _pushError()),
      );
      _subscriptions.add(
        _messaging.openedMessages.listen(
          _openPayload,
          onError: (_) => _pushError(),
        ),
      );
      _pendingInitial = await _messaging.initialMessage();
      await _syncToken();
      final pending = _pendingInitial;
      if (pending != null && _currentIdentity) {
        _pendingInitial = null;
        _openPayload(pending);
      }
    } catch (_) {
      _available = false;
      _enabled = false;
      // Inbox remains useful when Firebase is not configured or Play Services are absent.
    } finally {
      _notify();
    }
  }

  void _pushError() {
    _error = 'Notifikasi perangkat belum berhasil diperbarui. Coba lagi.';
    _notify();
  }

  bool _matchesPayload(Map<String, dynamic> data) =>
      _currentIdentity && data['user_id'] == _userId;
  void _openPayload(Map<String, dynamic> data) {
    if (!_matchesPayload(data)) return;
    unawaited(refreshInbox());
    final cat = data['cat_id'];
    onOpenCat?.call(cat is String && cat.isNotEmpty ? cat : null);
  }

  Future<void> setUser(String? userId) async {
    if (_disposed) return;
    if (_userId != userId) {
      _generation++;
      _inboxVersion++;
      _detaching = false;
      _enabling = false;
      _userId = userId;
      _notifications = [];
      _enabled = false;
      _loading = false;
      _error = null;
      _notify();
    }
    if (!_currentIdentity) return;
    final generation = _generation;
    await initialize();
    if (!_current(generation, userId!)) return;
    await Future.wait([refreshInbox(), _syncToken(), _touchActivity()]);
    if (!_current(generation, userId)) return;
    final pending = _pendingInitial;
    if (pending != null) {
      _pendingInitial = null;
      _openPayload(pending);
    }
  }

  Future<void> _touchActivity() async {
    if (!_currentIdentity) return;
    try {
      await _backend.touchActivity();
    } catch (_) {
      /* Activity heartbeat must not block account access. */
    }
  }

  Future<void> _syncToken() {
    final user = _userId;
    final generation = _generation;
    _registration = _registration
        .catchError((_) {})
        .then((_) async {
          if (user == null ||
              !_current(generation, user) ||
              !_available ||
              _detaching) {
            return;
          }
          final permitted = await _messaging.permissionGranted();
          if (!_current(generation, user)) return;
          if (!permitted) {
            _enabled = false;
            _notify();
            return;
          }
          final token = await _messaging.token();
          if (!_current(generation, user) ||
              token == null ||
              token.isEmpty ||
              _installId == null) {
            return;
          }
          await _backend.register(token, _installId!);
          if (!_current(generation, user)) return;
          _enabled = true;
          _notify();
        })
        .catchError((_) {
          if (user != null && _current(generation, user)) {
            _enabled = false;
            _pushError();
          }
        });
    return _registration;
  }

  Future<void> enable() async {
    if (_enabling) return;
    if (!_currentIdentity) {
      _error = 'Masuk untuk mengaktifkan notifikasi.';
      _notify();
      return;
    }
    final user = _userId!;
    final generation = _generation;
    _enabling = true;
    _loading = true;
    _error = null;
    _notify();
    try {
      await initialize();
      if (!_current(generation, user)) return;
      if (!_available) {
        _error =
            'Notifikasi perangkat belum tersedia pada versi atau perangkat ini. Kabar tetap bisa dibuka di sini.';
        return;
      }
      if (!await _messaging.requestPermission()) {
        if (_current(generation, user)) {
          _error =
              'Izin notifikasi belum diberikan. Kamu bisa mengizinkannya lewat pengaturan aplikasi di perangkat.';
        }
        return;
      }
      if (_current(generation, user)) await _syncToken();
    } catch (_) {
      if (_current(generation, user)) _pushError();
    } finally {
      if (_current(generation, user)) {
        _enabling = false;
        _loading = false;
        _notify();
      }
    }
  }

  /// Await before signing out. A failed detach is surfaced so the caller can
  /// keep the session and let the user retry instead of leaking device delivery.
  Future<void> detach() async {
    final user = _userId;
    final generation = _generation;
    if (user == null || !_current(generation, user)) return;
    _detaching = true;
    await _registration;
    if (!_current(generation, user)) return;
    final install = _installId ?? await _installation();
    if (!_current(generation, user)) return;
    try {
      await _backend.detach(install);
    } catch (_) {
      if (_current(generation, user)) _detaching = false;
      rethrow;
    }
    if (!_current(generation, user)) return;
    _enabled = false;
    _notify();
  }

  Future<void> refreshInbox() async {
    final user = _userId;
    if (user == null || !_currentIdentity) return;
    final generation = _generation;
    final version = ++_inboxVersion;
    _loading = true;
    _error = null;
    _notify();
    try {
      final rows = await _backend.inbox(user);
      if (_current(generation, user) && version == _inboxVersion) {
        _notifications = rows.where((item) => item.userId == user).toList();
      }
    } catch (_) {
      if (_current(generation, user) && version == _inboxVersion) {
        _error =
            'Kotak kabar belum berhasil dimuat. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (_current(generation, user) && version == _inboxVersion) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<void> markRead(String id) => _markRead(id);
  Future<void> markAllRead() => _markRead(null);
  Future<void> _markRead(String? id) async {
    final user = _userId;
    if (user == null || !_currentIdentity) return;
    final generation = _generation;
    try {
      if (id == null) {
        await _backend.markAllRead();
      } else {
        await _backend.markRead(id);
      }
      if (!_current(generation, user)) return;
      // Invalidate any older inbox read that could resurrect the unread flag.
      _inboxVersion++;
      _loading = false;
      final now = DateTime.now();
      _notifications = _notifications
          .map((item) => id == null || item.id == id ? item.asRead(now) : item)
          .toList();
      _notify();
    } catch (_) {
      if (_current(generation, user)) {
        _error = 'Kabar belum berhasil ditandai dibaca. Coba lagi.';
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
