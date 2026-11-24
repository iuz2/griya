import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:crypto/crypto.dart';
import 'catat_pembayaran_page.dart'; 
import '../../widgets/kwitansi_digital.dart';
import '../../widgets/confirm_dialog.dart';
import '../../utils/png_saver.dart';
import '../../utils/payment_checker.dart';

class PembayaranPage extends StatefulWidget {
    const PembayaranPage({Key? key}) : super(key: key);

    @override
    State<PembayaranPage> createState() => _PembayaranPageState();
}

class _PembayaranPageState extends State<PembayaranPage> {
    String _selectedFilter = 'Semua';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';
    bool _isSearchActive = false;

    // Kunci Konstanta Warna V4 Modern Teal
    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);

    final Color _statusPending = const Color(0xFFD97706);  
    final Color _statusBerhasil = const Color(0xFF059669); 
    final Color _statusDitolak = const Color(0xFFDC2626);  

    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    Map<dynamic, dynamic> _publicIncomingPayments = {};
    String _cachedPropertyId = '';

    // Variabel Cache Lokal untuk Mencegah Layar Blank Putih Saat Reload Mulus
    List<Map<String, dynamic>> _cachedLiveAllPembayaran = [];
    int _cachedCountPending = 0;
    int _cachedCountBerhasil = 0;
    int _cachedCountDitolak = 0;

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

    List<Map<String, dynamic>> _parseAndFilterData(List<Map<String, dynamic>> rawList) {
        return rawList.where((item) {
            final String statusVisual = item['status']?.toString() ?? 'Pending';
            
            bool matchesFilter = _selectedFilter == 'Semua';
            if (_selectedFilter == 'Pending') matchesFilter = (statusVisual == 'Pending' || statusVisual == 'Web Publik');
            if (_selectedFilter == 'Berhasil') matchesFilter = statusVisual == 'Berhasil';
            if (_selectedFilter == 'Ditolak') matchesFilter = statusVisual == 'Ditolak';

            final matchesSearch = item['penyewa']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                    item['kamar']!.toLowerCase().contains(_searchQuery.toLowerCase());
            return matchesFilter && matchesSearch;
        }).toList();
    }

    void _fetchPublicPayments(String propertyId) {
        if (propertyId.isEmpty || _cachedPropertyId == propertyId) return;
        _cachedPropertyId = propertyId;

        FirebaseDatabase.instance.ref()
            .child('public_data/$propertyId/incoming_payments')
            .onValue.listen((event) {
                if (event.snapshot.exists && event.snapshot.value != null) {
                    if (mounted) {
                        setState(() {
                            final dynamic rawVal = event.snapshot.value;
                            _publicIncomingPayments = rawVal is Map
                                ? Map<dynamic, dynamic>.from(rawVal)
                                : <dynamic, dynamic>{};
                        });
                    }
                } else {
                    if (mounted) {
                        setState(() {
                            _publicIncomingPayments = {};
                        });
                    }
                }
            });
    }

    void _manualRefreshData() async {
        try {
            final DataSnapshot testSnap = await FirebaseDatabase.instance.ref()
                .child('users_data/$_currentUid/profile').get();
            if (testSnap.exists) {
                _showSnackBar("🔄 Sinkronisasi berhasil! Data ter-update realtime.", _statusBerhasil);
                setState(() {});
            } else {
                _showSnackBar("⚠️ Gagal memuat profil, periksa izin database Anda.", _statusDitolak);
            }
        } catch (e) {
            _showSnackBar("🚨 Koneksi Gagal: Terjadi masalah jaringan internet!", _statusDitolak);
        }
    }
