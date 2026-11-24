import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/confirm_dialog.dart';
import '../../services/invoice_service.dart';
import '../../models/invoice.dart';
import '../../utils/formatters.dart';
import '../../utils/period.dart';
class TagihanPage extends StatefulWidget {
    const TagihanPage({super.key});

    @override
    State<TagihanPage> createState() => _TagihanPageState();
}

class _TagihanPageState extends State<TagihanPage> {
    String _selectedFilter = 'Semua';
    final TextEditingController _searchController = TextEditingController();
    String _searchQuery = '';

    bool _isSearchFieldVisible = false;
    bool _lunasExpanded = false;

    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);

    final Color _statusMenunggu = const Color(0xFFD97706);
    final Color _statusTerlambat = const Color(0xFFDC2626);
    final Color _statusTerkirim = const Color(0xFF059669);

    late final InvoiceService _service;
    StreamSubscription<List<Invoice>>? _invoiceStreamSub;
    List<Invoice> _invoices = [];
    String _dbAutoSavedLink = '';

    @override
    void initState() {
        super.initState();
        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        _service = InvoiceService(uid: uid);
        _invoiceStreamSub = _service.invoices.listen((list) {
            if (mounted) setState(() => _invoices = list);
        });
        _service.initialize();
        _fetchDatabaseSavedLink();
    }

    @override
    void dispose() {
        _invoiceStreamSub?.cancel();
        _service.dispose();
        _searchController.dispose();
        super.dispose();
    }

    Future<void> _fetchDatabaseSavedLink() async {
        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        if (uid.isEmpty) return;
        try {
            final snap = await FirebaseDatabase.instance
                .ref()
                .child('users_data/$uid/generated_links/web_link')
                .get();
            if (snap.exists && snap.value != null) {
                if (mounted) setState(() => _dbAutoSavedLink = snap.value.toString());
                }
                } catch (e) {
                debugPrint('[tagihan] ambil link auto-saved gagal: $e');
                }
                }

    Future<void> _eksekusiKirimNotifikasiWhatsApp(Map<String, dynamic> data, {bool isTeguran = false}) async {
        final String nomorTujuan = (data['telepon'] ?? '').toString();
        if (nomorTujuan.isEmpty || nomorTujuan == '-') {
            _showSnackBar("Nomor WhatsApp penyewa belum diisi.", _statusTerlambat);
            return;
        }

        if (_dbAutoSavedLink.isEmpty) {
            _showSnackBar("Atur link pembayaran dulu di menu Link Bayar Online.", _statusMenunggu);
            return;
        }

        final String linkPembayaran = _dbAutoSavedLink;

        final String templatePesan = !isTeguran
            ? "Halo *${data['penyewa']}*,\n\nBerikut rincian tagihan sewa untuk *${data['kamar']}* periode ${data['tanggal_tagihan']} dengan total *${data['nominal']}*.\n\nKonfirmasi pembayaran melalui:\n$linkPembayaran"
            : "Peringatan Keterlambatan! Halo *${data['penyewa']}*,\n\nTagihan *${data['kamar']}* status saat ini *TERLAMBAT (${data['umur_tagihan']})*.\n\nSegera selesaikan di:\n$linkPembayaran";

        Clipboard.setData(ClipboardData(text: templatePesan));

        final clean = nomorTujuan.replaceAll(RegExp(r'[^\d]'), '');
        final normalized = clean.startsWith('0') ? '62${clean.substring(1)}' : clean;
        final encodedText = Uri.encodeComponent(templatePesan);
        final deepLink = Uri.parse('whatsapp://send?phone=$normalized&text=$encodedText');
        final webLink = Uri.parse('https://wa.me/$normalized?text=$encodedText');

        bool launched = false;
        try {
            launched = await launchUrl(deepLink, mode: LaunchMode.externalApplication);
        } catch (_) {
            launched = false;
        }

        if (!launched) {
            try {
                launched = await launchUrl(webLink, mode: LaunchMode.externalApplication);
            } catch (_) {
                launched = false;
            }
        }

        if (launched) {
            final invId = data['invoice_id']?.toString() ?? '';
            await _service.markAsSent(invId);
        } else {
            _showSnackBar("Pesan sudah disalin. Tempel manual di WhatsApp.", _statusMenunggu);
        }
    }

    void _showSnackBar(String msg, Color color) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: color, duration: const Duration(seconds: 2)),
        );
    }

    void _showDetailBottomSheet(Map<String, dynamic> data) {
        Color badgeColor = _statusMenunggu;
        if (data['status'] == 'Terlambat') badgeColor = _statusTerlambat;
        if (data['status'] == 'Lunas') badgeColor = _statusTerkirim;
        bool isSent = data['status_kirim'] == 'Sudah dikirim';

        showModalBottomSheet(
            context: context,
            backgroundColor: Colors.white,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            builder: (context) {
                return SafeArea(
                    child: Padding(
                        padding: EdgeInsets.only(
                            left: 20, right: 20, top: 20,
                            bottom: MediaQuery.of(context).viewInsets.bottom + 20
                        ),
                        child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                        Text(
                                                            data['penyewa'] ?? '-',
                                                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                                                        ),
                                                        const SizedBox(height: 3),
                                                        Text(
                                                            '${data['kamar']} · ${data['tanggal_tagihan']}',
                                                            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
                                                        ),
                                                    ],
                                                ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                                (data['status'] ?? '').toString().toUpperCase(),
                                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: badgeColor, letterSpacing: 0.5),
                                            ),
                                        ],
                                    ),

                                    const SizedBox(height: 20),
                                    Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF9FAFB),
                                            borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                const Text(
                                                    'Total Tagihan',
                                                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                                ),
                                                const SizedBox(height: 4),
                                                FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment: Alignment.centerLeft,
                                                    child: Text(
                                                        data['nominal'] ?? 'Rp 0',
                                                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                                                    ),
                                                ),
                                            ],
                                        ),
                                    ),
                                    const SizedBox(height: 20),
                                    const Text('Detail', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151), letterSpacing: 0.3)),
                                    const SizedBox(height: 8),
                                    _buildDetailItem('No. WhatsApp', data['telepon'] ?? '-'),
                                    _buildDetailItem('Status Kirim', data['status_kirim'] ?? '-', valueColor: isSent ? _statusTerkirim : _textSlateMuted),
                                    _buildDetailItem('Status Bayar', data['umur_tagihan'] ?? '-', valueColor: badgeColor, isBold: true),

                                    const SizedBox(height: 24),

                                    if (data['status'] == 'Menunggu') ...[
                                        _buildBottomSheetButton(
                                            label: isSent ? 'Kirim Ulang Notifikasi WA' : 'Kirim Tagihan via WhatsApp',
                                            icon: Icons.chat_bubble_outline_rounded,
                                            color: const Color(0xFF25D366),
                                            onPressed: () async {
                                                final confirmed = await showConfirmDialog(
                                                    context,
                                                    title: 'Kirim Tagihan via WhatsApp?',
                                                    message: 'Pesan untuk ${data['penyewa']} (${data['kamar']} - ${data['tanggal_tagihan']}) akan dibuka di WhatsApp.',
                                                    confirmLabel: 'Kirim',
                                                );
                                                if (!confirmed) return;
                                                if (!context.mounted) return;
                                                Navigator.pop(context);
                                                _eksekusiKirimNotifikasiWhatsApp(data, isTeguran: false);
                                            },
                                        ),
                                    ] else if (data['status'] == 'Terlambat') ...[
                                        _buildBottomSheetButton(
                                            label: 'Kirim Teguran Keterlambatan',
                                            icon: Icons.warning_amber_rounded,
                                            color: _statusTerlambat,
                                            onPressed: () async {
                                                final confirmed = await showConfirmDialog(
                                                    context,
                                                    title: 'Kirim Teguran?',
                                                    message: 'Pesan teguran untuk ${data['penyewa']} (${data['kamar']}) akan dibuka di WhatsApp.',
                                                    confirmLabel: 'Kirim',
                                                    tone: ConfirmTone.danger,
                                                );
                                                if (!confirmed) return;
                                                if (!context.mounted) return;
                                                Navigator.pop(context);
                                                _eksekusiKirimNotifikasiWhatsApp(data, isTeguran: true);
                                            },
                                        ),
                                    ],
                                ],
                            ),
                        ),
                    ),
                );
            },
        );
    }

    @override
    Widget build(BuildContext context) {
        List<Map<String, dynamic>> liveTagihanData = [];
        int countMenunggu = 0;
        int countTerlambat = 0;
        int countLunas = 0;

        for (final inv in _invoices) {
            String status;
            String umur;
            if (inv.isPaid) {
                status = 'Lunas';
                umur = 'Sudah dibayar';
                countLunas++;
            } else if (inv.isOverdue) {
                status = 'Terlambat';
                umur = 'Lewat jatuh tempo';
                countTerlambat++;
            } else {
                status = 'Menunggu';
                umur = 'Belum jatuh tempo';
                countMenunggu++;
            }

            liveTagihanData.add({
                'invoice_id': inv.invoiceId,
                'room_id': inv.roomId,
                'period_key': inv.period,
                'kamar': 'Kamar ${inv.roomName}',
                'penyewa': inv.tenantName,
                'nominal': formatRupiah(inv.amount),
                'umur_tagihan': umur,
                'tanggal_tagihan': periodLabelFromKey(inv.period),
                'status': status,
                'status_kirim': inv.statusKirim,
                'telepon': _service.phoneForRoom(inv.roomId),
            });
        }

        liveTagihanData.sort((a, b) {
            final pa = a['period_key']?.toString() ?? '';
            final pb = b['period_key']?.toString() ?? '';
            final cmp = pb.compareTo(pa);
            if (cmp != 0) return cmp;
            return (a['kamar']?.toString() ?? '').compareTo(b['kamar']?.toString() ?? '');
        });

        final filteredList = liveTagihanData.where((item) {
            final matchesFilter = _selectedFilter == 'Semua' || item['status'] == _selectedFilter;
            final matchesSearch = item['kamar']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                                  item['penyewa']!.toLowerCase().contains(_searchQuery.toLowerCase());
            return matchesFilter && matchesSearch;
        }).toList();

        final belumLunas = filteredList.where((i) => i['status'] != 'Lunas').toList();
        final lunasList = filteredList.where((i) => i['status'] == 'Lunas').toList();
        final List<Widget> displayItems = [];

        if (filteredList.isNotEmpty) {
            if (_selectedFilter == 'Semua') {
                displayItems.add(_buildSectionHeader('Belum Bayar', belumLunas.length));
                if (belumLunas.isEmpty) {
                    displayItems.add(_buildEmptySectionMsg('Semua tagihan bulan ini sudah lunas.'));
                } else {
                    displayItems.addAll(belumLunas.map(_buildTagihanCard));
                }
                if (lunasList.isNotEmpty) {
                    displayItems.add(_buildSectionHeader(
                        'Sudah Bayar',
                        lunasList.length,
                        expandable: true,
                        expanded: _lunasExpanded,
                        onTap: () => setState(() => _lunasExpanded = !_lunasExpanded),
                    ));
                    if (_lunasExpanded) {
                        displayItems.addAll(lunasList.map(_buildTagihanCard));
                    }
                }
            } else {
                displayItems.addAll(filteredList.map(_buildTagihanCard));
            }
        }

        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            body: RefreshIndicator(
                onRefresh: () async {
                    await _fetchDatabaseSavedLink();
                },
                color: _tealPrimary,
                backgroundColor: Colors.white,
                child: SafeArea(
                    child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        slivers: [
                            SliverAppBar(
                                backgroundColor: Colors.white,
                                elevation: 0,
                                scrolledUnderElevation: 0,
                                pinned: false,
                                title: Text(
                                    'Tagihan Properti',
                                    style: TextStyle(color: _textSlatePrimary, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                centerTitle: true,
                                actions: [
                                    IconButton(
                                        icon: Icon(Icons.search_rounded, color: _isSearchFieldVisible ? _tealPrimary : _textSlateMuted, size: 22),
                                        onPressed: () => setState(() => _isSearchFieldVisible = !_isSearchFieldVisible),
                                    ),
                                    IconButton(
                                        icon: Icon(Icons.refresh_rounded, color: _textSlateMuted, size: 22),
                                        onPressed: () {
                                            _fetchDatabaseSavedLink();
                                            setState(() {});
                                        },
                                    ),
                                ],
                            ),

                            SliverToBoxAdapter(
                                child: Padding(
                                    padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 4.0),
                                    child: _buildKuantitasOverviewCard(
                                        menunggu: '$countMenunggu',
                                        terlambat: '$countTerlambat',
                                        lunas: '$countLunas',
                                    ),
                                ),
                            ),
                            if (_isSearchFieldVisible)
                                SliverToBoxAdapter(
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 4.0),
                                        child: _buildSearchSection(),
                                    ),
                                ),

                            SliverToBoxAdapter(
                                child: Padding(
                                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 4.0),
                                    child: _buildFilterChipsRow(),
                                ),
                            ),
                            displayItems.isEmpty
                                ? SliverToBoxAdapter(child: _buildEmptyState())
                                : SliverPadding(
                                    padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                    sliver: SliverList(
                                        delegate: SliverChildListDelegate(displayItems),
                                    ),
                                ),
                        ],
                    ),
                ),
            ),
        );
    }

    Widget _buildKuantitasOverviewCard({required String menunggu, required String terlambat, String lunas = '0'}) {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
                children: [
                    _buildStatItem('Menunggu', menunggu, _statusMenunggu),
                    _buildStatDivider(),
                    _buildStatItem('Terlambat', terlambat, _statusTerlambat),
                    _buildStatDivider(),
                    _buildStatItem('Lunas', lunas, _statusTerkirim),
                ],
            ),
        );
    }

    Widget _buildStatItem(String label, String value, Color color) {
        return Expanded(
            child: Column(
                children: [
                    Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: color)),
                    const SizedBox(height: 2),
                    Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                ],
            ),
        );
    }

    Widget _buildStatDivider() {
        return Container(height: 32, width: 1, color: const Color(0xFFE5E7EB));
    }

    Widget _buildSearchSection() {
        return Row(
            children: [
                Expanded(
                    child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderSlateLight, width: 1.2),
                        ),
                        child: TextField(
                            controller: _searchController,
                            style: TextStyle(color: _textSlatePrimary, fontSize: 15, fontWeight: FontWeight.w400),
                            onChanged: (val) {
                                setState(() { _searchQuery = val; });
                            },
                            decoration: InputDecoration(
                                hintText: 'Cari nama penyewa atau kamar...',
                                hintStyle: TextStyle(color: _textSlateMuted.withValues(alpha: 0.5), fontSize: 14),
                                prefixIcon: Icon(Icons.search_rounded, color: _textSlateMuted, size: 20),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(Icons.clear_rounded, color: _textSlateMuted, size: 18),
                                        onPressed: () {
                                            _searchController.clear();
                                            setState(() { _searchQuery = ''; });
                                        },
                                    )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                        ),
                    ),
                ),
                const SizedBox(width: 8),
                IconButton(
                    icon: Icon(Icons.close_rounded, color: _textSlateMuted),
                    onPressed: () {
                        _searchController.clear();
                        setState(() {
                            _searchQuery = '';
                            _isSearchFieldVisible = false;
                        });
                    },
                ),
            ],
        );
    }

    Widget _buildFilterChipsRow() {
        final filters = ['Semua', 'Menunggu', 'Terlambat', 'Lunas'];
        return SizedBox(
            height: 40,
            child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                itemBuilder: (context, index) {
                    final filter = filters[index];
                    final isActive = _selectedFilter == filter;
                    return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Material(
                            color: isActive ? _tealPrimary : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                                onTap: () => setState(() => _selectedFilter = filter),
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Center(
                                        child: Text(
                                            filter,
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                                color: isActive ? Colors.white : const Color(0xFF4B5563),
                                            ),
                                        ),
                                    ),
                                ),
                            ),
                        ),
                    );
                },
            ),
        );
    }

    Widget _buildSectionHeader(String title, int count, {bool expandable = false, bool expanded = false, VoidCallback? onTap}) {
        return Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4, right: 4),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: expandable ? onTap : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                            children: [
                                Expanded(
                                    child: Text(
                                        '$title ($count)',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6B7280), letterSpacing: 0.5),
                                    ),
                                ),
                                if (expandable)
                                    Icon(
                                        expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                        size: 20,
                                        color: const Color(0xFF6B7280),
                                    ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _buildEmptySectionMsg(String msg) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Text(msg, style: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF), fontStyle: FontStyle.italic)),
        );
    }

    Widget _buildTagihanCard(Map<String, dynamic> item) {
        final bool isTerlambat = item['status'] == 'Terlambat';
        final bool isLunas = item['status'] == 'Lunas';
        Color statusColor = _statusMenunggu;
        if (isTerlambat) statusColor = _statusTerlambat;
        if (isLunas) statusColor = _statusTerkirim;
        final bool isSent = item['status_kirim'] == 'Sudah dikirim';

        return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => _showDetailBottomSheet(item),
                    child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(
                                                item['penyewa'] ?? '-',
                                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF111827)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                                children: [
                                                    Flexible(
                                                        child: Text(
                                                            '${item['kamar']} · ${item['tanggal_tagihan']}',
                                                            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                        ),
                                                    ),
                                                    if (isSent) ...[
                                                        const SizedBox(width: 6),
                                                        Icon(Icons.done_all_rounded, size: 13, color: _statusTerkirim.withValues(alpha: 0.7)),
                                                    ],
                                                ],
                                            ),
                                        ],
                                    ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                        Text(
                                            item['nominal'] ?? 'Rp 0',
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                            (item['status'] ?? '').toString().toUpperCase(),
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                                        ),
                                    ],
                                ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _buildDetailItem(String label, String value, {bool isBold = false, Color? valueColor}) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Expanded(
                        flex: 4,
                        child: Text(label, style: TextStyle(fontSize: 14, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                        flex: 5,
                        child: Text(
                            value,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: isBold ? FontWeight.bold : FontWeight.w400,
                                color: valueColor ?? _textSlatePrimary
                            ),
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _buildBottomSheetButton({
        required String label,
        required IconData icon,
        required VoidCallback onPressed,
        Color? color,
        bool outlined = false,
        bool danger = false,
    }) {
        final Color accent = danger ? _statusTerlambat : (color ?? _tealPrimary);
        if (outlined) {
            return SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                    onPressed: onPressed,
                    icon: Icon(icon, size: 18),
                    label: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: accent)),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: BorderSide(color: danger ? accent.withValues(alpha: 0.4) : const Color(0xFFE5E7EB)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                ),
            );
        }
        return SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 18),
                label: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
            ),
        );
    }

    Widget _buildEmptyState() {
        return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 16),
            alignment: Alignment.center,
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                    Icon(Icons.space_dashboard_outlined, size: 44, color: _textSlateMuted.withValues(alpha: 0.3)),
                    const SizedBox(height: 12),
                    Text('Semua bersih & kondusif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                    const SizedBox(height: 4),
                    Text('Tidak ada sisa tunggakan tagihan aktif yang tertinggal.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: _textSlateMuted)),
                    const SizedBox(height: 14),
                    TextButton(
                        onPressed: () {
                            _searchController.clear();
                            setState(() {
                                _searchQuery = '';
                                _selectedFilter = 'Semua';
                            });
                        },
                        child: const Text('Reset Filter', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold)),
                    ),
                ],
            ),
        );
    }
}
