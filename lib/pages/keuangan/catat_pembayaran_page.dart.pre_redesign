import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/cloudinary_service.dart';

class CatatPembayaranPage extends StatefulWidget {
    final Map<String, dynamic>? kamar;

    const CatatPembayaranPage({
        Key? key,
        this.kamar,
    }) : super(key: key);

    @override
    State<CatatPembayaranPage> createState() => _CatatPembayaranPageState();
}

class _CatatPembayaranPageState extends State<CatatPembayaranPage> {
    final _formKey = GlobalKey<FormState>();
    bool _isLoading = false;

    final TextEditingController _etPeriode = TextEditingController();
    final TextEditingController _etBulan = TextEditingController(text: "1");
    final TextEditingController _etNominal = TextEditingController();

    Map<String, dynamic>? _activeKamarBlueprint;
    List<Map<String, dynamic>> _allDinamisRoomsList = [];
    List<Map<String, dynamic>> _allRawTenantsList = []; 
    String? _selectedRoomDropdownKey;
    String? _selectedMetode;
    
    // VARIABEL KUNCI UTAMA
    String selected_tenant_id = "";
    String selected_room_id = "";
    File? _buktiFile;
    Uint8List? _webImageBytes; 
    final ImagePicker _picker = ImagePicker();
    StreamSubscription<DatabaseEvent>? _roomsSub;
    StreamSubscription<DatabaseEvent>? _tenantsSub;

    // Kunci Konstanta Warna V4 Modern Teal
    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);
    final Color _errorColor = const Color(0xFFEF4444);

    final List<String> _listMetode = ["Cash / Tunai", "Transfer Bank", "E-Wallet"];
    final List<String> _nmBulans = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"];
    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    int _hargaKamarAsli = 0;

    @override
    void initState() {
        super.initState();
        final DateTime sekarang = DateTime.now();
        _etPeriode.text = "${_nmBulans[sekarang.month - 1]} ${sekarang.year}";
        
        _loadPusatDataSistem();
    }

    void _loadPusatDataSistem() async {
        try {
            final DataSnapshot tenantsSnap = await FirebaseDatabase.instance.ref()
                .child('users_data/$_currentUid/tenants').get();
            
            List<Map<String, dynamic>> tempTenants = [];
            if (tenantsSnap.exists && tenantsSnap.value != null) {
                final Map<dynamic, dynamic> tenantsMap = tenantsSnap.value as Map<dynamic, dynamic>;
                tenantsMap.forEach((key, val) {
                    final item = val as Map<dynamic, dynamic>;
                    tempTenants.add({
                        'tenant_id': key.toString(),
                        'room_id': item['room_id']?.toString() ?? '',
                        'tenant_name': item['tenant_name']?.toString() ?? item['name']?.toString() ?? '',
                    });
                });
            }

            final DataSnapshot roomsSnap = await FirebaseDatabase.instance.ref()
                .child('users_data/$_currentUid/rooms').get();

            List<Map<String, dynamic>> tempRooms = [];
            if (roomsSnap.exists && roomsSnap.value != null) {
                final Map<dynamic, dynamic> roomsMap = roomsSnap.value as Map<dynamic, dynamic>;
                roomsMap.forEach((key, val) {
                    final item = val as Map<dynamic, dynamic>;
                    if (item['availability_status'] == 'occupied') {
                        final String rId = key.toString();
                        
                        final matchedTenant = tempTenants.firstWhere(
                            (t) => t['room_id'] == rId,
                            orElse: () => {'tenant_id': item['active_tenant_id']?.toString() ?? item['tenant_id']?.toString() ?? ''},
                        );

                        tempRooms.add({
                            'room_id': rId,
                            'room_name': item['room_name']?.toString() ?? '-',
                            'tenant_name': item['tenant_name']?.toString() ?? 'Penyewa Aktif',
                            'tenant_id': matchedTenant['tenant_id'], 
                            'price': item['price'] is int ? item['price'] : (int.tryParse(item['price']?.toString() ?? '0') ?? 0),
                        });
                    }
                });
            }

            if (mounted) {
                setState(() {
                    _allRawTenantsList = tempTenants;
                    _allDinamisRoomsList = tempRooms;

                    if (widget.kamar != null && widget.kamar!.isNotEmpty) {
                        final String currentRoomIdFromWidget = widget.kamar!['room_id']?.toString() ?? '';
                        
                        final matchingRoom = _allDinamisRoomsList.firstWhere(
                            (r) => r['room_id'] == currentRoomIdFromWidget,
                            orElse: () => Map<String, dynamic>.from(widget.kamar!),
                        );

                        _activeKamarBlueprint = matchingRoom;
                        selected_room_id = matchingRoom['room_id']?.toString() ?? '';
                        selected_tenant_id = matchingRoom['tenant_id']?.toString() ?? '';
                        
                        final dynamic rawPrice = matchingRoom['price'] ?? widget.kamar!['room_price'] ?? 0;
                        _hargaKamarAsli = rawPrice is int ? rawPrice : (int.tryParse(rawPrice.toString().replaceAll(RegExp(r'[^\d]'), '')) ?? 0);
                        _hitungNominalOtomatis();
                        }
                        });
                        }
                        if (mounted && selected_room_id.isNotEmpty) {
                        _loadNextPeriodFromLastPayment(selected_room_id);
                        }
                        } catch (e) {
            _showSnackBar("Gagal memuat konfigurasi relasi database: $e", _errorColor);
        }
_listenRoomsRealtimeUpdate();
_listenTenantsRealtimeUpdate();
}

