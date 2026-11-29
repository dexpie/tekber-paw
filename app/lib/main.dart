import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'activity_screen.dart';
import 'add_cat_screen.dart';
import 'app_launch.dart';
import 'app_update_gate.dart';
import 'auth_screen.dart';
import 'backend_config.dart';
import 'cat_profile_screen.dart';
import 'favorites_controller.dart';
import 'collection_screen.dart';
import 'contribution_list_screen.dart';
import 'contribution_service.dart';
import 'map_screen.dart';
import 'models.dart';
import 'onboarding_screen.dart';
import 'paw_navigation_bar.dart';
import 'pawmap_repository.dart';
import 'profile_screen.dart';
import 'report_cat_screen.dart';
import 'push_service.dart';
import 'notifications_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    debug: false,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );
  runApp(const PawMapApp());
}

class PawMapApp extends StatelessWidget {
  const PawMapApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PawMap',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff28685e),
        surface: const Color(0xfff7faf7),
      ),
      useMaterial3: true,
      fontFamily: 'Nunito',
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
      scaffoldBackgroundColor: const Color(0xfff7faf7),
    ),
    home: const AppUpdateGate(child: PawMapHome()),
  );
}

class PawMapHome extends StatefulWidget {
  const PawMapHome({super.key});
  @override
  State<PawMapHome> createState() => _PawMapHomeState();
}

