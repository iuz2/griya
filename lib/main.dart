import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart'; 
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'pages/kamar_page.dart';
import 'pages/keuangan_page.dart';
import 'pages/lainnya_page.dart';
import 'pages/sub-pages/pembayaran_page.dart'; 
import 'pages/auth/login_page.dart'; 

void main() async {
    // 1. Pastikan binding framework Flutter siap sepenuhnya
    WidgetsFlutterBinding.ensureInitialized();
    
    // 2. Inisialisasi Firebase di tingkat teratas agar selesai sebelum UI dimuat
    try {
        await Firebase.initializeApp(
            options: const FirebaseOptions(
                apiKey: "AIzaSyB0dbEGCk58XyJqAOxd6E1hPo55wtDpk00", 
                appId: "1:720608313095:android:1bbcbd15589bcf84098fa2", 
                messagingSenderId: "720608313095", 
                projectId: "docu-merge-c7e70", 
                databaseURL: "https://docu-merge-c7e70-default-rtdb.firebaseio.com", 
                storageBucket: "docu-merge-c7e70.firebasestorage.app",
            ),
        );
    } catch (e) {
        debugPrint('Firebase initializeApp gagal: $e');
    }
    runApp(const GriyaApp());
}

class GriyaApp extends StatelessWidget {
    const GriyaApp({Key? key}) : super(key: key);

    @override
    Widget build(BuildContext context) {
        return MaterialApp(
            title: 'Griya',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                useMaterial3: true,
                colorSchemeSeed: const Color(0xFF0F766E), 
                scaffoldBackgroundColor: const Color(0xFFECEFF1),
            ),
            localizationsDelegates: [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
                Locale('id', 'ID'), 
            ],
            home: StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Scaffold(
                            body: Center(
                                child: CircularProgressIndicator(color: Color(0xFF0F766E)),
                            ),
                        );
                    }
                    if (snapshot.hasData) {
                        return const MainScreen(); 
                    }
                    return const LoginPage(); 
                },
            ),
        );
    }
}

class MainScreen extends StatefulWidget {
    const MainScreen({Key? key}) : super(key: key);

    @override
    State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
    int _selectedIndex = 0;

    final List<Widget> _pages = [
        const BerandaPage(),
        const KamarPage(),
        const KeuanganPage(),
        const LainnyaPage(),
    ];

    void _onItemTapped(int index) {
        setState(() {
            _selectedIndex = index;
        });
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            body: IndexedStack(
                index: _selectedIndex,
                children: _pages,
            ),
            bottomNavigationBar: Container(
                decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFCFD8DC), width: 1)),
                ),
                child: BottomNavigationBar(
                    currentIndex: _selectedIndex,
                    onTap: _onItemTapped,
                    backgroundColor: Colors.white,
                    selectedItemColor: const Color(0xFF0F766E), 
                    unselectedItemColor: const Color(0xFF94A3B8), 
                    type: BottomNavigationBarType.fixed,
                    elevation: 0,
                    selectedFontSize: 15, 
                    unselectedFontSize: 15, 
                    iconSize: 26, 
                    items: const [
                        BottomNavigationBarItem(
                            icon: Icon(Icons.grid_view_rounded),
                            label: 'Beranda',
                        ),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.door_sliding_outlined),
                            activeIcon: Icon(Icons.door_sliding_rounded),
                            label: 'Kamar',
                        ),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.account_balance_wallet_outlined),
                            activeIcon: Icon(Icons.account_balance_wallet_rounded),
                            label: 'Keuangan',
                        ),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.face_outlined),
                            activeIcon: Icon(Icons.face_rounded),
                            label: 'Lainnya',
                        ),
                    ],
                ),
            ),
        );
    }
}

class BerandaPage extends StatefulWidget {
    const BerandaPage({Key? key}) : super(key: key);

    @override
    State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> with SingleTickerProviderStateMixin {
    late AnimationController _animationController;
    late Animation<double> _fadeAnimation;

    @override
    void initState() {
        super.initState();
        _animationController = AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 350),
        );
        _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(parent: _animationController, curve: Curves.linear),
        );
        _animationController.forward();
    }

    @override
    void dispose() {
        _animationController.dispose();
        super.dispose();
    }

    Future<void> _handleRefresh() async {
        _animationController.reset();
        await Future.delayed(const Duration(milliseconds: 200));
        _animationController.forward();
    }
String _formatRupiah(int value) {
    final String raw = value.toString();
    final String formatted = raw.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]}.',
    );
    return 'Rp $formatted';
}

