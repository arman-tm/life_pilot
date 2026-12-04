import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';

/// Shows a confirmation dialog before permanently deleting a reminder.
Future<bool> showDeleteReminderDialog(
  BuildContext context, {
  required String reminderTitle,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Hapus Pengingat?'),
      content: Text(
        'Pengingat "$reminderTitle" dan jadwal notifikasinya akan dihapus secara permanen.',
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