void _updateStatusTransaksi(Map<String, dynamic> txData, String statusBaru) async {
    final String paymentId = txData['payment_id'] ?? '';
    if (paymentId.isEmpty) return;

    final bool isVerify = statusBaru == 'Berhasil';
    final bool confirmed = await showConfirmDialog(
        context,
        title: isVerify ? 'Verifikasi Pembayaran?' : 'Tolak Pembayaran?',
        message: isVerify
            ? 'Transaksi akan ditandai berhasil dan dihitung dalam total pemasukan properti.'
            : 'Transaksi akan ditandai ditolak dan tidak dihitung dalam total pemasukan properti.',
        confirmLabel: isVerify ? 'Verifikasi' : 'Tolak',
        tone: isVerify ? ConfirmTone.neutral : ConfirmTone.danger,
    );
    if (!confirmed) return;
    if (!mounted) return;
final DatabaseReference rootRef = FirebaseDatabase.instance.ref();
final String dbStatus = (statusBaru == 'Berhasil') ? 'verified' : 'rejected';
final String roomId = (txData['room_id_raw'] ?? '').toString();

String tenantId = '';
String tenantName = '-';
String roomName = '-';
try {
    final roomSnap = await rootRef.child('users_data/$_currentUid/rooms/$roomId').get();
    if (roomSnap.exists && roomSnap.value is Map) {
        final room = roomSnap.value as Map<dynamic, dynamic>;
        tenantId = (room['active_tenant_id'] ?? '').toString();
        tenantName = (room['tenant_name'] ?? '-').toString();
        roomName = (room['room_name'] ?? '-').toString();
    }
} catch (e) {
    debugPrint('lookup room error: $e');
}

if (tenantId.isEmpty) {
    _showSnackBar("Kamar belum punya penyewa aktif. Daftarkan penyewa terlebih dahulu.", _statusDitolak);
    return;
}
if (!mounted) return;
final String nominalStr = (txData['nominal_raw'] ?? 0).toString().replaceAll(RegExp(r'[^\d]'), '');
final String periodStr = (txData['tanggal'] ?? '').toString();

final conflictId = await findConflictingPayment(
    uid: _currentUid,
    roomId: roomId,
    newPeriod: periodStr,
);
if (conflictId != null && conflictId != paymentId) {
    if (!mounted) return;
    _showSnackBar("Pembayaran periode ini sudah tercatat sebelumnya.", _statusDitolak);
    return;
}
if (!mounted) return;

try {
    await rootRef.child('users_data/$_currentUid/payments/$paymentId').update({
        'payment_id': paymentId,
        'owner_id': _currentUid,
        'tenant_id': tenantId,
        'room_id': roomId,
        'room_name': roomName,
        'tenant_name': tenantName,
        'amount': nominalStr,
        'payment_period': (txData['tanggal'] ?? '').toString(),
        'payment_method': (txData['metode'] ?? 'Tunai').toString(),
        'proof_url': (txData['proof_url'] ?? '').toString(),
        'status': dbStatus,
        'verified_at': ServerValue.timestamp,
        'verified_by': _currentUid,
        'type': 'pemasukan',
    });

    if (txData['is_from_public'] == true && txData['property_id_raw'] != null) {
        await rootRef.child('public_data/${txData['property_id_raw']}/incoming_payments/$paymentId').remove();
    }

    _showSnackBar("Transaksi berhasil diverifikasi sebagai $statusBaru!", _statusBerhasil);
} catch (e) {
    debugPrint('verify error: $e');
    _showSnackBar("Gagal memproses verifikasi. Coba lagi.", _statusDitolak);
}
    }