class _PawMapHomeState extends State<PawMapHome> with WidgetsBindingObserver {
  static const _cacheKey = 'pawmap_cloud_cache_v1';
  final _client = Supabase.instance.client;
  late final _repository = PawMapRepository(_client);
  late final _favorites = FavoritesController(_repository);
  late final _push = PushService(_client);
  StreamSubscription<AuthState>? _auth;
  List<Cat> cats = [];
  Cat? selectedCat;
  bool _pickingHelpLocation = false;
  bool _missionActive = false;
  String? _missionCatName;
  bool loading = true,
      showIntro = false,
      finishingIntro = false,
      refreshing = false;
  int activeTab = 0;
  bool _mapControlsHidden = false;
  String? loadError;
  Completer<void>? _refreshDone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _push.addListener(_favoritesChanged);
    _push.onOpenCat = (id) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openNotificationCat(id));
    });
    unawaited(_push.initialize());
    unawaited(_push.setUser(_client.auth.currentUser?.id));
    _favorites.addListener(_favoritesChanged);
    _favorites.setUser(_client.auth.currentUser?.id);
    _bootstrap();
    _auth = _client.auth.onAuthStateChange.listen(
      (event) {
        _favorites.setUser(event.session?.user.id);
        unawaited(_push.setUser(event.session?.user.id));
        if (mounted) {
          setState(() {
            if (event.session == null) {
              selectedCat = null;
              _missionCatName = null;
            }
          });
        }
      },
      onError: (_) {
        if (mounted) {
          _message('Sesi akun perlu diperbarui. Coba masuk kembali.');
        }
      },
    );
  }

  @override
  void dispose() {
    _auth?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _push.removeListener(_favoritesChanged);
    _push.dispose();
    _favorites.removeListener(_favoritesChanged);
    _favorites.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_push.setUser(_client.auth.currentUser?.id));
    }
  }

  Future<void> _openNotificationCat(String? id) async {
    if (id == null) {
      _openNotifications();
      return;
    }
    try {
      final found = await _repository.loadCatsByIds([id]);
      if (!mounted) return;
      if (found.isEmpty) {
        _message('Profil kucing ini sudah tidak tersedia.');
        return;
      }
      _openCat(found.first);
    } catch (_) {
      _message('Profil belum bisa dibuka. Coba lagi saat terhubung.');
    }
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnimatedBuilder(
          animation: _push,
          builder: (context, _) => NotificationsScreen(
            service: _push,
            isSignedIn: _client.auth.currentUser != null,
            onSignIn: _signIn,
            onOpenCat: _openNotificationCat,
          ),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    await _push.detach();
    await _client.auth.signOut(scope: SignOutScope.local);
  }

  void _favoritesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleFavorite(Cat cat) async {
    if (_client.auth.currentUser == null) {
      if (!await _signIn() || !mounted) return;
      _favorites.setUser(_client.auth.currentUser?.id);
    }
    if (!mounted) return;
    final wasFavorite = _favorites.contains(cat.id);
    final saved = await _favorites.toggle(cat);
    if (!mounted) return;
    _message(
      saved
          ? (wasFavorite
                ? '${cat.name} dihapus dari favorit.'
                : '${cat.name} disimpan ke favorit.')
          : (_favorites.error ?? 'Favorit belum tersimpan. Coba lagi.'),
    );
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      List<Cat> cached = [];
      if (raw != null) {
        try {
          cached = (jsonDecode(raw) as List)
              .map((item) => Cat.fromJson(item as Map<String, dynamic>))
              .toList();
        } catch (_) {
          /* Fetch a fresh public snapshot if this cache is damaged. */
        }
      }
      if (!mounted) return;
      setState(() {
        cats = cached;
        loading = false;
        showIntro = !(prefs.getBool('pawmap_intro_v1') ?? false);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        showIntro = true;
      });
    }
    await _refresh();
  }

  Future<void> _refresh({bool afterCurrent = false}) async {
    if (refreshing) {
      await _refreshDone?.future;
      if (!afterCurrent || !mounted) return;
    }
    _refreshDone = Completer<void>();
    setState(() {
      refreshing = true;
      loadError = null;
    });
    try {
      final loaded = await _repository.loadCats().timeout(
        const Duration(seconds: 20),
      );
      if (!mounted) return;
      setState(() {
        cats = loaded;
        loadError = null;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _cacheKey,
          jsonEncode(loaded.map((c) => c.toJson()).toList()),
        );
      } catch (_) {
        /* Cloud reads remain usable even if the optional cache is full. */
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => loadError = cats.isEmpty
              ? 'Data belum bisa dimuat. Periksa koneksi internet.'
              : 'Menampilkan data terakhir. Koneksi belum tersedia.',
        );
      }
    } finally {
      if (mounted) unawaited(_favorites.refresh());
      if (mounted) setState(() => refreshing = false);
      _refreshDone?.complete();
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<bool> _signIn() async {
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SupabaseAuthScreen(client: _client)),
    );
    if (!mounted) return false;
    if (signedIn == true) {
      final user = _client.auth.currentUser;
      if (user != null) {
        final name =
            user.userMetadata?['display_name'] ??
            user.userMetadata?['full_name'];
        try {
          final displayName = name is String && name.trim().isNotEmpty
              ? String.fromCharCodes(name.trim().runes.take(60))
              : 'Teman kucing';
          final profile = await _client
              .from('profiles')
              .select('id')
              .eq('id', user.id)
              .maybeSingle();
          if (profile == null) {
            await _client.from('profiles').insert({
              'id': user.id,
              'display_name': displayName,
            });
          } else {
            await _client
                .from('profiles')
                .update({'display_name': displayName})
                .eq('id', user.id);
          }
        } catch (_) {
          /* Public profile can be retried independently of authentication. */
        }
      }
      setState(() {});
    }
    return _client.auth.currentUser != null;
  }

  Future<void> _add(double latitude, double longitude) async {
    if (_client.auth.currentUser == null) {
      final authenticated = await _signIn();
      if (!authenticated || !mounted) return;
    }
    final target = selectedCat;
    final requestId = const Uuid().v4();
    if (target != null && _pickingHelpLocation) {
      final sent = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ReportCatScreen(
            catName: target.name,
            isHelp: true,
            onSubmit: (reason, details) async {
              try {
                await _client
                    .from('cat_help_requests')
                    .insert({
                      'id': requestId,
                      'cat_id': target.id,
                      'condition': reason,
                      'details': details,
                      'latitude': latitude,
                      'longitude': longitude,
                    })
                    .timeout(const Duration(seconds: 20));
              } on PostgrestException catch (error) {
                // The same form can retry after a timeout following commit.
                if (error.code != '23505') rethrow;
              }
            },
          ),
        ),
      );
      if (sent == true && mounted) {
        setState(() => selectedCat = null);
        _message('Laporan bantuan dikirim ke pengelola.');
      }
      return;
    }
    if (target != null) {
      await _addSighting(target, latitude, longitude);
      return;
    }
    final pin = LatLng(latitude, longitude);
    const distance = Distance(roundResult: false);
    final nearby =
        [
            for (final cat in cats)
              if (cat.sightings.isNotEmpty)
                (
                  cat: cat,
                  meters: cat.sightings
                      .map(
                        (sighting) => distance.distance(
                          pin,
                          LatLng(sighting.latitude, sighting.longitude),
                        ),
                      )
                      .reduce((a, b) => a < b ? a : b),
                ),
          ].where((match) => match.meters <= 250).toList()
          ..sort((a, b) => a.meters.compareTo(b.meters));
    Cat? created;
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(
        builder: (_) => AddCatScreen(
          latitude: latitude,
          longitude: longitude,
          nearby: nearby
              .take(3)
              .map((match) => (cat: match.cat, meters: match.meters.round()))
              .toList(),
          onSave: (draft) async {
            created = await _repository
                .createCat(draft, requestId: requestId)
                .timeout(const Duration(seconds: 30));
          },
        ),
      ),
    );
    if (!mounted) return;
    if (result is Cat) {
      await _addSighting(result, latitude, longitude);
    } else if (result == true) {
      if (created != null) {
        setState(
          () =>
              cats = [created!, ...cats.where((cat) => cat.id != created!.id)],
        );
      }
      _message('Teman baru sudah ditambahkan ke PawMap.');
      await _refresh(afterCurrent: true);
    }
  }

  Future<void> _addSighting(
    Cat target,
    double latitude,
    double longitude,
  ) async {
    final requestId = const Uuid().v4();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddSightingScreen(
          catName: target.name,
          latitude: latitude,
          longitude: longitude,
          onSave: (draft) => _repository
              .addSighting(target.id, draft, requestId: requestId)
              .timeout(const Duration(seconds: 30)),
        ),
      ),
    );
    if (saved == true && mounted) {
      final missionCompleted = _missionActive;
      setState(() {
        selectedCat = null;
        if (missionCompleted) {
          _missionActive = false;
          _missionCatName = target.name;
        }
      });
      _message(
        missionCompleted
            ? 'Misi selesai! Penampakan ${target.name} sudah dibagikan.'
            : 'Penampakan dibagikan. Terima kasih sudah memberi kabar!',
      );
      await _refresh(afterCurrent: true);
    }
  }

  Future<void> _openContributions() async {
    final owner = _client.auth.currentUser;
    if (owner == null) {
      await _signIn();
    }
    final user = _client.auth.currentUser;
    if (!mounted || user == null) return;

    final service = ContributionService(_client, user.id);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => StreamBuilder<AuthState>(
          stream: _client.auth.onAuthStateChange,
          builder: (context, _) {
            if (_client.auth.currentUser?.id != service.ownerId) {
              return Scaffold(
                appBar: AppBar(title: const Text('Kontribusi Saya')),
                body: const Center(
                  child: Text('Masuk kembali untuk melihat kontribusi.'),
                ),
              );
            }
            return ContributionListScreen(
              service: service,
              onChanged: () => _refresh(afterCurrent: true),
            );
          },
        ),
      ),
    );
  }

  void _openCat(Cat cat) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (profileContext) => AnimatedBuilder(
          animation: _favorites,
          builder: (context, _) => CatProfileScreen(
            cat: cat,
            isFavorite: _favorites.contains(cat.id),
            favoriteBusy: _favorites.isBusy(cat.id),
            onToggleFavorite: () => _toggleFavorite(cat),
            onReport: () => _reportCat(cat),
            onHelp: () {
              Navigator.pop(profileContext);
              setState(() {
                selectedCat = cat;
                _pickingHelpLocation = true;
                activeTab = 0;
              });
            },
            onAddSighting: () {
              Navigator.pop(profileContext);
              setState(() {
                selectedCat = cat;
                _pickingHelpLocation = false;
                activeTab = 0;
              });
            },
          ),
        ),
      ),
    );
  }

  Future<void> _reportCat(Cat cat) async {
    if (_client.auth.currentUser == null) {
      final signedIn = await _signIn();
      if (!signedIn || !mounted) return;
    }
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReportCatScreen(
          catName: cat.name,
          onSubmit: (reason, details) => _repository
              .reportCat(cat.id, reason, details)
              .timeout(const Duration(seconds: 20)),
        ),
      ),
    );
    if (sent == true && mounted) {
      _message('Laporan sudah tercatat untuk ditinjau pengelola.');
    }
  }

  Future<void> _finishIntro() async {
    if (finishingIntro) return;
    setState(() => finishingIntro = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool('pawmap_intro_v1', true)) {
        throw StateError('Preference not saved');
      }
      if (mounted) setState(() => showIntro = false);
    } catch (_) {
      _message('Pilihan belum tersimpan. Coba tekan sekali lagi.');
    } finally {
      if (mounted) setState(() => finishingIntro = false);
    }
  }

  void _replayIntro() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (introContext) =>
            OnboardingScreen(onComplete: () => Navigator.pop(introContext)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AppLaunch(ready: !loading, child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    if (loading) {
      return const SizedBox.shrink();
    }
    if (showIntro) {
      return Stack(
        children: [
          AbsorbPointer(
            absorbing: finishingIntro,
            child: OnboardingScreen(onComplete: _finishIntro),
          ),
          if (finishingIntro)
            const Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
        ],
      );
    }
    void explore() => setState(() => activeTab = 0);
    final pages = [
      MapScreen(
        cats: cats,
        favoriteIds: _favorites.favoriteIds,
        onCatTap: _openCat,
        onAdd: _add,
        sightingCatName: selectedCat?.name,
        pickingHelpLocation: selectedCat != null && _pickingHelpLocation,
        missionActive: _missionActive,
        controlsHidden: _mapControlsHidden,
        onControlsChanged: (hidden) =>
            setState(() => _mapControlsHidden = hidden),
        onCancelSelection: () => setState(() => selectedCat = null),
      ),
      CollectionScreen(
        cats: cats,
        onCatTap: _openCat,
        onExplore: explore,
        favoriteIds: _favorites.favoriteIds,
        favoriteCats: _favorites.favoriteCats,
        busyFavoriteIds: {
          for (final cat in [...cats, ..._favorites.favoriteCats])
            if (_favorites.isBusy(cat.id)) cat.id,
        },
        favoritesLoading: _favorites.loading,
        favoritesError: _favorites.error,
        isSignedIn: _client.auth.currentUser != null,
        onToggleFavorite: _toggleFavorite,
        onSignIn: _signIn,
        onRetryFavorites: _favorites.refresh,
      ),
      ActivityScreen(
        onStartMission: () => setState(() {
          selectedCat = null;
          _missionCatName = null;
          _missionActive = true;
          activeTab = 0;
        }),
        missionAction: _missionActive
            ? 'Lanjutkan di peta'
            : _missionCatName == null
            ? 'Mulai misi di peta'
            : 'Mulai misi lagi',
        missionMessage: _missionActive
            ? 'Misi berjalan. Bagikan satu penampakan kucing yang sudah terdaftar.'
            : _missionCatName == null
            ? null
            : 'Misi selesai! Kamu sudah membagikan penampakan $_missionCatName.',
        cats: [
          ...cats,
          ..._favorites.favoriteCats.where(
            (favorite) => !cats.any((cat) => cat.id == favorite.id),
          ),
        ],
        onCatTap: _openCat,
        onExplore: explore,
        favoriteIds: _favorites.favoriteIds,
        isSignedIn: _client.auth.currentUser != null,
        onSignIn: _signIn,
      ),
      ProfileScreen(
        cats: cats,
        onReplayIntro: _replayIntro,
        onExplore: explore,
        client: _client,
        onSignIn: _signIn,
        onSignOut: _signOut,
        onContributions: _openContributions,
        onNotifications: _openNotifications,
        unreadNotifications: _push.unreadCount,
      ),
    ];
    return PopScope(
      canPop: activeTab == 0 && selectedCat == null && !_mapControlsHidden,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          setState(() {
            activeTab = 0;
            selectedCat = null;
            _mapControlsHidden = false;
          });
        }
      },
      child: Scaffold(
        body: Column(
          children: [
            if (loadError != null)
              SafeArea(
                bottom: false,
                child: Material(
                  color: const Color(0xffffedc9),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            loadError!,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: refreshing ? null : _refresh,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (refreshing) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: IndexedStack(
                index: activeTab,
                children: List.generate(
                  pages.length,
                  (i) => TickerMode(
                    enabled: activeTab == i,
                    child: i == 0
                        ? pages[i]
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: pages[i],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            activeTab == 0 && selectedCat == null && _mapControlsHidden
            ? null
            : PawNavigationBar(
                selectedIndex: activeTab,
                onSelect: (index) {
                  FocusScope.of(context).unfocus();
                  setState(() => activeTab = index);
                },
              ),
      ),
    );
  }
}
