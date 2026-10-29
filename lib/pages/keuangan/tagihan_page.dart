import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/confirm_dialog.dart';

class TagihanPage extends StatefulWidget {
    const TagihanPage({Key? key}) : super(key: key);

    @override
    State<TagihanPage> createState() => _TagihanPageState();
}

class _TagihanPageState extends State<TagihanPage> {
    String _selectedFilter = 'Semua';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';
    
    bool _isSearchFieldVisible = false;
    bool _lunasExpanded = false;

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
StreamSubscription<DatabaseEvent>? _paymentsSub;
List<Map<String, dynamic>> _invoices = [];
StreamSubscription<DatabaseEvent>? _invoicesSub;
StreamSubscription<DatabaseEvent>? _invoicesUnpaidSub;
Map<String, dynamic> _futureInvoicesRaw = {};
Map<String, dynamic> _unpaidInvoicesRaw = {};

void _rebuildInvoicesMerged() {
    final merged = <String, Map<String, dynamic>>{};
    _unpaidInvoicesRaw.forEach((k, v) {
        if (v is Map) merged[k.toString()] = Map<String, dynamic>.from(v);
    });
    _futureInvoicesRaw.forEach((k, v) {
        if (v is Map) merged[k.toString()] = Map<String, dynamic>.from(v);
    });
    final list = merged.values.toList();
    list.sort((a, b) => (b['period'] as String? ?? '').compareTo(a['period'] as String? ?? ''));
    if (!mounted) return;
    setState(() {
        _invoices = list;
        _invoicesLoaded = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
        _reconcileInvoicesWithPayments();
    });
    }
bool _isGenerating = false;
bool _paymentsLoaded = false;
bool _invoicesLoaded = false;
Map<dynamic, dynamic> _lastRoomsRaw = {};
List<Map<String, dynamic>> _lastPaidPayments = [];
void _subscribeInvoices(String period) {
    _invoicesSub?.cancel();
    _invoicesUnpaidSub?.cancel();
    _futureInvoicesRaw = {};
    _unpaidInvoicesRaw = {};

    _invoicesSub = FirebaseDatabase.instance
        .ref()
        .child('users_data/$_currentUid/invoices')
        .orderByKey()
        .startAt('${period}_')
        .onValue
        .listen((event) {
            _futureInvoicesRaw =
                Map<String, dynamic>.from((event.snapshot.value as Map<dynamic, dynamic>?) ?? {});
            _rebuildInvoicesMerged();
        });

    _invoicesUnpaidSub = FirebaseDatabase.instance
        .ref()
        .child('users_data/$_currentUid/invoices')
        .orderByChild('status')
        .equalTo('unpaid')
        .onValue
        .listen((event) {
            _unpaidInvoicesRaw =
                Map<String, dynamic>.from((event.snapshot.value as Map<dynamic, dynamic>?) ?? {});
            _rebuildInvoicesMerged();
        });
}
Future<void> _reconcileInvoicesWithPayments() async {
    if (_isGenerating || _currentUid.isEmpty) return;
    if (!_paymentsLoaded || !_invoicesLoaded) return;
    if (_invoices.isEmpty) return;

    final Map<String, Set<String>> paidPeriodsByRoom = {};
    for (final p in _lastPaidPayments) {
        final roomId = p['room_id'] as String? ?? '';
        if (roomId.isEmpty) continue;
        final absMonth = _parsePeriodToAbsMonth(p['period'] as String? ?? '');
        if (absMonth == 0) continue;
        final count = _durationFromPeriod(p['period'] as String? ?? '');
        for (int i = 0; i < count; i++) {
            final pk = _periodKey(_absMonthToDate(absMonth + i));
            paidPeriodsByRoom.putIfAbsent(roomId, () => {}).add(pk);
        }
    }

    final Map<String, dynamic> batch = {};
    for (final inv in _invoices) {
        final invId = inv['invoice_id'] as String? ?? '';
        final roomId = inv['room_id'] as String? ?? '';
        final period = inv['period'] as String? ?? '';
        final status = inv['status'] as String? ?? '';
        if (invId.isEmpty || roomId.isEmpty || period.isEmpty) continue;
        if (status != 'paid') continue;

        final paidPeriods = paidPeriodsByRoom[roomId] ?? const <String>{};
        if (!paidPeriods.contains(period)) {
            batch['users_data/$_currentUid/invoices/$invId/status'] = 'unpaid';
            batch['users_data/$_currentUid/invoices/$invId/reconciled_at'] = ServerValue.timestamp;
        }
    }

    if (batch.isEmpty) return;
    _isGenerating = true;
    try {
        await FirebaseDatabase.instance.ref().update(batch);
    } catch (_) {}
    _isGenerating = false;
}
Future<void> _generateInvoicesIfNeeded() async {
    if (_isGenerating || _currentUid.isEmpty) return;
    if (!_invoicesLoaded) return;
    if (_lastRoomsRaw.isEmpty) return;

    final period = _periodKey(DateTime.now());

    final Map<String, Set<String>> paidMonthsByRoom = {};
    for (final p in _lastPaidPayments) {
        final roomId = p['room_id'] as String? ?? '';
        if (roomId.isEmpty) continue;
        final absMonth = _parsePeriodToAbsMonth(p['period'] as String? ?? '');
        if (absMonth == 0) continue;
        final count = _durationFromPeriod(p['period'] as String? ?? '');
        for (int i = 0; i < count; i++) {
            final pk = _periodKey(_absMonthToDate(absMonth + i));
            paidMonthsByRoom.putIfAbsent(roomId, () => {}).add(pk);
        }
    }

    final Set<String> allPeriods = {period};
    for (final s in paidMonthsByRoom.values) allPeriods.addAll(s);

    final existingKeys = <String>{
        for (final inv in _invoices) inv['invoice_id'] as String? ?? '',
    };

    final Map<String, dynamic> batch = {};
    _lastRoomsRaw.forEach((key, val) {
        if (val is! Map) return;
        if (val['availability_status'] != 'occupied') return;
        final roomId = key.toString();
        final paid = paidMonthsByRoom[roomId] ?? {};
        for (final p in allPeriods) {
            final invKey = '${p}_$roomId';
            if (existingKeys.contains(invKey)) continue;
            batch['users_data/$_currentUid/invoices/$invKey'] = {
                'invoice_id': invKey,
                'room_id': roomId,
                'tenant_id': val['active_tenant_id']?.toString() ?? '',
                'tenant_name': val['tenant_name']?.toString() ?? '-',
                'room_name': val['room_name']?.toString() ?? '-',
                'period': p,
                'amount': val['price'] ?? 0,
                'status': paid.contains(p) ? 'paid' : 'unpaid',
                'due_date': _dueDateForPeriod(p),
                'created_at': ServerValue.timestamp,
            };
        }
    });

    if (batch.isEmpty) return;
    _isGenerating = true;
    try {
        await FirebaseDatabase.instance.ref().update(batch);
    } catch (_) {}
    _isGenerating = false;
}

int _parsePeriodToAbsMonth(String period) {
    if (period.isEmpty) return 0;
    const nmBulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    int durasi = 1;
    final match = RegExp(r'\((\d+)\s*Bulan\)').firstMatch(period);
    if (match != null) {
        durasi = int.tryParse(match.group(1) ?? '1') ?? 1;
    }
    final clean = period.split(' (').first.trim();
    final parts = clean.split(' ');
    if (parts.length < 2) return 0;
    final idxBulan = nmBulan.indexOf(parts[0]);
    final int? tahun = int.tryParse(parts[1]);
    if (idxBulan < 0 || tahun == null) return 0;
    return (tahun * 12 + idxBulan) + (durasi - 1);
}
String _periodKey(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

DateTime _absMonthToDate(int abs) =>
    DateTime(abs ~/ 12, (abs % 12) + 1);

int _durationFromPeriod(String period) {
    final m = RegExp(r'\((\d+)\s*Bulan\)').firstMatch(period);
    return m != null ? (int.tryParse(m.group(1) ?? '1') ?? 1) : 1;
}
int _dueDateForPeriod(String period) {
    final parts = period.split('-');
    if (parts.length != 2) return 0;
    final y = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 1;
    return DateTime(y, m, 10).millisecondsSinceEpoch;
}

String _periodLabelFromKey(String periodKey) {
    final parts = periodKey.split('-');
    if (parts.length != 2) return periodKey;
    const nmBulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    final y = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 1;
    if (m < 1 || m > 12) return periodKey;
    return '${nmBulan[m - 1]} $y';
}

void _subscribePayments() {
    _paymentsSub?.cancel();
    _paymentsSub = FirebaseDatabase.instance
        .ref()
        .child('users_data/$_currentUid/payments')
        .onValue
        .listen((event) {
            if (!mounted) return;
            _lastPaidPayments.clear();
            final Map<dynamic, dynamic> raw =
                (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
            raw.forEach((_, val) {
                if (val is! Map) return;
                if (val['is_archived'] == true) return;
                if (val['status'] != 'verified') return;
                final roomId = val['room_id']?.toString() ?? '';
                if (roomId.isEmpty) return;
                final period = val['payment_period']?.toString() ?? '';
                if (period.isEmpty) return;
                if (_parsePeriodToAbsMonth(period) == 0) return;
                final ts = int.tryParse(val['verified_at']?.toString() ?? '0') ?? 0;
                _lastPaidPayments.add({
                    'room_id': roomId,
                    'period': period,
                    'verified_at': ts,
                });
            });
            if (!mounted) return;
            setState(() {});
            _paymentsLoaded = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
                _reconcileInvoicesWithPayments();
            });
            });
            }
@override
void initState() {
    super.initState();
    _fetchDatabaseSavedLink();
    _subscribePayments();
    _subscribeInvoices(_periodKey(DateTime.now()));
}
@override
void dispose() {
    _paymentsSub?.cancel();
    _invoicesSub?.cancel();
    _invoicesUnpaidSub?.cancel();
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
Future<void> _eksekusiKirimNotifikasiWhatsApp(Map<String, dynamic> data, {bool isTeguran = false}) async {
    final String nomorTujuan = (data['telepon'] ?? '').toString();
    if (nomorTujuan.isEmpty || nomorTujuan == '-') {
        _showSnackBar("Nomor WhatsApp penyewa belum diisi.", _statusTerlambat);
        return;
    }

    if (_dbAutoSavedLink.isEmpty) {
        _showSnackBar("Atur link pembayaran dulu di menu Link Bayar Online.", _statusMenunggu);
        return;
    }

    final String linkPembayaran = _dbAutoSavedLink;

    final String templatePesan = !isTeguran
        ? "Halo *${data['penyewa']}*,\n\nBerikut rincian tagihan sewa untuk *${data['kamar']}* periode ${data['tanggal_tagihan']} dengan total *${data['nominal']}*.\n\nKonfirmasi pembayaran melalui:\n$linkPembayaran"
        : "Peringatan Keterlambatan! Halo *${data['penyewa']}*,\n\nTagihan *${data['kamar']}* status saat ini *TERLAMBAT (${data['umur_tagihan']})*.\n\nSegera selesaikan di:\n$linkPembayaran";

    Clipboard.setData(ClipboardData(text: templatePesan));
final clean = nomorTujuan.replaceAll(RegExp(r'[^\d]'), '');
final normalized = clean.startsWith('0') ? '62${clean.substring(1)}' : clean;
final encodedText = Uri.encodeComponent(templatePesan);
final deepLink = Uri.parse('whatsapp://send?phone=$normalized&text=$encodedText');
final webLink = Uri.parse('https://wa.me/$normalized?text=$encodedText');

bool launched = false;
try {
    launched = await launchUrl(deepLink, mode: LaunchMode.externalApplication);
} catch (_) {
    launched = false;
}

if (!launched) {
    try {
        launched = await launchUrl(webLink, mode: LaunchMode.externalApplication);
    } catch (_) {
        launched = false;
    }
}
if (launched && (data['invoice_id']?.toString().isNotEmpty ?? false)) {
    try {
        await FirebaseDatabase.instance
            .ref()
            .child('users_data/$_currentUid/invoices/${data['invoice_id']}')
            .update({'status_kirim': 'Sudah dikirim'});
    } catch (_) {}
} else if (!launched) {
        _showSnackBar("Pesan sudah disalin. Tempel manual di WhatsApp.", _statusMenunggu);
    }
}
// _eksekusiGenerateMassal dihapus 2026-10-24 — sebelumnya hanya menampilkan
// dialog dan snackbar tanpa menulis tagihan ke database (palsu).

    void _showSnackBar(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)));
    }

    void _showDetailBottomSheet(Map<String, dynamic> data) {
        Color badgeColor = _statusMenunggu;
        if (data['status'] == 'Terlambat') badgeColor = _statusTerlambat;
        if (data['status'] == 'Lunas') badgeColor = _statusTerkirim;
        bool isSent = data['status_kirim'] == 'Sudah dikirim';

        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: EdgeInsets.only(
                            left: 20, right: 20, top: 20, 
                            bottom: MediaQuery.of(context).viewInsets.bottom + 20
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
                                                            data['penyewa'] ?? '-',
                                                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                                                        ),
                                                        const SizedBox(height: 3),
                                                        Text(
                                                            '${data['kamar']} · ${data['tanggal_tagihan']}',
                                                            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
                                                        ),
                                                    ],
                                                ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                                (data['status'] ?? '').toString().toUpperCase(),
                                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: badgeColor, letterSpacing: 0.5),
                                            ),
                                        ],
                                    ),
                                    
                                    const SizedBox(height: 20),
                                    Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF9FAFB),
                                            borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                const Text(
                                                    'Total Tagihan',
                                                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                                ),
                                                const SizedBox(height: 4),
                                                FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment: Alignment.centerLeft,
                                                    child: Text(
                                                        data['nominal'] ?? 'Rp 0',
                                                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                                                    ),
                                                ),
                                            ],
                                        ),
                                    ),
                                    const SizedBox(height: 20),
                                    const Text('Detail', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151), letterSpacing: 0.3)),
                                    const SizedBox(height: 8),
                                    _buildDetailItem('No. WhatsApp', data['telepon'] ?? '-'),
                                    _buildDetailItem('Status Kirim', data['status_kirim'] ?? '-', valueColor: isSent ? _statusTerkirim : _textSlateMuted),
                                    _buildDetailItem('Status Bayar', data['umur_tagihan'] ?? '-', valueColor: badgeColor, isBold: true),
                                    
                                    const SizedBox(height: 24),
                                    
                                    if (data['status'] == 'Menunggu') ...[
                                        _buildBottomSheetButton(
                                            label: isSent ? 'Kirim Ulang Notifikasi WA' : 'Kirim Tagihan via WhatsApp',
                                            icon: Icons.chat_bubble_outline_rounded,
                                            color: const Color(0xFF25D366),
                                            onPressed: () async {
                                                final confirmed = await showConfirmDialog(
                                                    context,
                                                    title: 'Kirim Tagihan via WhatsApp?',
                                                    message: 'Pesan untuk ${data['penyewa']} (${data['kamar']} - ${data['tanggal_tagihan']}) akan dibuka di WhatsApp.',
                                                    confirmLabel: 'Kirim',
                                                );
                                                if (!confirmed) return;
                                                if (!mounted) return;
                                                Navigator.pop(context);
                                                _eksekusiKirimNotifikasiWhatsApp(data, isTeguran: false);
                                            },
                                        ),
                                    ] else if (data['status'] == 'Terlambat') ...[
                                        _buildBottomSheetButton(
                                            label: 'Kirim Teguran Keterlambatan',
                                            icon: Icons.warning_amber_rounded,
                                            color: _statusTerlambat,
                                            onPressed: () async {
                                                final confirmed = await showConfirmDialog(
                                                    context,
                                                    title: 'Kirim Teguran?',
                                                    message: 'Pesan teguran untuk ${data['penyewa']} (${data['kamar']}) akan dibuka di WhatsApp.',
                                                    confirmLabel: 'Kirim',
                                                    tone: ConfirmTone.danger,
                                                );
                                                if (!confirmed) return;
                                                if (!mounted) return;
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
                            int countLunas = 0;

                            if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                                try {
                                    final Map<dynamic, dynamic> roomsMap = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                                    _lastRoomsRaw = roomsMap;
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                        _generateInvoicesIfNeeded();
                                    });
                                } catch (_) {}
                            }

                            final int nowMs = DateTime.now().millisecondsSinceEpoch;
                            for (final inv in _invoices) {
                                final String roomId = inv['room_id']?.toString() ?? '';
                                final String periodKey = inv['period']?.toString() ?? '';
                                final Map<dynamic, dynamic> roomRaw =
                                    (_lastRoomsRaw[roomId] as Map<dynamic, dynamic>?) ?? {};
                                final int dueTs = int.tryParse(inv['due_date']?.toString() ?? '0') ?? 0;
                                final String invStatus = inv['status']?.toString() ?? 'unpaid';

                                String status;
                                String umur;
                                if (invStatus == 'paid') {
                                    status = 'Lunas';
                                    umur = 'Sudah dibayar';
                                    countLunas++;
                                } else if (dueTs > 0 && nowMs > dueTs) {
                                    status = 'Terlambat';
                                    umur = 'Lewat jatuh tempo';
                                    countTerlambat++;
                                } else {
                                    status = 'Menunggu';
                                    umur = 'Belum jatuh tempo';
                                    countMenunggu++;
                                }

                                liveTagihanData.add({
                                    'invoice_id': inv['invoice_id']?.toString() ?? '',
                                    'room_id': roomId,
                                    'period_key': periodKey,
                                    'kamar': 'Kamar ${inv['room_name'] ?? ''}',
                                    'penyewa': inv['tenant_name']?.toString() ?? '-',
                                    'nominal': _formatRupiah(inv['amount'] ?? 0),
                                    'umur_tagihan': umur,
                                    'tanggal_tagihan': _periodLabelFromKey(periodKey),
                                    'status': status,
                                    'status_kirim': inv['status_kirim']?.toString() ?? 'Belum dikirim',
                                    'telepon': roomRaw['tenant_phone']?.toString() ?? '-',
                                    });
                            }
                            liveTagihanData.sort((a, b) {
                                final pa = a['period_key']?.toString() ?? '';
                                final pb = b['period_key']?.toString() ?? '';
                                final cmp = pb.compareTo(pa);
                                if (cmp != 0) return cmp;
                                return (a['kamar']?.toString() ?? '').compareTo(b['kamar']?.toString() ?? '');
                            });
