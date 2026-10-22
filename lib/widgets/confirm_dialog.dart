import 'package:flutter/material.dart';

enum ConfirmTone { neutral, danger }

Future<bool> showConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Lanjutkan',
    String cancelLabel = 'Batal',
    ConfirmTone tone = ConfirmTone.neutral,
}) async {
    final result = await showDialog<bool>(
        context: context,
        builder: (ctx) {
            final accent = tone == ConfirmTone.danger
                ? const Color(0xFFB91C1C)
                : const Color(0xFF1F2937);
            return AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: Text(
                    title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF111827),
                    ),
                ),
                content: Text(
                    message,
                    style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Color(0xFF4B5563),
                    ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                actions: [
                    TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF6B7280),
                        ),
                        child: Text(cancelLabel),
                    ),
                    ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                            ),
                        ),
                        child: Text(confirmLabel),
                    ),
                ],
            );
        },
    );
    return result ?? false;
}
