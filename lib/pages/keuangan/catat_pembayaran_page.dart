import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/cloudinary_service.dart';
import '../../utils/formatters.dart';
import '../../utils/period.dart';
import '../../utils/payment_checker.dart';
import 'pembayaran_page.dart';

class CatatPembayaranPage extends StatefulWidget {
    final Map<String, dynamic>? kamar;

    const CatatPembayaranPage({super.key, this.kamar});

    @override
    State<CatatPembayaranPage> createState() => _CatatPembayaranPageState();
}

class _CatatPembayaranPageState extends State<CatatPembayaranPage> {
    final _formKey = GlobalKey<FormState>();
    bool _isSaving = false;

    final TextEditingController _etPeriode = TextEditingController();
    final TextEditingController _etBulan = TextEditingController(text: '1');
    final TextEditingController _etNominal = TextEditingController();
Map<String, dynamic>? _activeKamar;
Map<dynamic, dynamic> _roomsRawMap = {};
List<Map<String, dynamic>> _occupiedRooms = [];
    List<Map<String, dynamic>> _tenants = [];
    String? _selectedRoomKey;
    String? _selectedMetode;
String _selectedTenantId = '';
String _selectedRoomId = '';
Uint8List? _pickedBytes;
final ImagePicker _picker = ImagePicker();
StreamSubscription<DatabaseEvent>? _roomsSub;
StreamSubscription<DatabaseEvent>? _tenantsSub;
String _publicCode = '';
Set<String> _pendingRoomIds = {};
StreamSubscription<Set<String>>? _pendingSub;

    static const Color _teal = Color(0xFF0F766E);
    static const Color _tealDeep = Color(0xFF115E59);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _error = Color(0xFFDC2626);

    final List<String> _methods = ['Cash / Tunai', 'Transfer Bank', 'E-Wallet'];
    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    int _roomPrice = 0;

    @override
    void initState() {
        super.initState();
        final now = DateTime.now();
        _etPeriode.text = '${namaBulan(now.month)} ${now.year}';
        _bootstrap();
    }

    @override
    void dispose() {
        _roomsSub?.cancel();
        _tenantsSub?.cancel();
        _pendingSub?.cancel();
        _etPeriode.dispose();
        _etBulan.dispose();
        _etNominal.dispose();
        super.dispose();
    }
Future<void> _bootstrap() async {
    try {
        _publicCode = await fetchPublicCode(_uid);
        await _loadTenantsSnapshot();
        await _loadRoomsSnapshot();
        _applyPresetFromWidget();
        _listenRooms();
        _listenTenants();
        _listenPendingPayments();
    } catch (e) {
        _snack('Gagal memuat data. Coba lagi.', _error);
    }
}

    Future<void> _loadTenantsSnapshot() async {
        final snap = await FirebaseDatabase.instance
            .ref('users_data/$_uid/tenants').get();
        final temp = <Map<String, dynamic>>[];
        if (snap.exists && snap.value is Map) {
            (snap.value as Map<dynamic, dynamic>).forEach((key, val) {
                if (val is! Map) return;
                temp.add({
                    'tenant_id': key.toString(),
                    'room_id': val['room_id']?.toString() ?? '',
                    'tenant_name': val['tenant_name']?.toString() ?? val['name']?.toString() ?? '',
                });
            });
        }
        if (mounted) setState(() => _tenants = temp);
    }