final filteredList = liveTagihanData.where((item) {
    final matchesFilter = _selectedFilter == 'Semua' || item['status'] == _selectedFilter;
                                final matchesSearch = item['kamar']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                                                      item['penyewa']!.toLowerCase().contains(_searchQuery.toLowerCase());
                                return matchesFilter && matchesSearch;
                            }).toList();

                            final belumLunas = filteredList.where((i) => i['status'] != 'Lunas').toList();
                            final lunasList = filteredList.where((i) => i['status'] == 'Lunas').toList();
                            final List<Widget> displayItems = [];

                            if (filteredList.isNotEmpty) {
                                if (_selectedFilter == 'Semua') {
                                    displayItems.add(_buildSectionHeader('Belum Bayar', belumLunas.length));
                                    if (belumLunas.isEmpty) {
                                        displayItems.add(_buildEmptySectionMsg('Semua tagihan bulan ini sudah lunas.'));
                                    } else {
                                        displayItems.addAll(belumLunas.map(_buildTagihanCard));
                                    }
                                    if (lunasList.isNotEmpty) {
                                        displayItems.add(_buildSectionHeader(
                                            'Sudah Bayar',
                                            lunasList.length,
                                            expandable: true,
                                            expanded: _lunasExpanded,
                                            onTap: () => setState(() => _lunasExpanded = !_lunasExpanded),
                                        ));
                                        if (_lunasExpanded) {
                                            displayItems.addAll(lunasList.map(_buildTagihanCard));
                                        }
                                    }
                                } else {
                                    displayItems.addAll(filteredList.map(_buildTagihanCard));
                                }
                            }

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
                                                lunas: '$countLunas',
                                            ),
                                        ),
                                    ),
