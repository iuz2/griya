import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import '../penyewa/detail_penyewa_page.dart';
import '../keuangan/catat_pembayaran_page.dart';
import 'edit_kamar_page.dart';
import '../../utils/formatters.dart';

class DetailKamarPage extends StatelessWidget {
    final Map<String, dynamic> kamar;

    const DetailKamarPage({super.key, required this.kamar});

    static const Color _teal = Color(0xFF0F766E);
    static const Color _tealDeep = Color(0xFF115E59);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _amber = Color(0xFFD97706);
    static const Color _amberBg = Color(0xFFFEF3C7);

    Future<void> _launchWhatsApp(BuildContext context, String phone) async {
        String cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (cleaned.startsWith('0')) cleaned = '62${cleaned.substring(1)}';
        final deep = Uri.parse('whatsapp://send?phone=$cleaned');
        try {
            if (await canLaunchUrl(deep)) {
                await launchUrl(deep, mode: LaunchMode.externalApplication);
                return;
            }
        } catch (_) {}
        try {
            await launchUrl(Uri.parse('https://wa.me/$cleaned'), mode: LaunchMode.externalApplication);
        } catch (_) {
            if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tidak bisa membuka WhatsApp')),
                );
            }
        }
    }
String _formatPhone(String raw) {
    String num = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (num.isEmpty) return '-';
    if (num.startsWith('0')) {
        num = num.substring(1);
    } else if (num.startsWith('62')) {
        num = num.substring(2);
    }
    if (num.length < 9) return '+62 $num';
    return '+62 ${num.substring(0, 3)}-${num.substring(3, 7)}-${num.substring(7)}';
}

    @override
    Widget build(BuildContext context) {
        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        final roomId = (kamar['room_id'] ?? '').toString();
        final ref = FirebaseDatabase.instance.ref('users_data/$uid/rooms/$roomId');

        return Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                iconTheme: const IconThemeData(color: _text),
                title: const Text('Detail Kamar',
                    style: TextStyle(color: _text, fontSize: 17, fontWeight: FontWeight.w600)),
                centerTitle: true,
            ),
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: ref.onValue,
                    builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: _teal));
                        }

                        final data = (snapshot.hasData && snapshot.data!.snapshot.value != null)
                            ? snapshot.data!.snapshot.value as Map<dynamic, dynamic>
                            : <dynamic, dynamic>{};

                        final nomor = (data['room_name'] ?? kamar['nomor_kamar'] ?? '-').toString();
                        final tipe = (data['room_type'] ?? kamar['room_type'] ?? 'Standard').toString();
                        final harga = int.tryParse((data['price'] ?? kamar['harga_sewa'] ?? 0).toString()) ?? 0;
                        final availability = (data['availability_status'] ?? '').toString();
                        final hasPending = data['has_pending'] == true;
                        final isTerisi = availability == 'occupied';
                        final nama = (data['tenant_name'] ?? '').toString();
                        final telepon = (data['tenant_phone'] ?? '').toString();
                        final alamat = (data['tenant_address'] ?? '').toString();
                        final tglMasuk = (data['start_date'] ?? '').toString();
                        final catatan = (data['notes'] ?? '').toString();
                        final ktpUrl = (data['foto_ktp_url'] ?? '').toString();
                        final tenantId = (data['active_tenant_id'] ?? '').toString();

                        String statusLabel = 'Kosong';
                        Color statusColor = _textMuted;
                        Color statusBg = const Color(0xFFF3F4F6);
                        if (isTerisi && hasPending) {
                            statusLabel = 'Menunggak';
                            statusColor = _amber;
                            statusBg = _amberBg;
                        } else if (isTerisi) {
                            statusLabel = 'Terisi';
                            statusColor = _teal;
                            statusBg = const Color(0xFFCCFBF1);
                        }

                        final penyewaPayload = <String, dynamic>{
                            'tenant_id': tenantId,
                            'room_id': roomId,
                            'nama': nama,
                            'whatsapp': telepon,
                            'kamar': 'Kamar $nomor',
                            'tanggal_masuk': tglMasuk,
                            'alamat_asal': alamat,
                            'catatan_internal': catatan,
                            'foto_ktp_url': ktpUrl,
                            'has_foto': ktpUrl.isNotEmpty,
                        };

                        return Column(
                            children: [
                                Expanded(
                                    child: ListView(
                                        padding: const EdgeInsets.all(16),
                                        physics: const BouncingScrollPhysics(),
                                        children: [
                                            _headerCard(nomor, tipe, statusLabel, statusColor, statusBg, isTerisi),
                                            const SizedBox(height: 14),
                                            _infoCard(
                                                harga,
                                                tglMasuk,
                                                isTerisi,
                                                (data['facilities'] ?? '').toString(),
                                                () {
                                                    Navigator.push(context, MaterialPageRoute(
                                                        builder: (_) => EditKamarPage(kamar: {
                                                            'room_id': roomId,
                                                            'room_name': nomor,
                                                            'room_type': tipe,
                                                            'price': harga,
                                                            'facilities': (data['facilities'] ?? '').toString(),
                                                        }),
                                                    ));
                                                },
                                            ),
                                            if (isTerisi) ...[
                                                const SizedBox(height: 14),
                                                _penghuniCard(
                                                    context, nama, telepon, alamat,
                                                    onWhatsApp: telepon.isNotEmpty
                                                        ? () => _launchWhatsApp(context, telepon)
                                                        : null,
                                                ),
                                                const SizedBox(height: 14),
                                                _menuCard(context, penyewaPayload),
                                            ],
                                            if (catatan.isNotEmpty && catatan != '-') ...[
                                                const SizedBox(height: 14),
                                                _notesCard(catatan),
                                            ],
                                            const SizedBox(height: 16),
                                        ],
                                    ),
                                ),
                                _footer(context, isTerisi, nomor, nama, harga, roomId),
                            ],
                        );
                    },
                ),
            ),
        );
    }

    Widget _headerCard(String nomor, String tipe, String status, Color statusColor, Color statusBg, bool isTerisi) {
        final initial = nomor.isEmpty ? '?' : nomor.substring(0, 1).toUpperCase();
        return Container(
            padding: const EdgeInsets.all(20),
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
                                Text('Kamar $nomor',
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: -0.2),
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text('Tipe $tipe',
                                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                            ],
                        ),
                    ),
                    Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: isTerisi ? statusBg : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                            status,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: isTerisi ? statusColor : Colors.white,
                            ),
                        ),
                    ),
                ],
            ),
        );
    }
