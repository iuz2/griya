import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/cloudinary_service.dart';

enum PengeluaranMode { add, view, edit }

class DetailPengeluaranPage extends StatefulWidget {
    final PengeluaranMode mode;
    final Map<String, dynamic>? pengeluaran;
    const DetailPengeluaranPage({super.key, required this.mode, this.pengeluaran});

    @override
    State<DetailPengeluaranPage> createState() => _DetailPengeluaranPageState();
}

class _DetailPengeluaranPageState extends State<DetailPengeluaranPage> {
    final _formKey = GlobalKey<FormState>();
    late PengeluaranMode _currentMode;
    bool _isSaving = false;

    static const Color _teal = Color(0xFF0F766E);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _error = Color(0xFFDC2626);

    final _namaController = TextEditingController();
    final _nominalController = TextEditingController();
    final _tanggalController = TextEditingController();
    final _tokoController = TextEditingController();
    final _notaController = TextEditingController();
    final _catatanController = TextEditingController();
    final _kategoriBaruController = TextEditingController();

    String? _selectedKategori;
    bool _isKategoriLainnyaSelected = false;
    bool _isRoutine = false;
    String? _selectedRoomId;
    String? _selectedRoomName;

    Uint8List? _pickedBytes;
    String _notaUrl = '';
    final _picker = ImagePicker();

    final _kategoriList = ['Perawatan Bangunan', 'Utilitas', 'Operasional', 'Perlengkapan', 'Lainnya'];
    final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    List<Map<String, dynamic>> _rooms = [];

    @override
    void initState() {
        super.initState();
        _currentMode = widget.mode;
        _populate();
        _loadRooms();
    }

    bool get _isReadOnly => _currentMode == PengeluaranMode.view;

    void _populate() {
        final p = widget.pengeluaran;
        if (p == null) return;
        _namaController.text = (p['title'] ?? p['keperluan'] ?? '').toString();
        final rawNominal = p['amount'] ?? p['nominal'] ?? 0;
        final nominal = rawNominal is int ? rawNominal : (int.tryParse(rawNominal.toString().replaceAll(RegExp(r'[^\d]'), '')) ?? 0);
        _nominalController.text = _formatThousands(nominal);
        _tanggalController.text = (p['date'] ?? p['tanggal'] ?? '').toString();
        _tokoController.text = (p['toko'] ?? '').toString();
        _notaController.text = (p['nomor_nota'] ?? '').toString();
        _catatanController.text = (p['catatan'] ?? '').toString();
        _isRoutine = p['is_routine'] == true;
        _selectedRoomId = (p['room_id'] ?? '').toString().isEmpty ? null : p['room_id'].toString();
        _selectedRoomName = (p['room_name'] ?? '').toString().isEmpty ? null : p['room_name'].toString();
        final notaUrl = (p['nota_url'] ?? '').toString();
        if (notaUrl.startsWith('http')) _notaUrl = notaUrl;

        final kat = (p['category'] ?? p['kategori'] ?? '').toString();
        if (_kategoriList.contains(kat)) {
            _selectedKategori = kat;
            if (kat == 'Lainnya') {
                _isKategoriLainnyaSelected = true;
                _kategoriBaruController.text = (p['kategori_kustom'] ?? '').toString();
            }
        } else if (kat.isNotEmpty) {
            _selectedKategori = 'Lainnya';
            _isKategoriLainnyaSelected = true;
            _kategoriBaruController.text = kat;
        }
    }

    Future<void> _loadRooms() async {
        try {
            final snap = await FirebaseDatabase.instance.ref('users_data/$_uid/rooms').get();
            final list = <Map<String, dynamic>>[];
            if (snap.exists && snap.value is Map) {
                (snap.value as Map<dynamic, dynamic>).forEach((key, val) {
                    if (val is Map) {
                        list.add({
                            'room_id': key.toString(),
                            'room_name': (val['room_name'] ?? '-').toString(),
                        });
                    }
                });
                list.sort((a, b) => (a['room_name'] as String).compareTo(b['room_name'] as String));
            }
            if (mounted) setState(() => _rooms = list);
            } catch (e) {
            debugPrint('[detail_pengeluaran] ambil daftar kamar gagal: $e');
            }
            }