if (_isSearchFieldVisible)
    SliverToBoxAdapter(
        child: Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 4.0),
            child: _buildSearchSection(),
        ),
    ),

SliverToBoxAdapter(
    child: Padding(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 4.0),
        child: _buildFilterChipsRow(),
    ),
),
displayItems.isEmpty
    ? SliverToBoxAdapter(child: _buildEmptyState())
    : SliverPadding(
        padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
        sliver: SliverList(
            delegate: SliverChildListDelegate(displayItems),
        ),
      ),
                                ],
                            );
                        },
                    ),
                ),
            ),
            // FAB dihapus 2026-10-24: aksi tagihan per kamar lewat bottom sheet
            );
            }
Widget _buildKuantitasOverviewCard({required String menunggu, required String terlambat, String lunas = '0'}) {
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
            children: [
                _buildStatItem('Menunggu', menunggu, _statusMenunggu),
                _buildStatDivider(),
                _buildStatItem('Terlambat', terlambat, _statusTerlambat),
                _buildStatDivider(),
                _buildStatItem('Lunas', lunas, _statusTerkirim),
            ],
        ),
    );
}
Widget _buildStatItem(String label, String value, Color color) {
    return Expanded(
        child: Column(
            children: [
                Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: color)),
                const SizedBox(height: 2),
                Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: _textSlateMuted, fontWeight: FontWeight.w400)),
            ],
        ),
    );
}

