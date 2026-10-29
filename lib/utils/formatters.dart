/// Format angka menjadi "Rp 1.500.000".
/// Menerima dynamic supaya aman dipakai untuk field yang kadang String kadang int.
String formatRupiah(dynamic nominal) {
    final String raw = (nominal ?? 0).toString().replaceAll(RegExp(r'[^\d]'), '');
    final int value = int.tryParse(raw) ?? 0;
    final String formatted = value.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]}.',
    );
    return 'Rp $formatted';
}

const List<String> _bulanSingkat = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

const List<String> _bulanPanjang = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// Format timestamp ms → "15 Okt 2026, 14:30". Return "-" kalau kosong.
String formatDateTime(int ms) {
    if (ms <= 0) return '-';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}, $hh:$mm';
}

/// Format timestamp ms → "15 Okt 2026".
String formatDate(int ms) {
    if (ms <= 0) return '-';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}';
}

/// Format DateTime → "15 Oktober 2026".
String formatDateLong(DateTime d) {
    return '${d.day} ${_bulanPanjang[d.month - 1]} ${d.year}';
}

/// Ambil nama bulan panjang berdasarkan index 1-12.
String namaBulan(int month) {
    if (month < 1 || month > 12) return '-';
    return _bulanPanjang[month - 1];
}
