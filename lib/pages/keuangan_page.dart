import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'sub-pages/detail_pengeluaran_page.dart'; 
import 'sub-pages/tagihan_page.dart'; 
import 'sub-pages/pembayaran_page.dart'; 
import 'sub-pages/laporan_page.dart'; 
import 'sub-pages/pengaturan_link_page.dart';
import 'sub-pages/daftar_pengeluaran_page.dart'; 

class KeuanganPage extends StatefulWidget {
    const KeuanganPage({Key? key}) : super(key: key);

    @override
    State<KeuanganPage> createState() => _KeuanganPageState();
}

class _KeuanganPageState extends State<KeuanganPage> {
    String _selectedPeriod = 'Bulan Ini';
    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    Map<dynamic, dynamic> _incomingPayments = {};
    String _subscribedPropertyId = '';

    void _subscribeIncomingPayments(String propertyId) {
        FirebaseDatabase.instance
            .ref()
            .child('public_data/$propertyId/incoming_payments')
            .onValue
            .listen((event) {
                if (!mounted) return;
                setState(() {
                    _incomingPayments = (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
                });
            });
    }
bool _isInPeriod(int ts) {
    if (ts <= 0) return false;
    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final DateTime now = DateTime.now();
    if (_selectedPeriod == 'Bulan Ini') {
        return dt.year == now.year && dt.month == now.month;
    } else if (_selectedPeriod == 'Bulan Lalu') {
        final DateTime prev = DateTime(now.year, now.month - 1);
        return dt.year == prev.year && dt.month == prev.month;
    } else if (_selectedPeriod == 'Tahun Ini') {
        return dt.year == now.year;
    }
    return true;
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

    void _showAddDataBottomSheet() {
        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                                Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(color: const Color(0xFFCFD8DC), borderRadius: BorderRadius.circular(2)),
                                ),
                                const SizedBox(height: 16),
                                _buildBottomSheetTile(Icons.add_card_rounded, 'Catat Pembayaran', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(builder: (context) => const PembayaranPage()));
                                }),
                                _buildBottomSheetTile(Icons.shopping_bag_outlined, 'Catat Pengeluaran', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(builder: (context) => const DetailPengeluaranPage(mode: PengeluaranMode.add)));
                                }),
                                _buildBottomSheetTile(Icons.receipt_outlined, 'Buat Tagihan Baru', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(builder: (context) => const TagihanPage()));
                                }),
                            ],
                        ),
                    ),
                );
            },
        );
    }

    Widget _buildBottomSheetTile(IconData icon, String title, VoidCallback onTap) {
        return Material(
            color: Colors.transparent,
            child: InkWell(
                onTap: onTap,
                child: ListTile(
                    leading: Icon(icon, color: const Color(0xFF0F766E)),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 16)),
                ),
            ),
        );
    }

    @override
    Widget build(BuildContext context) {
        final DatabaseReference rootRef = FirebaseDatabase.instance.ref();

        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1), 
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: rootRef.child('users_data/$_currentUid').onValue,
                    builder: (context, snapshot) {
                        int totalPemasukanRaw = 0;
                        int totalPengeluaranRaw = 0; 
                        int pendingCount = 0;
                        int overdueCount = 0;
                        List<Map<String, dynamic>> rawTransactionList = [];
if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
    final Map<dynamic, dynamic> userData = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

    String propertyId = '';
    if (userData['profile'] is Map) {
        propertyId = ((userData['profile'] as Map)['public_code']?.toString() ?? '');
    }
    if (propertyId.isNotEmpty && propertyId != _subscribedPropertyId) {
        _subscribedPropertyId = propertyId;
        _subscribeIncomingPayments(propertyId);
    }

                            if (userData['rooms'] != null) {
                                final Map<dynamic, dynamic> rooms = userData['rooms'] as Map<dynamic, dynamic>;
                                rooms.forEach((key, val) {
                                    if (val['has_pending'] == true) overdueCount++;
                                });
                            }
if (userData['expenses'] != null) {
    final Map<dynamic, dynamic> expenses = userData['expenses'] as Map<dynamic, dynamic>;
    expenses.forEach((key, val) {
        if (val['is_hidden'] == true) return;
        final int expTs = int.tryParse(val['timestamp']?.toString() ?? '0') ?? 0;
        if (!_isInPeriod(expTs)) return;
        final int amt = int.tryParse(val['amount']?.toString() ?? '0') ?? 0;
        totalPengeluaranRaw += amt;
    });
}
if (_incomingPayments.isNotEmpty) {
    _incomingPayments.forEach((key, val) {
        final String cleanAmtStr = (val['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
        final int amt = int.tryParse(cleanAmtStr) ?? 0;
        final String status = val['status']?.toString() ?? '';
        final String roomId = val['room_id']?.toString() ?? '';
        final String period = val['payment_period']?.toString() ?? 'Bulan Ini';

        if (status == 'pending' || status == 'awaiting_payment' || status == 'awaiting_verification') {
            pendingCount++;
        }

        String namaKamar = 'Kamar';
        if (userData['rooms'] != null && userData['rooms'][roomId] != null) {
            namaKamar = 'Kamar ${userData['rooms'][roomId]['room_name'] ?? ''}';
        }

        rawTransactionList.add({
            'kamar': namaKamar,
            'nominal': _formatRupiah(amt),
            'tanggal': period,
            'status': 'Web Publik',
            'isPlus': false,
            'timestamp': int.tryParse(val['timestamp']?.toString() ?? '0') ?? 0,
        });
    });
}

                            if (userData['payments'] != null) {
                                final Map<dynamic, dynamic> payments = userData['payments'] as Map<dynamic, dynamic>;
                                payments.forEach((key, val) {
                                    if (val['is_archived'] == true) return;
                                    final String cleanAmtStr = (val['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
                                    final int amt = int.tryParse(cleanAmtStr) ?? 0;
                                    final String status = val['status']?.toString() ?? '';
                                    final String roomId = val['room_id']?.toString() ?? '';
                                    final String period = val['payment_period']?.toString() ?? 'Bulan Ini';
                                    final int paymentTs = int.tryParse(val['verified_at']?.toString() ?? val['timestamp']?.toString() ?? '0') ?? 0;

                                    final bool isVerified = status == 'verified' || status == 'success';
                                    if ((isVerified || status == 'cancelled') && _isInPeriod(paymentTs)) {
                                        totalPemasukanRaw += amt;
                                    }

                                    String namaKamar = 'Kamar';
                                    if (userData['rooms'] != null && userData['rooms'][roomId] != null) {
                                        namaKamar = 'Kamar ${userData['rooms'][roomId]['room_name'] ?? ''}';
                                    }

                                    String statusVisual = 'Dikonfirmasi';
                                    if (status == 'cancelled' || status == 'rejected') statusVisual = 'Ditolak';

                                    rawTransactionList.add({
                                        'kamar': namaKamar,
                                        'nominal': (statusVisual == 'Ditolak' ? '' : '+') + _formatRupiah(amt),
                                        'tanggal': period,
                                        'status': statusVisual,
                                        'isPlus': isVerified || status == 'cancelled',
                                        'timestamp': int.tryParse(val['verified_at']?.toString() ?? val['timestamp']?.toString() ?? '0') ?? 0,
                                    });
                                });
                            }

                            rawTransactionList.sort((a, b) => b['timestamp'].compareTo(a['timestamp']));
                        }
final List<Map<String, dynamic>> filteredTransactions = rawTransactionList.where((tx) {
    return _isInPeriod((tx['timestamp'] as int?) ?? 0);
}).toList();

                        final int labaBersihRaw = totalPemasukanRaw - totalPengeluaranRaw;

                        return RefreshIndicator(
                            onRefresh: () async {
                                setState(() {});
                            },
                            color: const Color(0xFF0F766E),
                            backgroundColor: Colors.white,
                            child: CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                                slivers: [
                                    SliverAppBar(
                                        backgroundColor: Colors.white,
                                        elevation: 0,
                                        scrolledUnderElevation: 0,
                                        pinned: false, 
                                        title: const Text(
                                            'Keuangan Properti',
                                            style: TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.bold),
                                        ),
                                        centerTitle: true,
                                    ),

                                    SliverAppBar(
                                        backgroundColor: const Color(0xFFECEFF1), 
                                        elevation: 0,
                                        scrolledUnderElevation: 0,
                                        pinned: true, 
                                        automaticallyImplyLeading: false,
                                        toolbarHeight: 74, 
                                        title: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                            child: _buildPeriodFilterRow(),
                                        ),
                                    ),

                                    SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                        sliver: SliverList(
                                            delegate: SliverChildListDelegate([
                                                _buildCardWrapper(child: _buildFunctionalBalanceList(
                                                    _formatRupiah(totalPemasukanRaw),
                                                    _formatRupiah(totalPengeluaranRaw),
                                                    _formatRupiah(labaBersihRaw),
                                                    pendingCount,
                                                    overdueCount
                                                )),
                                                const SizedBox(height: 16),
                                                _buildCardWrapper(child: _buildFinanceHubList()),
                                                const SizedBox(height: 16),
                                                _buildCardWrapper(child: _buildTransactionHistoryList(filteredTransactions)),
                                            ]),
                                        ),
                                    ),
                                ],
                            ),
                        );
                    },
                ),
            ),
            floatingActionButton: FloatingActionButton(
                onPressed: _showAddDataBottomSheet,
                backgroundColor: const Color(0xFF0F766E),
                elevation: 2,
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
            ),
        );
    }

    Widget _buildCardWrapper({required Widget child}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24.0), 
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0), 
                border: Border.all(color: const Color(0xFFCFD8DC), width: 1.2),
            ),
            child: child,
        );
    }

    Widget _buildPeriodFilterRow() {
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                const Text(
                    "Buku Kas",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF475569)),
                ),
                Container(
                    height: 44, 
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCFD8DC), width: 1.2),
                    ),
                    child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                            value: _selectedPeriod,
                            icon: const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF0F766E), size: 24),
                            style: const TextStyle(color: Color(0xFF0F766E), fontSize: 15, fontWeight: FontWeight.bold),
                            onChanged: (String? val) {
                                if (val != null) setState(() => _selectedPeriod = val);
                            },
                            items: <String>['Bulan Ini', 'Bulan Lalu', 'Tahun Ini'].map((String value) {
                                return DropdownMenuItem<String>(value: value, child: Text(value));
                            }).toList(),
                        ),
                    ),
                ),
            ],
        );
    }

    Widget _buildFunctionalBalanceList(String masuk, String keluar, String laba, int pending, int overdue) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Text('Ikhtisar Saldo', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A))),
                const SizedBox(height: 18),
                _buildDataRowItem("Total Pemasukan", masuk, const Color(0xFF0F766E)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Total Pengeluaran", keluar, const Color(0xFF1E293B)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Estimasi Laba Bersih", laba, const Color(0xFF0F766E)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Belum Diverifikasi", "$pending Transaksi", const Color(0xFF475569)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                        Row(
                            children: const [
                                Text('• ', style: TextStyle(color: Color(0xFFEF4444), fontSize: 16, fontWeight: FontWeight.bold)),
                                Text("Tunggakan Sewa Kos", style: TextStyle(fontSize: 15, color: Color(0xFF64748B), fontWeight: FontWeight.w400)),
                            ],
                        ),
                        Text("$overdue Unit", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xFF991B1B))),
                    ],
                ),
            ],
        );
    }

    Widget _buildDataRowItem(String title, String value, Color valueColor) {
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                Text(title, style: const TextStyle(fontSize: 15, color: Color(0xFF64748B), fontWeight: FontWeight.w400)),
                Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: valueColor)),
            ],
        );
    }

    Widget _buildFinanceHubList() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Text('Menu Pengelolaan Kas', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A))),
                const SizedBox(height: 12),
                _buildMenuRowItem(Icons.receipt_long_rounded, 'Manajemen Data Tagihan', 'Kelola & distribusikan invoice', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const TagihanPage()));
                }),
                _buildMenuRowItem(Icons.verified_rounded, 'Verifikasi Pembayaran', 'Konfirmasi setoran dana masuk', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const PembayaranPage()));
                }),
                _buildMenuRowItem(Icons.qr_code_scanner_rounded, 'Link Pembayaran PRO', 'Tautan & QR Code portal publik', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const PengaturanLinkPage()));
                }),
                _buildMenuRowItem(Icons.shopping_bag_rounded, 'Biaya & Pengeluaran Operasional', 'Catat nota belanja rutin kos', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const DaftarPengeluaranPage()));
                }),
                _buildMenuRowItem(Icons.analytics_rounded, 'Laporan & Analisis Kas', 'Grafik laba rugi bulanan', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const LaporanPage()));
                }),
            ],
        );
    }

    Widget _buildMenuRowItem(IconData icon, String title, String subtitle, VoidCallback onTap) {
        return Container(
            margin: const EdgeInsets.symmetric(vertical: 4.0),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                        child: Row(
                            children: [
                                Icon(icon, color: const Color(0xFF0F766E), size: 20),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF1E293B))),
                                            const SizedBox(height: 2),
                                            Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w400)),
                                        ],
                                    ),
                                ),
                                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF94A3B8)),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _buildTransactionHistoryList(List<Map<String, dynamic>> transactions) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                        const Text('Riwayat Pembayaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A))),
                        TextButton(
                            onPressed: () {
                                Navigator.push(context, MaterialPageRoute(builder: (context) => const PembayaranPage()));
                            },
                            style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), 
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
                            ),
                            child: const Text('Lihat Semua', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
                        ),
                    ],
                ),
                const SizedBox(height: 10),
                transactions.isEmpty 
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20.0),
                        child: Center(child: Text("Belum ada transaksi di periode ini", style: TextStyle(fontSize: 14, color: Color(0xFF64748B)))),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: transactions.length > 5 ? 5 : transactions.length, 
                        separatorBuilder: (context, index) => const Divider(height: 24, color: Color(0xFFF1F5F9)),
                        itemBuilder: (context, index) {
                            final tx = transactions[index];
                            final bool isPlusTransaction = tx['isPlus'] == true;
                            final String statusText = tx['status']?.toString() ?? '';
                            
                            Color statusColor = const Color(0xFF64748B); 
                            if (statusText == 'Dikonfirmasi') statusColor = const Color(0xFF0F766E); 
                            if (statusText == 'Ditolak') statusColor = const Color(0xFFEF4444); 

                            return Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                Text(
                                                    tx['kamar']?.toString() ?? 'Kamar', 
                                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A)),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                    children: [
                                                        Flexible(
                                                            child: Text(
                                                                statusText,
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: TextStyle(fontSize: 13, color: statusColor, fontWeight: FontWeight.bold),
                                                            ),
                                                        ),
                                                        Flexible(
                                                            child: Text(
                                                                ' • ${tx['tanggal'] ?? ''}',
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w400),
                                                            ),
                                                        ),
                                                    ],
                                                ),
                                            ],
                                        ),
                                    ),
                                    const SizedBox(width: 16), 
                                    Flexible(
                                        child: Text(
                                            tx['nominal']?.toString() ?? 'Rp 0',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 15, 
                                                fontWeight: FontWeight.w500, 
                                                color: isPlusTransaction ? const Color(0xFF0F766E) : const Color(0xFF1E293B),
                                            ),
                                        ),
                                    ),
                                ],
                            );
                        },
                    ),
            ],
        );
    }
}