void _arsipkanTransaksi(Map<String, dynamic> data) async {
    final String paymentId = data['payment_id'] ?? '';
    if (paymentId.isEmpty) return;

    if (data['is_from_public'] == true) {
        _showSnackBar("Transaksi portal web harus diverifikasi atau ditolak dulu.", _statusPending);
        return;
    }

    final confirmed = await showConfirmDialog(
        context,
        title: 'Arsipkan Transaksi?',
        message: 'Transaksi akan dihapus dari daftar dan tidak dihitung dalam total pemasukan. Tindakan ini tidak bisa dibatalkan.',
        confirmLabel: 'Arsipkan',
        tone: ConfirmTone.danger,
    );
    if (!confirmed) return;
try {
    await FirebaseDatabase.instance
        .ref()
        .child('users_data/$_currentUid/payments/$paymentId')
        .update({
            'is_archived': true,
            'archived_at': ServerValue.timestamp,
        });
    final roomId = (data['room_id_raw'] ?? '').toString();
    if (roomId.isNotEmpty) {
        await recalcLastPaidPeriod(uid: _currentUid, roomId: roomId);
    }
    _showSnackBar("Transaksi berhasil diarsipkan.", _statusBerhasil);
} catch (e) {
    _showSnackBar("Gagal mengarsipkan transaksi.", _statusDitolak);
}
}

void _showSnackBar(String message, Color bgColor) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: bgColor, duration: const Duration(seconds: 2)),
    );
}
Future<void> _shareKwitansi(Map<String, dynamic> data) async {
    if (_cachedPropertyId.isEmpty) {
        _showSnackBar("Data properti belum termuat. Coba lagi.", _statusPending);
        return;
    }

    final String paymentId = (data['payment_id'] ?? '').toString();
    final int amount = (data['nominal_raw'] is int) ? data['nominal_raw'] as int : 0;
    final String period = (data['tanggal'] ?? '-').toString();
    final int ts = (data['timestamp'] is int) ? data['timestamp'] as int : 0;

    if (paymentId.isEmpty || amount <= 0) {
        _showSnackBar("Data transaksi tidak lengkap untuk membuat kwitansi.", _statusDitolak);
        return;
    }
String propertyName = '';
try {
    final snap = await FirebaseDatabase.instance
        .ref()
        .child('users_data/$_currentUid/profile/property_name')
        .get();
    if (snap.exists && snap.value != null) {
        propertyName = snap.value.toString();
        }
        } catch (e) {
        debugPrint('[pembayaran] ambil property_name gagal: $e');
        }

String waNumber = '';
final String tenantId = (data['tenant_id'] ?? '').toString();
if (tenantId.isNotEmpty) {
    try {
        final snap = await FirebaseDatabase.instance
            .ref()
            .child('users_data/$_currentUid/tenants/$tenantId/tenant_phone')
            .get();
        if (snap.exists && snap.value != null) {
            waNumber = snap.value.toString();
            }
            } catch (e) {
            debugPrint('[pembayaran] ambil wa_number gagal: $e');
            }
            }

    final String payload = '$paymentId|$amount|$period|$ts|$_cachedPropertyId';
    final String hash = sha256.convert(utf8.encode(payload)).toString();
    final String qrData = 'GRY-VERIFY:$paymentId:${hash.substring(0, 16)}';

    final GlobalKey boundaryKey = GlobalKey();

    if (!mounted) return;
    await showDialog(
        context: context,
        builder: (ctx) {
            return Dialog(
                insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 32),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 720, maxWidth: 760),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Flexible(
                                child: SingleChildScrollView(
                                    child: RepaintBoundary(
                                        key: boundaryKey,
                                        child: KwitansiDigital(
                                            propertyName: propertyName,
                                            propertyCode: _cachedPropertyId,
                                            paymentId: paymentId,
                                            tenantName: (data['penyewa'] ?? '-').toString(),
                                            roomName: (data['kamar'] ?? '-').toString(),
                                            period: period,
                                            amount: amount,
                                            method: (data['metode'] ?? '-').toString(),
                                            status: (data['status'] ?? '-').toString(),
                                            verifiedAtMs: ts,
                                            qrData: qrData,
                                        ),
                                    ),
                                ),
                            ),
                            const Divider(height: 1),
                            Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                    children: [
                                        Expanded(
                                            child: OutlinedButton(
                                                onPressed: () => Navigator.pop(ctx),
                                                style: OutlinedButton.styleFrom(
                                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                ),
                                                child: const Text('Tutup'),
                                            ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                            child: OutlinedButton(
                                                onPressed: () async {
                                                    final bytes = await captureWidgetAsPng(boundaryKey, pixelRatio: 3.0);
                                                    if (bytes == null) {
                                                        if (mounted) _showSnackBar("Gagal membuat gambar kwitansi.", _statusDitolak);
                                                        return;
                                                    }
                                                    if (mounted) Navigator.pop(ctx);
                                                    try {
                                                        final shortId = paymentId.length >= 8 ? paymentId.substring(0, 8) : paymentId;
                                                        await savePng(bytes, 'kwitansi_$shortId.png');
                                                    } catch (e) {
                                                        if (mounted) _showSnackBar("Gagal menyimpan kwitansi.", _statusDitolak);
                                                    }
                                                },
                                                style: OutlinedButton.styleFrom(
                                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                ),
                                                child: const Text('Simpan'),
                                            ),
                                        ),
                                        if (waNumber.isNotEmpty) ...[
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: ElevatedButton(
                                                    onPressed: () async {
                                                        final bytes = await captureWidgetAsPng(boundaryKey, pixelRatio: 3.0);
                                                        if (bytes == null) {
                                                            if (mounted) _showSnackBar("Gagal membuat gambar kwitansi.", _statusDitolak);
                                                            return;
                                                        }
                                                        if (mounted) Navigator.pop(ctx);
                                                        try {
                                                            final shortId = paymentId.length >= 8 ? paymentId.substring(0, 8) : paymentId;
                                                            final text = 'Kwitansi pembayaran sewa periode $period. Terima kasih.';
                                                            await sharePng(bytes, 'kwitansi_$shortId.png', phone: waNumber, text: text);
                                                        } catch (e) {
                                                            if (mounted) _showSnackBar("Gagal mengirim kwitansi.", _statusDitolak);
                                                        }
                                                    },
                                                    style: ElevatedButton.styleFrom(
                                                        backgroundColor: _tealPrimary,
                                                        foregroundColor: Colors.white,
                                                        elevation: 0,
                                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                    ),
                                                    child: const Text('Kirim WA'),
                                                ),
                                            ),
                                        ],
                                    ],
                                ),
                            ),
                        ],
                    ),
                ),
            );
        },
    );
}
bool _hasValidProof(dynamic raw) {
    final url = raw?.toString() ?? '';
    if (url.isEmpty) return false;
    if (url == 'automatic_gateway') return false;
    if (!url.startsWith('http')) return false;
    return true;
}

