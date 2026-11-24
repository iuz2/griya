import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../utils/formatters.dart';
import 'detail_pengeluaran_page.dart';

class DaftarPengeluaranPage extends StatefulWidget {
    const DaftarPengeluaranPage({super.key});

    @override
    State<DaftarPengeluaranPage> createState() => _DaftarPengeluaranPageState();
}

class _DaftarPengeluaranPageState extends State<DaftarPengeluaranPage> {
    String _selectedPeriod = 'Bulan Ini';
    String _selectedType = 'Semua';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';
    bool _isSearchVisible = false;
    bool _isSaving = false;

    static const Color _teal = Color(0xFF0F766E);
    static const Color _tealDeep = Color(0xFF115E59);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _amber = Color(0xFFD97706);

    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    @override
    void dispose() {
        _searchController.dispose();
        super.dispose();
    }

    bool _isInPeriod(int ts, String period) {
        if (ts <= 0) return false;
        final dt = DateTime.fromMillisecondsSinceEpoch(ts);
        final now = DateTime.now();
        if (period == 'Bulan Ini') return dt.year == now.year && dt.month == now.month;
        if (period == 'Bulan Lalu') {
            final prev = DateTime(now.year, now.month - 1);
            return dt.year == prev.year && dt.month == prev.month;
        }
        if (period == 'Tahun Ini') return dt.year == now.year;
        return true;
    }

    Future<void> _arsipkanPengeluaran(String expId) async {
        if (_isSaving || _uid.isEmpty || expId.isEmpty) return;
        setState(() => _isSaving = true);
        try {
            await FirebaseDatabase.instance.ref()
                .child('users_data/$_uid/expenses/$expId')
                .update({
                    'is_hidden': true,
                    'hidden_at': ServerValue.timestamp,
                });
            _snack('Pengeluaran berhasil diarsipkan.', _teal);
        } catch (e) {
            debugPrint('Archive error: $e');
            _snack('Gagal mengarsipkan data', const Color(0xFFDC2626));
        } finally {
            if (mounted) setState(() => _isSaving = false);
        }
    }