Widget _buildStatDivider() {
    return Container(height: 32, width: 1, color: const Color(0xFFE5E7EB));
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
    final filters = ['Semua', 'Menunggu', 'Terlambat', 'Lunas'];
    return SizedBox(
        height: 40,
        child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: filters.length,
            itemBuilder: (context, index) {
                final filter = filters[index];
                final isActive = _selectedFilter == filter;
                return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Material(
                        color: isActive ? _tealPrimary : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                            onTap: () => setState(() => _selectedFilter = filter),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Center(
                                    child: Text(
                                        filter,
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                            color: isActive ? Colors.white : const Color(0xFF4B5563),
                                        ),
                                    ),
                                ),
                            ),
                        ),
                    ),
                );
            },
        ),
    );
}
Widget _buildSectionHeader(String title, int count, {bool expandable = false, bool expanded = false, VoidCallback? onTap}) {
    return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4, right: 4),
        child: Material(
            color: Colors.transparent,
            child: InkWell(
                onTap: expandable ? onTap : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                        children: [
                            Expanded(
                                child: Text(
                                    '$title ($count)',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6B7280), letterSpacing: 0.5),
                                ),
                            ),
                            if (expandable)
                                Icon(
                                    expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                    size: 20,
                                    color: const Color(0xFF6B7280),
                                ),
                        ],
                    ),
                ),
            ),
        ),
    );
}