@override
void dispose() {
_roomsSub?.cancel();
_tenantsSub?.cancel();
super.dispose();
}
void _listenRoomsRealtimeUpdate() {
    _roomsSub?.cancel();
    _roomsSub = FirebaseDatabase.instance.ref()
        .child('users_data/$_currentUid/rooms')
        .onValue.listen((event) {
            if (event.snapshot.value != null && mounted) {
                final Map<dynamic, dynamic> roomsMap = event.snapshot.value as Map<dynamic, dynamic>;
                List<Map<String, dynamic>> tempRooms = [];

                roomsMap.forEach((key, val) {
                    final item = val as Map<dynamic, dynamic>;
                    if (item['availability_status'] == 'occupied') {
                        final String rId = key.toString();
                        final matchedTenant = _allRawTenantsList.firstWhere(
                            (t) => t['room_id'] == rId,
                            orElse: () => {'tenant_id': ''},
                        );

                        tempRooms.add({
                            'room_id': rId,
                            'room_name': item['room_name']?.toString() ?? '-',
                            'tenant_name': item['tenant_name']?.toString() ?? 'Penyewa Aktif',
                            'tenant_id': matchedTenant['tenant_id']!.isNotEmpty ? matchedTenant['tenant_id'] : (item['active_tenant_id']?.toString() ?? ''),
                            'price': item['price'] is int ? item['price'] : (int.tryParse(item['price']?.toString() ?? '0') ?? 0),
                        });
                    }
                });

                setState(() {
                    _allDinamisRoomsList = tempRooms;
                });
            }
        });
}

void _listenTenantsRealtimeUpdate() {
    _tenantsSub?.cancel();
    _tenantsSub = FirebaseDatabase.instance.ref()
        .child('users_data/$_currentUid/tenants')
        .onValue.listen((event) {
            if (event.snapshot.value != null && mounted) {
                final Map<dynamic, dynamic> tenantsMap = event.snapshot.value as Map<dynamic, dynamic>;
                List<Map<String, dynamic>> tempTenants = [];
                tenantsMap.forEach((key, val) {
                    final item = val as Map<dynamic, dynamic>;
                    tempTenants.add({
                        'tenant_id': key.toString(),
                        'room_id': item['room_id']?.toString() ?? '',
                        'tenant_name': item['tenant_name']?.toString() ?? item['name']?.toString() ?? '',
                    });
                });
                setState(() {
                    _allRawTenantsList = tempTenants;
                });
            }
        });
}
void _hitungNominalOtomatis() {
    final int jumlahBulan = int.tryParse(_etBulan.text.trim()) ?? 1;
    setState(() {
        _etNominal.text = (_hargaKamarAsli * jumlahBulan).toString();
    });
}

