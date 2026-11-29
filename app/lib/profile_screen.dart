import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cat_mascot.dart';
import 'app_update_gate.dart';
import 'models.dart';
import 'admin_service.dart';
import 'admin_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.cats,
    required this.onReplayIntro,
    required this.onExplore,
    required this.client,
    required this.onSignIn,
    required this.onSignOut,
    this.onContributions,
    this.onNotifications,
    this.unreadNotifications = 0,
  });

  final List<Cat> cats;
  final VoidCallback onReplayIntro, onExplore, onSignIn;
  final SupabaseClient client;
  final Future<void> Function() onSignOut;
  final VoidCallback? onContributions;
  final VoidCallback? onNotifications;
  final int unreadNotifications;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;
  String? _adminIdentity;
  Future<bool>? _adminCheck;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await widget.onSignOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum bisa keluar. Periksa koneksi dan coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  void _showPrivacy(BuildContext context) {
    final text = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tentang data di PawMap',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Profil kucing, lokasi penampakan, dan foto yang kamu bagikan tersimpan di PawMap dan dapat dilihat oleh pengguna lainnya.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Kontribusi terhubung ke akun pembuatnya. Kontrol untuk menghapus akun belum tersedia di aplikasi ini.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Lokasi perangkat hanya diminta saat kamu menekan tombol lokasi. Kamu tetap bisa memilih tempat dengan menggeser peta.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Jika kamu mengaktifkan notifikasi, PawMap menyimpan pengenal instalasi dan token pengiriman perangkat. Firebase Cloud Messaging mengirim kabar, termasuk saat app ditutup. Waktu aktivitas dan riwayat penampakanmu dipakai untuk pengingat. Izin dapat dimatikan melalui pengaturan Android; token dilepas saat keluar dari akun.',
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Mengerti'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sightings = widget.cats.fold<int>(
      0,
      (total, cat) => total + cat.sightingCount,
    );
    return StreamBuilder<AuthState>(
      stream: widget.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = widget.client.auth.currentUser;
        if (_adminIdentity != user?.id || _adminCheck == null) {
          _adminIdentity = user?.id;
          _adminCheck = AdminService(widget.client).isAdmin();
        }
        final rawName =
            user?.userMetadata?['display_name'] ??
            user?.userMetadata?['full_name'];
        final name = rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : 'Teman para kucing';
        return SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Ruangmu',
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Setiap pertemuan punya tempat di sini.',
                    style: text.bodyLarge,
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xffe1eee5),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Column(
                      children: [
                        const CatMascot(size: 120),
                        const SizedBox(height: 12),
                        Text(
                          user == null ? 'Tamu PawMap' : name,
                          textAlign: TextAlign.center,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          user == null
                              ? 'Masuk untuk berbagi penampakan'
                              : (user.email ?? 'Akun PawMap'),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        if (user == null)
                          FilledButton.icon(
                            onPressed: widget.onSignIn,
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Masuk atau daftar'),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: _signingOut ? null : _signOut,
                            icon: _signingOut
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.logout_rounded),
                            label: Text(
                              _signingOut ? 'Sedang keluar...' : 'Keluar',
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (widget.onContributions != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history_edu_rounded),
                      title: const Text('Kontribusi Saya'),
                      subtitle: Text(
                        user == null
                            ? 'Masuk untuk membuka catatanmu'
                            : 'Lihat dan kelola catatan penampakanmu',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onContributions,
                    ),
                  Text(
                    'Kabar komunitas',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Jumlah kucing dan penampakan yang ditampilkan untuk semua pengguna.',
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: widget.cats.length,
                          label: 'Kucing komunitas',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _Stat(
                          value: sightings,
                          label: 'Penampakan komunitas',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.auto_stories_outlined),
                    title: const Text('Kenalan lagi dengan PawMap'),
                    subtitle: const Text('Putar ulang intro aplikasi'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: widget.onReplayIntro,
                  ),
                  const Divider(),
                  const AppUpdateTile(),
                  if (widget.onNotifications != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Badge(
                        isLabelVisible: widget.unreadNotifications > 0,
                        label: Text('${widget.unreadNotifications}'),
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                      title: const Text('Kotak kabar'),
                      subtitle: const Text(
                        'Penampakan favorit dan pesan PawMap',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onNotifications,
                    ),
                  if (user != null)
                    FutureBuilder<bool>(
                      future: _adminCheck,
                      builder: (context, snapshot) => snapshot.data == true
                          ? ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.admin_panel_settings_outlined,
                              ),
                              title: const Text('Ruang admin'),
                              subtitle: const Text(
                                'Ringkasan komunitas dan notifikasi',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AdminScreen(
                                    service: AdminService(widget.client),
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Tentang data PawMap'),
                    subtitle: const Text('Penyimpanan dan privasi'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showPrivacy(context),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: widget.onExplore,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Kembali menjelajah'),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'PawMap • Teman berbulu, cerita baru',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xff526861), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        '$value',
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      Text(label, textAlign: TextAlign.center),
    ],
  );
}