    Future<void> _loadRoomsSnapshot() async {
        final snap = await FirebaseDatabase.instance
            .ref('users_data/$_uid/rooms').get();
        _updateRoomsFromMap((snap.value as Map<dynamic, dynamic>?) ?? {});
    }
void _updateRoomsFromMap(Map<dynamic, dynamic> roomsMap) {
    _roomsRawMap = roomsMap;
    final temp = <Map<String, dynamic>>[];
        roomsMap.forEach((key, val) {
            if (val is! Map) return;
            if (val['availability_status'] != 'occupied') return;
            final rId = key.toString();
            final matched = _tenants.firstWhere(
                (t) => t['room_id'] == rId,
                orElse: () => {'tenant_id': val['active_tenant_id']?.toString() ?? ''},
            );
            temp.add({
                'room_id': rId,
                'room_name': val['room_name']?.toString() ?? '-',
                'tenant_name': val['tenant_name']?.toString() ?? 'Penyewa',
                'tenant_id': matched['tenant_id']?.toString() ?? '',
                'price': int.tryParse((val['price'] ?? 0).toString()) ?? 0,
            });
        });
        temp.sort((a, b) => (a['room_name'] as String).compareTo(b['room_name'] as String));
        if (mounted) setState(() => _occupiedRooms = temp);
    }

    void _applyPresetFromWidget() {
        final k = widget.kamar;
        if (k == null || k.isEmpty) return;
        final targetId = k['room_id']?.toString() ?? '';
        if (targetId.isEmpty) return;
        final match = _occupiedRooms.firstWhere(
            (r) => r['room_id'] == targetId,
            orElse: () => {
                'room_id': targetId,
                'room_name': k['room_name']?.toString() ?? '-',
                'tenant_name': k['tenant_name']?.toString() ?? '-',
                'tenant_id': k['tenant_id']?.toString() ?? '',
                'price': int.tryParse((k['price'] ?? 0).toString()) ?? 0,
            },
        );
        setState(() {
            _activeKamar = match;
            _selectedRoomId = match['room_id']?.toString() ?? '';
            _selectedTenantId = match['tenant_id']?.toString() ?? '';
            _roomPrice = match['price'] as int? ?? 0;
        });
        _hitungNominal();
        _loadNextPeriod(_selectedRoomId);
    }

    void _listenRooms() {
        _roomsSub?.cancel();
        _roomsSub = FirebaseDatabase.instance
            .ref('users_data/$_uid/rooms')
            .onValue
            .listen((event) {
                if (!mounted) return;
                _updateRoomsFromMap((event.snapshot.value as Map<dynamic, dynamic>?) ?? {});
            });
    }

    void _listenTenants() {
        _tenantsSub?.cancel();
        _tenantsSub = FirebaseDatabase.instance
            .ref('users_data/$_uid/tenants')
            .onValue
            .listen((event) {
                if (!mounted) return;
                final raw = (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
                final temp = <Map<String, dynamic>>[];
                raw.forEach((key, val) {
                    if (val is! Map) return;
                    temp.add({
                        'tenant_id': key.toString(),
                        'room_id': val['room_id']?.toString() ?? '',
                        'tenant_name': val['tenant_name']?.toString() ?? val['name']?.toString() ?? '',
                    });
                });
                setState(() => _tenants = temp);
                _refreshRoomsWithNewTenants();
            });
    }
void _refreshRoomsWithNewTenants() {
    if (_roomsRawMap.isEmpty) return;
    _updateRoomsFromMap(_roomsRawMap);
}

void _listenPendingPayments() {
    if (_publicCode.isEmpty) return;
    _pendingSub?.cancel();
    _pendingSub = watchPendingRoomIds(_publicCode).listen((set) {
        if (!mounted) return;
        setState(() => _pendingRoomIds = set);
    });
}

void _hitungNominal() {
        final bulan = int.tryParse(_etBulan.text.trim()) ?? 1;
        setState(() => _etNominal.text = (_roomPrice * bulan).toString());
    }

    Future<void> _loadNextPeriod(String roomId) async {
        if (roomId.isEmpty) return;
        try {
            final snap = await FirebaseDatabase.instance
                .ref('users_data/$_uid/payments').get();
            if (!snap.exists || snap.value is! Map) return;
            final payments = Map<dynamic, dynamic>.from(snap.value as Map);
            int lastTs = 0;
            String lastPeriod = '';
            payments.forEach((_, val) {
                if (val is! Map) return;
                if (val['room_id']?.toString() != roomId) return;
                if (val['is_archived'] == true) return;
                final ts = int.tryParse(val['verified_at']?.toString() ?? val['timestamp']?.toString() ?? '0') ?? 0;
                if (ts > lastTs) {
                    lastTs = ts;
                    lastPeriod = val['payment_period']?.toString() ?? '';
                }
            });
            if (lastPeriod.isEmpty) return;
            final abs = parsePeriodToAbsMonth(lastPeriod);
            if (abs == 0) return;
            final next = absMonthToDate(abs + 1);
            if (mounted) {
                setState(() {
                    _etPeriode.text = '${namaBulan(next.month)} ${next.year}';
                    _etBulan.text = '1';
                });
                _hitungNominal();
                }
                } catch (e) {
                debugPrint('[catat_pembayaran] parse tanggal gagal: $e');
                }
                }

    Future<void> _selectPeriode() async {
        final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
            locale: const Locale('id', 'ID'),
        );
        if (picked == null) return;
        final durasi = int.tryParse(_etBulan.text.trim()) ?? 1;
        setState(() {
            _etPeriode.text = '${namaBulan(picked.month)} ${picked.year}${durasi > 1 ? ' ($durasi Bulan)' : ''}';
        });
    }

