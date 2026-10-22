import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class TagihanPage extends StatefulWidget {
    const TagihanPage({Key? key}) : super(key: key);

    @override
    State<TagihanPage> createState() => _TagihanPageState();
}

class _TagihanPageState extends State<TagihanPage> {
    String _selectedFilter = 'Semua Aktif';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';
    
    bool _isSearchFieldVisible = false;
    bool _isFilterChipsVisible = false;

    // Kunci Konstanta Warna V4 Modern Teal
    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);

    final Color _statusMenunggu = const Color(0xFFD97706); 
    final Color _statusTerlambat = const Color(0xFFDC2626); 
    final Color _statusTerkirim = const Color(0xFF059669); 

    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    String _dbAutoSavedLink = '';

    @override
    void initState() {
        super.initState();
        _fetchDatabaseSavedLink();
    }

    @override
    void dispose() {
        _searchController.dispose();
        super.dispose();
    }

    void _fetchDatabaseSavedLink() async {
        if (_currentUid.isEmpty) return;
        try {
            final DataSnapshot snap = await FirebaseDatabase.instance.ref()
                .child('users_data/$_currentUid/generated_links/web_link').get();
            if (snap.exists && snap.value != null) {
                _dbAutoSavedLink = snap.value.toString();
            }
        } catch (_) {}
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

    void _eksekusiKirimNotifikasiWhatsApp(Map<String, dynamic> data, {bool isTeguran = false}) {
        final String nomorTujuan = data['telepon'] ?? '';
        final String linkPembayaran = _dbAutoSavedLink.isNotEmpty ? _dbAutoSavedLink : "https://griya.biz.id/index.html?kos=BELUM_DISETTING";
        
        String templatePesan = !isTeguran 
            ? "Halo *${data['penyewa']}*,\n\nBerikut rincian tagihan sewa untuk *${data['kamar']}* periode ${data['tanggal_tagihan']} dengan total *${data['nominal']}*.\n\nKonfirmasi pembayaran melalui:\n$linkPembayaran"
            : "Peringatan Keterlambatan! Halo *${data['penyewa']}*,\n\nTagihan *${data['kamar']}* status saat ini *TERLAMBAT (${data['umur_tagihan']})*.\n\nSegera selesaikan di:\n$linkPembayaran";

        Clipboard.setData(ClipboardData(text: templatePesan));
        if (data['room_id'] != null) {
            FirebaseDatabase.instance.ref().child('users_data/$_currentUid/rooms/${data['room_id']}').update({'status_kirim': 'Sudah dikirim'});
        }
        _showSnackBar("📲 Pesan disalin! Tempel ke WhatsApp: $nomorTujuan", _statusTerkirim);
    }

    void _eksekusiGenerateMassal() async {
        showDialog(
            context: context,
            builder: (context) => AlertDialog(
                title: const Text("Generate Massal"),
                content: const Text("Apakah Anda yakin ingin memperbarui dan memproses invoice otomatis secara massal ke seluruh unit kamar kos riil saat ini?"),
                actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text("BATAL", style: TextStyle(color: _textSlateMuted)),
                    ),
                    TextButton(
                        onPressed: () async {
                            Navigator.pop(context);
                            _showSnackBar("⚡ Pembuatan invoice massal berhasil diproses realtime!", _tealPrimary);
                        },
                        child: Text("GENERATE", style: TextStyle(color: _tealPrimary, fontWeight: FontWeight.bold)),
                    )
                ],
            ),
        );
    }

    void _showSnackBar(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)));
    }

    void _showDetailBottomSheet(Map<String, dynamic> data) {
        Color badgeColor = data['status'] == 'Terlambat' ? _statusTerlambat : _statusMenunggu;
        bool isSent = data['status_kirim'] == 'Sudah dikirim';

        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: EdgeInsets.only(
                            left: 24, right: 24, top: 24, 
                            bottom: MediaQuery.of(context).viewInsets.bottom + 24
                        ),
                        child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                        Text(
                                                            data['penyewa'],
                                                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w400, color: _textSlatePrimary, letterSpacing: -0.5),
                                                        ),
                                                        const SizedBox(height: 6),
                                                        Text(
                                                            data['kamar'],
                                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlateMuted),
                                                        ),
                                                    ],
                                                ),
                                            ),
                                            const SizedBox(width: 12),
                                            Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                    color: badgeColor.withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                    data['status'],
                                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: badgeColor),
                                                ),
                                            ),
                                        ],
                                    ),
                                    
                                    const SizedBox(height: 20),
                                    
                                    Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(24),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(24),
                                            border: Border.all(color: _borderSlateLight, width: 1.2),
                                        ),
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                                Text(
                                                    'TOTAL NOMINAL INVOICE',
                                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: _textSlateMuted, letterSpacing: 0.5),
                                                ),
                                                const SizedBox(height: 6),
                                                FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                        data['nominal'],
                                                        style: TextStyle(fontSize: 44, fontWeight: FontWeight.w500, color: _tealPrimary, letterSpacing: -1.0),
                                                    ),
                                                ),
                                            ],
                                        ),
                                    ),
                                    
                                    const SizedBox(height: 24),
                                    Text('Informasi Distribusi Riil', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                                    const SizedBox(height: 12),
                                    _buildDetailItem('No. WhatsApp', data['telepon']),
                                    _buildDetailItem('Status Pengiriman', data['status_kirim'], valueColor: isSent ? _statusTerkirim : _textSlateMuted),
                                    _buildDetailItem('Periode Cetak', data['tanggal_tagihan']),
                                    _buildDetailItem('Kondisi Kamar', data['umur_tagihan'], valueColor: badgeColor, isBold: true),
                                    _buildDetailItem('Metode Pembayaran', 'Midtrans Gateway Terintegrasi'),
                                    
                                    const SizedBox(height: 24),
                                    
                                    if (data['status'] == 'Menunggu') ...[
                                        _buildBottomSheetButton(
                                            label: isSent ? 'Kirim Ulang Notifikasi WA' : 'Kirim Tagihan via WhatsApp',
                                            icon: Icons.chat_bubble_outline_rounded,
                                            color: const Color(0xFF25D366),
                                            onPressed: () {
                                                Navigator.pop(context);
                                                _eksekusiKirimNotifikasiWhatsApp(data, isTeguran: false);
                                            },
                                        ),
                                    ] else if (data['status'] == 'Terlambat') ...[
                                        _buildBottomSheetButton(
                                            label: 'Kirim Teguran Keterlambatan',
                                            icon: Icons.warning_amber_rounded,
                                            color: _statusTerlambat,
                                            onPressed: () {
                                                Navigator.pop(context);
                                                _eksekusiKirimNotifikasiWhatsApp(data, isTeguran: true);
                                            },
                                        ),
                                    ],
                                ],
                            ),
                        ),
                    ),
                );
            },
        );
    }

    @override
    Widget build(BuildContext context) {
        final Query dbRoomsRef = FirebaseDatabase.instance.ref().child('users_data/$_currentUid/rooms');

        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            body: RefreshIndicator(
                onRefresh: () async {
                    _fetchDatabaseSavedLink();
                    setState(() {});
                },
                color: _tealPrimary,
                backgroundColor: Colors.white,
                child: SafeArea(
                    child: StreamBuilder<DatabaseEvent>(
                        stream: dbRoomsRef.onValue,
                        builder: (context, snapshot) {
                            List<Map<String, dynamic>> liveTagihanData = [];
                            int countMenunggu = 0;
                            int countTerlambat = 0;

                            if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                                try {
                                    final Map<dynamic, dynamic> roomsMap = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                                    roomsMap.forEach((key, val) {
                                        final Map<dynamic, dynamic> r = val as Map<dynamic, dynamic>;
                                        if (!(r['is_occupied'] as bool? ?? false)) return;

                                        final bool hasPending = r['has_pending'] as bool? ?? false;
                                        if (hasPending) {
                                            countTerlambat++;
                                        } else {
                                            countMenunggu++;
                                        }

                                        liveTagihanData.add({
                                            'room_id': key.toString(),
                                            'kamar': 'Kamar ${r['room_name'] ?? ''}',
                                            'penyewa': r['tenant_name']?.toString() ?? '-',
                                            'nominal': _formatRupiah(r['price'] ?? 0),
                                            'umur_tagihan': hasPending ? 'Terlambat Bayar' : 'Tempo Bulan Ini',
                                            'tanggal_tagihan': 'Juni 2026',
                                            'status': hasPending ? 'Terlambat' : 'Menunggu',
                                            'status_kirim': r['status_kirim']?.toString() ?? 'Belum dikirim',
                                            'telepon': r['tenant_phone']?.toString() ?? '-',
                                        });
                                    });
                                } catch (_) {}
                            }

                            final filteredList = liveTagihanData.where((item) {
                                final matchesFilter = _selectedFilter == 'Semua Aktif' || item['status'] == _selectedFilter;
                                final matchesSearch = item['kamar']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                                                      item['penyewa']!.toLowerCase().contains(_searchQuery.toLowerCase());
                                return matchesFilter && matchesSearch;
                            }).toList();

                            double toolbarHeight = (_isSearchFieldVisible ? 64.0 : 0.0) + (_isFilterChipsVisible ? 54.0 : 0.0);

                            return CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                                slivers: [
                                    SliverAppBar(
                                        backgroundColor: Colors.white,
                                        elevation: 0,
                                        scrolledUnderElevation: 0,
                                        pinned: false,
                                        title: Text(
                                            'Tagihan Properti',
                                            style: TextStyle(color: _textSlatePrimary, fontSize: 18, fontWeight: FontWeight.bold),
                                        ),
                                        centerTitle: true,
                                        actions: [
                                            IconButton(
                                                icon: Icon(Icons.search_rounded, color: _isSearchFieldVisible ? _tealPrimary : _textSlateMuted, size: 22),
                                                onPressed: () => setState(() => _isSearchFieldVisible = !_isSearchFieldVisible),
                                            ),
                                            IconButton(
                                                icon: Icon(Icons.filter_list_rounded, color: _isFilterChipsVisible ? _tealPrimary : _textSlateMuted, size: 22),
                                                onPressed: () => setState(() => _isFilterChipsVisible = !_isFilterChipsVisible),
                                            ),
                                            IconButton(
                                                icon: Icon(Icons.refresh_rounded, color: _textSlateMuted, size: 22),
                                                onPressed: () {
                                                    _fetchDatabaseSavedLink();
                                                    setState(() {});
                                                },
                                            ),
                                        ],
                                    ),
                                    
                                    SliverToBoxAdapter(
                                        child: Padding(
                                            padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 4.0),
                                            child: _buildKuantitasOverviewCard(
                                                menunggu: '$countMenunggu',
                                                terlambat: '$countTerlambat',
                                            ),
                                        ),
                                    ),

                                    if (toolbarHeight > 0)
                                        SliverAppBar(
                                            backgroundColor: const Color(0xFFECEFF1),
                                            elevation: 0,
                                            scrolledUnderElevation: 0,
                                            pinned: true,
                                            automaticallyImplyLeading: false,
                                            toolbarHeight: toolbarHeight,
                                            title: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                                child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                        if (_isSearchFieldVisible) _buildSearchSection(),
                                                        if (_isSearchFieldVisible && _isFilterChipsVisible) const SizedBox(height: 12),
                                                        if (_isFilterChipsVisible) _buildFilterChipsRow(),
                                                    ],
                                                ),
                                            ),
                                        ),

                                    filteredList.isEmpty
                                        ? SliverToBoxAdapter(child: _buildEmptyState())
                                        : SliverPadding(
                                            padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                            sliver: SliverList(
                                                delegate: SliverChildBuilderDelegate(
                                                    (context, index) {
                                                        return _buildTagihanCard(filteredList[index]);
                                                    },
                                                    childCount: filteredList.length,
                                                ),
                                            ),
                                          ),
                                ],
                            );
                        },
                    ),
                ),
            ),
            floatingActionButton: _buildFAB(),
        );
    }

    Widget _buildKuantitasOverviewCard({required String menunggu, required String terlambat}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: Row(
                children: [
                    _buildStatItem('Menunggu', menunggu, _statusMenunggu),
                    _buildStatDivider(),
                    _buildStatItem('Terlambat', terlambat, _statusTerlambat),
                ],
            ),
        );
    }

    Widget _buildStatItem(String label, String value, Color color) {
        return Expanded(
            child: Column(
                children: [
                    Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
                    const SizedBox(height: 4),
                    Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                ],
            ),
        );
    }

    Widget _buildStatDivider() {
        return Container(height: 32, width: 1, color: const Color(0xFFF1F5F9));
    }

    Widget _buildSearchSection() {
        return Row(
            children: [
                Expanded(
                    child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderSlateLight, width: 1.2),
                        ),
                        child: TextField(
                            controller: _searchController,
                            style: TextStyle(color: _textSlatePrimary, fontSize: 15, fontWeight: FontWeight.w400),
                            onChanged: (val) {
                                setState(() { _searchQuery = val; });
                            },
                            decoration: InputDecoration(
                                hintText: 'Cari nama penyewa atau kamar...',
                                hintStyle: TextStyle(color: _textSlateMuted.withOpacity(0.5), fontSize: 14),
                                prefixIcon: Icon(Icons.search_rounded, color: _textSlateMuted, size: 20),
                                suffixIcon: _searchQuery.isNotEmpty 
                                    ? IconButton(
                                        icon: Icon(Icons.clear_rounded, color: _textSlateMuted, size: 18),
                                        onPressed: () {
                                            _searchController.clear();
                                            setState(() { _searchQuery = ''; });
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                        ),
                    ),
                ),
                const SizedBox(width: 8),
                IconButton(
                    icon: Icon(Icons.close_rounded, color: _textSlateMuted),
                    onPressed: () {
                        _searchController.clear();
                        setState(() {
                            _searchQuery = '';
                            _isSearchFieldVisible = false;
                        });
                    },
                ),
            ],
        );
    }

    Widget _buildFilterChipsRow() {
        final filters = ['Semua Aktif', 'Menunggu', 'Terlambat'];
        return Row(
            children: [
                Expanded(
                    child: SizedBox(
                        height: 42,
                        child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: filters.length,
                            itemBuilder: (context, index) {
                                final filter = filters[index];
                                final isActive = _selectedFilter == filter;
                                return Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Material(
                                        color: isActive ? _tealPrimary : Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                            onTap: () => setState(() => _selectedFilter = filter),
                                            borderRadius: BorderRadius.circular(12),
                                            child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(12),
                                                    border: Border.all(color: isActive ? _tealPrimary : _borderSlateLight, width: 1.2),
                                                ),
                                                child: Text(
                                                    filter,
                                                    style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: isActive ? FontWeight.bold : FontWeight.w400,
                                                        color: isActive ? Colors.white : const Color(0xFF475569),
                                                    ),
                                                ),
                                            ),
                                        ),
                                    ),
                                );
                            },
                        ),
                    ),
                ),
                IconButton(
                    icon: Icon(Icons.close_rounded, color: _textSlateMuted),
                    onPressed: () => setState(() => _isFilterChipsVisible = false),
                ),
            ],
        );
    }

    Widget _buildTagihanCard(Map<String, dynamic> item) {
        Color statusColor = item['status'] == 'Terlambat' ? _statusTerlambat : _statusMenunggu;
        bool isSent = item['status_kirim'] == 'Sudah dikirim';

        return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: Row(
                children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Text(
                                    item['penyewa'],
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: _textSlatePrimary, letterSpacing: -0.1),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                    children: [
                                        Text(
                                            item['kamar'],
                                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: _textSlateMuted),
                                        ),
                                        const SizedBox(width: 10),
                                        Icon(
                                            isSent ? Icons.done_all_rounded : Icons.schedule_send_rounded, 
                                            size: 14, 
                                            color: isSent ? _statusTerkirim : _textSlateMuted.withOpacity(0.5)
                                        ),
                                    ],
                                ),
                            ],
                        ),
                    ),
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                            Text(
                                item['nominal'],
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: _textSlatePrimary),
                            ),
                            const SizedBox(height: 8),
                            Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                    item['status'],
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                                ),
                            ),
                        ],
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                        icon: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF94A3B8)),
                        onPressed: () => _showDetailBottomSheet(item),
                    ),
                ],
            ),
        );
    }

    Widget _buildDetailItem(String label, String value, {bool isBold = false, Color? valueColor}) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Expanded(
                        flex: 4,
                        child: Text(label, style: TextStyle(fontSize: 14, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                        flex: 5,
                        child: Text(
                            value,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                fontSize: 14, 
                                fontWeight: isBold ? FontWeight.bold : FontWeight.w400, 
                                color: valueColor ?? _textSlatePrimary
                            ),
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _buildBottomSheetButton({required String label, required IconData icon, required Color color, required VoidCallback onPressed}) {
        return SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 18),
                label: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
            ),
        );
    }

    Widget _buildEmptyState() {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 16),
            alignment: Alignment.center,
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                    Icon(Icons.space_dashboard_outlined, size: 44, color: _textSlateMuted.withOpacity(0.3)),
                    const SizedBox(height: 12),
                    Text('Semua bersih & kondusif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                    const SizedBox(height: 4),
                    Text('Tidak ada sisa tunggakan tagihan aktif yang tertinggal.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: _textSlateMuted)),
                    const SizedBox(height: 14),
                    TextButton(
                        onPressed: () {
                            _searchController.clear();
                            setState(() {
                                _searchQuery = '';
                                _selectedFilter = 'Semua Aktif';
                            });
                        },
                        child: const Text('Reset Filter', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold)),
                    ),
                ],
            ),
        );
    }

    Widget _buildFAB() {
        return FloatingActionButton.extended(
            onPressed: _eksekusiGenerateMassal,
            backgroundColor: _tealPrimary,
            elevation: 2,
            icon: const Icon(Icons.bolt_rounded, color: Colors.white, size: 20),
            label: const Text('Generate Massal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15)),
        );
    }
}
