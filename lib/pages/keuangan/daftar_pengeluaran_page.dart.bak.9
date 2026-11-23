import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'detail_pengeluaran_page.dart'; // Menghubungkan ke form input Anda

class DaftarPengeluaranPage extends StatefulWidget {
    const DaftarPengeluaranPage({Key? key}) : super(key: key);

    @override
    State<DaftarPengeluaranPage> createState() => _DaftarPengeluaranPageState();
}

class _DaftarPengeluaranPageState extends State<DaftarPengeluaranPage> {
    String _selectedPeriod = 'Bulan Ini';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';
    
    bool _isSearchVisible = false;
    bool _isFilterVisible = false;

    // Pakem V4 Modern Teal
    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);
    final Color _bgSlateClean = const Color(0xFFECEFF1);

    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    @override
    void dispose() {
        _searchController.dispose();
        super.dispose();
    }

    String _formatRupiah(dynamic nominal) {
        final String raw = (nominal ?? 0).toString().replaceAll(RegExp(r'[^\d]'), '');
        final int value = int.tryParse(raw) ?? 0;
        final String formatted = value.toString().replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
            (Match m) => '${m[1]}.'
        );
        return 'Rp $formatted';
    }

    // Fungsi sembunyikan/hide transaksi operasional tanpa menghapus permanen (Soft Delete)
    void _arsipkanPengeluaran(String expId) async {
        if (_currentUid.isEmpty || expId.isEmpty) return;
        try {
            await FirebaseDatabase.instance.ref()
                .child('users_data/$_currentUid/expenses/$expId')
                .update({
                    'is_hidden': true,
                    'hidden_at': ServerValue.timestamp,
                });
            _showSnackBar("📥 Pengeluaran berhasil diarsipkan dari perhitungan!", _tealPrimary);
        } catch (e) {
            _showSnackBar("❌ Gagal mengarsipkan data", Colors.red);
        }
    }

    void _showSnackBar(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)),
        );
    }

    void _showDetailBottomSheet(Map<String, dynamic> data) {
        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Text(data['keperluan'], style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                                const SizedBox(height: 4),
                                Text(data['tanggal'], style: TextStyle(fontSize: 13, color: _textSlateMuted)),
                                const Divider(height: 24),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                        Text("Total Biaya", style: TextStyle(color: _textSlateMuted, fontSize: 14)),
                                        Text(data['nominal_str'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                                    ],
                                ),
                                const SizedBox(height: 28),
                                Row(
                                    children: [
                                        Expanded(
                                            child: OutlinedButton.icon(
                                                onPressed: () {
                                                    Navigator.pop(context); // Tutup bottom sheet terlebih dahulu
                                                    // VALIDASI ULANG: Tampilkan dialog konfirmasi agar tidak salah sentuh
                                                    showDialog(
                                                        context: context,
                                                        builder: (BuildContext dialogContext) {
                                                            return AlertDialog(
                                                                title: const Text("Konfirmasi Arsip"),
                                                                content: Text("Apakah Anda yakin ingin mengarsipkan pengeluaran '${data['keperluan']}'?\n\nData ini akan disembunyikan dari daftar utama dan laporan saldo kas bulanan."),
                                                                actions: [
                                                                    TextButton(
                                                                        onPressed: () => Navigator.pop(dialogContext),
                                                                        child: Text("BATAL", style: TextStyle(color: _textSlateMuted)),
                                                                    ),
                                                                    TextButton(
                                                                        onPressed: () {
                                                                            Navigator.pop(dialogContext); // Tutup dialog
                                                                            _arsipkanPengeluaran(data['id']); // Eksekusi arsip riil ke database
                                                                        },
                                                                        child: const Text("ARSIPKAN", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                                                    ),
                                                                ],
                                                            );
                                                        },
                                                    );
                                                },
                                                icon: const Icon(Icons.archive_outlined, size: 18),
                                                label: const Text("ARSIPKAN", style: TextStyle(fontWeight: FontWeight.bold)),
                                                style: OutlinedButton.styleFrom(
                                                    foregroundColor: Colors.red,
                                                    side: const BorderSide(color: Colors.red),
                                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                ),
                                            ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: ElevatedButton.icon(
                                                onPressed: () {
                                                    Navigator.pop(context);
                                                    Navigator.push(context, MaterialPageRoute(
                                                        builder: (context) => DetailPengeluaranPage(
                                                            mode: PengeluaranMode.edit,
                                                            pengeluaran: data,
                                                        ),
                                                    ));
                                                },
                                                icon: const Icon(Icons.edit_outlined, size: 18),
                                                label: const Text("EDIT DATA", style: TextStyle(fontWeight: FontWeight.bold)),
                                                style: ElevatedButton.styleFrom(
                                                    backgroundColor: _tealPrimary,
                                                    foregroundColor: Colors.white,
                                                    elevation: 0,
                                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                ),
                                            ),
                                        ),
                                    ],
                                )
                            ],
                        ),
                    ),
                );
            },
        );
    }

    @override
    Widget build(BuildContext context) {
        final Query dbRef = FirebaseDatabase.instance.ref().child('users_data/$_currentUid/expenses');
        double toolbarHeightAmt = (_isSearchVisible ? 64.0 : 0.0) + (_isFilterVisible ? 54.0 : 0.0);

        return Scaffold(
            backgroundColor: _bgSlateClean,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _textSlatePrimary),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Text("Daftar Pengeluaran", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                centerTitle: true,
                actions: [
                    IconButton(icon: Icon(Icons.search_rounded, color: _isSearchVisible ? _tealPrimary : _textSlateMuted, size: 22), onPressed: () => setState(() => _isSearchVisible = !_isSearchVisible)),
                    IconButton(icon: Icon(Icons.filter_list_rounded, color: _isFilterVisible ? _tealPrimary : _textSlateMuted, size: 22), onPressed: () => setState(() => _isFilterVisible = !_isFilterVisible)),
                    IconButton(
                        icon: Icon(Icons.refresh_rounded, color: _textSlateMuted, size: 22), 
                        onPressed: () {
                            setState(() {});
                            _showSnackBar("🔄 Daftar pengeluaran berhasil diperbarui!", _tealPrimary);
                        },
                    )
                ],
            ),
            body: RefreshIndicator(
                onRefresh: () async => setState(() {}),
                color: _tealPrimary,
                child: StreamBuilder<DatabaseEvent>(
                    stream: dbRef.onValue,
                    builder: (context, snapshot) {
                        List<Map<String, dynamic>> liveExpenses = [];
                        int totalBiayaRaw = 0;
                        int jumlahNota = 0;

                        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                            try {
                                final Map<dynamic, dynamic> dataMap = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                                dataMap.forEach((key, val) {
                                    final Map<dynamic, dynamic> exp = val as Map<dynamic, dynamic>;
                                    
                                    if (exp['is_hidden'] == true) return;

                                    final int amt = int.tryParse(exp['amount']?.toString() ?? '0') ?? 0;
                                    final String keperluanText = exp['title']?.toString() ?? exp['description']?.toString() ?? 'Pengeluaran';
                                    final String tgl = exp['date']?.toString() ?? 'Juni 2026';

                                    totalBiayaRaw += amt;
                                    jumlahNota++;

                                    liveExpenses.add({
                                        'id': key.toString(),
                                        'keperluan': keperluanText,
                                        'nominal': amt,
                                        'nominal_str': _formatRupiah(amt),
                                        'tanggal': tgl,
                                    });
                                });
                            } catch (_) {}
                        }

                        final filteredList = liveExpenses.where((item) {
                            final String tglStr = item['tanggal'].toString().toLowerCase();
                            bool matchesPeriod = true;
                            
                            final List<String> namaBulanSingkat = ['jan', 'feb', 'mar', 'apr', 'mei', 'jun', 'jul', 'agu', 'sep', 'okt', 'nov', 'des'];
                            final DateTime sekarang = DateTime.now();
                            final String bulanSekarang = namaBulanSingkat[sekarang.month - 1];
                            final String tahunSekarang = sekarang.year.toString();
                        
                            if (_selectedPeriod == 'Bulan Ini') {
                                matchesPeriod = tglStr.contains(bulanSekarang) && tglStr.contains(tahunSekarang);
                            } else if (_selectedPeriod == 'Bulan Lalu') {
                                final int bulanLaluIdx = sekarang.month == 1 ? 11 : sekarang.month - 2;
                                final String bulanLalu = namaBulanSingkat[bulanLaluIdx];
                                final String tahunLalu = sekarang.month == 1 ? (sekarang.year - 1).toString() : tahunSekarang;
                                matchesPeriod = tglStr.contains(bulanLalu) && tglStr.contains(tahunLalu);
                            }
                            
                            final matchesSearch = item['keperluan'].toLowerCase().contains(_searchQuery.toLowerCase());
                            return matchesPeriod && matchesSearch;
                        }).toList();

                        return CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            slivers: [
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 4.0),
                                        child: _buildKuantitasOverviewCard(
                                            total: _formatRupiah(totalBiayaRaw),
                                            nota: '$jumlahNota',
                                        ),
                                    ),
                                ),
                                if (toolbarHeightAmt > 0)
                                    SliverAppBar(
                                        backgroundColor: _bgSlateClean,
                                        pinned: true,
                                        automaticallyImplyLeading: false,
                                        toolbarHeight: toolbarHeightAmt,
                                        title: Column(
                                            children: [
                                                if (_isSearchVisible) _buildSearchSection(),
                                                if (_isSearchVisible && _isFilterVisible) const SizedBox(height: 12),
                                                if (_isFilterVisible) _buildFilterChipsRow(),
                                            ],
                                        ),
                                    ),
                                filteredList.isEmpty
                                    ? const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: Text("Belum ada pengeluaran di buku kas"))))
                                    : SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                        sliver: SliverList(
                                            delegate: SliverChildBuilderDelegate(
                                                (context, index) => _buildExpenseCard(filteredList[index]),
                                                childCount: filteredList.length,
                                            ),
                                        ),
                                      ),
                            ],
                        );
                    },
                ),
            ),
            floatingActionButton: FloatingActionButton(
                onPressed: () {
                    Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const DetailPengeluaranPage(mode: PengeluaranMode.add),
                    ));
                },
                backgroundColor: _tealPrimary,
                elevation: 2,
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
            ),
        );
    }

    Widget _buildKuantitasOverviewCard({required String total, required String nota}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24.0), border: Border.all(color: _borderSlateLight, width: 1.2)),
            child: Row(
                children: [
                    _buildStatItem('Total Operasional', total, _tealPrimary),
                    Container(height: 32, width: 1, color: const Color(0xFFF1F5F9)),
                    _buildStatItem('Jumlah Transaksi', nota, _textSlatePrimary),
                ],
            ),
        );
    }

    Widget _buildStatItem(String label, String value, Color color) {
        return Expanded(
            child: Column(
                children: [
                    Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
                    const SizedBox(height: 4),
                    Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: _textSlateMuted)),
                ],
            ),
        );
    }

    Widget _buildSearchSection() {
        return Row(
            children: [
                Expanded(
                    child: Container(
                        height: 52,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _borderSlateLight, width: 1.2)),
                        child: TextField(
                            controller: _searchController,
                            style: TextStyle(color: _textSlatePrimary, fontSize: 15),
                            onChanged: (val) => setState(() => _searchQuery = val),
                            decoration: InputDecoration(
                                hintText: 'Cari nama pengeluaran/nota...',
                                hintStyle: TextStyle(color: _textSlateMuted.withOpacity(0.5), fontSize: 14),
                                prefixIcon: Icon(Icons.search_rounded, color: _textSlateMuted, size: 20),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                        ),
                    ),
                ),
                IconButton(icon: Icon(Icons.close_rounded, color: _textSlateMuted), onPressed: () => setState(() { _searchController.clear(); _searchQuery = ''; _isSearchVisible = false; })),
            ],
        );
    }

    Widget _buildFilterChipsRow() {
        final periods = ['Semua', 'Bulan Ini', 'Bulan Lalu'];
        return Row(
            children: [
                Expanded(
                    child: SizedBox(
                        height: 42,
                        child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: periods.length,
                            itemBuilder: (context, index) {
                                final prd = periods[index];
                                final isActive = _selectedPeriod == prd;
                                return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Material(
                                        color: isActive ? _tealPrimary : Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                            onTap: () => setState(() => _selectedPeriod = prd),
                                            borderRadius: BorderRadius.circular(12),
                                            child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: isActive ? _tealPrimary : _borderSlateLight)),
                                                child: Text(prd, style: TextStyle(fontSize: 13, color: isActive ? Colors.white : _textSlatePrimary, fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
                                            ),
                                        ),
                                    ),
                                );
                            },
                        ),
                    ),
                ),
                IconButton(icon: Icon(Icons.close_rounded, color: _textSlateMuted), onPressed: () => setState(() => _isFilterVisible = false)),
            ],
        );
    }

    Widget _buildExpenseCard(Map<String, dynamic> item) {
        return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _borderSlateLight, width: 1.2)),
            child: Row(
                children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Text(item['keperluan'], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _textSlatePrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text(item['tanggal'], style: TextStyle(fontSize: 13, color: _textSlateMuted)),
                            ],
                        ),
                    ),
                    const SizedBox(width: 12),
                    Text(item['nominal_str'], style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                    const SizedBox(width: 8),
                    IconButton(
                        icon: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF94A3B8)),
                        onPressed: () => _showDetailBottomSheet(item),
                    ),
                ],
            ),
        );
    }
}
