import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../widgets/confirm_dialog.dart';
class PengaturanGatewayPage extends StatefulWidget {
    const PengaturanGatewayPage({super.key});

    @override
    State<PengaturanGatewayPage> createState() => _PengaturanGatewayPageState();
}

class _PengaturanGatewayPageState extends State<PengaturanGatewayPage> {
    bool _isGatewayActive = false;
    bool _isServerKeyObscured = true;
    bool _isLoading = true;
    String _publicCode = '';

    final TextEditingController _etMerchantId = TextEditingController();
    final TextEditingController _etClientKey = TextEditingController();
    final TextEditingController _etServerKey = TextEditingController();

    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);
    final Color _bgSlateClean = const Color(0xFFECEFF1);

    @override
    void initState() {
        super.initState();
        _muatKredensialDatabase();
    }

    @override
    void dispose() {
        _etMerchantId.dispose();
        _etClientKey.dispose();
        _etServerKey.dispose();
        super.dispose();
    }

    void _muatKredensialDatabase() async {
        if (_currentUid.isEmpty) return;

        final DatabaseReference rootRef = FirebaseDatabase.instance.ref();

        try {
            final DataSnapshot snapProfile = await rootRef.child('users_data/$_currentUid/profile/public_code').get();
            if (snapProfile.exists) _publicCode = snapProfile.value.toString();

            final DataSnapshot snapConfig = await rootRef.child('users_data/$_currentUid/payment_gateway_config').get();
            if (snapConfig.exists && snapConfig.value is Map) {
                final Map<dynamic, dynamic> config = Map<dynamic, dynamic>.from(snapConfig.value as Map);
                _etMerchantId.text = config['merchant_id']?.toString() ?? '';
                _etClientKey.text = config['client_key']?.toString() ?? '';
                _etServerKey.text = config['server_key']?.toString() ?? '';
                _isGatewayActive = config['is_active'] as bool? ?? false;
            }

            setState(() => _isLoading = false);
        } catch (e) {
            setState(() => _isLoading = false);
        }
    }
    Future<void> _simpanKredensial() async {
        final String mId = _etMerchantId.text.trim();
        final String cKey = _etClientKey.text.trim();
        final String sKey = _etServerKey.text.trim();

        if (_isGatewayActive && (mId.isEmpty || cKey.isEmpty || sKey.isEmpty)) {
            _showSnackBar("Seluruh kredensial API wajib diisi jika gateway aktif!", Colors.amber.shade900);
            return;
        }

        final confirmed = await showConfirmDialog(
            context,
            title: 'Simpan Konfigurasi Gateway?',
            message: _isGatewayActive
                ? 'Kredensial akan disimpan dan gateway diaktifkan. Pastikan data sudah benar karena ini mempengaruhi proses pembayaran penyewa.'
                : 'Kredensial akan disimpan tanpa mengaktifkan gateway. Penyewa belum bisa membayar online.',
            confirmLabel: 'Simpan',
        );
        if (!confirmed) return;
        if (!mounted) return;

        setState(() => _isLoading = true);
        final DatabaseReference rootRef = FirebaseDatabase.instance.ref();

        try {
            final Map<String, dynamic> dataUpdate = {
                'merchant_id': mId,
                'client_key': cKey,
                'server_key': sKey,
                'is_active': _isGatewayActive,
            };

            await rootRef.child('users_data/$_currentUid/payment_gateway_config').update(dataUpdate);

            if (_publicCode.isNotEmpty) {
                await rootRef.child('public_data/$_publicCode/payment_gateway_config').update({
                    'client_key': cKey,
                    'is_active': _isGatewayActive,
                });
            }

            _showSnackBar("Kredensial API Midtrans berhasil diperbarui.", _tealPrimary);
            if (!mounted) return;
            Navigator.pop(context);
        } catch (e) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            _showSnackBar("Gagal menyimpan konfigurasi: $e", Colors.red);
        }
    }

    void _showSnackBar(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color),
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
                title: Text("Payment Gateway", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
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
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                                Text("Aktivasi Pembayaran Otomatis", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _textSlatePrimary)),
                                                Switch.adaptive(
                                                    value: _isGatewayActive,
                                                    activeThumbColor: _tealPrimary,
                                                    onChanged: (val) => setState(() => _isGatewayActive = val),
                                                ),
                                            ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text("Tenant akan membayar via QRIS/VA otomatis tanpa perlu upload bukti transfer.", style: TextStyle(fontSize: 12, color: _textSlateMuted, height: 1.4)),
                                    ],
                                ),
                            ),
                            const SizedBox(height: 16),
                            _buildCardWrapper(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text("Kredensial API Midtrans", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _tealPrimary)),
                                        const SizedBox(height: 20),
                                        _buildFieldLabel("MERCHANT ID"),
                                        _buildFlatInputField(controller: _etMerchantId, hint: "Masukkan Merchant ID", icon: Icons.badge_outlined),
                                        _buildFieldLabel("CLIENT KEY"),
                                        _buildFlatInputField(controller: _etClientKey, hint: "SB-Mid-client-...", icon: Icons.vpn_key_outlined),
                                        _buildFieldLabel("SERVER KEY"),
                                        _buildServerKeyInputField(),
                                        const SizedBox(height: 28),
                                        SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                                onPressed: _simpanKredensial,
                                                style: ElevatedButton.styleFrom(
                                                    backgroundColor: _tealPrimary,
                                                    foregroundColor: Colors.white,
                                                    elevation: 0,
                                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                                ),
                                                child: const Text("SIMPAN KONFIGURASI", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                            ),
                                        ),
                                    ],
                                ),
                            ),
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

    Widget _buildFieldLabel(String label) {
        return Padding(
            padding: const EdgeInsets.only(bottom: 8.0, top: 12.0),
            child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _textSlateMuted, letterSpacing: 0.5)),
        );
    }

    Widget _buildFlatInputField({required TextEditingController controller, required String hint, required IconData icon}) {
        return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderSlateLight, width: 1),
            ),
            child: TextField(
                controller: controller,
                style: TextStyle(fontSize: 14, color: _textSlatePrimary),
                decoration: InputDecoration(
                    prefixIcon: Icon(icon, color: _textSlateMuted, size: 20),
                    hintText: hint,
                    hintStyle: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 13),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                ),
            ),
        );
    }

    Widget _buildServerKeyInputField() {
        return Container(
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderSlateLight, width: 1),
            ),
            child: TextField(
                controller: _etServerKey,
                obscureText: _isServerKeyObscured,
                style: TextStyle(fontSize: 14, color: _textSlatePrimary),
                decoration: InputDecoration(
                    prefixIcon: Icon(Icons.lock_outline_rounded, color: _textSlateMuted, size: 20),
                    suffixIcon: IconButton(
                        icon: Icon(_isServerKeyObscured ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: _textSlateMuted, size: 18),
                        onPressed: () => setState(() => _isServerKeyObscured = !_isServerKeyObscured),
                    ),
                    hintText: "SB-Mid-server-...",
                    hintStyle: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 13),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                ),
            ),
        );
    }
}