    void _onDurasiChanged(String val) {
        final durasi = int.tryParse(val) ?? 1;
        _hitungNominal();
        if (_etPeriode.text.isNotEmpty) {
            final base = _etPeriode.text.split(' (').first;
            setState(() {
                _etPeriode.text = base + (durasi > 1 ? ' ($durasi Bulan)' : '');
            });
        }
    }

    Future<void> _pickImage(ImageSource source) async {
        try {
            final picked = await _picker.pickImage(
                source: source,
                imageQuality: 70,
                maxWidth: 1280,
                maxHeight: 1280,
            );
            if (picked == null) return;
            final bytes = await picked.readAsBytes();
            if (!mounted) return;
            setState(() => _pickedBytes = bytes);
        } catch (_) {
            _snack('Gagal memproses foto', _error);
        }
    }

    void _showImageSource() {
        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
            builder: (_) => SafeArea(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        ListTile(
                            leading: const Icon(Icons.camera_alt_outlined, color: _teal),
                            title: const Text('Ambil dari Kamera'),
                            onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
                        ),
                        ListTile(
                            leading: const Icon(Icons.photo_library_outlined, color: _teal),
                            title: const Text('Pilih dari Galeri'),
                            onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
                        ),
                    ],
                ),
            ),
        );
    }

    Future<void> _handleSave() async {
        if (!_formKey.currentState!.validate()) {
            _snack('Lengkapi data pembayaran', _error);
            return;
        }
        if (_selectedRoomId.isEmpty || _selectedTenantId.isEmpty) {
            _snack('Kamar/penyewa belum dipilih', _error);
            return;
        }
        if (_pendingRoomIds.contains(_selectedRoomId)) {
            _snack('Ada pembayaran web yang menunggu verifikasi. Verifikasi dulu sebelum catat manual.', _error);
            return;
        }
        final nominalStr = _etNominal.text.trim().replaceAll(RegExp(r'[^\d]'), '');
        if (nominalStr.isEmpty || nominalStr == '0') {
            _snack('Nominal tidak valid', _error);
            return;
        }

        final conflictId = await findConflictingPayment(
            uid: _uid,
            roomId: _selectedRoomId,
            newPeriod: _etPeriode.text.trim(),
        );
        if (conflictId != null) {
            _snack('Pembayaran periode ini sudah tercatat sebelumnya.', _error);
            return;
        }

        setState(() => _isSaving = true);
        try {
            String proofUrl = '';
            if (_pickedBytes != null) {
                final url = await CloudinaryService.uploadImage(
                    _pickedBytes!,
                    folder: 'griya/payment_proofs/$_uid',
                    publicId: 'PAY_${DateTime.now().millisecondsSinceEpoch}',
                );
                if (url == null) {
                    if (!mounted) return;
                    setState(() => _isSaving = false);
                    _snack('Gagal upload bukti. Coba lagi.', _error);
                    return;
                }
                proofUrl = url;
            }

            final dbRef = FirebaseDatabase.instance.ref();
            final paymentId = dbRef.child('users_data/$_uid/payments').push().key;
            if (paymentId == null) {
                if (!mounted) return;
                setState(() => _isSaving = false);
                return;
            }

            final ts = DateTime.now().millisecondsSinceEpoch.toString();
            final reqId = '${_selectedTenantId}_${_etPeriode.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')}';

            await dbRef.update({
                'users_data/$_uid/payments/$paymentId': {
                    'payment_id': paymentId,
                    'client_request_id': reqId,
                    'owner_id': _uid,
                    'tenant_id': _selectedTenantId,
                    'room_id': _selectedRoomId,
                    'amount': nominalStr,
                    'payment_period': _etPeriode.text.trim(),
                    'payment_method': _selectedMetode,
                    'status': 'verified',
                    'proof_url': proofUrl,
                    'created_at': ts,
                    'created_by': _uid,
                    'timestamp': ts,
                    'verified_at': ts,
                    'verified_by': _uid,
                    'room_name': _activeKamar?['room_name'] ?? '-',
                    'tenant_name': _activeKamar?['tenant_name'] ?? '-',
                    'type': 'pemasukan',
                },
                'users_data/$_uid/rooms/$_selectedRoomId/has_pending': false,
                'users_data/$_uid/rooms/$_selectedRoomId/pending_amount': 0,
                'users_data/$_uid/rooms/$_selectedRoomId/active_tenant_id': _selectedTenantId,
                });

                await recalcLastPaidPeriod(uid: _uid, roomId: _selectedRoomId);

            if (!mounted) return;
            _snack('Pembayaran berhasil dicatat', _teal);
            Navigator.pop(context);
        } catch (_) {
            if (!mounted) return;
            setState(() => _isSaving = false);
            _snack('Gagal menyimpan. Coba lagi.', _error);
        }
    }

    void _snack(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color),
        );
    }

    @override
    Widget build(BuildContext context) {
        final hasPreset = widget.kamar != null && widget.kamar!.isNotEmpty;
        final title = hasPreset ? 'Catat Pembayaran' : 'Pembayaran Baru';

        return Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _text),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Text(title, style: const TextStyle(color: _text, fontSize: 17, fontWeight: FontWeight.w600)),
                centerTitle: true,
            ),
            body: SafeArea(
                child: Form(
                    key: _formKey,
                    child: Column(
                        children: [
                            Expanded(
                                child: ListView(
                                    padding: const EdgeInsets.all(16),
                                    physics: const BouncingScrollPhysics(),
                                    children: [
                                        if (_pendingRoomIds.contains(_selectedRoomId)) ...[
                                            _pendingWarningBanner(),
                                            const SizedBox(height: 14),
                                        ],
                                        _roomSelector(hasPreset),
                                        const SizedBox(height: 14),
                                        _detailsCard(),
                                        const SizedBox(height: 14),
                                        _proofCard(),
                                        const SizedBox(height: 14),
                                        _historyCard(),
                                    ],
                                ),
                            ),
                            _footer(),
                        ],
                    ),
                ),
            ),
        );
    }

    Widget _roomSelector(bool hasPreset) {
        if (hasPreset) {
            return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [_teal, _tealDeep],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                    children: [
                        Container(
                            width: 44, height: 44,
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(Icons.lock_person_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Text(
                                        _activeKamar?['tenant_name']?.toString() ?? '-',
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                                        maxLines: 1, overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                        'Kamar ${_activeKamar?['room_name'] ?? '-'} · ${formatRupiah(_roomPrice)}',
                                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                                    ),
                                ],
                            ),
                        ),
                    ],
                ),
            );
        }

        return _card(
            title: 'Pilih Kamar',
            children: [
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedRoomKey,
                    isExpanded: true,
                    hint: const Text('Pilih kamar', style: TextStyle(fontSize: 14, color: _textMuted)),
                    items: _occupiedRooms.map((r) => DropdownMenuItem<String>(
                        value: r['room_id'].toString(),
                        child: Text('${r['tenant_name']} (Kamar ${r['room_name']})',
                            style: const TextStyle(fontSize: 14, color: _textBody), overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: (v) {
                        if (v == null) return;
                        final room = _occupiedRooms.firstWhere((r) => r['room_id'] == v);
                        setState(() {
                            _selectedRoomKey = v;
                            _activeKamar = room;
                            _selectedRoomId = room['room_id'].toString();
                            _selectedTenantId = room['tenant_id']?.toString() ?? '';
                            _roomPrice = room['price'] as int? ?? 0;
                        });
                        _hitungNominal();
                        _loadNextPeriod(_selectedRoomId);
                    },
                    validator: (v) => v == null ? 'Pilih kamar' : null,
                    decoration: _inputDeco('Pilih kamar'),
                ),
            ],
        );
    }

    Widget _detailsCard() {
        return _card(
            title: 'Detail Pembayaran',
            children: [
                _fieldLabel('Periode'),
                const SizedBox(height: 6),
                InkWell(
                    onTap: _selectPeriode,
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                        decoration: _inputDeco('').copyWith(
                            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 16, color: _textMuted),
                        ),
                        child: Text(_etPeriode.text, style: const TextStyle(fontSize: 14, color: _textBody)),
                    ),
                ),
                const SizedBox(height: 14),
                _fieldLabel('Durasi (bulan)'),
                const SizedBox(height: 6),
                TextFormField(
                    controller: _etBulan,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: _onDurasiChanged,
                    style: const TextStyle(fontSize: 14, color: _textBody),
                    decoration: _inputDeco('Jumlah bulan'),
                ),
                const SizedBox(height: 14),
                _fieldLabel('Nominal'),
                const SizedBox(height: 6),
                Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF0FDFA),
                        borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                        children: [
                            const Text('Rp', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _teal)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(
                                    formatRupiah(int.tryParse(_etNominal.text) ?? 0).replaceFirst('Rp ', ''),
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _teal),
                                ),
                            ),
                        ],
                    ),
                ),
                const SizedBox(height: 14),
                _fieldLabel('Metode'),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedMetode,
                    isExpanded: true,
                    hint: const Text('Pilih metode', style: TextStyle(fontSize: 14, color: _textMuted)),
                    items: _methods.map((m) => DropdownMenuItem<String>(
                        value: m,
                        child: Text(m, style: const TextStyle(fontSize: 14, color: _textBody)),
                    )).toList(),
                    onChanged: (v) => setState(() => _selectedMetode = v),
                    validator: (v) => v == null ? 'Pilih metode' : null,
                    decoration: _inputDeco('Pilih metode'),
                ),
            ],
        );
    }

    Widget _proofCard() {
        return _card(
            title: 'Bukti Pembayaran',
            subtitle: 'Opsional',
            children: [
                if (_pickedBytes == null)
                    GestureDetector(
                        onTap: _showImageSource,
                        child: Container(
                            width: double.infinity,
                            height: 100,
                            decoration: BoxDecoration(
                                color: const Color(0xFFF9FAFB),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _border),
                            ),
                            child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                    Icon(Icons.add_photo_alternate_outlined, size: 28, color: _textMuted),
                                    SizedBox(height: 6),
                                    Text('Ketuk untuk tambah bukti', style: TextStyle(fontSize: 13, color: _textMuted)),
                                ],
                            ),
                        ),
                    )
                else
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: AspectRatio(
                                    aspectRatio: 3 / 2,
                                    child: Image.memory(_pickedBytes!, fit: BoxFit.cover),
                                ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                                onPressed: _showImageSource,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Ganti bukti', style: TextStyle(fontSize: 13)),
                                style: OutlinedButton.styleFrom(
                                    foregroundColor: _textBody,
                                    side: const BorderSide(color: _border),
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                            ),
                        ],
                    ),
            ],
        );
    }

    Widget _historyCard() {
        if (_selectedRoomId.isEmpty) return const SizedBox.shrink();
        final paymentsRef = FirebaseDatabase.instance.ref('users_data/$_uid/payments');
        return StreamBuilder<DatabaseEvent>(
            stream: paymentsRef.onValue,
            builder: (context, snapshot) {
                final list = <Map<String, dynamic>>[];
                if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                    final dynamic rawVal = snapshot.data!.snapshot.value;
                    final Map<dynamic, dynamic> raw = rawVal is Map
                        ? Map<dynamic, dynamic>.from(rawVal)
                        : <dynamic, dynamic>{};
                    raw.forEach((_, val) {
                        if (val is! Map) return;
                        if (val['room_id']?.toString() != _selectedRoomId) return;
                        if (val['is_archived'] == true) return;
                        final amt = int.tryParse((val['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
                        list.add({
                            'periode': val['payment_period']?.toString() ?? '-',
                            'nominal': formatRupiah(amt),
                            'ts': int.tryParse(val['verified_at']?.toString() ?? val['timestamp']?.toString() ?? '0') ?? 0,
                        });
                    });
                    list.sort((a, b) => (b['ts'] as int).compareTo(a['ts'] as int));
                }

                return _card(
                    title: 'Riwayat Kamar Ini',
                    children: [
                        if (list.isEmpty)
                            const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text('Belum ada pembayaran tercatat.',
                                    style: TextStyle(fontSize: 13, color: _textMuted)),
                            )
                        else
                            ...list.take(5).map((tx) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                    children: [
                                        Expanded(
                                            child: Text(tx['periode'],
                                                style: const TextStyle(fontSize: 14, color: _textBody)),
                                        ),
                                        Text(tx['nominal'],
                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _teal)),
                                    ],
                                ),
                            )),
                    ],
                );
            },
        );
    }

    Widget _card({required String title, String? subtitle, required List<Widget> children}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        children: [
                            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _text)),
                            if (subtitle != null) ...[
                                const SizedBox(width: 6),
                                Text(subtitle, style: const TextStyle(fontSize: 12, color: _textMuted)),
                            ],
                        ],
                    ),
                    const SizedBox(height: 14),
                    ...children,
                ],
            ),
        );
    }

    Widget _fieldLabel(String text) =>
        Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted));

    InputDecoration _inputDeco(String hint) {
        return InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 14, color: _textMuted),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _teal, width: 1.5)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _error)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _error, width: 1.5)),
        );
    }
Widget _pendingWarningBanner() {
    return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Icon(Icons.info_outline_rounded, size: 20, color: Color(0xFF92400E)),
                        SizedBox(width: 10),
                        Expanded(
                            child: Text(
                                'Ada pembayaran web menunggu verifikasi untuk kamar ini. Verifikasi dulu sebelum catat manual.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
                            ),
                        ),
                    ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                        onPressed: () {
                            Navigator.push(context, MaterialPageRoute(
                                builder: (_) => const PembayaranPage(),
                            ));
                        },
                        icon: const Icon(Icons.verified_outlined, size: 16),
                        label: const Text('Buka Verifikasi Pembayaran',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF92400E),
                            side: const BorderSide(color: Color(0xFFD97706)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                    ),
                ),
            ],
        ),
    );
}

Widget _footer() {
    final hasPending = _pendingRoomIds.contains(_selectedRoomId);
    return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: _border)),
        ),
        child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
                onPressed: (_isSaving || hasPending) ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: hasPending ? const Color(0xFF9CA3AF) : _teal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _isSaving
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(
                        hasPending ? 'Verifikasi Pembayaran Web Dulu' : 'Simpan Pembayaran',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
            ),
        ),
    );
}
}
