import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/room_mirror_service.dart';
import 'pages/beranda/beranda_page.dart';
import 'pages/kamar/kamar_page.dart';
import 'pages/keuangan/keuangan_page.dart';
import 'pages/pengaturan/lainnya_page.dart';
import 'pages/auth/login_page.dart';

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
            localizationsDelegates: const [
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
    late final RoomMirrorService _roomMirror;

    static const List<Widget> _pages = [
        BerandaPage(),
        KamarPage(),
        KeuanganPage(),
        LainnyaPage(),
    ];
@override
void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _roomMirror = RoomMirrorService(uid: uid);
    _roomMirror.initialize();
}

@override
void dispose() {
    _roomMirror.dispose();
    super.dispose();
}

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
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE5E7EB), width: 1)),
                ),
                child: BottomNavigationBar(
                    currentIndex: _selectedIndex,
                    onTap: _onItemTapped,
                    backgroundColor: Colors.white,
                    selectedItemColor: const Color(0xFF0F766E),
                    unselectedItemColor: const Color(0xFF9CA3AF),
                    type: BottomNavigationBarType.fixed,
                    elevation: 0,
                    selectedFontSize: 12,
                    unselectedFontSize: 12,
                    selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
                    unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
                    iconSize: 24,
                    items: const [
                        BottomNavigationBarItem(
                            icon: Icon(Icons.grid_view_outlined),
                            activeIcon: Icon(Icons.grid_view_rounded),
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
                            icon: Icon(Icons.person_outline_rounded),
                            activeIcon: Icon(Icons.person_rounded),
                            label: 'Lainnya',
                        ),
                    ],
                ),
            ),
        );
    }
}
