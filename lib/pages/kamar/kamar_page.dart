import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../utils/formatters.dart';
import 'detail_kamar_page.dart';
import 'setup_kamar_page.dart';

class KamarPage extends StatefulWidget {
    const KamarPage({super.key});

    @override
    State<KamarPage> createState() => _KamarPageState();
}

class _KamarPageState extends State<KamarPage> {
    final TextEditingController _searchController = TextEditingController();
    final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    String _selectedFilter = 'Semua';
    String _searchQuery = '';
    bool _isSearchVisible = false;

    static const Color _teal = Color(0xFF0F766E);
    static const Color _tealDeep = Color(0xFF115E59);
    static const Color _text = Color(0xFF111827);
    static const Color _textBody = Color(0xFF1F2937);
    static const Color _textMuted = Color(0xFF6B7280);
    static const Color _border = Color(0xFFE5E7EB);
    static const Color _bg = Color(0xFFECEFF1);
    static const Color _amber = Color(0xFFD97706);

    @override
    void dispose() {
        _searchController.dispose();
        super.dispose();
    }

    @override
    Widget build(BuildContext context) {
        final query = FirebaseDatabase.instance.ref('users_data/$_currentUid/rooms');

        return Scaffold(
            backgroundColor: _bg,
            body: SafeArea(
                child: StreamBuilder<DatabaseEvent>(
                    stream: query.onValue,
                    builder: (context, snapshot) {
                        final rooms = _parseRooms(snapshot);

                        if (snapshot.connectionState == ConnectionState.waiting && rooms.isEmpty) {
                            return const Center(child: CircularProgressIndicator(color: _teal));
                        }

                        final filtered = _filter(rooms);
                        final total = rooms.length;
                        final terisi = rooms.where((r) => r['status'] == 'Terisi' || r['status'] == 'Menunggak').length;
                        final kosong = rooms.where((r) => r['status'] == 'Kosong').length;

                        return CustomScrollView(
                            physics: const BouncingScrollPhysics(),
                            slivers: [
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                                        child: _header(total, terisi, kosong),
                                    ),
                                ),
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                        child: Row(
                                            children: [
                                                Expanded(child: _searchField()),
                                                const SizedBox(width: 8),
                                                _iconButton(
                                                    icon: Icons.search_rounded,
                                                    active: _isSearchVisible,
                                                    onTap: () {
                                                        setState(() {
                                                            _isSearchVisible = !_isSearchVisible;
                                                            if (!_isSearchVisible) {
                                                                _searchController.clear();
                                                                _searchQuery = '';
                                                            }
                                                        });
                                                    },
                                                ),
                                            ],
                                        ),
                                    ),
                                ),
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                        child: _filterChips(),
                                    ),
                                ),
                                filtered.isEmpty
                                    ? SliverToBoxAdapter(child: _emptyState())
                                    : SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                                        sliver: SliverList(
                                            delegate: SliverChildBuilderDelegate(
                                                (context, i) => _card(filtered[i]),
                                                childCount: filtered.length,
                                            ),
                                        ),
                                    ),
                            ],
                        );
                    },
                ),
            ),
            floatingActionButton: FloatingActionButton.extended(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SetupKamarPage())),
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                elevation: 2,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Kamar Baru',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
        );
    }

    List<Map<String, dynamic>> _parseRooms(AsyncSnapshot<DatabaseEvent> snap) {
        final list = <Map<String, dynamic>>[];
        if (!snap.hasData || snap.data!.snapshot.value == null) return list;
        final raw = snap.data!.snapshot.value as Map<dynamic, dynamic>;
        raw.forEach((key, val) {
            if (val is! Map) return;
            final occupied = val['availability_status'] == 'occupied';
            final pending = val['has_pending'] == true;
            String status = 'Kosong';
            if (occupied && pending) {
                status = 'Menunggak';
            } else if (occupied) {
                status = 'Terisi';
            }
            list.add({
                'id': val['room_id']?.toString() ?? key.toString(),
                'nomor': val['room_name']?.toString() ?? '-',
                'status': status,
                'harga': int.tryParse((val['price'] ?? 0).toString()) ?? 0,
                'tipe': val['room_type']?.toString() ?? 'Standard',
            });
        });
        list.sort((a, b) => _naturalCompare(a['nomor'] as String, b['nomor'] as String));
        return list;
    }

    int _naturalCompare(String a, String b) {
        final re = RegExp(r'(\d+)|(\D+)');
        final ma = re.allMatches(a).toList();
        final mb = re.allMatches(b).toList();
        final n = ma.length < mb.length ? ma.length : mb.length;
        for (var i = 0; i < n; i++) {
            final va = ma[i].group(0)!;
            final vb = mb[i].group(0)!;
            final na = int.tryParse(va);
            final nb = int.tryParse(vb);
            if (na != null && nb != null) {
                if (na != nb) return na.compareTo(nb);
            } else {
                final c = va.toLowerCase().compareTo(vb.toLowerCase());
                if (c != 0) return c;
            }
        }
        return ma.length.compareTo(mb.length);
    }

    List<Map<String, dynamic>> _filter(List<Map<String, dynamic>> rooms) {
        return rooms.where((r) {
            if (_searchQuery.isNotEmpty &&
                !(r['nomor'] as String).toLowerCase().contains(_searchQuery.toLowerCase())) {
                return false;
            }
            if (_selectedFilter == 'Semua') return true;
            if (_selectedFilter == 'Terisi') return r['status'] == 'Terisi' || r['status'] == 'Menunggak';
            if (_selectedFilter == 'Belum Bayar') return r['status'] == 'Menunggak';
            return r['status'] == _selectedFilter;
        }).toList();
    }

    Widget _header(int total, int terisi, int kosong) {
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
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    const Text('Kamar',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: -0.2)),
                    const SizedBox(height: 4),
                    Text('$total unit terdaftar',
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 18),
                    Row(
                        children: [
                            _statItem('Terisi', terisi, true),
                            _statDivider(),
                            _statItem('Kosong', kosong, false),
                        ],
                    ),
                ],
            ),
        );
    }

    Widget _statItem(String label, int value, bool filled) {
        return Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text('$value',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(label,
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: filled ? 0.9 : 0.7))),
                ],
            ),
        );
    }
