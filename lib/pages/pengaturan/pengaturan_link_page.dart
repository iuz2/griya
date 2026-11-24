import 'dart:math';
import 'package:http/http.dart' as http;
import '../../utils/png_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'pengaturan_gateway_page.dart'; 

class PengaturanLinkPage extends StatefulWidget {
    const PengaturanLinkPage({Key? key}) : super(key: key);

    @override
    State<PengaturanLinkPage> createState() => _PengaturanLinkPageState();
}

class _PengaturanLinkPageState extends State<PengaturanLinkPage> {
    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    bool _isLoading = true;
    bool _isGatewayActive = false;
    String _publicCode = '';
    String _generatedLink = '';
    String _qrApiUrl = '';

    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);
    final Color _bgSlateClean = const Color(0xFFECEFF1);

    @override
    void initState() {
        super.initState();
        _jalankanInisialisasiLengkap();
    }

    String _generateCustomRandomCode() {
        final Random random = Random();
        const String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
        return List.generate(8, (index) => chars[random.nextInt(chars.length)]).join();
    }

    void _jalankanInisialisasiLengkap() async {
        if (_currentUid.isEmpty) return;

        final DatabaseReference rootRef = FirebaseDatabase.instance.ref();

        try {
            final DataSnapshot snapCode = await rootRef.child('users_data/$_currentUid/profile/public_code').get();
            String targetPubId = '';

            if (snapCode.exists && snapCode.value != null) {
                targetPubId = snapCode.value.toString();
            } else {
                targetPubId = "GRY-${_generateCustomRandomCode()}";
                await rootRef.child('users_data/$_currentUid/profile/public_code').set(targetPubId);
            }

            _generatedLink = "https://griya.biz.id/index.html?kos=$targetPubId";
            _qrApiUrl = "https://api.qrserver.com/v1/create-qr-code/?size=500x500&data=${Uri.encodeComponent(_generatedLink)}";

            await rootRef.child('users_data/$_currentUid/generated_links').update({
                'web_link': _generatedLink,
                'updated_at': ServerValue.timestamp,
            });

            await rootRef.child('public_mappings/$targetPubId').set(_currentUid);

            final DataSnapshot snapGate = await rootRef.child('users_data/$_currentUid/payment_gateway_config/is_active').get();
            if (snapGate.exists && snapGate.value != null) {
                _isGatewayActive = snapGate.value == true;
            }

            if (mounted) {
                setState(() {
                    _publicCode = targetPubId;
                    _isLoading = false;
                });
            }
        } catch (e) {
            if (mounted) setState(() => _isLoading = false);
        }
    }

    void _toggleGatewayActivation(bool value) async {
        setState(() => _isLoading = true);
        final DatabaseReference rootRef = FirebaseDatabase.instance.ref();

        try {
            await rootRef.child('users_data/$_currentUid/payment_gateway_config/is_active').set(value);
            if (_publicCode.isNotEmpty) {
                await rootRef.child('public_data/$_publicCode/payment_gateway_config/is_active').set(value);
            }
            
            if (!mounted) return;
            setState(() {
                _isGatewayActive = value;
                _isLoading = false;
            });

            if (value) {
                Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const PengaturanGatewayPage()),
                ).then((_) => _jalankanInisialisasiLengkap()); 
            }
        } catch (e) {
            if (mounted) setState(() => _isLoading = false);
        }
        }

        void _salinTautanKeClipboard() {
        if (_generatedLink.isEmpty) return;
        Clipboard.setData(ClipboardData(text: _generatedLink));
        _showSnackBar("📋 Tautan web berhasil disalin ke papan klip!", _tealPrimary);
    }

    void _bagikanTautanKePenyewa() {
        if (_generatedLink.isEmpty) return;
        Clipboard.setData(ClipboardData(text: "Konfirmasi pembayaran sewa Griya Anda melalui link web berikut:\n\n$_generatedLink"));
        _showSnackBar("📲 Pesan tagihan disalin! Silakan tempel ke WhatsApp penyewa.", _tealPrimary);
    }

    void _simpanQRCodeKeGaleri() async {
        if (_qrApiUrl.isEmpty) return;
        _showSnackBar("⏳ Mengunduh QR Code...", _textSlateMuted);

        try {
            final http.Response response = await http.get(Uri.parse(_qrApiUrl));
            if (response.statusCode != 200) {
                throw Exception('HTTP ${response.statusCode}');
            }
            
            final Uint8List bytes = response.bodyBytes;
            final String fileName = "QR_Griya_$_publicCode.png";
            await savePng(bytes, fileName);

            _showSnackBar("✅ Berhasil! QR Code siap disimpan/dibagikan: $fileName", _tealPrimary);
        } catch (e) {
            _showSnackBar("❌ Gagal mendownload gambar QR.", Colors.red);
        }
    }

    void _showSnackBar(String msg, Color color) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)),
        );
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: _bgSlateClean,
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _textSlatePrimary),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Text("Link Pembayaran PRO", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                centerTitle: true,
                bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(1),
                    child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
            ),
            body: _isLoading
                ? Center(child: CircularProgressIndicator(color: _tealPrimary))
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                        children: [
                            _buildCardWrapper(
                                child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Text("Metode Gerbang Otomatis", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                                                    const SizedBox(height: 4),
                                                    Text("Aktifkan penagihan terintegrasi Midtrans", style: TextStyle(fontSize: 12, color: _textSlateMuted)),
                                                ],
                                            ),
                                        ),
                                        Switch.adaptive(
                                            value: _isGatewayActive,
                                            activeColor: _tealPrimary,
                                            onChanged: _toggleGatewayActivation,
                                        ),
                                    ],
                                ),
                            ),
                            const SizedBox(height: 16),
                            _buildCardWrapper(
                                child: Column(
                                    children: [
                                        Text("QR Code Gateway Pembayaran", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                                        const SizedBox(height: 20),
                                        Container(
                                            width: 220,
                                            height: 220,
                                            padding: const EdgeInsets.all(12.0),
                                            decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(24.0),
                                                border: Border.all(color: _borderSlateLight, width: 1.2),
                                            ),
                                            child: ClipRRect(
                                                borderRadius: BorderRadius.circular(12.0),
                                                child: Image.network(
                                                    _qrApiUrl,
                                                    fit: BoxFit.cover,
                                                    loadingBuilder: (context, child, loadingProgress) {
                                                        if (loadingProgress == null) return child;
                                                        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                                                    },
                                                ),
                                            ),
                                        ),
                                        const SizedBox(height: 24),
                                        Material(
                                            color: const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(16.0),
                                            child: InkWell(
                                                onTap: _salinTautanKeClipboard,
                                                borderRadius: BorderRadius.circular(16.0),
                                                child: Container(
                                                    width: double.infinity,
                                                    padding: const EdgeInsets.all(16.0),
                                                    decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(16.0),
                                                        border: Border.all(color: _borderSlateLight, width: 1),
                                                    ),
                                                    child: Row(
                                                        children: [
                                                            Icon(Icons.copy_all_rounded, color: _tealPrimary, size: 20),
                                                            const SizedBox(width: 12),
                                                            Expanded(
                                                                child: Text(
                                                                    _generatedLink,
                                                                    style: TextStyle(fontSize: 13, color: _textSlatePrimary, fontWeight: FontWeight.w500),
                                                                    maxLines: 1,
                                                                    overflow: TextOverflow.ellipsis,
                                                                ),
                                                            ),
                                                        ],
                                                    ),
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                            ),
                            const SizedBox(height: 16),
                            _buildActionButtons(),
                            const SizedBox(height: 20),
                            _buildMinimalistTipsCard(),
                        ],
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

    Widget _buildActionButtons() {
        return Row(
            children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: _simpanQRCodeKeGaleri,
                        icon: const Icon(Icons.file_download_outlined, size: 18),
                        label: const Text("SIMPAN QR", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _tealPrimary,
                            side: BorderSide(color: _tealPrimary, width: 1.2),
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
                        ),
                    ),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: ElevatedButton.icon(
                        onPressed: _bagikanTautanKePenyewa,
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text("BAGIKAN LINK", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: _tealPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
                        ),
                    ),
                ),
            ],
        );
    }

    Widget _buildMinimalistTipsCard() {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(color: _borderSlateLight, width: 1.2),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        children: [
                            Icon(Icons.lightbulb_outline_rounded, color: _tealPrimary, size: 20),
                            const SizedBox(width: 8),
                            Text("Tips Penggunaan Operasional:", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                        ],
                    ),
                    const SizedBox(height: 14),
                    _buildTipsRow("1.", "Cetak gambar QR Code, lalu tempel di mading kos."),
                    const SizedBox(height: 10),
                    _buildTipsRow("2.", "Jika otomatisasi aktif, tagihan tenant akan langsung terverifikasi via QRIS Midtrans secara realtime."),
                ],
            ),
        );
    }

    Widget _buildTipsRow(String number, String text) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text("$number ", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _tealPrimary)),
                const SizedBox(width: 6),
                Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: _textSlateMuted, height: 1.4))),
            ],
        );
    }
}
