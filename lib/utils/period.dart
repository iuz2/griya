import 'formatters.dart';

/// Helper untuk periode tagihan (format YYYY-MM) dan
/// konversi ke/ dari string "Oktober 2026" atau "Oktober 2026 (3 Bulan)".

/// Konversi "Oktober 2026 (3 Bulan)" → integer bulan absolut (2026*12 + 9 + 2).
/// Return 0 kalau tidak valid.
int parsePeriodToAbsMonth(String period) {
    if (period.isEmpty) return 0;
    final match = RegExp(r'\((\d+)\s*Bulan\)').firstMatch(period);
    final durasi = match != null
        ? (int.tryParse(match.group(1) ?? '1') ?? 1)
        : 1;
    final clean = period.split(' (').first.trim();
    final parts = clean.split(' ');
    if (parts.length < 2) return 0;
    final idxBulan = namaBulanList.indexOf(parts[0]);
    final tahun = int.tryParse(parts[1]);
    if (idxBulan < 0 || tahun == null) return 0;
    return (tahun * 12 + idxBulan) + (durasi - 1);
}

/// Konversi DateTime → "2026-10".
String periodKey(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
}

/// Konversi bulan absolut (2026*12 + 9) → DateTime.
DateTime absMonthToDate(int abs) {
    return DateTime(abs ~/ 12, (abs % 12) + 1);
}

/// Durasi bulan dari string periode, misal "(3 Bulan)" → 3. Default 1.
int durationFromPeriod(String period) {
    final m = RegExp(r'\((\d+)\s*Bulan\)').firstMatch(period);
    return m != null ? (int.tryParse(m.group(1) ?? '1') ?? 1) : 1;
}

/// Tanggal jatuh tempo (tanggal 10) untuk periode "YYYY-MM".
int dueDateForPeriod(String period) {
    final parts = period.split('-');
    if (parts.length != 2) return 0;
    final y = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 1;
    if (y == 0) return 0;
    return DateTime(y, m, 10).millisecondsSinceEpoch;
}

/// Konversi "2026-10" → "Oktober 2026".
String periodLabelFromKey(String periodKey) {
    final parts = periodKey.split('-');
    if (parts.length != 2) return periodKey;
    final y = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 1;
    if (m < 1 || m > 12) return periodKey;
    return '${namaBulan(m)} $y';
}

const List<String> namaBulanList = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