Widget _statDivider() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16),
    height: 36, width: 1, color: Colors.white.withValues(alpha: 0.2),
);

    Widget _iconButton({required IconData icon, required bool active, required VoidCallback onTap}) {
        return Material(
            color: _isSearchVisible ? _teal : Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _isSearchVisible ? _teal : _border),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 20, color: _isSearchVisible ? Colors.white : _textMuted),
                ),
            ),
        );
    }

    Widget _searchField() {
        if (!_isSearchVisible) {
            return Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _border),
                ),
                alignment: Alignment.centerLeft,
                child: Text(
                    _searchQuery.isEmpty ? 'Cari kamar' : _searchQuery,
                    style: TextStyle(fontSize: 14, color: _searchQuery.isEmpty ? _textMuted : _textBody),
                ),
            );
        }
        return Container(
            height: 44,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border),
            ),
            child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(fontSize: 14, color: _textBody),
                decoration: const InputDecoration(
                    hintText: 'Cari kamar',
                    hintStyle: TextStyle(fontSize: 14, color: _textMuted),
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: _textMuted),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
            ),
        );
    }

    Widget _filterChips() {
        const filters = ['Semua', 'Terisi', 'Kosong', 'Belum Bayar'];
        return SizedBox(
            height: 38,
            child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                itemBuilder: (_, i) {
                    final f = filters[i];
                    final active = _selectedFilter == f;
                    return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Material(
                            color: active ? _teal : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                                onTap: () => setState(() => _selectedFilter = f),
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Center(
                                        child: Text(f,
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                                color: active ? Colors.white : const Color(0xFF4B5563),
                                            )),
                                    ),
                                ),
                            ),
                        ),
                    );
                },
            ),
        );
    }

    Widget _card(Map<String, dynamic> room) {
        final status = room['status'] as String;
        Color statusColor = _textMuted;
        if (status == 'Terisi') statusColor = _teal;
        if (status == 'Menunggak') statusColor = _amber;
        if (status == 'Kosong') statusColor = _textMuted;

        return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => DetailKamarPage(kamar: {
                            'room_id': room['id'],
                            'nomor_kamar': room['nomor'],
                            'status': status,
                            'harga_sewa': room['harga'],
                            'room_type': room['tipe'],
                        }))),
                    child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _border),
                        ),
                        child: Row(
                            children: [
                                Container(
                                    width: 44, height: 44,
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDFA),
                                        borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                        (room['nomor'] as String).isEmpty ? '?' : (room['nomor'] as String).substring(0, 1).toUpperCase(),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _teal),
                                    ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text('Kamar ${room['nomor']}',
                                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _text),
                                                maxLines: 1, overflow: TextOverflow.ellipsis),
                                            const SizedBox(height: 3),
                                            Text('${room['tipe']} · ${formatRupiah(room['harga'])}',
                                                style: const TextStyle(fontSize: 12, color: _textMuted),
                                                maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ],
                                    ),
                                ),
                                const SizedBox(width: 8),
                                Text(status.toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                        letterSpacing: 0.5,
                                    )),
                                const SizedBox(width: 4),
                                const Icon(Icons.chevron_right_rounded, size: 20, color: _textMuted),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _emptyState() {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
            child: Column(
                children: [
                    Icon(Icons.meeting_room_outlined, size: 40, color: _textMuted.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    const Text('Belum ada kamar',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _text)),
                    const SizedBox(height: 4),
                    Text(
                        _searchQuery.isNotEmpty || _selectedFilter != 'Semua'
                            ? 'Coba ubah filter atau kata kunci.'
                            : 'Tambahkan kamar lewat tombol di bawah.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: _textMuted),
                    ),
                    if (_searchQuery.isNotEmpty || _selectedFilter != 'Semua') ...[
                        const SizedBox(height: 12),
                        TextButton(
                            onPressed: () => setState(() {
                                _selectedFilter = 'Semua';
                                _searchController.clear();
                                _searchQuery = '';
                            }),
                            child: const Text('Reset Filter',
                                style: TextStyle(color: _teal, fontWeight: FontWeight.w600)),
                        ),
                    ],
                ],
            ),
        );
    }
}