Future<void> _loadNextPeriodFromLastPayment(String roomId) async {
    if (roomId.isEmpty) return;
    try {
        final snap = await FirebaseDatabase.instance.ref()
            .child('users_data/$_currentUid/payments')
            .get();
        if (!snap.exists || snap.value == null) return;

        final Map<dynamic, dynamic> payments = snap.value as Map<dynamic, dynamic>;
        int lastTs = 0;
        String lastPeriod = '';
payments.forEach((_, val) {
    final item = val as Map<dynamic, dynamic>;
    if (item['room_id']?.toString() != roomId) return;
    if (item['is_archived'] == true) return;
            final ts = int.tryParse(
                item['verified_at']?.toString()
                ?? item['timestamp']?.toString()
                ?? '0',
            ) ?? 0;
            if (ts > lastTs) {
                lastTs = ts;
                lastPeriod = item['payment_period']?.toString() ?? '';
            }
        });

        if (lastPeriod.isEmpty) return;

        int durasi = 1;
        final match = RegExp(r'\((\d+)\s*Bulan\)').firstMatch(lastPeriod);
        if (match != null) {
            durasi = int.tryParse(match.group(1) ?? '1') ?? 1;
        }

        final cleanPeriod = lastPeriod.split(' (').first.trim();
        final parts = cleanPeriod.split(' ');
        if (parts.length < 2) return;

        final int idxBulan = _nmBulans.indexOf(parts[0]);
        final int? tahun = int.tryParse(parts[1]);
        if (idxBulan < 0 || tahun == null) return;

        int nextMonth = idxBulan + durasi;
        int nextYear = tahun + (nextMonth ~/ 12);
        nextMonth = nextMonth % 12;

        if (mounted) {
            setState(() {
                _etPeriode.text = "${_nmBulans[nextMonth]} $nextYear";
                _etBulan.text = "1";
            });
            _hitungNominalOtomatis();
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

    Future<void> _selectPeriodeDate(BuildContext context) async {
        final DateTime? picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
            builder: (context, child) {
                return Theme(
                    data: Theme.of(context).copyWith(
                        colorScheme: ColorScheme.light(
                            primary: _tealPrimary,
                            onPrimary: Colors.white,
                            onSurface: _textSlatePrimary,
                        ),
                    ),
                    child: child!,
                );
            },
        );
        if (picked != null) {
            final int durasiBulan = int.tryParse(_etBulan.text.trim()) ?? 1;
            setState(() {
                _etPeriode.text = "${_nmBulans[picked.month - 1]} ${picked.year}" + (durasiBulan > 1 ? " ($durasiBulan Bulan)" : "");
            });
        }
    }

    void _showImageSourceBottomSheet() {
        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                                ListTile(
                                    leading: Icon(Icons.camera_alt_outlined, color: _tealPrimary),
                                    title: const Text('Ambil Lewat Kamera HP', style: TextStyle(fontSize: 15)),
                                    onTap: () {
                                        Navigator.pop(context);
                                        _pickImage(ImageSource.camera);
                                    },
                                ),
                                ListTile(
                                    leading: Icon(Icons.photo_library_outlined, color: _tealPrimary),
                                    title: const Text('Ambil Dari Galeri Foto', style: TextStyle(fontSize: 15)),
                                    onTap: () {
                                        Navigator.pop(context);
                                        _pickImage(ImageSource.gallery);
                                    },
                                ),
                            ],
                        ),
                    ),
                );
            },
        );
    }

    Future<void> _pickImage(ImageSource source) async {
        try {
            final XFile? pickedFile = await _picker.pickImage(
            source: source,
            imageQuality: 70,
            maxWidth: 1280,
            maxHeight: 1280,
        );
            if (pickedFile != null) {
                final Uint8List bytes = await pickedFile.readAsBytes();
                setState(() {
                    _webImageBytes = bytes;
                    _buktiFile = File(pickedFile.path);
                });
                _showSnackBar('Bukti transaksi berhasil dilampirkan', _tealPrimary);
            }
        } catch (e) {
            _showSnackBar('Gagal mengambil gambar bukti transfer', _errorColor);
        }
    }