Widget _buildEmptySectionMsg(String msg) {
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Text(msg, style: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF), fontStyle: FontStyle.italic)),
    );
}

Widget _buildTagihanCard(Map<String, dynamic> item) {
    final bool isTerlambat = item['status'] == 'Terlambat';
    final bool isLunas = item['status'] == 'Lunas';
    Color statusColor = _statusMenunggu;
    if (isTerlambat) statusColor = _statusTerlambat;
    if (isLunas) statusColor = _statusTerkirim;
    final bool isSent = item['status_kirim'] == 'Sudah dikirim';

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
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text(
                                            item['penyewa'] ?? '-',
                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF111827)),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                            children: [
                                                Flexible(
                                                    child: Text(
                                                        '${item['kamar']} · ${item['tanggal_tagihan']}',
                                                        style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                    ),
                                                ),
                                                if (isSent) ...[
                                                    const SizedBox(width: 6),
                                                    Icon(Icons.done_all_rounded, size: 13, color: _statusTerkirim.withValues(alpha: 0.7)),
                                                ],
                                            ],
                                        ),
                                    ],
                                ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                    Text(
                                        item['nominal'] ?? 'Rp 0',
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                        (item['status'] ?? '').toString().toUpperCase(),
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                                    ),
                                ],
                            ),
                        ],
                    ),
                ),
            ),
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
Widget _buildBottomSheetButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    Color? color,
    bool outlined = false,
    bool danger = false,
}) {
    final Color accent = danger ? _statusTerlambat : (color ?? _tealPrimary);
    if (outlined) {
        return SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 18),
                label: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: accent)),
                style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(color: danger ? accent.withValues(alpha: 0.4) : const Color(0xFFE5E7EB)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
            ),
        );
    }
    return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                                _selectedFilter = 'Semua';
                            });
                        },
                        child: const Text('Reset Filter', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold)),
                    ),
                ],
            ),
        );
    }
// _buildFAB dihapus 2026-10-24 — halaman tagihan menggunakan aksi per-kamar
// lewat bottom sheet detail, bukan generate massal.
}
