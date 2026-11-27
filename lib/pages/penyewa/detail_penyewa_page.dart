import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/cloudinary_service.dart';

class DetailPenyewaPage extends StatefulWidget {
    final bool isEditMode;
    final bool isReadOnly;
    final Map<String, dynamic>? penyewa;

    const DetailPenyewaPage({
        super.key,
        required this.isEditMode,
        required this.isReadOnly,
        this.penyewa,
    });

    @override
    State<DetailPenyewaPage> createState() => _DetailPenyewaPageState();
}

class _DetailPenyewaPageState extends State<DetailPenyewaPage> {
    final _formKey = GlobalKey<FormState>();
    late bool _isViewMode;
    bool _isSaving = false;

    final Color _teal = const Color(0xFF0F766E);
    final Color _tealDeep = const Color(0xFF115E59);
    final Color _textPrimary = const Color(0xFF111827);
    final Color _textBody = const Color(0xFF1F2937);
    final Color _textMuted = const Color(0xFF6B7280);
    final Color _border = const Color(0xFFE5E7EB);
    final Color _bg = const Color(0xFFECEFF1);
    final Color _error = const Color(0xFFDC2626);

    final TextEditingController _nama = TextEditingController();
    final TextEditingController _wa = TextEditingController();
    final TextEditingController _tanggalMasuk = TextEditingController();
    final TextEditingController _namaPj = TextEditingController();
    final TextEditingController _waPj = TextEditingController();
    final TextEditingController _alamat = TextEditingController();
    final TextEditingController _catatan = TextEditingController();
    final TextEditingController _deposit = TextEditingController();

    String? _selectedKamarId;
    String? _selectedKamarName;
    String? _selectedHubungan;
    String _ktpUrl = '';
    Uint8List? _pickedImageBytes;
    final ImagePicker _picker = ImagePicker();

    List<Map<String, dynamic>> _liveRooms = [];
    final List<String> _hubunganList = ['Orang Tua', 'Suami / Istri', 'Saudara Kandung', 'Kerabat', 'Teman', 'Lainnya'];
    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    @override
    void initState() {
        super.initState();
        _isViewMode = widget.isReadOnly;
        _populate();
    }

    void _populate() {
        final p = widget.penyewa;
        if (p == null) return;
        _nama.text = p['nama'] ?? '';
        _wa.text = p['whatsapp'] ?? '';
        _tanggalMasuk.text = p['tanggal_masuk'] ?? '';
        _namaPj.text = p['nama_pj'] ?? '';
        _waPj.text = p['whatsapp_pj'] ?? '';
        _alamat.text = p['alamat_asal'] ?? '';
        _catatan.text = p['catatan_internal'] ?? '';
        final dep = p['deposit_amount'];
        _deposit.text = dep == null ? '' : dep.toString();
        _selectedKamarId = p['room_id'];
        _selectedKamarName = p['kamar']?.toString().replaceAll('Kamar ', '');
        final h = p['hubungan_pj'];
        if (_hubunganList.contains(h)) _selectedHubungan = h;
        final url = p['foto_ktp_url'];
        if (url != null && url.startsWith('http')) _ktpUrl = url;
    }

    @override
    void dispose() {
        _nama.dispose();
        _wa.dispose();
        _tanggalMasuk.dispose();
        _namaPj.dispose();
        _waPj.dispose();
        _alamat.dispose();
        _catatan.dispose();
        _deposit.dispose();
        super.dispose();
    }

