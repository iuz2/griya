import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class PengaturanAkunPage extends StatefulWidget {
    const PengaturanAkunPage({Key? key}) : super(key: key);

    // Memperbaiki typo prapasang nama kelas agar konsisten saat dipanggil
    @override
    State<PengaturanAkunPage> createState() => _PengaturanAkunPageState();
}

class _PengaturanAkunPageState extends State<PengaturanAkunPage> {
    final TextEditingController _etNamaKos = TextEditingController();
    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final String _userEmail = FirebaseAuth.instance.currentUser?.email ?? '-';
    bool _isSaving = false;

    @override
    void initState() {
        super.initState();
        _loadProfile();
    }

    Future<void> _loadProfile() async {
        if (_uid.isEmpty) return;
        try {
            final snap = await FirebaseDatabase.instance
                .ref('users_data/$_uid/profile/property_name')
                .get();
            if (snap.exists && snap.value != null && mounted) {
                setState(() {
                    _etNamaKos.text = snap.value.toString();
                    });
                    }
                    } catch (e) {
                    debugPrint('[pengaturan_akun] ambil nama kos gagal: $e');
                    }
                    }

    void _snack(String msg, Color color) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color),
        );
    }

    Future<void> _simpanNamaKos() async {
        final nama = _etNamaKos.text.trim();
        if (nama.isEmpty) {
            _snack('Nama kos tidak boleh kosong.', const Color(0xFFEF4444));
            return;
        }
        if (_uid.isEmpty) {
            _snack('Sesi tidak valid. Silakan login ulang.', const Color(0xFFEF4444));
            return;
        }
        setState(() => _isSaving = true);
        try {
            await FirebaseDatabase.instance
                .ref('users_data/$_uid/profile/property_name')
                .set(nama);
            _snack('Nama kos berhasil disimpan.', const Color(0xFF059669));
        } catch (e) {
            _snack('Gagal menyimpan: $e', const Color(0xFFEF4444));
        }
        if (mounted) setState(() => _isSaving = false);
    }

    Future<void> _resetPassword() async {
        if (_userEmail == '-' || _userEmail.isEmpty) {
            _snack('Email akun tidak ditemukan.', const Color(0xFFEF4444));
            return;
        }
        try {
            await FirebaseAuth.instance.sendPasswordResetEmail(email: _userEmail);
            _snack('Link reset dikirim ke $_userEmail', const Color(0xFF3B82F6));
        } catch (e) {
            _snack('Gagal mengirim reset: $e', const Color(0xFFEF4444));
        }
    }

    void _konfirmasiLogout() {
        showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: const Text('Logout Akun?',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                content: const Text('Anda akan keluar dari sistem manajemen kos Griya.',
                    style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
                actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal',
                            style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
                    ),
                    ElevatedButton(
                        onPressed: () async {
                            Navigator.pop(ctx);
                            await FirebaseAuth.instance.signOut();
                            if (mounted) {
                                Navigator.of(context).popUntil((route) => route.isFirst);
                            }
                        },
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444),
                            foregroundColor: Colors.white,
                            elevation: 0,
                        ),
                        child: const Text('Keluar'),
                    ),
                ],
            ),
        );
    }

    @override
    void dispose() {
        _etNamaKos.dispose();
        super.dispose();
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: const Color(0xFFF8FAFC), // Latar Slate 50 bersih
            appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: Color(0xFF0F172A)),
                    onPressed: () => Navigator.pop(context),
                ),
                title: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                        Text(
                            "Pengaturan Akun",
                            style: TextStyle(
                                fontSize: 18, 
                                fontWeight: FontWeight.bold, 
                                color: Color(0xFF0F172A)
                            ),
                        ),
                        SizedBox(height: 2),
                        Text(
                            "• Data Tersinkronisasi",
                            style: TextStyle(
                                fontSize: 11, 
                                fontWeight: FontWeight.bold, 
                                color: Color(0xFF10B981) // Hijau Emerald Sukses
                            ),
                        ),
                    ],
                ),
                centerTitle: true,
                bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(1),
                    child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
            ),
            body: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20.0),
                child: Column(
                    children: [
                        _buildFormAkunCard(),
                        const SizedBox(height: 16),
                        _buildAksiAkunCard(),
                    ],
                ),
            ),
        );
    }

    // =========================================================================
    // 1. CARD UTAMA: DETAIL EMAIL & FORM NAMA KOS
    // =========================================================================
    Widget _buildFormAkunCard() {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    const Text(
                        "Email Akun Terdaftar",
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        _userEmail,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 24),
                    
                    const Text(
                        "Nama Kos / Properti",
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    
                    // Input Field Flat Modern
                    Container(
                        decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14.0),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: TextField(
                            controller: _etNamaKos,
                            style: const TextStyle(fontSize: 15, color: Color(0xFF0F172A)),
                            decoration: const InputDecoration(
                                hintText: "Masukkan Nama Kos",
                                hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                                prefixIcon: Icon(Icons.corporate_fare_rounded, color: Color(0xFF64748B), size: 20),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                            ),
                        ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Tombol Simpan Perubahan Utama
                    ElevatedButton(
                        onPressed: _isSaving ? null : _simpanNamaKos,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669), // Emerald
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.0)),
                        ),
                        child: const Text("SIMPAN PERUBAHAN", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                ],
            ),
        );
    }

    // =========================================================================
    // 2. CARD AKSI Tambahan: RESET PASSWORD & LOGOUT
    // =========================================================================
    Widget _buildAksiAkunCard() {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
            ),
            child: Column(
                children: [
                    // Tombol Reset Password (Outline Soft Blue)
                    OutlinedButton(
                        onPressed: _resetPassword,
                        style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF3B82F6),
                            minimumSize: const Size.fromHeight(52),
                            side: const BorderSide(color: Color(0xFFBFDBFE), width: 1.5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.0)),
                        ),
                        child: const Text("RESET KATA SANDI", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 12),
                    
                    // Tombol Logout (Flat Soft Red Danger Indicator)
                    ElevatedButton(
                        onPressed: _konfirmasiLogout,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFEF2F2), // Latar merah super soft
                            foregroundColor: const Color(0xFFEF4444), // Teks merah tegas
                            elevation: 0,
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.0),
                                side: const BorderSide(color: Color(0xFFFEE2E2), width: 1),
                            ),
                        ),
                        child: const Text("KELUAR (LOGOUT)", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                ],
            ),
        );
    }
}
