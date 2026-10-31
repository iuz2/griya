import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/invoice.dart';
import '../../models/payment.dart';
import '../../models/expense.dart';
import '../../services/invoice_service.dart';
import '../../services/payment_service.dart';
import '../../services/expense_service.dart';
import '../../utils/formatters.dart';
import 'detail_pengeluaran_page.dart';
import 'tagihan_page.dart';
import 'pembayaran_page.dart';
import 'laporan_page.dart';
import 'daftar_pengeluaran_page.dart';
import '../pengaturan/pengaturan_link_page.dart';
class KeuanganPage extends StatefulWidget {
    const KeuanganPage({super.key});

    @override
    State<KeuanganPage> createState() => _KeuanganPageState();
}

class _KeuanganPageState extends State<KeuanganPage> {
    String _selectedPeriod = 'Bulan Ini';
    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    late final PaymentService _paymentService;
    late final ExpenseService _expenseService;
    late final InvoiceService _invoiceService;

    StreamSubscription<List<Payment>>? _paymentSub;
    StreamSubscription<List<Expense>>? _expenseSub;
    StreamSubscription<List<Invoice>>? _invoiceSub;

    List<Payment> _payments = [];
    List<Expense> _expenses = [];
    List<Invoice> _invoices = [];

    @override
    void initState() {
        super.initState();
        _paymentService = PaymentService(uid: _currentUid);
        _expenseService = ExpenseService(uid: _currentUid);
        _invoiceService = InvoiceService(uid: _currentUid);

        _paymentSub = _paymentService.payments.listen((list) {
            if (mounted) setState(() => _payments = list);
        });
        _expenseSub = _expenseService.expenses.listen((list) {
            if (mounted) setState(() => _expenses = list);
        });
        _invoiceSub = _invoiceService.invoices.listen((list) {
            if (mounted) setState(() => _invoices = list);
        });

        _paymentService.initialize();
        _expenseService.initialize();
        _invoiceService.initialize();
    }

    @override
    void dispose() {
        _paymentSub?.cancel();
        _expenseSub?.cancel();
        _invoiceSub?.cancel();
        _paymentService.dispose();
        _expenseService.dispose();
        _invoiceService.dispose();
        super.dispose();
    }

