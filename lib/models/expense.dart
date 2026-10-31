/// Model pengeluaran operasional.
/// Disimpan di `users_data/{uid}/expenses/{id}`.
class Expense {
    final String expenseId;
    final String title;
    final int amount;
    final String dateLabel; // "21 Jun 2026" — dari form, bisa bebas format
    final String category;
    final String categoryCustom;
    final String toko;
    final String nomorNota;
    final String catatan;
    final bool hasNota;
    final int timestamp; // ms epoch — sumber utama filter periode
    final bool isHidden; // soft-delete

    const Expense({
        required this.expenseId,
        required this.title,
        required this.amount,
        required this.dateLabel,
        required this.category,
        required this.categoryCustom,
        required this.toko,
        required this.nomorNota,
        required this.catatan,
        required this.hasNota,
        required this.timestamp,
        required this.isHidden,
    });

    factory Expense.fromMap(Map<dynamic, dynamic> map, String expenseId) {
        return Expense(
            expenseId: expenseId,
            title: map['title']?.toString() ?? '-',
            amount: _parseAmount(map['amount']),
            dateLabel: map['date']?.toString() ?? '-',
            category: map['category']?.toString() ?? 'Lainnya',
            categoryCustom: map['kategori_kustom']?.toString() ?? '',
            toko: map['toko']?.toString() ?? '',
            nomorNota: map['nomor_nota']?.toString() ?? '',
            catatan: map['catatan']?.toString() ?? '',
            hasNota: map['has_nota'] == true,
            timestamp: _parseTs(map['timestamp']),
            isHidden: map['is_hidden'] == true,
        );
    }

    /// Nama kategori final: pakai custom kalau ada, kalau tidak pakai default.
    String get displayCategory {
        if (category == 'Lainnya' && categoryCustom.isNotEmpty) {
            return categoryCustom;
        }
        return category;
    }

    /// Filter berdasarkan periode kalender (Bulan Ini / Bulan Lalu / Tahun Ini).
    bool isInPeriod(String period, DateTime reference) {
        if (timestamp <= 0) return false;
        final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
        if (period == 'Bulan Ini') {
            return dt.year == reference.year && dt.month == reference.month;
        }
        if (period == 'Bulan Lalu') {
            final prev = DateTime(reference.year, reference.month - 1);
            return dt.year == prev.year && dt.month == prev.month;
        }
        if (period == 'Tahun Ini') {
            return dt.year == reference.year;
        }
        return true;
    }

    static int _parseAmount(dynamic v) {
        if (v is int) return v;
        if (v == null) return 0;
        final clean = v.toString().replaceAll(RegExp(r'[^\d]'), '');
        return int.tryParse(clean) ?? 0;
    }

    static int _parseTs(dynamic v) {
        if (v is int) return v;
        return int.tryParse(v?.toString() ?? '0') ?? 0;
    }
}
