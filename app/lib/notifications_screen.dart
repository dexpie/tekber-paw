import 'package:flutter/material.dart';

import 'cat_mascot.dart';
import 'push_service.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.service,
    required this.isSignedIn,
    this.onSignIn,
    this.onOpenCat,
  });
  final PushService service;
  final bool isSignedIn;
  final VoidCallback? onSignIn;
  final ValueChanged<String?>? onOpenCat;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff7faf7),
    appBar: AppBar(
      title: const Text('Kotak kabar'),
      backgroundColor: const Color(0xfff7faf7),
    ),
    body: AnimatedBuilder(
      animation: service,
      builder: (context, _) => RefreshIndicator(
        onRefresh: service.refreshInbox,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  'Kabar kecil, dekat di hati.',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xff18332f),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Kabar kucing favorit, pengingat pertemuan, dan informasi PawMap.',
                  style: TextStyle(color: Color(0xff526861), height: 1.5),
                ),
                const SizedBox(height: 24),
                if (!isSignedIn)
                  _Notice(
                    title: 'Kabar untukmu ada di sini',
                    body:
                        'Masuk untuk mengikuti kabar kucing yang kamu simpan dan menyimpan riwayat pemberitahuan di akunmu.',
                    action: 'Masuk untuk melihat kabar',
                    onAction: onSignIn,
                    mascot: true,
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xffe4f0e8),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              service.enabled
                                  ? Icons.notifications_active_outlined
                                  : Icons.notifications_none_rounded,
                              color: const Color(0xff28685e),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                service.enabled
                                    ? 'Notifikasi perangkat aktif'
                                    : 'Biar kabarnya tidak terlewat',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xff18332f),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          service.enabled
                              ? 'Kabar baru bisa muncul di perangkat ini. Kamu tetap bisa membacanya lagi di kotak kabar.'
                              : service.available
                              ? 'Izinkan PawMap mengirim kabar ke perangkat ini. Kamu bisa mengubah izin lewat pengaturan perangkat.'
                              : 'Notifikasi perangkat belum tersedia pada versi atau perangkat ini. Kabar akunmu tetap bisa dibaca di bawah.',
                          style: const TextStyle(
                            color: Color(0xff526861),
                            height: 1.5,
                          ),
                        ),
                        if (!service.enabled && service.available) ...[
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: service.loading ? null : service.enable,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.notifications_outlined),
                            label: const Text('Aktifkan notifikasi'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (service.error != null) ...[
                    const SizedBox(height: 16),
                    _Notice(
                      title: 'Kabar belum diperbarui',
                      body: service.error!,
                      action: 'Coba lagi',
                      onAction: service.refreshInbox,
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(
                        service.unreadCount == 0
                            ? 'Riwayat kabar'
                            : '${service.unreadCount} belum dibaca',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (service.unreadCount > 0)
                        TextButton(
                          onPressed: service.loading
                              ? null
                              : service.markAllRead,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: const Text('Tandai semua dibaca'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (service.loading && service.notifications.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (service.notifications.isEmpty &&
                      service.error == null)
                    const _Notice(
                      title: 'Belum ada kabar baru',
                      body:
                          'Simpan kucing favoritmu. Saat ada kabar untuk akunmu, riwayatnya akan tersimpan di sini.',
                      mascot: true,
                    )
                  else
                    for (final notification in service.notifications)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _NotificationTile(
                          notification: notification,
                          onTap: () async {
                            await service.markRead(notification.id);
                            if (!context.mounted ||
                                !service.notifications.any(
                                  (item) =>
                                      item.id == notification.id &&
                                      item.userId == notification.userId,
                                )) {
                              return;
                            }
                            onOpenCat?.call(notification.catId);
                          },
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final PawNotification notification;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final date = notification.createdAt.toLocal();
    final timestamp =
        '${date.day}/${date.month}/${date.year}, ${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}';
    return Semantics(
      label: notification.isUnread ? 'Belum dibaca' : 'Sudah dibaca',
      child: Material(
        color: notification.isUnread ? const Color(0xffedf5ed) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xffdce8dd)),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  notification.catId == null
                      ? Icons.campaign_outlined
                      : Icons.pets_outlined,
                  color: const Color(0xff28685e),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notification.title,
                        style: TextStyle(
                          fontWeight: notification.isUnread
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: const Color(0xff18332f),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notification.body,
                        style: const TextStyle(
                          color: Color(0xff526861),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        timestamp,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xff526861),
                        ),
                      ),
                    ],
                  ),
                ),
                if (notification.isUnread)
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 5),
                    child: Icon(
                      Icons.circle,
                      size: 8,
                      color: Color(0xff28685e),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    this.mascot = false,
  });
  final String title, body;
  final String? action;
  final VoidCallback? onAction;
  final bool mascot;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
    child: Column(
      children: [
        if (mascot) ...[
          const CatMascot(size: 88, animate: false),
          const SizedBox(height: 18),
        ],
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff18332f),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xff526861), height: 1.5),
        ),
        if (action != null && onAction != null) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(action!),
          ),
        ],
      ],
    ),
  );
}
