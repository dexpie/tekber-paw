import 'package:flutter/material.dart';

import 'contribution_service.dart';

Future<bool> confirmContributionDeletion(
  BuildContext context,
  Contribution contribution,
  ContributionService service,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: const Text('Hapus penampakan?'),
        content: Text(
          'Catatan tentang ${contribution.catName} ini akan hilang dari jurnal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus catatan'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return false;

  try {
    await service.delete(contribution.id);
    return true;
  } on ContributionAccessDenied {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catatan ini sudah tidak bisa kamu hapus.'),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan belum terhapus. Coba lagi.')),
      );
    }
  }
  return false;
}