// _showDebugPopupDialog dihapus (production cleanup)

    void _handleSavePayment() async {
        if (!_formKey.currentState!.validate() || _selectedMetode == null || _activeKamarBlueprint == null) {
            _showSnackBar("Mohon lengkapi data nominal, metode, dan unit kamar secara valid!", _errorColor);
            return;
        }

        final String nominalStr = _etNominal.text.trim().replaceAll(RegExp(r'[^\d]'), '');
if (selected_room_id.isEmpty || selected_tenant_id.isEmpty || nominalStr.isEmpty || nominalStr == '0') {
    _showSnackBar("Data unit atau nominal belum lengkap. Mohon periksa kembali formulir.", _errorColor);
    return;
}

        setState(() => _isLoading = true);

        final DatabaseReference dbRef = FirebaseDatabase.instance.ref();
        final String? paymentId = dbRef.child('users_data/$_currentUid/payments').push().key;

        if (paymentId == null) {
            setState(() => _isLoading = false);
            return;
        }

        String buktiStorageUrl = "";

        if (_webImageBytes != null || _buktiFile != null) {
            try {
                final Uint8List bytes = _webImageBytes ?? await _buktiFile!.readAsBytes();
                final url = await CloudinaryService.uploadImage(
                    bytes,
                    folder: 'griya/payment_proofs/$_currentUid',
                    publicId: paymentId,
                );
                if (url == null) {
                    throw Exception("Upload ke Cloudinary gagal, cek preset mode unsigned");
                }
                buktiStorageUrl = url;
            } catch (e) {
                _showSnackBar("Gagal mengunggah gambar bukti transfer: ${e.toString()}", _errorColor);
                setState(() => _isLoading = false);
                return;
            }
        }

        final String stringTimestampSekarang = DateTime.now().millisecondsSinceEpoch.toString();
        final String reqId = '${selected_tenant_id}_${_etPeriode.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')}';

        final Map<String, dynamic> transaksionalPayload = {
            'users_data/$_currentUid/payments/$paymentId': {
                'payment_id': paymentId,
                'client_request_id': reqId,
                'owner_id': _currentUid,                    
                'tenant_id': selected_tenant_id,                      
                'room_id': selected_room_id,                          
                'amount': nominalStr,                       
                'payment_period': _etPeriode.text.trim(),   
                'payment_method': _selectedMetode,
                'status': 'verified',                       
                'proof_url': buktiStorageUrl, 
                'created_at': stringTimestampSekarang,       
                'created_by': _currentUid,                  
                'timestamp': stringTimestampSekarang,
                'verified_at': stringTimestampSekarang,
                'verified_by': _currentUid,
                'room_name': _activeKamarBlueprint!['room_name'] ?? '-',
                'tenant_name': _activeKamarBlueprint!['tenant_name'] ?? '-',
                'type': 'pemasukan',
            },
            'users_data/$_currentUid/rooms/$selected_room_id/has_pending': false,
            'users_data/$_currentUid/rooms/$selected_room_id/pending_amount': 0,
            'users_data/$_currentUid/rooms/$selected_room_id/last_paid_period': _etPeriode.text.trim(),
            'users_data/$_currentUid/rooms/$selected_room_id/active_tenant_id': selected_tenant_id,
        };

        try {
            await dbRef.update(transaksionalPayload);
            _showSnackBar("🧾 Pembayaran kas berhasil dicatat langsung ke Buku Kas Internal!", _tealPrimary);
            if (mounted) Navigator.pop(context);
        } catch (e) {
            _showSnackBar("Ditolak Validasi Aturan Server: ${e.toString()}", _errorColor);
        } finally {
            if (mounted) setState(() => _isLoading = false);
        }
    }

    void _showSnackBar(String message, Color bgColor) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message), backgroundColor: bgColor),
        );
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1), 
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textSlatePrimary, size: 18),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Text(
                    widget.kamar != null && widget.kamar!.isNotEmpty ? "Catat Setoran Unit" : "Pencatatan Umum Kas",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textSlatePrimary),
                ),
                centerTitle: true,
                bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(1),
                    child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
            ),
            body: Form(
                key: _formKey,
                child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(20.0), 
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            _buildFormCard(context),
                            const SizedBox(height: 16),
                            _buildHistorySection(),
                            const SizedBox(height: 24),
                        ],
                    ),
                ),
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
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: child,
        );
    }

    Widget _buildFormCard(BuildContext context) {
        return _buildCardWrapper(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    _buildFieldLabel("Pilih Unit Kamar & Penghuni"),
                    
                    widget.kamar != null && widget.kamar!.isNotEmpty
                        ? Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12.0),
                            padding: const EdgeInsets.all(16.0),
                            decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12.0),
                                border: Border.all(color: _tealPrimary, width: 1.2),
                            ),
                            child: Row(
                                children: [
                                    Icon(Icons.lock_person_rounded, color: _tealPrimary, size: 20),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Text(
                                            "${_activeKamarBlueprint?['tenant_name'] ?? widget.kamar!['tenant_name']} (Kamar ${_activeKamarBlueprint?['room_name'] ?? widget.kamar!['room_name']})",
                                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textSlatePrimary),
                                        ),
                                    ),
                                ],
                            ),
                          )
                        : Container(
                            margin: const EdgeInsets.only(bottom: 12.0),
                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12.0),
                                border: Border.all(color: _borderSlateLight, width: 1.2),
                            ),
                            child: DropdownButtonFormField<String>(
                                // ignore: deprecated_member_use
                                value: _selectedRoomDropdownKey,
                                hint: Text("Pilih unit aktif...", style: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 15)),
                                icon: Icon(Icons.keyboard_arrow_down_rounded, color: _textSlateMuted),
                                decoration: InputDecoration(
                                    prefixIcon: Icon(Icons.meeting_room_outlined, color: _textSlateMuted, size: 20),
                                    border: InputBorder.none,
                                ),
                                style: TextStyle(fontSize: 15, color: _textSlatePrimary, fontWeight: FontWeight.w400),
                                items: _allDinamisRoomsList.map((room) {
                                    return DropdownMenuItem<String>(
                                        value: room['room_id'],
                                        child: Text("${room['tenant_name']} (${room['room_name']})"),
                                    );
                                }).toList(),
                                onChanged: (val) {
                                    if (val != null) {
                                        final selectedRoom = _allDinamisRoomsList.firstWhere((r) => r['room_id'] == val);
                                        setState(() {
                                            _selectedRoomDropdownKey = val;
                                            _activeKamarBlueprint = selectedRoom;
                                            
                                            selected_room_id = selectedRoom['room_id']?.toString() ?? '';
                                            selected_tenant_id = selectedRoom['tenant_id']?.toString() ?? '';
                                            _hargaKamarAsli = selectedRoom['price'] ?? 0;

                                            _hitungNominalOtomatis();
                                            });
                                            _loadNextPeriodFromLastPayment(val);
                                            }
                                            },
                            ),
                          ),
                    
                    _buildFieldLabel("Periode Tagihan Buku"),
                    _buildDatePickerField(context),

                    _buildFieldLabel("Durasi Pembayaran (Bulan)"),
                    _buildBulanField(),
                    
                    _buildFieldLabel("Nominal Setoran Bayar (Format Rupiah Terbaca)"),
                    _buildNominalField(),
                    
                    _buildFieldLabel("Metode Transaksi"),
                    _buildDropdownField(
                        value: _selectedMetode,
                        hint: "Pilih metode transaksi...",
                        icon: Icons.account_balance_wallet_outlined,
                        items: _listMetode,
                        onChanged: (val) => setState(() => _selectedMetode = val),
                    ),

                    _buildFieldLabel("Unggah Lampiran Bukti Transfer (Opsional)"),
                    _buildBuktiUploadContent(),
                    const SizedBox(height: 24),
                    
                    SizedBox(
                        width: double.infinity,
                        child: Material(
                            color: _tealPrimary,
                            borderRadius: BorderRadius.circular(16.0),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                                onTap: _isLoading ? null : _handleSavePayment,
                                child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 18),
                                    alignment: Alignment.center,
                                    child: _isLoading
                                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                        : const Text(
                                                "Simpan Pembayaran Kas", 
                                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                                            ),
                                ),
                            ),
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _buildHistorySection() {
        final String currentTargetRoomId = selected_room_id.isNotEmpty ? selected_room_id : 'kosong';
        final DatabaseReference paymentsRef = FirebaseDatabase.instance.ref().child('users_data/$_currentUid/payments');

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Padding(
                    padding: const EdgeInsets.only(left: 4.0, bottom: 12.0),
                    child: Text(
                        "Riwayat Pembayaran Unit",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: _textSlatePrimary),
                    ),
                ),
                StreamBuilder<DatabaseEvent>(
                    stream: paymentsRef.onValue,
                    builder: (context, snapshot) {
                        List<Map<String, dynamic>> roomHistoryList = [];
                        
                        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                            final Map<dynamic, dynamic> fullPayments = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                            fullPayments.forEach((key, val) {
                                final item = val as Map<dynamic, dynamic>;
                                if (item['room_id']?.toString() == currentTargetRoomId) {
                                    final String cleanAmtStr = (item['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
                                    final int amt = int.tryParse(cleanAmtStr) ?? 0;
                                    roomHistoryList.add({
                                        'periode': item['payment_period']?.toString() ?? item['billing_period']?.toString() ?? '-',
                                        'nominal': _formatRupiah(amt),
                                        'tanggal': item['transaction_date']?.toString() ?? '-',
                                        'ts': int.tryParse(item['verified_at']?.toString() ?? item['created_at']?.toString() ?? item['timestamp']?.toString() ?? '0') ?? 0,
                                    });
                                }
                            });
                            roomHistoryList.sort((a, b) => (b['ts'] as int).compareTo(a['ts'] as int));
                        }

                        if (roomHistoryList.isEmpty) {
                            return _buildCardWrapper(
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                            Container(
                                                width: 56,
                                                height: 56,
                                                decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16.0)),
                                                alignment: Alignment.center,
                                                child: const Text("🧾", style: TextStyle(fontSize: 24)),
                                            ),
                                            const SizedBox(height: 16),
                                            Text("Belum Ada Rekam Setoran", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                                            const SizedBox(height: 4),
                                            Text("Pilih unit kamar untuk menarik riwayat transaksi kas masuk", style: TextStyle(fontSize: 13, color: _textSlateMuted), textAlign: TextAlign.center),
                                        ],
                                    ),
                                ),
                            );
                        }

                        return _buildCardWrapper(
                            child: ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: roomHistoryList.length,
                                separatorBuilder: (context, index) => const Divider(height: 24, color: Color(0xFFF1F5F9)),
                                itemBuilder: (context, index) {
                                    final tx = roomHistoryList[index];
                                    return Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                            Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Text("Periode ${tx['periode']}", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _textSlatePrimary)),
                                                    const SizedBox(height: 4),
                                                    Text("Dicatat tgl: ${tx['tanggal']}", style: TextStyle(fontSize: 13, color: _textSlateMuted)),
                                                ],
                                            ),
                                            Text(tx['nominal'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _tealPrimary)),
                                        ],
                                    );
                                },
                            ),
                        );
                    },
                ),
            ],
        );
    }

    Widget _buildFieldLabel(String label) {
        return Padding(
            padding: const EdgeInsets.only(left: 2.0, bottom: 8.0, top: 12.0),
            child: Text(label, style: TextStyle(fontSize: 14, color: _textSlateMuted, fontWeight: FontWeight.w400)),
        );
    }

    Widget _buildDropdownField({
        required String? value,
        required String hint,
        required IconData icon,
        required List<String> items,
        required ValueChanged<String?>? onChanged,
    }) {
        return Container(
            margin: const EdgeInsets.only(bottom: 12.0),
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: value,
                hint: Text(hint, style: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 15)),
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: _textSlateMuted),
                decoration: InputDecoration(
                    prefixIcon: Icon(icon, color: _textSlateMuted, size: 20),
                    border: InputBorder.none,
                ),
                style: TextStyle(fontSize: 15, color: _textSlatePrimary, fontWeight: FontWeight.w400),
                items: items.map((String val) {
                    return DropdownMenuItem<String>(value: val, child: Text(val));
                }).toList(),
                onChanged: onChanged,
            ),
        );
    }

    Widget _buildDatePickerField(BuildContext context) {
        return Container(
            margin: const EdgeInsets.only(bottom: 12.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: TextField(
                controller: _etPeriode,
                readOnly: true,
                onTap: () => _selectPeriodeDate(context),
                style: TextStyle(fontSize: 15, color: _textSlatePrimary, fontWeight: FontWeight.w400),
                decoration: InputDecoration(
                    hintText: "Pilih periode pembayaran",
                    hintStyle: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 15),
                    prefixIcon: Icon(Icons.calendar_month_outlined, color: _textSlateMuted, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                ),
            ),
        );
    }

    Widget _buildBulanField() {
        return Container(
            margin: const EdgeInsets.only(bottom: 12.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: TextField(
                controller: _etBulan,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _textSlatePrimary),
                onChanged: (val) {
                    _hitungNominalOtomatis();
                    if (_etPeriode.text.isNotEmpty) {
                        final int durasi = int.tryParse(val) ?? 1;
                        String basePeriode = _etPeriode.text.split(" (")[0];
                        setState(() {
                            _etPeriode.text = basePeriode + (durasi > 1 ? " ($durasi Bulan)" : "");
                        });
                    }
                },
                decoration: InputDecoration(
                    hintText: "Masukkan jumlah bulan sewa",
                    prefixIcon: Icon(Icons.timelapse_rounded, color: _textSlateMuted, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                ),
            ),
        );
    }

    Widget _buildNominalField() {
        return Container(
            margin: const EdgeInsets.only(bottom: 12.0),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC), 
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: TextField(
                controller: _etNominal,
                readOnly: true, 
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _tealPrimary),
                decoration: InputDecoration(
                    prefixIcon: Icon(Icons.payments_outlined, color: _tealPrimary, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                ),
            ),
        );
    }

    Widget _buildBuktiUploadContent() {
        return Container(
            width: double.infinity,
            decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderSlateLight),
            ),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: _showImageSourceBottomSheet,
                    borderRadius: BorderRadius.circular(14),
                    child: (_webImageBytes == null && _buktiFile == null)
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                            child: Column(
                                children: [
                                    Icon(Icons.cloud_upload_outlined, size: 30, color: _tealPrimary),
                                    const SizedBox(height: 8),
                                    Text('Belum ada lampiran struk', style: TextStyle(color: _textSlatePrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 2),
                                    const Text('Ketuk di sini untuk unggah berkas bukti pembayaran', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                                ],
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                                Container(
                                    height: 160,
                                    padding: const EdgeInsets.all(8),
                                    child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: kIsWeb && _webImageBytes != null
                                            ? Image.memory(_webImageBytes!, fit: BoxFit.cover)
                                            : Image.file(_buktiFile!, fit: BoxFit.cover),
                                    ),
                                ),
                                Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                                        border: Border(top: BorderSide(color: _borderSlateLight)),
                                    ),
                                    child: Text('Ganti Lampiran Bukti Transfer', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _tealPrimary)),
                                ),
                            ],
                          ),
                ),
            ),
        );
    }
}
