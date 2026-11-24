import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../utils/formatters.dart';
import 'dart:async';
import '../keuangan/pembayaran_page.dart';
import '../keuangan/catat_pembayaran_page.dart';
import '../../utils/payment_checker.dart';

class BerandaPage extends StatefulWidget {
    const BerandaPage({super.key});

    @override
    State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
    static const Color _teal = Color(0xFF0F766E);
    static const Color _tealDeep = Color(0xFF115E59);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);

    int _pendingCount = 0;
    StreamSubscription<int>? _pendingSub;

    @override
    void initState() {
        super.initState();
        _bootstrapPending();
    }

    Future<void> _bootstrapPending() async {
        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        if (uid.isEmpty) return;
        final code = await fetchPublicCode(uid);
        if (!mounted) return;
        if (code.isEmpty) return;
        _pendingSub?.cancel();
        _pendingSub = watchPendingCount(code).listen((count) {
            if (mounted) setState(() => _pendingCount = count);
        });
    }

    @override
    void dispose() {
        _pendingSub?.cancel();
        super.dispose();
    }

    Future<void> _handleRefresh() async {
        await Future.delayed(const Duration(milliseconds: 300));
    }

    Map<String, dynamic> _parse(AsyncSnapshot<DatabaseEvent> snapshot) {
        final result = <String, dynamic>{
            'propertyName': '',
            'thisMonth': 0,
            'lastMonth': 0,
            'totalRooms': 0,
            'occupiedRooms': 0,
            'recent': <Map<String, String>>[],
        };
        final dynamic rawValue = snapshot.data?.snapshot.value;
        if (rawValue is! Map) return result;
        final userData = Map<dynamic, dynamic>.from(rawValue);

        if (userData['profile'] is Map) {
            final p = userData['profile'] as Map<dynamic, dynamic>;
            result['propertyName'] = (p['property_name'] ?? '').toString();
        }

        if (userData['rooms'] is Map) {
            final rooms = userData['rooms'] as Map<dynamic, dynamic>;
            int total = 0, occupied = 0;
            rooms.forEach((_, v) {
                total++;
                if (v is Map && v['availability_status'] == 'occupied') occupied++;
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
            int thisMonth = 0, lastMonth = 0;
            final entries = <MapEntry<int, Map<String, String>>>[];

            payments.forEach((key, v) {
                if (v is! Map) return;
                if (v['is_archived'] == true) return;
                if ((v['status'] ?? '').toString() != 'verified') return;

                final amountStr = (v['amount'] ?? '0').toString().replaceAll(RegExp(r'[^\d]'), '');
                final amount = int.tryParse(amountStr) ?? 0;
                final ts = int.tryParse((v['verified_at'] ?? v['timestamp'] ?? '0').toString()) ?? 0;

                if (ts > 0) {
                    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
                    final k = '${dt.year}-${dt.month}';
                    if (k == currentKey) thisMonth += amount;
                    if (k == prevKey) lastMonth += amount;
                }

                final roomName = (v['room_name'] ?? '').toString();
                final tenantName = (v['tenant_name'] ?? v['penyewa'] ?? 'Penyewa').toString();
                final period = (v['payment_period'] ?? '-').toString();

                entries.add(MapEntry(ts, {
                    'unit': roomName.isEmpty ? 'Pembayaran' : 'Kamar $roomName',
                    'action': tenantName,
                    'time': period,
                    'val': '+${formatRupiah(amount)}',
                }));
            });

            entries.sort((a, b) => b.key.compareTo(a.key));
            result['thisMonth'] = thisMonth;
            result['lastMonth'] = lastMonth;
            result['recent'] = entries.take(5).map((e) => e.value).toList();
        }

        return result;
    }

    String _greeting() {
        final h = DateTime.now().hour;
        if (h < 11) return 'Selamat pagi';
        if (h < 15) return 'Selamat siang';
        if (h < 19) return 'Selamat sore';
        return 'Selamat malam';
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: _bg,
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: FirebaseDatabase.instance
                        .ref()
                        .child('users_data/${FirebaseAuth.instance.currentUser?.uid ?? ''}')
                        .onValue,
                    builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: _teal));
                        }

                        Map<String, dynamic> data;
                        try {
                            data = _parse(snapshot);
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

                        final propertyName = (data['propertyName'] as String?) ?? '';
                        final thisMonth = (data['thisMonth'] as int?) ?? 0;
                        final lastMonth = (data['lastMonth'] as int?) ?? 0;
                        final totalRooms = (data['totalRooms'] as int?) ?? 0;
                        final occupiedRooms = (data['occupiedRooms'] as int?) ?? 0;
                        final recent = (data['recent'] as List<Map<String, String>>?) ?? [];

                        return RefreshIndicator(
                            onRefresh: _handleRefresh,
                            color: _teal,
                            backgroundColor: Colors.white,
                            child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        _header(propertyName, thisMonth, lastMonth),
                                        const SizedBox(height: 14),
                                        _occupancyCard(totalRooms, occupiedRooms),
                                        const SizedBox(height: 14),
                                        _actions(context),
                                        const SizedBox(height: 14),
                                        _activityCard(recent),
                                    ],
                                ),
                            ),
                        );
                    },
                ),
            ),
        );
    }

    Widget _header(String propertyName, int thisMonth, int lastMonth) {
        String trend = '';
        Color trendColor = Colors.white70;
        if (thisMonth == 0) {
            trend = 'Belum ada pemasukan bulan ini';
        } else if (lastMonth > 0) {
            final pct = ((thisMonth - lastMonth) / lastMonth * 100).round();
            if (pct >= 0) {
                trend = 'Naik $pct% dari bulan lalu';
            } else {
                trend = 'Turun ${pct.abs()}% dari bulan lalu';
                trendColor = const Color(0xFFFCA5A5);
            }
        } else {
            trend = 'Baru bulan ini';
        }

        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [_teal, _tealDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(_greeting(),
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 2),
                    Text(
                        propertyName.isEmpty ? 'Kos Anda' : propertyName,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: -0.2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 20),
                    Text('Pemasukan bulan ini',
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.7))),
                    const SizedBox(height: 4),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                            formatRupiah(thisMonth),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -0.5),
                        ),
                    ),
                    const SizedBox(height: 6),
                    Text(trend, style: TextStyle(fontSize: 12, color: trendColor)),
                ],
            ),
        );
    }

    Widget _occupancyCard(int total, int occupied) {
        final kosong = total - occupied;
        final pct = total > 0 ? occupied / total : 0.0;
        return _card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                            const Text('Kamar terisi',
                                style: TextStyle(fontSize: 13, color: _textMuted)),
                            Text('$occupied dari $total unit',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _text)),
                        ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: const Color(0xFFF3F4F6),
                            valueColor: const AlwaysStoppedAnimation<Color>(_teal),
                            minHeight: 6,
                        ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                        total == 0
                            ? 'Belum ada kamar terdaftar.'
                            : (kosong > 0
                                ? '$kosong kamar kosong siap disewakan.'
                                : 'Semua kamar terisi.'),
                        style: const TextStyle(fontSize: 12, color: _textMuted),
                    ),
                ],
            ),
        );
    }

    Widget _actions(BuildContext context) {
        return Row(
            children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => const CatatPembayaranPage(kamar: {}))),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Catat pembayaran'),
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            foregroundColor: _teal,
                            side: const BorderSide(color: Color(0xFFE5E7EB)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                    ),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: ElevatedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => const PembayaranPage())),
                        style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: _teal,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                const Icon(Icons.verified_outlined, size: 18),
                                const SizedBox(width: 6),
                                const Text('Verifikasi',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                if (_pendingCount > 0) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFDC2626),
                                            borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                            '$_pendingCount',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                                        ),
                                    ),
                                ],
                            ],
                        ),
                    ),
                ),
            ],
        );
    }

    Widget _activityCard(List<Map<String, String>> items) {
        return _card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    const Text('Aktivitas terbaru',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _text)),
                    const SizedBox(height: 12),
                    if (items.isEmpty)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                                child: Column(
                                    children: [
                                        Icon(Icons.receipt_long_outlined, size: 32, color: _textMuted.withValues(alpha: 0.5)),
                                        const SizedBox(height: 8),
                                        const Text('Belum ada aktivitas.',
                                            style: TextStyle(fontSize: 13, color: _textMuted)),
                                    ],
                                ),
                            ),
                        )
                    else
                        ...items.asMap().entries.map((entry) {
                            final i = entry.key;
                            final item = entry.value;
                            final isPlus = (item['val'] ?? '').startsWith('+');
                            return Column(
                                children: [
                                    if (i > 0)
                                        const Padding(
                                            padding: EdgeInsets.symmetric(vertical: 10),
                                            child: Divider(height: 1, color: _border),
                                        ),
                                    Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                        Text(item['unit'] ?? '-',
                                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _textBody),
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis),
                                                        const SizedBox(height: 2),
                                                        Text('${item['action'] ?? ''} · ${item['time'] ?? ''}',
                                                            style: const TextStyle(fontSize: 12, color: _textMuted),
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis),
                                                    ],
                                                ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(item['val'] ?? '',
                                                style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: isPlus ? _teal : _textBody,
                                                )),
                                        ],
                                    ),
                                ],
                            );
                        }),
                ],
            ),
        );
    }

    Widget _card({required Widget child}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
            ),
            child: child,
        );
    }
}