Map<String, dynamic> _parseBerandaData(AsyncSnapshot<DatabaseEvent> snapshot) {
    final result = <String, dynamic>{
        'propertyName': '',
        'thisMonth': 0,
        'lastMonth': 0,
        'totalRooms': 0,
        'occupiedRooms': 0,
        'recent': <Map<String, String>>[],
    };
    if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
        return result;
    }
    final Map<dynamic, dynamic> userData =
        snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

    if (userData['profile'] is Map) {
        final p = userData['profile'] as Map<dynamic, dynamic>;
        result['propertyName'] = (p['property_name'] ?? '').toString();
    }

    if (userData['rooms'] is Map) {
        final rooms = userData['rooms'] as Map<dynamic, dynamic>;
        int total = 0;
        int occupied = 0;
        rooms.forEach((_, v) {
            total++;
            if (v is Map && v['availability_status'] == 'occupied') {
                occupied++;
            }
        });
        result['totalRooms'] = total;
        result['occupiedRooms'] = occupied;
    }

    if (userData['payments'] is Map) {
        final payments = userData['payments'] as Map<dynamic, dynamic>;
        final now = DateTime.now();
        final currentKey = '${now.year}-${now.month}';
        final prevMonth = DateTime(now.year, now.month - 1);
        final prevKey = '${prevMonth.year}-${prevMonth.month}';
        int thisMonth = 0;
        int lastMonth = 0;

        final List<MapEntry<int, Map<String, String>>> recentEntries = [];
payments.forEach((key, v) {
    if (v is! Map) return;
    if (v['is_archived'] == true) return;
    final status = (v['status'] ?? '').toString();
    if (status != 'verified') return;

            final amountStr = (v['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
            final amount = int.tryParse(amountStr) ?? 0;

            final ts = int.tryParse(
                (v['verified_at'] ?? v['timestamp'] ?? '0').toString(),
            ) ?? 0;
            if (ts > 0) {
                final dt = DateTime.fromMillisecondsSinceEpoch(ts);
                final k = '${dt.year}-${dt.month}';
                if (k == currentKey) thisMonth += amount;
                if (k == prevKey) lastMonth += amount;
            }

            final roomName = (v['room_name'] ?? '').toString();
            final tenantName = (v['tenant_name'] ?? v['penyewa'] ?? 'Penyewa').toString();
            final period = (v['payment_period'] ?? '-').toString();

            recentEntries.add(MapEntry(ts, {
                'unit': roomName.isEmpty ? 'Pembayaran' : 'Kamar $roomName',
                'action': 'Pembayaran dari $tenantName',
                'time': period,
                'val': '+${_formatRupiah(amount)}',
            }));
        });

        recentEntries.sort((a, b) => b.key.compareTo(a.key));
        result['thisMonth'] = thisMonth;
        result['lastMonth'] = lastMonth;
        result['recent'] = recentEntries.take(5).map((e) => e.value).toList();
    }

    return result;
}

String _getGreeting() {
    final hour = DateTime.now().hour;
        if (hour < 12) return 'Pagi';
        if (hour < 18) return 'Siang';
        return 'Malam';
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            appBar: AppBar(
                backgroundColor: const Color(0xFFECEFF1),
                elevation: 0,
                scrolledUnderElevation: 0,
                toolbarHeight: 16, 
            ),
            body: StreamBuilder<DatabaseEvent>(
                stream: FirebaseDatabase.instance
                    .ref()
                    .child('users_data/${FirebaseAuth.instance.currentUser?.uid ?? ''}')
                    .onValue,
                builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator(color: Color(0xFF0F766E)),
                        );
                    }

                    Map<String, dynamic> data;
                    try {
                        data = _parseBerandaData(snapshot);
                    } catch (e) {
                        debugPrint('Parse Beranda gagal: $e');
                        data = {
                            'propertyName': '',
                            'thisMonth': 0,
                            'lastMonth': 0,
                            'totalRooms': 0,
                            'occupiedRooms': 0,
                            'recent': <Map<String, String>>[],
                        };
                    }

                    final String propertyName = (data['propertyName'] as String?) ?? '';
                    final int thisMonth = (data['thisMonth'] as int?) ?? 0;
                    final int lastMonth = (data['lastMonth'] as int?) ?? 0;
                    final int totalRooms = (data['totalRooms'] as int?) ?? 0;
                    final int occupiedRooms = (data['occupiedRooms'] as int?) ?? 0;
                    final List<Map<String, String>> recent =
                        (data['recent'] as List<Map<String, String>>?) ?? <Map<String, String>>[];

                    return RefreshIndicator(
                        onRefresh: _handleRefresh,
                        color: const Color(0xFF0F766E),
                        backgroundColor: Colors.white,
                        child: FadeTransition(
                            opacity: _fadeAnimation,
                            child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 32.0),
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        _buildSimpleHeader(propertyName),
                                        const SizedBox(height: 24),
                                        _buildCardWrapper(child: _buildBigTextIncome(thisMonth, lastMonth)),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(child: _buildSimpleProgressOccupancy(totalRooms, occupiedRooms)),
                                        const SizedBox(height: 16),
                                        _buildJumboActionButtons(context),
                                        const SizedBox(height: 24),
                                        _buildCardWrapper(child: _buildCleanActivityLog(recent)),
                                    ],
                                ),
                            ),
                        ),
                    );
                },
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
                border: Border.all(color: const Color(0xFFCFD8DC), width: 1.2),
            ),
            child: child,
        );
    }
