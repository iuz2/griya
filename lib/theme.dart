import 'package:flutter/material.dart';

/// Palet warna Griya. Semua warna yang dipakai konsisten di seluruh app
/// harus ambil dari sini, bukan hardcode `Color(0xFF...)` di tiap file.
class AppColors {
    AppColors._();

    // Brand
    static const Color primary = Color(0xFF0F766E);

    // Text
    static const Color textPrimary = Color(0xFF0F172A);
    static const Color textStrong = Color(0xFF111827);
    static const Color textBody = Color(0xFF1E293B);
    static const Color textMuted = Color(0xFF64748B);
    static const Color textSubtle = Color(0xFF6B7280);
    static const Color textPlaceholder = Color(0xFF94A3B8);

    // Surface
    static const Color surface = Colors.white;
    static const Color background = Color(0xFFECEFF1);
    static const Color surfaceSoft = Color(0xFFF9FAFB);
    static const Color surfaceMuted = Color(0xFFF3F4F6);
    static const Color surfaceField = Color(0xFFF8FAFC);

    // Border
    static const Color border = Color(0xFFE5E7EB);
    static const Color borderStrong = Color(0xFFCFD8DC);

    // Status
    static const Color warning = Color(0xFFD97706);
    static const Color danger = Color(0xFFDC2626);
    static const Color dangerDeep = Color(0xFFB91C1C);
    static const Color success = Color(0xFF059669);
    static const Color whatsapp = Color(0xFF25D366);
}

/// Radius standar. Pakai salah satu dari ini, jangan bikin angka baru
/// tanpa alasan kuat.
class AppRadius {
    AppRadius._();

    static const double card = 12;
    static const double sheet = 16;
    static const double button = 10;
    static const double field = 12;
    static const double pill = 20;
    static const double small = 8;
}

/// Spacing standar kelipatan 4.
class AppSpacing {
    AppSpacing._();

    static const double xs = 4;
    static const double sm = 8;
    static const double md = 12;
    static const double lg = 16;
    static const double xl = 20;
    static const double xxl = 24;
    static const double xxxl = 32;
}
