import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'pawmap_repository.dart';

/// Account-scoped private state. Never persisted in the shared public cat cache.
class FavoritesController extends ChangeNotifier {
  FavoritesController(this.repository);

  final PawMapRepository repository;
  String? _userId;
  Set<String> _ids = {};
  Map<String, Cat> _cats = {};
  final _pending = <String, Completer<void>>{};
  int _generation = 0;
  int _loadVersion = 0;
  bool _loading = false;
  bool _disposed = false;
  String? _error;

  bool get _hasIdentity =>
      !_disposed &&
      _userId != null &&
      repository.authenticatedUserId == _userId;

  Set<String> get favoriteIds => Set.unmodifiable(_hasIdentity ? _ids : {});
  List<Cat> get favoriteCats => List.unmodifiable([
    if (_hasIdentity)
      for (final id in _ids) ?_cats[id],
  ]);
  bool get loading => _hasIdentity && _loading;
  String? get error => _error;
  bool isBusy(String catId) => _hasIdentity && _pending.containsKey(catId);
  bool contains(String catId) => _hasIdentity && _ids.contains(catId);

  bool _current(int generation, String userId) =>
      _hasIdentity && _generation == generation && _userId == userId;

  /// Call on every auth identity change. Old data disappears synchronously.
  void setUser(String? userId) {
    if (_disposed || _userId == userId) return;
    _generation++;
    _loadVersion++;
    _userId = userId;
    _ids = {};
    _cats = {};
    _pending.clear();
    _loading = false;
    _error = null;
    notifyListeners();
    if (userId != null) unawaited(refresh());
  }

  Future<void> refresh() => _refresh(clearError: true);

  Future<void> _refresh({required bool clearError}) async {
    final userId = _userId;
    if (userId == null || !_hasIdentity) return;
    final generation = _generation;
    final version = ++_loadVersion;
    _loading = true;
    if (clearError) _error = null;
    notifyListeners();
    try {
      // Do not read a half-completed save/remove. New writes invalidate this
      // load, and the final completed write starts one authoritative refresh.
      await Future.wait(_pending.values.map((pending) => pending.future));
      if (!_current(generation, userId) || version != _loadVersion) return;
      final ids = await repository.loadFavoriteIds(userId);
      if (!_current(generation, userId) || version != _loadVersion) return;
      final cats = await repository.loadCatsByIds(ids);
      if (!_current(generation, userId) || version != _loadVersion) return;
      _ids = ids.toSet();
      _cats = {for (final cat in cats) cat.id: cat};
    } catch (_) {
      if (_current(generation, userId) && version == _loadVersion) {
        _error ??=
            'Favorit belum berhasil dimuat. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (_current(generation, userId) && version == _loadVersion) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Returns true only after the server accepts the write for this identity.
  /// Failed writes leave the last confirmed selection and profile intact.
  Future<bool> toggle(Cat cat) async {
    final userId = _userId;
    if (userId == null || !_hasIdentity) {
      if (!_disposed) {
        _error = 'Masuk untuk menyimpan kucing favorit.';
        notifyListeners();
      }
      return false;
    }
    if (_pending.containsKey(cat.id)) return false;
    final generation = _generation;
    final removing = _ids.contains(cat.id);
    final barrier = Completer<void>();
    _pending[cat.id] = barrier;
    _loadVersion++;
    _loading = false;
    _error = null;
    notifyListeners();
    try {
      if (removing) {
        await repository.removeFavorite(userId, cat.id);
      } else {
        await repository.addFavorite(userId, cat.id);
      }
      if (!_current(generation, userId)) return false;
      if (removing) {
        _ids.remove(cat.id);
        _cats.remove(cat.id);
      } else {
        _ids = {cat.id, ..._ids};
        _cats[cat.id] = cat;
      }
      return true;
    } catch (_) {
      if (_current(generation, userId)) {
        _error = removing
            ? 'Kucing belum berhasil dihapus dari favorit. Coba lagi.'
            : 'Kucing belum berhasil disimpan. Coba lagi.';
      }
      return false;
    } finally {
      barrier.complete();
      if (_current(generation, userId)) {
        _pending.remove(cat.id);
        notifyListeners();
        if (_pending.isEmpty) unawaited(_refresh(clearError: false));
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _ids.clear();
    _cats.clear();
    _pending.clear();
    super.dispose();
  }
}