    String _formatThousands(int v) {
        return v.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    }

    @override
    void dispose() {
        _namaController.dispose();
        _nominalController.dispose();
        _tanggalController.dispose();
        _tokoController.dispose();
        _notaController.dispose();
        _catatanController.dispose();
        _kategoriBaruController.dispose();
        super.dispose();
    }

    Future<void> _selectTanggal() async {
        if (_isReadOnly) return;
        final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2030),
            locale: const Locale('id', 'ID'),
        );
        if (picked == null) return;
        const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        setState(() => _tanggalController.text = '${picked.day} ${bulan[picked.month - 1]} ${picked.year}');
    }

    Future<void> _pickImage(ImageSource source) async {
        try {
            final picked = await _picker.pickImage(source: source, imageQuality: 70, maxWidth: 1600, maxHeight: 1600);
            if (picked == null) return;
            final bytes = await picked.readAsBytes();
            if (!mounted) return;
            setState(() => _pickedBytes = bytes);
        } catch (_) {
            _snack('Gagal memproses foto', _error);
        }
    }

    void _showImageSource() {
        if (_isReadOnly) return;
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

    Future<void> _handlePrimaryButtonAction() async {
        if (_isSaving) return;
        if (_isReadOnly) {
            setState(() => _currentMode = PengeluaranMode.edit);
            return;
        }

        if (!_formKey.currentState!.validate()) return;
        final nominalRaw = int.tryParse(_nominalController.text.replaceAll('.', '')) ?? 0;
        if (nominalRaw <= 0) {
            _snack('Nominal tidak valid', _error);
            return;
        }

        setState(() => _isSaving = true);
        try {
            String finalNotaUrl = _notaUrl;
            if (_pickedBytes != null) {
                final url = await CloudinaryService.uploadImage(
                    _pickedBytes!,
                    folder: 'griya/expense_receipts/$_uid',
                    publicId: 'NOTA_${DateTime.now().millisecondsSinceEpoch}',
                );
                if (url == null) {
                    if (!mounted) return;
                    setState(() => _isSaving = false);
                    _snack('Gagal upload foto nota', _error);
                    return;
                }
                finalNotaUrl = url;
            }

            final dbRef = FirebaseDatabase.instance.ref();
            final payload = <String, dynamic>{
                'title': _namaController.text.trim(),
                'amount': nominalRaw,
                'date': _tanggalController.text.trim(),
                'category': _selectedKategori,
                'kategori_kustom': _isKategoriLainnyaSelected ? _kategoriBaruController.text.trim() : '',
                'toko': _tokoController.text.trim(),
                'nomor_nota': _notaController.text.trim(),
                'catatan': _catatanController.text.trim(),
                'has_nota': finalNotaUrl.isNotEmpty,
                'nota_url': finalNotaUrl,
                'is_routine': _isRoutine,
                'room_id': _selectedRoomId ?? '',
                'room_name': _selectedRoomName ?? '',
                'updated_at': ServerValue.timestamp,
            };

            if (_currentMode == PengeluaranMode.add) {
                final newKey = dbRef.child('users_data/$_uid/expenses').push().key;
                if (newKey == null) {
                    if (!mounted) return;
                    setState(() => _isSaving = false);
                    return;
                }
                payload['timestamp'] = ServerValue.timestamp;
                payload['is_hidden'] = false;
                await dbRef.child('users_data/$_uid/expenses/$newKey').set(payload);
            } else {
                final id = widget.pengeluaran?['id'];
                if (id != null) {
                    await dbRef.child('users_data/$_uid/expenses/$id').update(payload);
                }
            }

            if (!mounted) return;
            _snack(_currentMode == PengeluaranMode.add ? 'Pengeluaran ditambahkan' : 'Perubahan disimpan', _teal);
            Navigator.pop(context);
        } catch (e) {
            debugPrint('Save expense error: $e');
            if (!mounted) return;
            setState(() => _isSaving = false);
            _snack('Gagal menyimpan. Coba lagi.', _error);
        }
    }

    void _snack(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
    }

    @override
    Widget build(BuildContext context) {
        String title = 'Tambah Pengeluaran';
        if (_currentMode == PengeluaranMode.view) title = 'Detail Pengeluaran';
        if (_currentMode == PengeluaranMode.edit) title = 'Edit Pengeluaran';

        return Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _text, size: 18),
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
                                        _card(title: 'Informasi Utama', children: [
                                            _field(_namaController, 'Nama pengeluaran', 'Contoh: Perbaikan atap', required: true,
                                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null),
                                            const SizedBox(height: 14),
                                            _field(_nominalController, 'Nominal (Rp)', '0', required: true,
                                                keyboard: TextInputType.number,
                                                formatters: [_ThousandsFormatter()],
                                                validator: (v) {
                                                    final clean = (v ?? '').replaceAll('.', '');
                                                    if ((int.tryParse(clean) ?? 0) <= 0) return 'Nominal wajib diisi';
                                                    return null;
                                                }),
                                            const SizedBox(height: 14),
                                            _fieldTanggal(),
                                            const SizedBox(height: 14),
                                            _dropdownKategori(),
                                        ]),
                                        const SizedBox(height: 14),
                                        _card(title: 'Klasifikasi', children: [
                                            SwitchListTile.adaptive(
                                                contentPadding: EdgeInsets.zero,
                                                title: const Text('Pengeluaran Rutin', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                                subtitle: const Text('Biaya bulanan (listrik, air, internet, dll)', style: TextStyle(fontSize: 12, color: _textMuted)),
                                                value: _isRoutine,
                                                activeThumbColor: _teal,
                                                onChanged: _isReadOnly ? null : (v) => setState(() => _isRoutine = v),
                                            ),
                                            const Divider(height: 20),
                                            _dropdownRoom(),
                                        ]),
                                        const SizedBox(height: 14),
                                        _card(title: 'Detail Tambahan', children: [
                                            _field(_tokoController, 'Toko / Vendor', 'Contoh: TB Sinar Maju'),
                                            const SizedBox(height: 14),
                                            _field(_notaController, 'Nomor nota', 'Contoh: INV-98742'),
                                            const SizedBox(height: 14),
                                            _field(_catatanController, 'Catatan', 'Keterangan tambahan...', maxLines: 3),
                                        ]),
                                        const SizedBox(height: 14),
                                        _card(title: 'Bukti Pembelian', subtitle: 'Opsional', children: [
                                            _buktiContent(),
                                        ]),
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

    Widget _field(TextEditingController c, String label, String hint, {bool required = false, TextInputType? keyboard, List<TextInputFormatter>? formatters, String? Function(String?)? validator, int maxLines = 1}) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Row(
                    children: [
                        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted)),
                        if (required) const Text(' *', style: TextStyle(fontSize: 13, color: _error, fontWeight: FontWeight.w600)),
                    ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                    controller: c,
                    keyboardType: keyboard,
                    inputFormatters: formatters,
                    validator: validator,
                    maxLines: maxLines,
                    style: const TextStyle(fontSize: 14, color: _textBody),
                    decoration: _inputDeco(hint),
                ),
            ],
        );
    }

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

    Widget _fieldTanggal() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Row(
                    children: [
                        Text('Tanggal', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted)),
                        Text(' *', style: TextStyle(fontSize: 13, color: _error, fontWeight: FontWeight.w600)),
                    ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                    controller: _tanggalController,
                    readOnly: true,
                    onTap: _selectTanggal,
                    validator: (v) => (v == null || v.isEmpty) ? 'Wajib diisi' : null,
                    style: const TextStyle(fontSize: 14, color: _textBody),
                    decoration: _inputDeco('Pilih tanggal').copyWith(
                        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 16, color: _textMuted),
                    ),
                ),
            ],
        );
    }

    Widget _dropdownKategori() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Row(
                    children: [
                        Text('Kategori', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted)),
                        Text(' *', style: TextStyle(fontSize: 13, color: _error, fontWeight: FontWeight.w600)),
                    ],
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedKategori,
                    isExpanded: true,
                    hint: const Text('Pilih kategori', style: TextStyle(fontSize: 14, color: _textMuted)),
                    items: _kategoriList.map((k) => DropdownMenuItem<String>(
                        value: k,
                        child: Text(k, style: const TextStyle(fontSize: 14, color: _textBody)),
                    )).toList(),
                    onChanged: _isReadOnly ? null : (v) {
                        setState(() {
                            _selectedKategori = v;
                            _isKategoriLainnyaSelected = v == 'Lainnya';
                        });
                    },
                    validator: (v) => v == null ? 'Wajib dipilih' : null,
                    decoration: _inputDeco('Pilih kategori'),
                ),
                if (_isKategoriLainnyaSelected) ...[
                    const SizedBox(height: 14),
                    _field(_kategoriBaruController, 'Nama kategori baru', 'Contoh: Pajak', required: true,
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null),
                ],
            ],
        );
    }

    Widget _dropdownRoom() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const Text('Kaitkan ke kamar (opsional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textMuted)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedRoomId,
                    isExpanded: true,
                    hint: const Text('Tanpa kamar', style: TextStyle(fontSize: 14, color: _textMuted)),
                    items: [
                        const DropdownMenuItem<String>(value: null, child: Text('Tanpa kamar', style: TextStyle(fontSize: 14, color: _textMuted))),
                        ..._rooms.map((r) => DropdownMenuItem<String>(
                            value: r['room_id'].toString(),
                            child: Text('Kamar ${r['room_name']}', style: const TextStyle(fontSize: 14, color: _textBody), overflow: TextOverflow.ellipsis),
                        )),
                    ],
                    onChanged: _isReadOnly ? null : (v) {
                        setState(() {
                            _selectedRoomId = v;
                            _selectedRoomName = _rooms.firstWhere((r) => r['room_id'] == v, orElse: () => {})['room_name']?.toString();
                        });
                    },
                    decoration: _inputDeco('Pilih kamar'),
                ),
            ],
        );
    }

    Widget _buktiContent() {
        final hasImage = _pickedBytes != null || _notaUrl.isNotEmpty;
        if (!hasImage) {
            return GestureDetector(
                onTap: _isReadOnly ? null : _showImageSource,
                child: Container(
                    width: double.infinity,
                    height: 100,
                    decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border),
                    ),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            const Icon(Icons.receipt_long_outlined, size: 28, color: _textMuted),
                            const SizedBox(height: 6),
                            Text(
                                _isReadOnly ? 'Tidak ada nota' : 'Ketuk untuk unggah nota',
                                style: const TextStyle(fontSize: 13, color: _textMuted),
                            ),
                        ],
                    ),
                ),
            );
        }
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: AspectRatio(
                        aspectRatio: 3 / 2,
                        child: _pickedBytes != null
                            ? Image.memory(_pickedBytes!, fit: BoxFit.cover)
                            : Image.network(
                                _notaUrl,
                                fit: BoxFit.cover,
                                loadingBuilder: (_, c, p) => p == null ? c : const Center(child: CircularProgressIndicator()),
                                errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 32, color: Color(0xFF94A3B8))),
                            ),
                    ),
                ),
                if (!_isReadOnly) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                        onPressed: _showImageSource,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Ganti foto', style: TextStyle(fontSize: 13)),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _textBody,
                            side: const BorderSide(color: _border),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                    ),
                ],
            ],
        );
    }

    Widget _footer() {
        final label = _isReadOnly ? 'Edit Data' : 'Simpan';
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
            ),
            child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                    onPressed: _isSaving ? null : _handlePrimaryButtonAction,
                    style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _isSaving
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
            ),
        );
    }
}

class _ThousandsFormatter extends TextInputFormatter {
    @override
    TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
        if (newValue.text.isEmpty) return newValue.copyWith(text: '');
        final clean = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
        if (clean.isEmpty) return const TextEditingValue(text: '');
        final formatted = clean.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
        final offset = newValue.text.length - newValue.selection.end;
        int pos = formatted.length - offset;
        if (pos < 0) pos = 0;
        return TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: pos));
    }
}
