import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class EditKamarPage extends StatefulWidget {
    final Map<String, dynamic> kamar;
    const EditKamarPage({super.key, required this.kamar});

    @override
    State<EditKamarPage> createState() => _EditKamarPageState();
}

class _EditKamarPageState extends State<EditKamarPage> {
    final _formKey = GlobalKey<FormState>();
    final _namaController = TextEditingController();
    final _hargaController = TextEditingController();
    final _tipeController = TextEditingController();
    final _fasilitasTambahanController = TextEditingController();
    bool _isSaving = false;

    static const Color _teal = Color(0xFF0F766E);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _error = Color(0xFFDC2626);

    static const List<String> _predefined = [
        'AC', 'Kamar Mandi Dalam', 'Kasur', 'WiFi', 'Water Heater', 'Lemari', 'Meja & Kursi',
    ];

    final Map<String, bool> _fasilitasMap = { for (final f in _predefined) f: false };
    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    @override
    void initState() {
        super.initState();
        _populate();
    }

    void _populate() {
        final k = widget.kamar;
        _namaController.text = (k['room_name'] ?? k['nomor_kamar'] ?? '').toString();
        final rawHarga = k['price'] ?? k['harga_sewa'] ?? 0;
        final harga = rawHarga is int ? rawHarga : (int.tryParse(rawHarga.toString().replaceAll(RegExp(r'[^\d]'), '')) ?? 0);
        _hargaController.text = _formatThousands(harga);
        _tipeController.text = (k['room_type'] ?? 'Standard').toString();

        final String fasRaw = (k['facilities'] ?? '').toString();
        if (fasRaw.isNotEmpty) {
            final parts = fasRaw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
            final extras = <String>[];
            for (final p in parts) {
                final matched = _predefined.firstWhere(
                    (x) => x.toLowerCase() == p.toLowerCase(),
                    orElse: () => '',
                );
                if (matched.isNotEmpty) {
                    _fasilitasMap[matched] = true;
                } else {
                    extras.add(p);
                }
            }
            _fasilitasTambahanController.text = extras.join(', ');
        }
    }

    String _formatThousands(int v) {
        return v.toString().replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]}.',
        );
    }

    String _buildFasilitasString() {
        final selected = _fasilitasMap.entries.where((e) => e.value).map((e) => e.key);
        final extra = _fasilitasTambahanController.text
            .split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
        return [...selected, ...extra].join(', ');
    }

    @override
    void dispose() {
        _namaController.dispose();
        _hargaController.dispose();
        _tipeController.dispose();
        _fasilitasTambahanController.dispose();
        super.dispose();
    }

    Future<void> _handleSave() async {
        if (!_formKey.currentState!.validate() || _isSaving) return;
        final nama = _namaController.text.trim();
        final hargaStr = _hargaController.text.replaceAll('.', '');
        final harga = int.tryParse(hargaStr) ?? 0;
        if (nama.isEmpty || harga <= 0) {
            _snack('Nama dan harga wajib diisi', _error);
            return;
        }

        final roomId = (widget.kamar['room_id'] ?? '').toString();
        if (roomId.isEmpty) {
            _snack('ID kamar tidak valid', _error);
            return;
        }

        setState(() => _isSaving = true);
        try {
            final roomsRef = FirebaseDatabase.instance.ref('users_data/$_uid/rooms');
            final snap = await roomsRef.get();
            if (snap.exists && snap.value is Map) {
                final existing = snap.value as Map<dynamic, dynamic>;
                bool duplicate = false;
                existing.forEach((key, v) {
                    if (key.toString() == roomId) return;
                    if (v is Map) {
                        final n = (v['room_name'] ?? '').toString().trim().toLowerCase();
                        if (n == nama.toLowerCase()) duplicate = true;
                    }
                });
                if (duplicate) {
                    if (!mounted) return;
                    setState(() => _isSaving = false);
                    _snack('Nama "$nama" sudah dipakai kamar lain.', _error);
                    return;
                }
            }

            await roomsRef.child(roomId).update({
                'room_name': nama,
                'room_type': _tipeController.text.trim().isEmpty ? 'Standard' : _tipeController.text.trim(),
                'price': harga,
                'facilities': _buildFasilitasString(),
            });

            if (!mounted) return;
            _snack('Kamar berhasil diperbarui', _teal);
            Navigator.pop(context);
        } catch (e) {
            debugPrint('EditKamar error: $e');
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
                title: const Text('Edit Kamar', style: TextStyle(color: _text, fontSize: 17, fontWeight: FontWeight.w600)),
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
                                        _card(title: 'Identitas', children: [
                                            _field(_namaController, 'Nama kamar', 'Contoh: A1', required: true,
                                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null),
                                            const SizedBox(height: 14),
                                            _field(_tipeController, 'Tipe', 'Contoh: Standard'),
                                            const SizedBox(height: 14),
                                            _field(_hargaController, 'Harga sewa (Rp/bulan)', '0', required: true,
                                                keyboard: TextInputType.number,
                                                formatters: [_ThousandsFormatter()],
                                                validator: (v) {
                                                    final clean = (v ?? '').replaceAll('.', '');
                                                    final harga = int.tryParse(clean) ?? 0;
                                                    if (harga <= 0) return 'Harga wajib diisi';
                                                    return null;
                                                }),
                                        ]),
                                        const SizedBox(height: 14),
                                        _card(title: 'Fasilitas', children: [
                                            Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: _predefined.map((f) {
                                                    final sel = _fasilitasMap[f] ?? false;
                                                    return FilterChip(
                                                        label: Text(f, style: TextStyle(fontSize: 13, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? _teal : _textBody)),
                                                        selected: sel,
                                                        onSelected: (v) => setState(() => _fasilitasMap[f] = v),
                                                        selectedColor: const Color(0xFFCCFBF1),
                                                        checkmarkColor: _teal,
                                                        backgroundColor: Colors.white,
                                                        shape: RoundedRectangleBorder(
                                                            borderRadius: BorderRadius.circular(20),
                                                            side: BorderSide(color: sel ? _teal : _border),
                                                        ),
                                                    );
                                                }).toList(),
                                            ),
                                            const SizedBox(height: 14),
                                            _field(_fasilitasTambahanController, 'Fasilitas tambahan', 'Pisahkan dengan koma'),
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

    Widget _footer() {
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
            ),
            child: SizedBox(
                width: double.infinity,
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
                        : const Text('Simpan Perubahan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
            ),
        );
    }

    Widget _card({required String title, required List<Widget> children}) {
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
                    Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _text)),
                    const SizedBox(height: 14),
                    ...children,
                ],
            ),
        );
    }

    Widget _field(TextEditingController c, String label, String hint, {bool required = false, TextInputType? keyboard, List<TextInputFormatter>? formatters, String? Function(String?)? validator}) {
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
                    style: const TextStyle(fontSize: 14, color: _textBody),
                    decoration: InputDecoration(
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
                    ),
                ),
            ],
        );
    }
}

class _ThousandsFormatter extends TextInputFormatter {
    @override
    TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
        if (newValue.text.isEmpty) return newValue.copyWith(text: '');
        final clean = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
        if (clean.isEmpty) return const TextEditingValue(text: '');
        final formatted = clean.replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]}.',
        );
        final offset = newValue.text.length - newValue.selection.end;
        int pos = formatted.length - offset;
        if (pos < 0) pos = 0;
        return TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: pos),
        );
    }
}