    Future<void> _pickTanggal() async {
        final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
            locale: const Locale('id', 'ID'),
        );
        if (picked == null) return;
        const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        setState(() => _tanggalMasuk.text = '${picked.day} ${bulan[picked.month - 1]} ${picked.year}');
    }

    Future<void> _pickImage(ImageSource source) async {
        try {
            final picked = await _picker.pickImage(
                source: source,
                imageQuality: 70,
                maxWidth: 1600,
                maxHeight: 1600,
            );
            if (picked == null) return;
            final bytes = await picked.readAsBytes();
            if (!mounted) return;
            setState(() => _pickedImageBytes = bytes);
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
                            leading: Icon(Icons.camera_alt_outlined, color: _teal),
                            title: const Text('Ambil dari Kamera'),
                            onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
                        ),
                        ListTile(
                            leading: Icon(Icons.photo_library_outlined, color: _teal),
                            title: const Text('Pilih dari Galeri'),
                            onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
                        ),
                    ],
                ),
            ),
        );
    }

    void _showKtpFullscreen() {
        final hasLocal = _pickedImageBytes != null;
        final hasRemote = _ktpUrl.isNotEmpty;
        if (!hasLocal && !hasRemote) return;
        showDialog(
            context: context,
            builder: (_) => Dialog(
                backgroundColor: Colors.black,
                insetPadding: const EdgeInsets.all(8),
                child: Stack(
                    children: [
                        InteractiveViewer(
                            minScale: 1, maxScale: 5,
                            child: Center(
                                child: hasLocal
                                    ? Image.memory(_pickedImageBytes!, fit: BoxFit.contain)
                                    : Image.network(_ktpUrl, fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Text('Gagal memuat', style: TextStyle(color: Colors.white))),
                            ),
                        ),
                        Positioned(
                            top: 8, right: 8,
                            child: IconButton(
                                icon: const Icon(Icons.close, color: Colors.white),
                                onPressed: () => Navigator.pop(context),
                            ),
                        ),
                    ],
                ),
            ),
        );
    }

    void _enterEditMode() {
        setState(() => _isViewMode = false);
    }

    Future<void> _handleSave() async {
        if (!_formKey.currentState!.validate() || _selectedKamarId == null) {
            _snack('Lengkapi seluruh kolom wajib', _error);
            return;
        }

        setState(() => _isSaving = true);

        try {
            String finalKtpUrl = _ktpUrl;
            if (_pickedImageBytes != null) {
                final url = await CloudinaryService.uploadImage(
                    _pickedImageBytes!,
                    folder: 'griya/tenant_identities/$_uid',
                    publicId: 'KTP_${DateTime.now().millisecondsSinceEpoch}',
                );
                if (url == null) {
                    if (!mounted) return;
                    setState(() => _isSaving = false);
                    _snack('Gagal upload foto KTP. Coba lagi.', _error);
                    return;
                }
                finalKtpUrl = url;
            }

            final dbRef = FirebaseDatabase.instance.ref();
            String? tenantId = widget.penyewa?['tenant_id'];
            if (tenantId == null || tenantId.isEmpty) {
                tenantId = dbRef.child('users_data/$_uid/tenants').push().key;
            }
            if (tenantId == null) {
                if (!mounted) return;
                setState(() => _isSaving = false);
                return;
            }

            final payload = <String, dynamic>{
                'users_data/$_uid/tenants/$tenantId': {
                    'tenant_id': tenantId,
                    'tenant_name': _nama.text.trim(),
                    'tenant_phone': _wa.text.trim(),
                    'emergency_contact_name': _namaPj.text.trim(),
                    'emergency_contact_phone': _waPj.text.trim(),
                    'room_id': _selectedKamarId,
                    'room_name': _selectedKamarName,
                    'join_date': _tanggalMasuk.text.trim(),
                    'tenant_address': _alamat.text.trim().isEmpty ? '-' : _alamat.text.trim(),
                    'notes': _catatan.text.trim(),
                    'deposit_amount': int.tryParse(_deposit.text.trim()) ?? 0,
                    'hubungan_pj': _selectedHubungan,
                    'foto_ktp_url': finalKtpUrl,
                },
                'users_data/$_uid/rooms/$_selectedKamarId/availability_status': 'occupied',
                'users_data/$_uid/rooms/$_selectedKamarId/active_tenant_id': tenantId,
                'users_data/$_uid/rooms/$_selectedKamarId/tenant_name': _nama.text.trim(),
                'users_data/$_uid/rooms/$_selectedKamarId/tenant_phone': _wa.text.trim(),
                'users_data/$_uid/rooms/$_selectedKamarId/tenant_address': _alamat.text.trim().isEmpty ? '-' : _alamat.text.trim(),
                'users_data/$_uid/rooms/$_selectedKamarId/start_date': _tanggalMasuk.text.trim(),
                'users_data/$_uid/rooms/$_selectedKamarId/notes': _catatan.text.trim(),
                'users_data/$_uid/rooms/$_selectedKamarId/foto_ktp_url': finalKtpUrl,
            };

            await dbRef.update(payload);
            if (!mounted) return;
            _snack('Data penyewa berhasil disimpan', _teal);
            Navigator.pop(context);
        } catch (_) {
            if (!mounted) return;
            _snack('Gagal menyimpan data', _error);
        } finally {
            if (mounted) setState(() => _isSaving = false);
        }
    }

    void _snack(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color),
        );
    }

    String _title() {
        if (widget.penyewa == null) return 'Tambah Penyewa';
        if (_isViewMode) return 'Detail Penyewa';
        return 'Edit Penyewa';
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textPrimary, size: 18),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Text(_title(), style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w600)),
                centerTitle: true,
            ),
            body: SafeArea(
                child: _isViewMode ? _buildViewMode() : _buildEditMode(),
            ),
        );
    }

    // ============================================================
    // VIEW MODE
    // ============================================================
    Widget _buildViewMode() {
        final nama = _nama.text.trim();
        final wa = _wa.text.trim();
        final kamar = _selectedKamarName ?? '-';
        final hasKontak = _namaPj.text.trim().isNotEmpty ||
            _waPj.text.trim().isNotEmpty ||
            _selectedHubungan != null;

        return Column(
            children: [
                Expanded(
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        physics: const BouncingScrollPhysics(),
                        children: [
                            _profileHeader(nama, kamar),
                            const SizedBox(height: 14),
                            _accordion(
                                title: 'Data Pribadi',
                                initiallyExpanded: true,
                                children: [
                                    _infoRow('Nama lengkap', nama.isEmpty ? '-' : nama),
                                    _infoRow('WhatsApp', wa.isEmpty ? '-' : wa),
                                    _infoRow('Alamat asal', _alamat.text.trim().isEmpty ? '-' : _alamat.text.trim()),
                                ],
                            ),
                            const SizedBox(height: 10),
                            _accordion(
                                title: 'Hunian',
                                initiallyExpanded: true,
                                children: [
                                    _infoRow('Kamar', 'Kamar $kamar'),
                                    _infoRow('Tanggal masuk', _tanggalMasuk.text.trim().isEmpty ? '-' : _tanggalMasuk.text.trim()),
                                    if (_deposit.text.trim().isNotEmpty)
                                        _infoRow('Deposit', 'Rp ${_deposit.text.trim()}'),
                                    if (_catatan.text.trim().isNotEmpty)
                                        _infoRow('Catatan', _catatan.text.trim()),
                                ],
                            ),
                            if (hasKontak) ...[
                                const SizedBox(height: 10),
                                _accordion(
                                    title: 'Kontak Darurat',
                                    initiallyExpanded: false,
                                    children: [
                                        _infoRow('Nama wali', _namaPj.text.trim().isEmpty ? '-' : _namaPj.text.trim()),
                                        if (_selectedHubungan != null) _infoRow('Hubungan', _selectedHubungan!),
                                        _infoRow('WhatsApp wali', _waPj.text.trim().isEmpty ? '-' : _waPj.text.trim()),
                                    ],
                                ),
                            ],
                            const SizedBox(height: 10),
                            _ktpAccordion(),
                            const SizedBox(height: 16),
                        ],
                    ),
                ),
                _buildViewFooter(),
            ],
        );
    }

    Widget _profileHeader(String nama, String kamar) {
        final initial = nama.isEmpty ? '?' : nama.trim().substring(0, 1).toUpperCase();
        return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [_teal, _tealDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
                children: [
                    Container(
                        width: 56, height: 56,
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(initial, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Text(
                                    nama.isEmpty ? 'Tanpa Nama' : nama,
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: -0.2),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                    'Kamar $kamar',
                                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                ),
                            ],
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _accordion({required String title, required List<Widget> children, bool initiallyExpanded = false}) {
        return Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                    initiallyExpanded: initiallyExpanded,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                    childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    iconColor: _teal,
                    collapsedIconColor: _textMuted,
                    title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary)),
                    children: [
                        Divider(height: 1, color: _border),
                        const SizedBox(height: 14),
                        ...children,
                    ],
                ),
            ),
        );
    }

    Widget _infoRow(String label, String value) {
        return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    SizedBox(
                        width: 110,
                        child: Text(label, style: TextStyle(fontSize: 13, color: _textMuted)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _textBody)),
                    ),
                ],
            ),
        );
    }

    Widget _ktpAccordion() {
        final hasImage = _ktpUrl.isNotEmpty;
        return Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                    initiallyExpanded: false,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                    childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    iconColor: _teal,
                    collapsedIconColor: _textMuted,
                    title: Text('Foto KTP', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary)),
                    subtitle: Text(
                        hasImage ? 'Terlampir' : 'Belum ada',
                        style: TextStyle(fontSize: 12, color: _textMuted),
                    ),
                    children: [
                        Divider(height: 1, color: _border),
                        const SizedBox(height: 14),
                        if (hasImage)
                            GestureDetector(
                                onTap: _showKtpFullscreen,
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: AspectRatio(
                                        aspectRatio: 3 / 2,
                                        child: Image.network(
                                            _ktpUrl,
                                            fit: BoxFit.cover,
                                            loadingBuilder: (_, c, p) => p == null ? c : const Center(child: CircularProgressIndicator()),
                                            errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 32, color: Color(0xFF94A3B8))),
                                        ),
                                    ),
                                ),
                            )
                        else
                            Container(
                                width: double.infinity,
                                height: 100,
                                decoration: BoxDecoration(
                                    color: const Color(0xFFF9FAFB),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: _border),
                                ),
                                alignment: Alignment.center,
                                child: Text('Belum ada foto KTP', style: TextStyle(fontSize: 13, color: _textMuted)),
                            ),
                    ],
                ),
            ),
        );
    }

    Future<void> _handleCheckout() async {
        final tenantId = widget.penyewa?['tenant_id'];
        final roomId = widget.penyewa?['room_id'];
        if (tenantId == null || tenantId.toString().isEmpty) {
            _snack('Data penyewa tidak valid', _error);
            return;
        }
        final depCtrl = TextEditingController(text: _deposit.text.trim());
        final potCtrl = TextEditingController(text: '0');
        final noteCtrl = TextEditingController();
        String fmt(int v) {
            final s = v.toString();
            final buf = StringBuffer();
            for (int i = 0; i < s.length; i++) {
                if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
                buf.write(s[i]);
            }
            return buf.toString();
        }
        int sisa = (int.tryParse(depCtrl.text.trim()) ?? 0) - (int.tryParse(potCtrl.text.trim()) ?? 0);
        final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => StatefulBuilder(
                builder: (ctx, setSt) {
                    void recalc() {
                        final d = int.tryParse(depCtrl.text.trim()) ?? 0;
                        final p = int.tryParse(potCtrl.text.trim()) ?? 0;
                        setSt(() => sisa = d - p);
                    }
                    return AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: const Text('Check-out Penyewa'),
                        content: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Text('Penyewa akan dikeluarkan dan kamar menjadi kosong.', style: TextStyle(fontSize: 13, color: _textMuted)),
                                    const SizedBox(height: 14),
                                    TextField(
                                        controller: depCtrl,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                        decoration: const InputDecoration(labelText: 'Deposit diterima (Rp)', border: OutlineInputBorder()),
                                        onChanged: (_) => recalc(),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                        controller: potCtrl,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                        decoration: const InputDecoration(labelText: 'Potongan (Rp)', border: OutlineInputBorder()),
                                        onChanged: (_) => recalc(),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                        controller: noteCtrl,
                                        decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
                                    ),
                                    const SizedBox(height: 14),
                                    Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF0FDFA),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: _teal.withValues(alpha: 0.3)),
                                        ),
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                Text('Deposit dikembalikan', style: TextStyle(fontSize: 12, color: _textMuted)),
                                                const SizedBox(height: 4),
                                                Text('Rp ${fmt(sisa < 0 ? 0 : sisa)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _tealDeep)),
                                            ],
                                        ),
                                    ),
                                ],
                            ),
                        ),
                        actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                            ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(backgroundColor: _error, foregroundColor: Colors.white),
                                child: const Text('Check-out'),
                            ),
                        ],
                    );
                },
            ),
        );
        final deposit = int.tryParse(depCtrl.text.trim()) ?? 0;
        final potongan = int.tryParse(potCtrl.text.trim()) ?? 0;
        final catatan = noteCtrl.text.trim();
        depCtrl.dispose();
        potCtrl.dispose();
        noteCtrl.dispose();
        if (ok != true) return;
        if (!mounted) return;
        setState(() => _isSaving = true);
        try {
            final dbRef = FirebaseDatabase.instance.ref();
            final updates = <String, dynamic>{
                'users_data/$_uid/tenants/$tenantId/is_archived': true,
                'users_data/$_uid/tenants/$tenantId/archived_at': ServerValue.timestamp,
                'users_data/$_uid/tenants/$tenantId/checkout_date': DateTime.now().toIso8601String(),
                'users_data/$_uid/tenants/$tenantId/deposit_amount': deposit,
                'users_data/$_uid/tenants/$tenantId/deposit_deduction': potongan,
                'users_data/$_uid/tenants/$tenantId/deposit_returned': deposit - potongan,
                'users_data/$_uid/tenants/$tenantId/checkout_notes': catatan,
            };
            if (roomId != null && roomId.toString().isNotEmpty) {
                updates['users_data/$_uid/rooms/$roomId/availability_status'] = 'empty';
                updates['users_data/$_uid/rooms/$roomId/active_tenant_id'] = null;
                updates['users_data/$_uid/rooms/$roomId/tenant_name'] = null;
                updates['users_data/$_uid/rooms/$roomId/tenant_phone'] = null;
                updates['users_data/$_uid/rooms/$roomId/tenant_address'] = null;
                updates['users_data/$_uid/rooms/$roomId/start_date'] = null;
                updates['users_data/$_uid/rooms/$roomId/notes'] = null;
                updates['users_data/$_uid/rooms/$roomId/foto_ktp_url'] = null;
            }
            await dbRef.update(updates);
            if (!mounted) return;
            _snack('Penyewa berhasil check-out', _teal);
            Navigator.pop(context);
        } catch (_) {
            if (!mounted) return;
            _snack('Gagal check-out', _error);
        } finally {
            if (mounted) setState(() => _isSaving = false);
        }
    }

    Widget _buildViewFooter() {
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
            ),
            child: Row(
                children: [
                    Expanded(
                        child: OutlinedButton(
                            onPressed: _isSaving ? null : _enterEditMode,
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                foregroundColor: _teal,
                                side: BorderSide(color: _teal),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Edit Data', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                        child: ElevatedButton(
                            onPressed: _isSaving ? null : _handleCheckout,
                            style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                backgroundColor: _error,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Check-out', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                    ),
                ],
            ),
        );
    }
    // ============================================================
    // EDIT MODE
    // ============================================================
    Widget _buildEditMode() {
        final roomsQuery = FirebaseDatabase.instance.ref().child('users_data/$_uid/rooms');
        return StreamBuilder<DatabaseEvent>(
            stream: roomsQuery.onValue,
            builder: (context, snap) {
                _rebuildRoomList(snap);
                return Column(
                    children: [
                        Expanded(
                            child: Form(
                                key: _formKey,
                                child: ListView(
                                    padding: const EdgeInsets.all(16),
                                    physics: const BouncingScrollPhysics(),
                                    children: [
                                        _card(title: 'Data Penyewa', children: [
                                            _field(_nama, 'Nama lengkap', 'Sesuai KTP', required: true,
                                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null),
                                            _gap(),
                                            _field(_wa, 'Nomor WhatsApp', '08xxxxxxxxxx', required: true,
                                                keyboard: TextInputType.phone,
                                                formatters: [FilteringTextInputFormatter.digitsOnly],
                                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null),
                                            _gap(),
                                            _field(_alamat, 'Alamat asal (KTP)', 'Alamat lengkap'),
                                        ]),
                                        _gap(),
                                        _card(title: 'Hunian', children: [
                                            _dropdownRoom(),
                                            _gap(),
                                            _fieldTanggal(),
                                            _gap(),
                                            _field(_catatan, 'Catatan internal', 'Opsional'),
                                            _gap(),
                                            _field(_deposit, 'Deposit / jaminan', 'Contoh: 500000',
                                                keyboard: TextInputType.number,
                                                formatters: [FilteringTextInputFormatter.digitsOnly]),
                                        ]),
                                        _gap(),
                                        _card(title: 'Kontak Darurat', subtitle: 'Opsional', children: [
                                            _field(_namaPj, 'Nama wali', 'Nama lengkap'),
                                            _gap(),
                                            _dropdownHubungan(),
                                            _gap(),
                                            _field(_waPj, 'WhatsApp wali', '08xxxxxxxxxx',
                                                keyboard: TextInputType.phone,
                                                formatters: [FilteringTextInputFormatter.digitsOnly]),
                                        ]),
                                        _gap(),
                                        _card(title: 'Foto KTP', subtitle: 'Opsional', children: [_ktpArea()]),
                                    ],
                                ),
                            ),
                        ),
                        _buildEditFooter(),
                    ],
                );
            },
        );
    }

    Widget _buildEditFooter() {
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
            ),
            child: Row(
                children: [
                    Expanded(
                        child: OutlinedButton(
                            onPressed: _isSaving ? null : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                foregroundColor: _textBody,
                                side: BorderSide(color: _border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Batal', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                        flex: 2,
                        child: ElevatedButton(
                            onPressed: _isSaving ? null : _handleSave,
                            style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                backgroundColor: _teal,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: _isSaving
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Simpan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                    ),
                ],
            ),
        );
    }

    void _rebuildRoomList(AsyncSnapshot<DatabaseEvent> snap) {
        final list = <Map<String, dynamic>>[];
        if (snap.hasData && snap.data!.snapshot.value != null) {
            final dynamic rawVal = snap.data!.snapshot.value;
            if (rawVal is! Map) return;
            final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(rawVal);
            raw.forEach((key, val) {
                if (val is! Map) return;
                if (val['availability_status'] == 'empty') {
                    list.add({
                        'room_id': val['room_id']?.toString() ?? key.toString(),
                        'room_name': val['room_name']?.toString() ?? '-',
                    });
                }
            });
            list.sort((a, b) => (a['room_name'] as String).compareTo(b['room_name'] as String));
        }
        if (_selectedKamarId != null && _selectedKamarName != null) {
            if (!list.any((r) => r['room_id'] == _selectedKamarId)) {
                list.insert(0, {'room_id': _selectedKamarId!, 'room_name': _selectedKamarName!});
            }
        }
        _liveRooms = list;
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
                            Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary)),
                            if (subtitle != null) ...[
                                const SizedBox(width: 6),
                                Text(subtitle, style: TextStyle(fontSize: 12, color: _textMuted)),
                            ],
                        ],
                    ),
                    const SizedBox(height: 14),
                    ...children,
                ],
            ),
        );
    }

    Widget _gap() => const SizedBox(height: 12);

    Widget _field(TextEditingController c, String label, String hint, {bool required = false, TextInputType? keyboard, List<TextInputFormatter>? formatters, String? Function(String?)? validator}) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _label(label, required: required),
                const SizedBox(height: 6),
                TextFormField(
                    controller: c,
                    keyboardType: keyboard,
                    inputFormatters: formatters,
                    validator: validator,
                    style: TextStyle(fontSize: 14, color: _textBody),
                    decoration: _inputDeco(hint),
                ),
            ],
        );
    }

    Widget _label(String text, {bool required = false}) {
        return Row(
            children: [
                Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted)),
                if (required) Text(' *', style: TextStyle(fontSize: 13, color: _error, fontWeight: FontWeight.w600)),
            ],
        );
    }

    InputDecoration _inputDeco(String hint) {
        return InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 14, color: _textMuted),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: _border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: _teal, width: 1.5)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: _error)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: _error, width: 1.5)),
        );
    }

    Widget _fieldTanggal() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _label('Tanggal masuk', required: true),
                const SizedBox(height: 6),
                TextFormField(
                    controller: _tanggalMasuk,
                    readOnly: true,
                    onTap: _pickTanggal,
                    validator: (v) => (v == null || v.isEmpty) ? 'Wajib diisi' : null,
                    style: TextStyle(fontSize: 14, color: _textBody),
                    decoration: _inputDeco('Pilih tanggal').copyWith(
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 16, color: _textMuted),
                    ),
                ),
            ],
        );
    }

    Widget _dropdownRoom() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _label('Kamar', required: true),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedKamarId,
                    isExpanded: true,
                    items: _liveRooms.map((r) => DropdownMenuItem<String>(
                        value: r['room_id'].toString(),
                        child: Text('Kamar ${r['room_name']}', style: TextStyle(fontSize: 14, color: _textBody), overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                            _selectedKamarId = v;
                            _selectedKamarName = _liveRooms.firstWhere((r) => r['room_id'] == v)['room_name'];
                        });
                    },
                    validator: (v) => v == null ? 'Pilih kamar' : null,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: _textMuted, size: 20),
                    decoration: _inputDeco('Pilih kamar'),
                ),
            ],
        );
    }

    Widget _dropdownHubungan() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _label('Hubungan'),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedHubungan,
                    isExpanded: true,
                    items: _hubunganList.map((h) => DropdownMenuItem<String>(
                        value: h,
                        child: Text(h, style: TextStyle(fontSize: 14, color: _textBody)),
                    )).toList(),
                    onChanged: (v) => setState(() => _selectedHubungan = v),
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: _textMuted, size: 20),
                    decoration: _inputDeco('Pilih hubungan'),
                ),
            ],
        );
    }

    Widget _ktpArea() {
        final hasImage = _pickedImageBytes != null || _ktpUrl.isNotEmpty;
        if (!hasImage) {
            return GestureDetector(
                onTap: _showImageSource,
                child: Container(
                    width: double.infinity,
                    height: 140,
                    decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border),
                    ),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            Icon(Icons.add_photo_alternate_outlined, size: 32, color: _textMuted),
                            const SizedBox(height: 8),
                            Text('Ketuk untuk tambah foto KTP', style: TextStyle(fontSize: 13, color: _textMuted)),
                        ],
                    ),
                ),
            );
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                GestureDetector(
                    onTap: _showKtpFullscreen,
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AspectRatio(
                            aspectRatio: 3 / 2,
                            child: _pickedImageBytes != null
                                ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                                : Image.network(
                                    _ktpUrl,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (_, c, p) => p == null ? c : const Center(child: CircularProgressIndicator()),
                                    errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 32, color: Color(0xFF94A3B8))),
                                ),
                        ),
                    ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                    onPressed: _showImageSource,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Ganti foto', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: _textBody,
                        side: BorderSide(color: _border),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                ),
            ],
        );
    }
}