void _showProofImage(String url) {
    showDialog(
        context: context,
        builder: (ctx) {
            return Dialog(
                backgroundColor: Colors.black,
                insetPadding: const EdgeInsets.all(8),
                child: Stack(
                    children: [
                        InteractiveViewer(
                            minScale: 1,
                            maxScale: 5,
                            child: Center(
                                child: Image.network(
                                    url,
                                    fit: BoxFit.contain,
                                    loadingBuilder: (context, child, progress) {
                                        if (progress == null) return child;
                                        return const SizedBox(
                                            height: 200,
                                            child: Center(
                                                child: CircularProgressIndicator(color: Colors.white),
                                            ),
                                        );
                                    },
                                    errorBuilder: (context, error, stack) {
                                        return const Padding(
                                            padding: EdgeInsets.all(24),
                                            child: Text(
                                                'Gagal memuat gambar bukti.',
                                                style: TextStyle(color: Colors.white),
                                                textAlign: TextAlign.center,
                                            ),
                                        );
                                    },
                                ),
                            ),
                        ),
                        Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                                icon: const Icon(Icons.close, color: Colors.white),
                                onPressed: () => Navigator.pop(ctx),
                            ),
                        ),
                    ],
                ),
            );
        },
    );
}

void _showDetailBottomSheet(Map<String, dynamic> data) {
        final String statusText = data['status'] ?? 'Pending';
        Color badgeColor = _statusPending;
        if (statusText == 'Berhasil') badgeColor = _statusBerhasil;
        if (statusText == 'Ditolak') badgeColor = _statusDitolak;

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
                                                            data['penyewa'],
                                                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _textSlatePrimary),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Text(
                                                            data['kamar'],
                                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlateMuted),
                                                        ),
                                                    ],
                                                ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                                statusText.toUpperCase(),
                                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: badgeColor, letterSpacing: 0.8),
                                            ),
                                        ],
                                    ),
                                    
                                    const SizedBox(height: 20),
                                    Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF9FAFB),
                                            borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                Text(
                                                    'Nominal',
                                                    style: TextStyle(fontSize: 12, color: _textSlateMuted),
                                                ),
                                                const SizedBox(height: 4),
                                                FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment: Alignment.centerLeft,
                                                    child: Text(
                                                        data['nominal'],
                                                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: _textSlatePrimary),
                                                    ),
                                                ),
                                            ],
                                        ),
                                    ),
                                    
                                    const SizedBox(height: 24),
                                    Text('Informasi Transaksi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                                    const SizedBox(height: 12),
                                    _buildDetailItem('Metode Bayar', data['metode']),
                                    _buildDetailItem('Periode Sewa', data['tanggal']),
                                    _buildDetailItem('ID Referensi', data['referensi']),
                                    const SizedBox(height: 24),
                                    if (_hasValidProof(data['proof_url'])) ...[
                                        _buildBottomSheetButton(
                                            label: 'Lihat Bukti Transfer',
                                            icon: Icons.receipt_long_outlined,
                                            outlined: true,
                                            onPressed: () => _showProofImage(data['proof_url']),
                                        ),
                                        const SizedBox(height: 10),
                                    ],
                                    if (statusText == 'Pending' || statusText == 'Web Publik') ...[
                                        _buildBottomSheetButton(
                                            label: 'Verifikasi Pembayaran',
                                            icon: Icons.check_circle_outline_rounded,
                                            onPressed: () {
                                                Navigator.pop(context);
                                                _updateStatusTransaksi(data, 'Berhasil');
                                            },
                                        ),
                                        const SizedBox(height: 10),
                                        _buildBottomSheetButton(
                                            label: 'Tolak Setoran',
                                            icon: Icons.cancel_outlined,
                                            outlined: true,
                                            danger: true,
                                            onPressed: () {
                                                Navigator.pop(context);
                                                _updateStatusTransaksi(data, 'Ditolak');
                                            },
                                        ),
                                    ] else ...[
                                        if (statusText == 'Berhasil') ...[
                                            _buildBottomSheetButton(
                                                label: 'Bagikan Kwitansi',
                                                icon: Icons.ios_share_rounded,
                                                onPressed: () {
                                                    Navigator.pop(context);
                                                    _shareKwitansi(data);
                                                },
                                            ),
                                            const SizedBox(height: 10),
                                        ],
                                        _buildBottomSheetButton(
                                            label: 'Tutup',
                                            icon: Icons.close_rounded,
                                            outlined: true,
                                            onPressed: () => Navigator.pop(context),
                                        ),
                                        if (data['is_from_public'] != true) ...[
                                            const SizedBox(height: 10),
                                            _buildBottomSheetButton(
                                                label: 'Arsipkan',
                                                icon: Icons.archive_outlined,
                                                outlined: true,
                                                danger: true,
                                                onPressed: () {
                                                    Navigator.pop(context);
                                                    _arsipkanTransaksi(data);
                                                },
                                            ),
                                        ],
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
        final Query userSecureRef = FirebaseDatabase.instance.ref().child('users_data/$_currentUid');

        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: userSecureRef.onValue,
                    builder: (context, snapshot) {
                        if (snapshot.hasError) {
                            return Center(child: Text("Sistem Error: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
                        }

                        // KOREKSI 3: Hilangkan Loading Screen Putih yang Mengganggu Saat Mengetik/Filter
                        if (snapshot.connectionState == ConnectionState.waiting && _cachedLiveAllPembayaran.isEmpty) {
                            return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                            try {
                                final Map<dynamic, dynamic> userData = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

                                String propertyId = '';
                                if (userData['profile'] != null && (userData['profile'] as Map)['public_code'] != null) {
                                    propertyId = (userData['profile'] as Map)['public_code'].toString();
                                }

                                if (propertyId.isNotEmpty) {
                                    _fetchPublicPayments(propertyId);
                                }

                                List<Map<String, dynamic>> tempLiveAllPembayaran = [];
                                int tempCountPending = 0;
                                int tempCountBerhasil = 0;
                                int tempCountDitolak = 0;

                                // 1. ANTREAN DATA: public_data -> incoming_payments
                                if (_publicIncomingPayments.isNotEmpty) {
                                    _publicIncomingPayments.forEach((key, val) {
                                        final Map<dynamic, dynamic> v = val as Map<dynamic, dynamic>; 
                                        final String cleanAmtStr = (v['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
                                        final int amt = int.tryParse(cleanAmtStr) ?? 0;
                                        final String roomId = v['room_id']?.toString() ?? '';
                                        final String period = v['payment_period']?.toString() ?? 'Bulan Ini';

                                        tempCountPending++;

                                        String namaKamar = 'Kamar';
                                        String namaPenyewa = v['tenant_name']?.toString() ?? 'Penyewa Web';
                                        if (userData['rooms'] != null && userData['rooms'][roomId] != null) {
                                            final Map<dynamic, dynamic> rData = userData['rooms'][roomId] as Map<dynamic, dynamic>;
                                            namaKamar = 'Kamar ${rData['room_name'] ?? ''}';
                                            if (namaPenyewa == 'Penyewa Web') {
                                                namaPenyewa = rData['tenant_name']?.toString() ?? 'Penyewa Web';
                                            }
                                        }

                                        tempLiveAllPembayaran.add({
                                            'payment_id': key.toString(),
                                            'penyewa': namaPenyewa,
                                            'kamar': namaKamar,
                                            'nominal': _formatRupiah(amt),
                                            'nominal_raw': amt,
                                            'tanggal': period,
                                            'status': 'Web Publik',
                                            'metode': v['payment_method']?.toString() ?? 'Gateway',
                                            'referensi': key.toString().substring(0, 8).toUpperCase(),
                                            'proof_url': v['proof_url'] ?? '',
                                            'room_id_raw': roomId,
                                            'tenant_id': v['tenant_id']?.toString() ?? '',
                                            'is_from_public': true,
                                            'property_id_raw': propertyId,
                                            'timestamp': int.tryParse(v['timestamp']?.toString() ?? '0') ?? 0,
                                        });
                                    });
                                }

                                // KOREKSI 1: HAPUS TOTAL DATA DAN PERHITUNGAN DARI NODE LAPORAN_KAS

                                // 2. DATA RESMI ASLI UTAMA: users_data -> payments
                                if (userData['payments'] != null) {
                                    final Map<dynamic, dynamic> payments = userData['payments'] as Map<dynamic, dynamic>;
                                    payments.forEach((key, val) {
                                        final Map<dynamic, dynamic> v = val as Map<dynamic, dynamic>; 
                                        if (v['is_archived'] == true) return;
                                        final String cleanAmtStr = (v['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
                                        final int amt = int.tryParse(cleanAmtStr) ?? 0;
                                        final String status = v['status']?.toString() ?? '';
                                        final String roomId = v['room_id']?.toString() ?? '';
                                        final String period = v['payment_period']?.toString() ?? 'Bulan Ini';

                                        String statusVisual = 'Berhasil';
                                        if (status == 'cancelled' || status == 'rejected') {
                                            statusVisual = 'Ditolak';
                                            tempCountDitolak++;
                                        } else if (status == 'pending') {
                                            statusVisual = 'Pending';
                                            tempCountPending++;
                                        } else {
                                            tempCountBerhasil++;
                                        }

                                        String namaKamar = 'Kamar';
                                        if (v['room_name'] != null && v['room_name'].toString().isNotEmpty) {
                                            namaKamar = 'Kamar ${v['room_name']}';
                                        } else if (userData['rooms'] != null && userData['rooms'][roomId] != null) {
                                            final Map<dynamic, dynamic> rData = userData['rooms'][roomId] as Map<dynamic, dynamic>;
                                            namaKamar = 'Kamar ${rData['room_name'] ?? ''}';
                                        } else {
                                            namaKamar = 'Kamar $roomId';
                                        }

                                        String namaPenyewa = v['tenant_name']?.toString() ?? v['penyewa']?.toString() ?? 'Penyewa Kos';
                                        if (namaPenyewa == 'Penyewa Kos' && userData['rooms'] != null && userData['rooms'][roomId] != null) {
                                            final Map<dynamic, dynamic> rData = userData['rooms'][roomId] as Map<dynamic, dynamic>;
                                            namaPenyewa = rData['tenant_name']?.toString() ?? 'Penyewa Kos';
                                        }

                                        tempLiveAllPembayaran.add({
                                            'payment_id': key.toString(),
                                            'penyewa': namaPenyewa,
                                            'kamar': namaKamar,
                                            'nominal': _formatRupiah(amt),
                                            'nominal_raw': amt,
                                            'tanggal': period,
                                            'status': statusVisual,
                                            'metode': v['payment_method']?.toString() ?? 'Tunai',
                                            'referensi': key.toString().substring(0, 8).toUpperCase(),
                                            'proof_url': v['proof_url'] ?? '',
                                            'room_id_raw': roomId,
                                            'is_from_public': false,
                                            'timestamp': int.tryParse(v['verified_at']?.toString() ?? v['timestamp']?.toString() ?? '0') ?? 0,
                                        });
                                    });
                                }
                                
                                tempLiveAllPembayaran.sort((a, b) => b['timestamp'].compareTo(a['timestamp']));

                                // Perbarui Cache memori penampung lokal secara halus
                                _cachedLiveAllPembayaran = tempLiveAllPembayaran;
                                _cachedCountPending = tempCountPending;
                                _cachedCountBerhasil = tempCountBerhasil;
                                _cachedCountDitolak = tempCountDitolak;

                            } catch (e) {
                                // Fallback aman jika parsing bermasalah agar layar tidak blank merah
                            }
                        }

                        final filteredList = _parseAndFilterData(_cachedLiveAllPembayaran);

                        return CustomScrollView(
                            physics: const BouncingScrollPhysics(),
                            slivers: [
                                _buildSliverAppBar(),
                                
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 4.0),
                                        child: _buildKuantitasOverviewCard(
                                            pending: '$_cachedCountPending',
                                            berhasil: '$_cachedCountBerhasil',
                                            ditolak: '$_cachedCountDitolak',
                                        ),
                                    ),
                                ),

                                SliverAppBar(
                                    backgroundColor: const Color(0xFFECEFF1),
                                    elevation: 0,
                                    scrolledUnderElevation: 0,
                                    pinned: true,
                                    automaticallyImplyLeading: false,
                                    toolbarHeight: 64,
                                    title: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                        child: _buildFilterChipsRow(),
                                    ),
                                ),

                                filteredList.isEmpty
                                    ? SliverToBoxAdapter(child: _buildEmptyState())
                                    : SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                        sliver: SliverList(
                                            delegate: SliverChildBuilderDelegate(
                                                (context, index) {
                                                    return _buildPembayaranCard(filteredList[index]);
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
            floatingActionButton: _buildFAB(),
        );
    }

    Widget _buildSliverAppBar() {
        return SliverAppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            pinned: false,
            leading: IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textSlatePrimary, size: 18),
                onPressed: () => Navigator.pop(context),
            ),
            title: _isSearchActive
                ? Container(
                    height: 44,
                    decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderSlateLight, width: 1.2),
                    ),
                    child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        cursorColor: _tealPrimary,
                        style: TextStyle(color: _textSlatePrimary, fontSize: 15, fontWeight: FontWeight.w400),
                        onChanged: (val) {
                            setState(() { _searchQuery = val; });
                        },
                        decoration: InputDecoration(
                            hintText: 'Cari penyewa atau unit...',
                            hintStyle: TextStyle(color: _textSlateMuted.withOpacity(0.5), fontSize: 14),
                            prefixIcon: Icon(Icons.search_rounded, color: _textSlateMuted, size: 20),
                            suffixIcon: IconButton(
                                icon: Icon(Icons.close_rounded, color: _textSlateMuted, size: 18),
                                onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                        _searchQuery = '';
                                        _isSearchActive = false;
                                    });
                                },
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                    ),
                  )
                : Text(
                    _selectedFilter == 'Semua' ? 'Verifikasi Setoran' : 'Setoran ($_selectedFilter)',
                    style: TextStyle(color: _textSlatePrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
            centerTitle: true,
            actions: [
                if (!_isSearchActive) ...[
                    IconButton(
                        icon: Icon(Icons.search_rounded, color: _textSlateMuted, size: 22),
                        onPressed: () => setState(() => _isSearchActive = true),
                    ),
                ],
                IconButton(
                    icon: Icon(Icons.refresh_rounded, color: _textSlateMuted, size: 22),
                    // KOREKSI 4: Tambahkan Toast Informasi Jaringan Saat Tombol Refresh Ditekan
                    onPressed: _manualRefreshData,
                ),
            ],
            bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: Color(0xFFF1F5F9)),
            ),
        );
    }
Widget _buildKuantitasOverviewCard({required String pending, required String berhasil, required String ditolak}) {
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
                _buildStatItem('Antrean', pending, _statusPending),
                _buildStatDivider(),
                _buildStatItem('Diterima', berhasil, _statusBerhasil),
                _buildStatDivider(),
                _buildStatItem('Ditolak', ditolak, _statusDitolak),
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
Widget _buildFilterChipsRow() {
    final filters = ['Semua', 'Pending', 'Berhasil', 'Ditolak'];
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

    Widget _buildPembayaranCard(Map<String, dynamic> item) {
        final String statusText = item['status'] ?? 'Pending';
        Color statusColor = _statusPending;
        if (statusText == 'Berhasil') statusColor = _statusBerhasil;
        if (statusText == 'Ditolak') statusColor = _statusDitolak;

        return Container(
            margin: const EdgeInsets.only(bottom: 14),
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
                                                item['penyewa'],
                                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _textSlatePrimary),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                                '${item['kamar']} · ${item['tanggal']}',
                                                style: TextStyle(fontSize: 12, color: _textSlateMuted),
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
                                            item['nominal'],
                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textSlatePrimary),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                            statusText.toUpperCase(),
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
    bool outlined = false,
    bool danger = false,
}) {
    final Color accent = danger ? _statusDitolak : _tealPrimary;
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
                    Icon(Icons.payment_outlined, size: 44, color: _textSlateMuted.withOpacity(0.3)),
                    const SizedBox(height: 12),
                    Text('Tidak ada riwayat transaksi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                    const SizedBox(height: 4),
                    Text('Data setoran dana tidak ditemukan pada filter ini.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: _textSlateMuted)),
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

    Widget _buildFAB() {
        return FloatingActionButton(
            onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const CatatPembayaranPage(kamar: {}),
                    ),
                );
            },
            backgroundColor: _tealPrimary,
            elevation: 2,
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
        );
    }
}