    Map<String, dynamic> _paymentToTx(Payment p) {
        String status;
        bool isPlus = false;
        String nominal;

        if (p.isPending) {
            status = 'Menunggu';
            nominal = formatRupiah(p.amount);
        } else if (p.isRejected) {
            status = p.isFromPublic ? 'Ditolak' : 'Batal';
            nominal = formatRupiah(p.amount);
        } else {
            status = 'Lunas';
            isPlus = true;
            nominal = '+${formatRupiah(p.amount)}';
        }

        return {
            'kamar': p.roomName.isNotEmpty ? 'Kamar ${p.roomName}' : 'Kamar',
            'nominal': nominal,
            'tanggal': p.period,
            'status': status,
            'isPlus': isPlus,
            'timestamp': p.effectiveTs,
        };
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
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFCFD8DC),
                                        borderRadius: BorderRadius.circular(2),
                                    ),
                                ),
                                const SizedBox(height: 16),
                                _buildBottomSheetTile(Icons.add_card_rounded, 'Catat Pembayaran', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(
                                        builder: (context) => const PembayaranPage()));
                                }),
                                _buildBottomSheetTile(Icons.shopping_bag_outlined, 'Catat Pengeluaran', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(
                                        builder: (context) => const DetailPengeluaranPage(mode: PengeluaranMode.add)));
                                }),
                                _buildBottomSheetTile(Icons.receipt_outlined, 'Buat Tagihan Baru', () {
                                    Navigator.pop(context);
                                    Navigator.push(context, MaterialPageRoute(
                                        builder: (context) => const TagihanPage()));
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
        final DateTime now = DateTime.now();

        int totalPemasukan = 0;
        int totalPengeluaran = 0;
        int pendingCount = 0;
        int overdueCount = 0;
        final List<Map<String, dynamic>> rawTransactions = [];

        for (final p in _payments) {
            if (p.isArchived) continue;
            if (p.isPending) pendingCount++;
            if (!p.isInPeriod(period: _selectedPeriod, reference: now)) continue;
            if (!p.isFromPublic && p.isVerified) {
                totalPemasukan += p.amount;
            }
            rawTransactions.add(_paymentToTx(p));
        }

        for (final e in _expenses) {
            if (e.isHidden) continue;
            if (!e.isInPeriod(_selectedPeriod, now)) continue;
            totalPengeluaran += e.amount;
        }

        for (final inv in _invoices) {
            if (inv.isOverdue) overdueCount++;
        }

        rawTransactions.sort((a, b) =>
            (b['timestamp'] as int).compareTo(a['timestamp'] as int));

        final int labaBersih = totalPemasukan - totalPengeluaran;

        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            body: SafeArea(
                child: RefreshIndicator(
                    onRefresh: () async {
                        setState(() {});
                    },
                    color: const Color(0xFF0F766E),
                    backgroundColor: Colors.white,
                    child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics()),
                        slivers: [
                            const SliverAppBar(
                                backgroundColor: Colors.white,
                                elevation: 0,
                                scrolledUnderElevation: 0,
                                pinned: false,
                                title: Text(
                                    'Keuangan',
                                    style: TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                    ),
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
                                        _buildCardWrapper(
                                            child: _buildFunctionalBalanceList(
                                                formatRupiah(totalPemasukan),
                                                formatRupiah(totalPengeluaran),
                                                formatRupiah(labaBersih),
                                                pendingCount,
                                                overdueCount,
                                            ),
                                        ),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(child: _buildFinanceHubList()),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(
                                            child: _buildTransactionHistoryList(rawTransactions),
                                        ),
                                    ]),
                                ),
                            ),
                        ],
                    ),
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
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: child,
        );
    }

    Widget _buildPeriodFilterRow() {
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                const Text(
                    "Periode",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF475569)),
                ),
                Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(20),
                    ),
                    child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                            value: _selectedPeriod,
                            icon: const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF0F766E), size: 22),
                            style: const TextStyle(color: Color(0xFF0F766E), fontSize: 13, fontWeight: FontWeight.w600),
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
                const Text('Ringkasan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A))),
                const SizedBox(height: 18),
                _buildDataRowItem("Uang Masuk", masuk, const Color(0xFF0F766E)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Uang Keluar", keluar, const Color(0xFF1E293B)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Keuntungan", laba, const Color(0xFF0F766E)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Belum Dicek", "$pending Transaksi", const Color(0xFF475569)),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                        const Row(
                            children: [
                                Text('• ', style: TextStyle(color: Color(0xFFEF4444), fontSize: 16, fontWeight: FontWeight.bold)),
                                Text("Sewa Belum Dibayar", style: TextStyle(fontSize: 15, color: Color(0xFF64748B), fontWeight: FontWeight.w400)),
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
                const Text('Menu Keuangan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF0F172A))),
                const SizedBox(height: 12),
                _buildMenuRowItem(Icons.receipt_long_rounded, 'Tagihan Penyewa', 'Buat & kirim tagihan', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const TagihanPage()));
                }),
                _buildMenuRowItem(Icons.verified_rounded, 'Pembayaran', 'Cek uang masuk dari penyewa', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const PembayaranPage()));
                }),
                _buildMenuRowItem(Icons.qr_code_scanner_rounded, 'Link Bayar Online', 'Link & QR untuk penyewa bayar', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const PengaturanLinkPage()));
                }),
                _buildMenuRowItem(Icons.shopping_bag_rounded, 'Pengeluaran', 'Belanja & biaya operasional', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const DaftarPengeluaranPage()));
                }),
                _buildMenuRowItem(Icons.analytics_rounded, 'Laporan Keuangan', 'Lihat untung rugi per bulan', () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const LaporanPage()));
                }),
            ],
        );
    }

    Widget _buildMenuRowItem(IconData icon, String title, String subtitle, VoidCallback onTap) {
        return Container(
            margin: const EdgeInsets.symmetric(vertical: 2.0),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 4.0),
                        child: Row(
                            children: [
                                Icon(icon, color: const Color(0xFF0F766E), size: 20),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF111827))),
                                            const SizedBox(height: 2),
                                            Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w400)),
                                        ],
                                    ),
                                ),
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
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                            if (statusText == 'Lunas') statusColor = const Color(0xFF0F766E);
                            if (statusText == 'Ditolak' || statusText == 'Batal') statusColor = const Color(0xFFEF4444);

                            return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                Text(
                                                    tx['kamar']?.toString() ?? 'Kamar',
                                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF111827)),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                    '${tx['tanggal'] ?? ''}',
                                                    style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                ),
                                            ],
                                        ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                            Text(
                                                tx['nominal']?.toString() ?? 'Rp 0',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    color: isPlusTransaction ? const Color(0xFF0F766E) : const Color(0xFF1E293B),
                                                ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                                statusText.toUpperCase(),
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: statusColor,
                                                    letterSpacing: 0.5,
                                                ),
                                            ),
                                        ],
                                    ),
                                ],
                            );
                        },
                    ),
            ],
        );
    }
}