    void _snack(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)),
        );
    }

    void _showDetailBottomSheet(Map<String, dynamic> data) {
        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
            builder: (sheetContext) {
                return SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Row(
                                    children: [
                                        Expanded(
                                            child: Text(data['title'] ?? 'Pengeluaran',
                                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _text),
                                                maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ),
                                        if (data['is_routine'] == true)
                                            _badge('RUTIN', _amber),
                                    ],
                                ),
                                const SizedBox(height: 3),
                                Text(data['date'] ?? '-', style: const TextStyle(fontSize: 13, color: _textMuted)),
                                if ((data['room_name'] ?? '').toString().isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('Kamar ${data['room_name']}', style: const TextStyle(fontSize: 12, color: _teal, fontWeight: FontWeight.w500)),
                                ],
                                const Divider(height: 24),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                        const Text("Total Biaya", style: TextStyle(color: _textMuted, fontSize: 13)),
                                        Text(formatRupiah(data['amount'] ?? 0),
                                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _text)),
                                    ],
                                ),
                                const SizedBox(height: 24),
                                Row(
                                    children: [
                                        Expanded(
                                            child: OutlinedButton.icon(
                                                onPressed: () {
                                                    Navigator.pop(sheetContext);
                                                    showDialog(
                                                        context: context,
                                                        builder: (dialogContext) => AlertDialog(
                                                            title: const Text("Arsipkan Pengeluaran?"),
                                                            content: Text("Data '${data['title']}' akan disembunyikan dari daftar dan laporan."),
                                                            actions: [
                                                                TextButton(
                                                                    onPressed: () => Navigator.pop(dialogContext),
                                                                    child: const Text("Batal"),
                                                                ),
                                                                TextButton(
                                                                    onPressed: () {
                                                                        Navigator.pop(dialogContext);
                                                                        _arsipkanPengeluaran(data['id']);
                                                                    },
                                                                    child: const Text("Arsipkan", style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                                                                ),
                                                            ],
                                                        ),
                                                    );
                                                },
                                                icon: const Icon(Icons.archive_outlined, size: 16),
                                                label: const Text("Arsipkan", style: TextStyle(fontWeight: FontWeight.w600)),
                                                style: OutlinedButton.styleFrom(
                                                    foregroundColor: const Color(0xFFDC2626),
                                                    side: const BorderSide(color: Color(0xFFFECACA)),
                                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                            ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                            child: ElevatedButton.icon(
                                                onPressed: () {
                                                    Navigator.pop(sheetContext);
                                                    Navigator.push(context, MaterialPageRoute(
                                                        builder: (_) => DetailPengeluaranPage(
                                                            mode: PengeluaranMode.edit,
                                                            pengeluaran: data,
                                                        ),
                                                    ));
                                                },
                                                icon: const Icon(Icons.edit_outlined, size: 16),
                                                label: const Text("Edit", style: TextStyle(fontWeight: FontWeight.w600)),
                                                style: ElevatedButton.styleFrom(
                                                    backgroundColor: _teal,
                                                    foregroundColor: Colors.white,
                                                    elevation: 0,
                                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                            ],
                        ),
                    ),
                );
            },
        );
    }

    Widget _badge(String label, Color color) {
        return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
            ),
            child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.3)),
        );
    }

    @override
    Widget build(BuildContext context) {
        final ref = FirebaseDatabase.instance.ref('users_data/$_uid/expenses');
        return Scaffold(
            backgroundColor: _bg,
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: ref.onValue,
                    builder: (context, snapshot) {
                        final all = _parseExpenses(snapshot);
                        final thisMonth = all.where((e) => _isInPeriod(e['timestamp'] as int, 'Bulan Ini')).toList();
                        final totalThisMonth = thisMonth.fold<int>(0, (s, e) => s + (e['amount'] as int));

                        final filtered = _applyFilter(all);

                        return CustomScrollView(
                            physics: const BouncingScrollPhysics(),
                            slivers: [
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                                        child: _header(totalThisMonth, thisMonth.length),
                                    ),
                                ),
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                        child: Row(
                                            children: [
                                                Expanded(child: _searchField()),
                                                const SizedBox(width: 8),
                                                _iconButton(
                                                    icon: Icons.search_rounded,
                                                    active: _isSearchVisible,
                                                    onTap: () {
                                                        setState(() {
                                                            _isSearchVisible = !_isSearchVisible;
                                                            if (!_isSearchVisible) {
                                                                _searchController.clear();
                                                                _searchQuery = '';
                                                            }
                                                        });
                                                    },
                                                ),
                                            ],
                                        ),
                                    ),
                                ),
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                        child: _periodChips(),
                                    ),
                                ),
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                        child: _typeChips(),
                                    ),
                                ),
                                filtered.isEmpty
                                    ? SliverToBoxAdapter(child: _emptyState())
                                    : SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                                        sliver: SliverList(
                                            delegate: SliverChildBuilderDelegate(
                                                (context, i) => _card(filtered[i]),
                                                childCount: filtered.length,
                                            ),
                                        ),
                                    ),
                            ],
                        );
                    },
                ),
            ),
            floatingActionButton: FloatingActionButton.extended(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const DetailPengeluaranPage(mode: PengeluaranMode.add),
                )),
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                elevation: 2,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Tambah', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
        );
    }

    List<Map<String, dynamic>> _parseExpenses(AsyncSnapshot<DatabaseEvent> snap) {
        final list = <Map<String, dynamic>>[];
        if (!snap.hasData || snap.data!.snapshot.value == null) return list;
        final dynamic rawVal = snap.data!.snapshot.value;
        if (rawVal is! Map) return list;
        final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(rawVal);
        raw.forEach((key, val) {
            if (val is! Map) return;
            if (val['is_hidden'] == true) return;
            final amt = int.tryParse((val['amount'] ?? 0).toString().replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
            list.add({
                'id': key.toString(),
                'title': (val['title'] ?? val['description'] ?? 'Pengeluaran').toString(),
                'amount': amt,
                'date': (val['date'] ?? '-').toString(),
                'category': (val['category'] ?? '').toString(),
                'kategori_kustom': (val['kategori_kustom'] ?? '').toString(),
                'toko': (val['toko'] ?? '').toString(),
                'nomor_nota': (val['nomor_nota'] ?? '').toString(),
                'catatan': (val['catatan'] ?? '').toString(),
                'has_nota': val['has_nota'] == true,
                'nota_url': (val['nota_url'] ?? '').toString(),
                'is_routine': val['is_routine'] == true,
                'room_id': (val['room_id'] ?? '').toString(),
                'room_name': (val['room_name'] ?? '').toString(),
                'timestamp': int.tryParse((val['timestamp'] ?? 0).toString()) ?? 0,
            });
        });
        list.sort((a, b) => (b['timestamp'] as int).compareTo(a['timestamp'] as int));
        return list;
    }

    List<Map<String, dynamic>> _applyFilter(List<Map<String, dynamic>> all) {
        return all.where((e) {
            if (_selectedPeriod != 'Semua' && !_isInPeriod(e['timestamp'] as int, _selectedPeriod)) {
                return false;
            }
            if (_selectedType == 'Rutin' && e['is_routine'] != true) return false;
            if (_selectedType == 'Insidental' && e['is_routine'] == true) return false;
            if (_searchQuery.isNotEmpty && !(e['title'] as String).toLowerCase().contains(_searchQuery.toLowerCase())) {
                return false;
            }
            return true;
        }).toList();
    }

    Widget _header(int totalThisMonth, int countThisMonth) {
        return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [_teal, _tealDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text('Pengeluaran',
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 2),
                    Text('Bulan ini',
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.7))),
                    const SizedBox(height: 16),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                            formatRupiah(totalThisMonth),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -0.5),
                        ),
                    ),
                    const SizedBox(height: 6),
                    Text('$countThisMonth transaksi',
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
                ],
            ),
        );
    }

    Widget _iconButton({required IconData icon, required bool active, required VoidCallback onTap}) {
        return Material(
            color: active ? _teal : Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: active ? _teal : _border),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 20, color: active ? Colors.white : _textMuted),
                ),
            ),
        );
    }

    Widget _searchField() {
        if (!_isSearchVisible) {
            return Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _border),
                ),
                alignment: Alignment.centerLeft,
                child: Text(
                    _searchQuery.isEmpty ? 'Cari pengeluaran' : _searchQuery,
                    style: TextStyle(fontSize: 14, color: _searchQuery.isEmpty ? _textMuted : _textBody),
                ),
            );
        }
        return Container(
            height: 44,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border),
            ),
            child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(fontSize: 14, color: _textBody),
                decoration: const InputDecoration(
                    hintText: 'Cari pengeluaran',
                    hintStyle: TextStyle(fontSize: 14, color: _textMuted),
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: _textMuted),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
            ),
        );
    }

    Widget _periodChips() {
        const options = ['Semua', 'Bulan Ini', 'Bulan Lalu', 'Tahun Ini'];
        return SizedBox(
            height: 38,
            child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: options.length,
                itemBuilder: (_, i) {
                    final o = options[i];
                    final active = _selectedPeriod == o;
                    return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Material(
                            color: active ? _teal : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                                onTap: () => setState(() => _selectedPeriod = o),
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Center(
                                        child: Text(o, style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                            color: active ? Colors.white : const Color(0xFF4B5563),
                                        )),
                                    ),
                                ),
                            ),
                        ),
                    );
                },
            ),
        );
    }

    Widget _typeChips() {
        const options = ['Semua', 'Rutin', 'Insidental'];
        return Row(
            children: options.map((o) {
                final active = _selectedType == o;
                return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                        onTap: () => setState(() => _selectedType = o),
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                                color: active ? const Color(0xFFF0FDFA) : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: active ? _teal : _border),
                            ),
                            child: Text(o, style: TextStyle(
                                fontSize: 12,
                                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                color: active ? _teal : _textMuted,
                            )),
                        ),
                    ),
                );
            }).toList(),
        );
    }

    Widget _card(Map<String, dynamic> item) {
        return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => _showDetailBottomSheet(item),
                    child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _border),
                        ),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Row(
                                                children: [
                                                    Expanded(
                                                        child: Text(
                                                            item['title'] ?? '-',
                                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _text),
                                                            maxLines: 1, overflow: TextOverflow.ellipsis,
                                                        ),
                                                    ),
                                                    if (item['is_routine'] == true) ...[
                                                        const SizedBox(width: 6),
                                                        _badge('RUTIN', _amber),
                                                    ],
                                                ],
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                                children: [
                                                    Flexible(
                                                        child: Text(
                                                            (item['room_name'] ?? '').toString().isNotEmpty
                                                                ? 'Kamar ${item['room_name']} · ${item['date']}'
                                                                : item['date'] ?? '-',
                                                            style: const TextStyle(fontSize: 12, color: _textMuted),
                                                            maxLines: 1, overflow: TextOverflow.ellipsis,
                                                        ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    const Icon(Icons.chevron_right_rounded, size: 16, color: _textMuted),
                                                ],
                                            ),
                                        ],
                                    ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                    formatRupiah(item['amount'] ?? 0),
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textBody),
                                ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _emptyState() {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
            child: Column(
                children: [
                    Icon(Icons.receipt_long_outlined, size: 40, color: _textMuted.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    const Text('Belum ada pengeluaran',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _text)),
                    const SizedBox(height: 4),
                    Text(
                        _searchQuery.isNotEmpty || _selectedType != 'Semua' || _selectedPeriod != 'Semua'
                            ? 'Coba ubah filter atau kata kunci.'
                            : 'Tambahkan pengeluaran lewat tombol di bawah.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: _textMuted),
                    ),
                ],
            ),
        );
    }
}