Widget _infoCard(int harga, String tglMasuk, bool isTerisi, [String fasilitas = '', VoidCallback? onEdit]) {
    final list = fasilitas.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    return Container(
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 8, 0),
                    child: Row(
                        children: [
                            const Text('Informasi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _text)),
                            const Spacer(),
                            if (onEdit != null)
                                TextButton.icon(
                                    onPressed: onEdit,
                                    icon: const Icon(Icons.edit_outlined, size: 14),
                                    label: const Text('Edit', style: TextStyle(fontSize: 13)),
                                    style: TextButton.styleFrom(foregroundColor: _teal),
                                ),
                        ],
                    ),
                ),
                Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            _row('Harga sewa', '${formatRupiah(harga)} / bulan'),
                            if (isTerisi && tglMasuk.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _row('Tanggal masuk', tglMasuk),
                            ],
                            if (list.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _row('Fasilitas', list.join(' · ')),
                            ],
                        ],
                    ),
                ),
            ],
        ),
    );
}

    Widget _penghuniCard(BuildContext context, String nama, String telepon, String alamat, {VoidCallback? onWhatsApp}) {
        return _card(
            title: 'Penghuni',
            children: [
                _row('Nama', nama.isEmpty ? '-' : nama),
                const SizedBox(height: 10),
                _row('WhatsApp', telepon.isEmpty ? '-' : _formatPhone(telepon)),
                if (alamat.isNotEmpty && alamat != '-') ...[
                    const SizedBox(height: 10),
                    _row('Alamat asal', alamat),
                ],
                if (onWhatsApp != null) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                            onPressed: onWhatsApp,
                            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                            label: const Text('Chat WhatsApp'),
                            style: OutlinedButton.styleFrom(
                                foregroundColor: _teal,
                                side: const BorderSide(color: Color(0xFFCCFBF1)),
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                        ),
                    ),
                ],
            ],
        );
    }

    Widget _menuCard(BuildContext context, Map<String, dynamic> penyewa) {
        return _card(
            title: 'Manajemen',
            children: [
                _menuRow(
                    context, 'Lihat data penyewa', Icons.person_outline_rounded,
                    () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => DetailPenyewaPage(isEditMode: false, isReadOnly: true, penyewa: penyewa))),
                ),
                _divider(),
                _menuRow(
                    context, 'Ganti / alih penghuni', Icons.sync_alt_rounded,
                    () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => DetailPenyewaPage(isEditMode: true, isReadOnly: false, penyewa: penyewa))),
                ),
            ],
        );
    }

    Widget _notesCard(String notes) {
        return _card(
            title: 'Catatan',
            children: [
                Text(notes, style: const TextStyle(fontSize: 14, color: _textBody, height: 1.5)),
            ],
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

    Widget _row(String label, String value) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                SizedBox(
                    width: 110,
                    child: Text(label, style: const TextStyle(fontSize: 13, color: _textMuted)),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _textBody)),
                ),
            ],
        );
    }
Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 2),
    child: Divider(height: 1, color: _border),
);

    Widget _menuRow(BuildContext context, String label, IconData icon, VoidCallback onTap) {
        return Material(
            color: Colors.transparent,
            child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                        children: [
                            Icon(icon, size: 20, color: _textMuted),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(label, style: const TextStyle(fontSize: 14, color: _textBody)),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 20, color: _textMuted),
                        ],
                    ),
                ),
            ),
        );
    }

    Widget _footer(BuildContext context, bool isTerisi, String nomor, String nama, int harga, String roomId) {
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
            ),
            child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                    onPressed: () {
                        if (isTerisi) {
                            Navigator.push(context, MaterialPageRoute(
                                builder: (_) => CatatPembayaranPage(kamar: {
                                    'room_id': roomId,
                                    'room_name': nomor,
                                    'tenant_name': nama,
                                    'price': harga,
                                }),
                            ));
                        } else {
                            Navigator.push(context, MaterialPageRoute(
                                builder: (_) => DetailPenyewaPage(
                                    isEditMode: false,
                                    isReadOnly: false,
                                    penyewa: {'kamar': 'Kamar $nomor', 'room_id': roomId},
                                ),
                            ));
                        }
                    },
                    style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(
                        isTerisi ? 'Catat Pembayaran' : 'Daftarkan Penyewa',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                ),
            ),
        );
    }
}
