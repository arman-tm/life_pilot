import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';

/// Shows a confirmation dialog before permanently deleting a calendar event.
Future<bool> showDeleteEventDialog(
  BuildContext context, {
  required String eventTitle,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Hapus Agenda?'),
      content: Text(
        'Agenda "$eventTitle" akan dihapus secara permanen dan tidak dapat dikembalikan.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Ya, Hapus'),
        ),
      ],
    ),
  );
  return result ?? false;
}