Widget _buildSimpleHeader([String propertyName = '']) {
    final subtitle = propertyName.isEmpty
        ? 'Berikut adalah kondisi kos Anda hari ini.'
        : 'Berikut kondisi $propertyName hari ini.';
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Text(
                'Selamat ${_getGreeting()}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w400, color: Color(0xFF0F172A), letterSpacing: -0.4),
            ),
            const SizedBox(height: 4),
            Text(
                subtitle,
                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w400),
            ),
        ],
    );
}
Widget _buildBigTextIncome([int thisMonth = 0, int lastMonth = 0]) {
    String trendText = 'Belum ada pemasukan bulan ini';
    Color trendColor = const Color(0xFF64748B);
    if (thisMonth > 0) {
        if (lastMonth > 0) {
            final double pct = (thisMonth - lastMonth) / lastMonth * 100;
            if (pct >= 0) {
                trendText = '↑ Naik ${pct.toStringAsFixed(0)}% dari bulan lalu';
                trendColor = const Color(0xFF0F766E);
            } else {
                trendText = '↓ Turun ${pct.abs().toStringAsFixed(0)}% dari bulan lalu';
                trendColor = const Color(0xFFDC2626);
            }
        } else {
            trendText = '↑ Baru bulan ini';
            trendColor = const Color(0xFF0F766E);
        }
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            const Text(
                'Pemasukan Bulan Ini',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: Color(0xFF64748B), letterSpacing: 0.5),
            ),
            const SizedBox(height: 6),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                    _formatRupiah(thisMonth),
                    style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w500, color: Color(0xFF0F766E), letterSpacing: -1.0),
                ),
            ),
            const SizedBox(height: 6),
            Text(
                trendText,
                style: TextStyle(fontSize: 15, color: trendColor, fontWeight: FontWeight.w500),
            ),
        ],
    );
}
Widget _buildSimpleProgressOccupancy([int total = 0, int occupied = 0]) {
    final int kosong = total - occupied;
    final double pct = total > 0 ? occupied / total : 0.0;
    final int pctInt = (pct * 100).round();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                    Text(
                        'Kamar Terisi ($pctInt%)',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF0F172A)),
                    ),
                    Text(
                        '$occupied / $total Unit',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF0F766E)),
                    ),
                ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    value: pct,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0F766E)),
                    minHeight: 10,
                ),
            ),
            const SizedBox(height: 10),
            Text(
                total == 0
                    ? 'Belum ada kamar terdaftar.'
                    : (kosong > 0
                        ? 'Tersisa $kosong unit kamar kosong yang siap disewakan.'
                        : 'Semua kamar sudah terisi.'),
                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w400),
            ),
        ],
    );
}

    Widget _buildJumboActionButtons(BuildContext context) {
        return Row(
            children: [
                Expanded(child: _buildLargeActionTile(Icons.add_box_rounded, 'Catat Kas', const Color(0xFF0F766E), () {
                    // Terkunci aman
                })),
                const SizedBox(width: 14),
                Expanded(child: _buildLargeActionTile(Icons.check_circle_rounded, 'Verifikasi', const Color(0xFF1E293B), () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const PembayaranPage()),
                    );
                })),
            ],
        );
    }

    Widget _buildLargeActionTile(IconData icon, String label, Color color, VoidCallback onTap) {
        return ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 20), 
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                    Icon(icon, size: 22, color: Colors.white),
                    const SizedBox(width: 10),
                    Flexible(
                        child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: 0.3),
                        ),
                    ),
                ],
            ),
        );
    }
Widget _buildCleanActivityLog([List<Map<String, String>>? items]) {
    final logs = items ?? <Map<String, String>>[];
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            const Text(
                'Aktivitas Terbaru',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 16),
            if (logs.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                        'Belum ada aktivitas pembayaran.',
                        style: TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w400),
                    ),
                )
            else
                ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: logs.length,
                    separatorBuilder: (context, index) => const Divider(height: 28, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                        final item = logs[index];
                        final isPlus = (item['val'] ?? '').startsWith('+');
                        return Row(
                            children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(
                                                item['unit'] ?? '',
                                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF0F172A)),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                                '${item['action'] ?? ''} • ${item['time'] ?? ''}',
                                                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w400),
                                            ),
                                        ],
                                    ),
                                ),
                                Text(
                                    item['val'] ?? '',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: isPlus ? const Color(0xFF0F766E) : const Color(0xFF0F172A),
                                    ),
                                ),
                            ],
                        );
                    },
                ),
        ],
    );
}
}
