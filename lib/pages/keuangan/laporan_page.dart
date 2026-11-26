import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:excel/excel.dart' as xls;
import 'package:share_plus/share_plus.dart';
import '../../models/payment.dart';
import '../../models/expense.dart';
import '../../services/payment_service.dart';
import '../../services/expense_service.dart';
import '../../utils/formatters.dart';

class LaporanPage extends StatefulWidget {
    const LaporanPage({super.key});

    @override
    State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
    String _selectedPeriod = 'Bulan Ini';
    final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final DateTime _now = DateTime.now();

    late final PaymentService _paymentService;
    late final ExpenseService _expenseService;

    StreamSubscription<List<Payment>>? _paymentSub;
    StreamSubscription<List<Expense>>? _expenseSub;

    List<Payment> _payments = [];
    List<Expense> _expenses = [];

    // Kunci Konstanta Warna V4 Modern Teal
    final Color _tealPrimary = const Color(0xFF0F766E);
    final Color _textSlatePrimary = const Color(0xFF0F172A);
    final Color _textSlateMuted = const Color(0xFF64748B);
    final Color _borderSlateLight = const Color(0xFFCFD8DC);

    @override
    void initState() {
        super.initState();
        if (_uid.isEmpty) return;
        _paymentService = PaymentService(uid: _uid);
        _expenseService = ExpenseService(uid: _uid);
        _paymentSub = _paymentService.payments.listen((list) {
            if (mounted) setState(() => _payments = list);
        });
        _expenseSub = _expenseService.expenses.listen((list) {
            if (mounted) setState(() => _expenses = list);
        });
        _paymentService.initialize();
        _expenseService.initialize();
        _roomsSub = FirebaseDatabase.instance
            .ref('users_data/$_uid/rooms')
            .onValue
            .listen((event) {
                final val = event.snapshot.value;
                if (mounted && val is Map) setState(() => _rooms = val);
            });
        }

        @override
        void dispose() {
            _paymentSub?.cancel();
            _expenseSub?.cancel();
            _roomsSub?.cancel();
            if (_uid.isNotEmpty) {
                _paymentService.dispose();
                _expenseService.dispose();
            }
            super.dispose();
        }

    int _totalPemasukan() {
        int total = 0;
        for (final p in _payments) {
            if (p.isArchived) continue;
            if (!p.isInPeriod(period: _selectedPeriod, reference: _now)) continue;
            if (!p.isFromPublic && p.isVerified) total += p.amount;
        }
        return total;
    }

    int _totalPengeluaran() {
        int total = 0;
        for (final e in _expenses) {
            if (e.isHidden) continue;
            if (!e.isInPeriod(_selectedPeriod, _now)) continue;
            total += e.amount;
        }
        return total;
    }

    String get _pemasukan => formatRupiah(_totalPemasukan());
    String get _pengeluaran => formatRupiah(_totalPengeluaran());
    Map<dynamic, dynamic> _rooms = {};
    StreamSubscription<DatabaseEvent>? _roomsSub;

    String get _labaBersih => formatRupiah(_totalPemasukan() - _totalPengeluaran());

    int get _totalRooms => _rooms.length;

    int get _occupiedRooms => _rooms.values.where((r) {
        if (r is! Map) return false;
        if (r['is_occupied'] == true) return true;
        return r['availability_status']?.toString() == 'occupied';
    }).length;

    int get _okupansiPersen {
        if (_totalRooms == 0) return 0;
        return ((_occupiedRooms / _totalRooms) * 100).round();
    }

    String _formatRingkas(int v) {
        if (v <= 0) return '0';
        if (v >= 1000000) {
            final jt = v / 1000000;
            return '${jt.toStringAsFixed(jt >= 10 ? 0 : 1)} Jt';
        }
        if (v >= 1000) return '${(v / 1000).round()} Rb';
        return v.toString();
    }

    List<String> get _insightList {
        final list = <String>[];
        final masuk = _totalPemasukan();
        final keluar = _totalPengeluaran();

        if (masuk == 0 && keluar == 0) {
            list.add('Belum ada transaksi tercatat pada periode ini.');
        }

        // Tren pemasukan bulan ini vs bulan lalu
        final tren = _trenPemasukan;
        if (tren.length >= 2) {
            final now = tren[tren.length - 1];
            final prev = tren[tren.length - 2];
            if (now > 0 && prev > 0) {
                final selisih = ((now - prev) / prev * 100).round();
                if (selisih > 0) {
                    list.add('Pemasukan bulan ini naik $selisih% dibanding bulan lalu.');
                } else if (selisih < 0) {
                    list.add('Pemasukan bulan ini turun ${selisih.abs()}% dibanding bulan lalu.');
                } else {
                    list.add('Pemasukan bulan ini stabil, sama dengan bulan lalu.');
                }
            } else if (now > 0) {
                list.add('Pemasukan bulan ini mulai tercatat kembali.');
            }
        }

        // Kategori pengeluaran terbesar
        final perKategori = <String, int>{};
        for (final e in _expenses) {
            if (e.isHidden) continue;
            if (!e.isInPeriod(_selectedPeriod, _now)) continue;
            perKategori[e.displayCategory] = (perKategori[e.displayCategory] ?? 0) + e.amount;
        }
        if (perKategori.isNotEmpty) {
            final top = perKategori.entries.reduce((a, b) => a.value >= b.value ? a : b);
            list.add('Pengeluaran terbesar: ${top.key} (${formatRupiah(top.value)}).');
        }

        // Rasio pengeluaran
        if (masuk > 0) {
            final rasio = (keluar / masuk * 100).round();
            list.add('Biaya operasional menyerap $rasio% dari pemasukan.');
        }

        // Okupansi
        if (_totalRooms == 0) {
            list.add('Data kamar belum tersedia.');
        } else {
            list.add('Okupansi hunian saat ini $_okupansiPersen% ($_occupiedRooms dari $_totalRooms kamar terisi).');
        }

        return list;
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            backgroundColor: const Color(0xFFECEFF1), 
            body: SafeArea(
                child: RefreshIndicator(
                    onRefresh: () async => setState(() {}),
                    color: _tealPrimary,
                    child: CustomScrollView(
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        slivers: [
                            SliverAppBar(
                                backgroundColor: Colors.white,
                                elevation: 0,
                                scrolledUnderElevation: 0,
                                pinned: false,
                                leading: IconButton(
                                    icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textSlatePrimary, size: 18),
                                    onPressed: () => Navigator.pop(context),
                                ),
                                title: Text(
                                    'Analisis Laporan Kos',
                                    style: TextStyle(color: _textSlatePrimary, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                centerTitle: true,
                            ),

                            SliverAppBar(
                                backgroundColor: const Color(0xFFECEFF1),
                                elevation: 0,
                                scrolledUnderElevation: 0,
                                pinned: true,
                                automaticallyImplyLeading: false,
                                toolbarHeight: 74,
                                title: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                    child: _buildPeriodFilterRow(),
                                ),
                            ),

                            SliverPadding(
                                padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 80.0),
                                sliver: SliverList(
                                    delegate: SliverChildListDelegate([
                                        _buildCardWrapper(child: _buildFinancialSummaryContent()),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(child: _buildChartTrenContent()),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(child: _buildInsightOtomatisContent()),
                                        const SizedBox(height: 16),
                                        _buildCardWrapper(child: _buildExportDocumentMenuHub()),
                                    ]),
                                ),
                            ),
                        ],
                    ),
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

    Widget _buildPeriodFilterRow() {
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                Text(
                    "Buku Laporan",
                    style: TextStyle(fontSize: 16, color: _textSlateMuted, fontWeight: FontWeight.w400),
                ),
                Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderSlateLight, width: 1.2),
                    ),
                    child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                            value: _selectedPeriod,
                            icon: Icon(Icons.arrow_drop_down_rounded, color: _tealPrimary, size: 24),
                            style: TextStyle(color: _tealPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                            onChanged: (String? val) {
                                if (val != null) setState(() => _selectedPeriod = val);
                            },
                            items: <String>['Bulan Ini', 'Bulan Lalu', 'Tahun Ini'].map((String value) {
                                return DropdownMenuItem<String>(value: value, child: Text(value));
                            }).toList(),
                        ),
                    ),
                ),
            ],
        );
    }

    Widget _buildFinancialSummaryContent() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text('Ikhtisar Pembukuan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                const SizedBox(height: 18),
                _buildDataRowItem("Pemasukan Sewa", _pemasukan, _tealPrimary),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Pengeluaran Nota", _pengeluaran, _textSlatePrimary),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                _buildDataRowItem("Laba Bersih Riil", _labaBersih, _tealPrimary),
                const Divider(height: 24, color: Color(0xFFF1F5F9)),
                
                Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Text(
                            "Rasio Hunian Kamar Aktif", 
                            style: TextStyle(fontSize: 15, color: _textSlateMuted, fontWeight: FontWeight.w400),
                        ),
                        const SizedBox(height: 6),
                        Text(
                            "$_occupiedRooms Unit Terisi  •  ${_totalRooms - _occupiedRooms} Unit Kosong ($_okupansiPersen%)", 
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _textSlateMuted),
                        ),
                    ],
                ),
            ],
        );
    }

    Widget _buildDataRowItem(String title, String value, Color valueColor) {
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                Text(title, style: TextStyle(fontSize: 15, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: valueColor)),
            ],
        );
    }

    List<DateTime> get _lastSixMonths {
        final list = <DateTime>[];
        for (int i = 5; i >= 0; i--) {
            list.add(DateTime(_now.year, _now.month - i));
        }
        return list;
    }

    List<int> get _trenPemasukan {
        final list = <int>[];
        for (final m in _lastSixMonths) {
            int total = 0;
            for (final p in _payments) {
                if (p.isArchived) continue;
                if (!p.isFromPublic && !p.isVerified) continue;
                final ts = p.isFromPublic ? p.timestamp : p.verifiedAt;
                if (ts <= 0) continue;
                final dt = DateTime.fromMillisecondsSinceEpoch(ts);
                if (dt.year == m.year && dt.month == m.month) total += p.amount;
            }
            list.add(total);
        }
        return list;
    }

    List<int> get _trenPengeluaran {
        final list = <int>[];
        for (final m in _lastSixMonths) {
            int total = 0;
            for (final e in _expenses) {
                if (e.isHidden || e.timestamp <= 0) continue;
                final dt = DateTime.fromMillisecondsSinceEpoch(e.timestamp);
                if (dt.year == m.year && dt.month == m.month) total += e.amount;
            }
            list.add(total);
        }
        return list;
    }

    int get _maxTren {
        int maxVal = 0;
        for (final v in _trenPemasukan) {
            if (v > maxVal) maxVal = v;
        }
        for (final v in _trenPengeluaran) {
            if (v > maxVal) maxVal = v;
        }
        return maxVal;
    }

    Widget _buildChartTrenContent() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text('Tren Kas 6 Bulan Terakhir', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                const SizedBox(height: 18),
                Row(
                    children: [
                        SizedBox(
                            height: 100,
                            width: 36,
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    _maxTren,
                                    (_maxTren * 2) ~/ 3,
                                    _maxTren ~/ 3,
                                    0,
                                ].map((v) {
                                    return Text(_formatRingkas(v), style: TextStyle(fontSize: 11, color: _textSlateMuted, fontWeight: FontWeight.w400));
                                }).toList(),
                            ),
                        ),
                        Expanded(
                            child: SizedBox(
                                height: 100,
                                child: CustomPaint(
                                    painter: _LineChartPainter(
                                        blueLine: _tealPrimary,
                                        redLine: _textSlatePrimary,
                                        gridColor: const Color(0xFFF1F5F9),
                                        valuesPemasukan: _trenPemasukan,
                                        valuesPengeluaran: _trenPengeluaran,
                                        maxValue: _maxTren,
                                    ),
                                ),
                            ),
                        ),
                    ],
                ),
                const SizedBox(height: 12),
                Padding(
                    padding: const EdgeInsets.only(left: 36.0),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: _lastSixMonths.map((d) {
                            return Text(namaBulan(d.month).substring(0, 3), style: TextStyle(fontSize: 12, color: _textSlateMuted, fontWeight: FontWeight.w400));
                        }).toList(),
                    ),
                ),
                
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12.0),
                    child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),
                Padding(
                    padding: const EdgeInsets.only(left: 36.0),
                    child: Row(
                        children: [
                            _buildLegendItem("Pemasukan", _tealPrimary),
                            const SizedBox(width: 24),
                            _buildLegendItem("Pengeluaran", _textSlatePrimary),
                        ],
                    ),
                ),
            ],
        );
    }

    Widget _buildLegendItem(String label, Color color) {
        return Row(
            children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(
                    label, 
                    style: TextStyle(fontSize: 13, color: _textSlateMuted, fontWeight: FontWeight.w400),
                ),
            ],
        );
    }

    Widget _buildInsightOtomatisContent() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text('Analisis Keuangan Otomatis', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                const SizedBox(height: 16),
                for (int i = 0; i < _insightList.length; i++) ...[
                    _buildInsightRowItem("•", _insightList[i]),
                    if (i < _insightList.length - 1)
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                ],
            ],
        );
    }

    Widget _buildInsightRowItem(String bullet, String text) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(bullet, style: TextStyle(color: _tealPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(
                        text,
                        style: TextStyle(fontSize: 14, color: _textSlatePrimary, fontWeight: FontWeight.w300, height: 1.4),
                    ),
                ),
            ],
        );
    }


    String _csvDate(int ts) {
        if (ts <= 0) return '-';
        final dt = DateTime.fromMillisecondsSinceEpoch(ts);
        final d = dt.day.toString().padLeft(2, '0');
        final m = dt.month.toString().padLeft(2, '0');
        return '$d-$m-${dt.year}';
    }

    Future<void> _exportLaporanExcel() async {
      try {
        final stamp = DateTime.now();
        final paid = _payments
            .where((p) =>
                !p.isArchived &&
                p.isInPeriod(period: _selectedPeriod, reference: _now) &&
                !p.isFromPublic &&
                p.isVerified)
            .toList()
          ..sort((a, b) => a.effectiveTs.compareTo(b.effectiveTs));
        final spent = _expenses
            .where((e) => !e.isHidden && e.isInPeriod(_selectedPeriod, _now))
            .toList();

        final excel = xls.Excel.createExcel();
        final sheet = excel['Laporan'];
        if (excel.sheets.containsKey('Sheet1')) {
          excel.delete('Sheet1');
        }

        final teal = xls.ExcelColor.fromHexString('#0F766E');
        final white = xls.ExcelColor.fromHexString('#FFFFFF');
        final dark = xls.ExcelColor.fromHexString('#0F172A');
        final softTeal = xls.ExcelColor.fromHexString('#CCFBF1');
        final softGreen = xls.ExcelColor.fromHexString('#DCFCE7');
        final lineColor = xls.ExcelColor.fromHexString('#94A3B8');
        final line = xls.Border(
          borderStyle: xls.BorderStyle.Thin,
          borderColorHex: lineColor,
        );

        xls.CellStyle st({
          bool bold = false,
          xls.ExcelColor? bg,
          xls.ExcelColor? fg,
          xls.HorizontalAlign align = xls.HorizontalAlign.Left,
          bool boxed = false,
          xls.NumFormat? num,
        }) {
          return xls.CellStyle(
            bold: bold,
            backgroundColorHex: bg ?? xls.ExcelColor.none,
            fontColorHex: fg ?? dark,
            horizontalAlign: align,
            verticalAlign: xls.VerticalAlign.Center,
            numberFormat: num ?? xls.NumFormat.standard_0,
            leftBorder: boxed ? line : null,
            rightBorder: boxed ? line : null,
            topBorder: boxed ? line : null,
            bottomBorder: boxed ? line : null,
          );
        }

        void put(int col, int row, xls.CellValue val, xls.CellStyle style) {
          final cell = sheet.cell(
            xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
          );
          cell.value = val;
          cell.cellStyle = style;
        }

        void merge(int row, int from, int to) {
          sheet.merge(
            xls.CellIndex.indexByColumnRow(columnIndex: from, rowIndex: row),
            xls.CellIndex.indexByColumnRow(columnIndex: to, rowIndex: row),
          );
        }

        sheet.setColumnWidth(0, 14.0);
        sheet.setColumnWidth(1, 22.0);
        sheet.setColumnWidth(2, 20.0);
        sheet.setColumnWidth(3, 16.0);
        sheet.setColumnWidth(4, 16.0);
        sheet.setColumnWidth(5, 16.0);
        sheet.setColumnWidth(6, 12.0);

        var row = 0;
        put(0, row, xls.TextCellValue('LAPORAN KEUANGAN KOS'),
            st(bold: true, bg: teal, fg: white, align: xls.HorizontalAlign.Center));
        merge(row, 0, 6);
        row++;
        put(0, row, xls.TextCellValue('Periode: $_selectedPeriod'),
            st(align: xls.HorizontalAlign.Center));
        merge(row, 0, 6);
        row++;
        put(0, row, xls.TextCellValue('Dibuat: ${_csvDate(stamp.millisecondsSinceEpoch)}'),
            st(align: xls.HorizontalAlign.Center));
        merge(row, 0, 6);
        row += 2;

        put(0, row, xls.TextCellValue('PEMASUKAN'), st(bold: true, bg: softTeal));
        merge(row, 0, 6);
        row++;
        const masukHeader = ['Tanggal', 'Kamar', 'Penyewa', 'Periode', 'Metode', 'Nominal', 'Status'];
        for (var i = 0; i < masukHeader.length; i++) {
          put(i, row, xls.TextCellValue(masukHeader[i]),
              st(bold: true, bg: teal, fg: white, boxed: true,
                  align: i == 5 ? xls.HorizontalAlign.Right : xls.HorizontalAlign.Center));
        }
        row++;
        var totalMasuk = 0;
        for (final p in paid) {
          totalMasuk += p.amount;
          put(0, row, xls.TextCellValue(_csvDate(p.effectiveTs)),
              st(boxed: true, align: xls.HorizontalAlign.Center));
          put(1, row, xls.TextCellValue(p.roomName), st(boxed: true));
          put(2, row, xls.TextCellValue(p.tenantName), st(boxed: true));
          put(3, row, xls.TextCellValue(p.period),
              st(boxed: true, align: xls.HorizontalAlign.Center));
          put(4, row, xls.TextCellValue(p.method),
              st(boxed: true, align: xls.HorizontalAlign.Center));
          put(5, row, xls.IntCellValue(p.amount),
              st(boxed: true, align: xls.HorizontalAlign.Right, num: xls.NumFormat.standard_3));
          put(6, row, xls.TextCellValue('Lunas'),
              st(boxed: true, align: xls.HorizontalAlign.Center));
          row++;
        }
        put(0, row, xls.TextCellValue('TOTAL PEMASUKAN'),
            st(bold: true, bg: softGreen, boxed: true, align: xls.HorizontalAlign.Right));
        for (var i = 1; i <= 4; i++) {
          put(i, row, xls.TextCellValue(''), st(bg: softGreen, boxed: true));
        }
        put(5, row, xls.IntCellValue(totalMasuk),
            st(bold: true, bg: softGreen, boxed: true,
                align: xls.HorizontalAlign.Right, num: xls.NumFormat.standard_3));
        put(6, row, xls.TextCellValue(''), st(bg: softGreen, boxed: true));
        merge(row, 0, 4);
        row += 2;

        put(0, row, xls.TextCellValue('PENGELUARAN'), st(bold: true, bg: softTeal));
        merge(row, 0, 6);
        row++;
        put(0, row, xls.TextCellValue('Tanggal'),
            st(bold: true, bg: teal, fg: white, boxed: true, align: xls.HorizontalAlign.Center));
        put(1, row, xls.TextCellValue('Keterangan'),
            st(bold: true, bg: teal, fg: white, boxed: true));
        for (var i = 2; i <= 4; i++) {
          put(i, row, xls.TextCellValue(''), st(bg: teal, boxed: true));
        }
        put(5, row, xls.TextCellValue('Nominal'),
            st(bold: true, bg: teal, fg: white, boxed: true, align: xls.HorizontalAlign.Right));
        put(6, row, xls.TextCellValue(''), st(bg: teal, boxed: true));
        merge(row, 1, 4);
        row++;
        var totalKeluar = 0;
        for (final e in spent) {
          totalKeluar += e.amount;
          put(0, row, xls.TextCellValue(e.dateLabel),
              st(boxed: true, align: xls.HorizontalAlign.Center));
          put(1, row, xls.TextCellValue(e.title), st(boxed: true));
          for (var i = 2; i <= 4; i++) {
            put(i, row, xls.TextCellValue(''), st(boxed: true));
          }
          put(5, row, xls.IntCellValue(e.amount),
              st(boxed: true, align: xls.HorizontalAlign.Right, num: xls.NumFormat.standard_3));
          put(6, row, xls.TextCellValue(''), st(boxed: true));
          merge(row, 1, 4);
          row++;
        }
        put(0, row, xls.TextCellValue('TOTAL PENGELUARAN'),
            st(bold: true, bg: softGreen, boxed: true, align: xls.HorizontalAlign.Right));
        for (var i = 1; i <= 4; i++) {
          put(i, row, xls.TextCellValue(''), st(bg: softGreen, boxed: true));
        }
        put(5, row, xls.IntCellValue(totalKeluar),
            st(bold: true, bg: softGreen, boxed: true,
                align: xls.HorizontalAlign.Right, num: xls.NumFormat.standard_3));
        put(6, row, xls.TextCellValue(''), st(bg: softGreen, boxed: true));
        merge(row, 0, 4);
        row += 2;

        put(0, row, xls.TextCellValue('SALDO AKHIR'),
            st(bold: true, bg: teal, fg: white, boxed: true, align: xls.HorizontalAlign.Right));
        for (var i = 1; i <= 4; i++) {
          put(i, row, xls.TextCellValue(''), st(bg: teal, boxed: true));
        }
        put(5, row, xls.IntCellValue(totalMasuk - totalKeluar),
            st(bold: true, bg: teal, fg: white, boxed: true,
                align: xls.HorizontalAlign.Right, num: xls.NumFormat.standard_3));
        put(6, row, xls.TextCellValue(''), st(bg: teal, boxed: true));
        merge(row, 0, 4);

        final data = excel.encode();
        if (data == null) throw StateError('encode kosong');
        final bytes = Uint8List.fromList(data);
        final nama = 'laporan-kos-${stamp.year}'
            '${stamp.month.toString().padLeft(2, '0')}'
            '${stamp.day.toString().padLeft(2, '0')}.xlsx';
        await SharePlus.instance.share(ShareParams(
          files: [
            XFile.fromData(bytes,
                name: nama,
                mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
          ],
          subject: 'Laporan Keuangan Kos - $_selectedPeriod',
          text: 'Laporan keuangan periode $_selectedPeriod',
        ));
      } catch (e) {
        debugPrint('[laporan] ekspor excel gagal: $e');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Gagal membuat berkas ekspor.'), backgroundColor: _tealPrimary),
        );
      }
    }


    Widget _buildExportDocumentMenuHub() {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text('Dokumen Keluar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                const SizedBox(height: 12),
                ListTile(
                    onTap: _exportLaporanExcel,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.description_outlined, color: _tealPrimary, size: 20),
                    title: Text('Ekspor Laporan ke Excel', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: _textSlatePrimary)),
                    subtitle: Text('Unduh berkas spreadsheet pembukuan kos lengkap', style: TextStyle(fontSize: 13, color: _textSlateMuted, fontWeight: FontWeight.w400)),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF94A3B8)),
                ),
            ],
        );
    }
}

class _LineChartPainter extends CustomPainter {
    final Color blueLine;
    final Color redLine;
    final Color gridColor;
    final List<int> valuesPemasukan;
    final List<int> valuesPengeluaran;
    final int maxValue;
    _LineChartPainter({
        required this.blueLine,
        required this.redLine,
        required this.gridColor,
        this.valuesPemasukan = const [],
        this.valuesPengeluaran = const [],
        this.maxValue = 0,
    });

    List<Offset> _pointsFor(List<int> values, Size size) {
        if (values.isEmpty) return const [];
        final safeMax = maxValue <= 0 ? 1 : maxValue;
        final stepX = values.length <= 1 ? size.width : size.width / (values.length - 1);
        return List<Offset>.generate(values.length, (i) {
            final ratio = (values[i] / safeMax).clamp(0.0, 1.0).toDouble();
            return Offset(i * stepX, size.height - (ratio * size.height));
        });
    }

    @override
    void paint(Canvas canvas, Size size) {
        final paintGrid = Paint()
            ..color = gridColor
            ..strokeWidth = 1.0
            ..style = PaintingStyle.stroke;

        canvas.drawLine(const Offset(0, 0), Offset(size.width, 0), paintGrid);
        canvas.drawLine(Offset(0, size.height * 0.33), Offset(size.width, size.height * 0.33), paintGrid);
        canvas.drawLine(Offset(0, size.height * 0.66), Offset(size.width, size.height * 0.66), paintGrid);
        canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), paintGrid);

        final paintBlue = Paint()
            ..color = blueLine
            ..strokeWidth = 2.5
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round;

        final paintRed = Paint()
            ..color = redLine
            ..strokeWidth = 2.5
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round;

        final List<Offset> bluePoints = _pointsFor(valuesPemasukan, size);

        final List<Offset> redPoints = _pointsFor(valuesPengeluaran, size);

        // REVISI MUTLAK: Pemisahan inisialisasi yang legal (bebas error void)
        final pathBlue = Path();
        pathBlue.moveTo(bluePoints[0].dx, bluePoints[0].dy);
        for (int i = 1; i < bluePoints.length; i++) {
            final prev = bluePoints[i - 1];
            final current = bluePoints[i];
            pathBlue.cubicTo((prev.dx + current.dx) / 2, prev.dy, (prev.dx + current.dx) / 2, current.dy, current.dx, current.dy);
        }
        canvas.drawPath(pathBlue, paintBlue);

        final pathRed = Path();
        pathRed.moveTo(redPoints[0].dx, redPoints[0].dy);
        for (int i = 1; i < redPoints.length; i++) {
            final prev = redPoints[i - 1];
            final current = redPoints[i];
            pathRed.cubicTo((prev.dx + current.dx) / 2, prev.dy, (prev.dx + current.dx) / 2, current.dy, current.dx, current.dy);
        }
        canvas.drawPath(pathRed, paintRed);
    }

    @override
    bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
        if (oldDelegate.maxValue != maxValue) return true;
        if (oldDelegate.valuesPemasukan.length != valuesPemasukan.length) return true;
        if (oldDelegate.valuesPengeluaran.length != valuesPengeluaran.length) return true;
        for (int i = 0; i < valuesPemasukan.length; i++) {
            if (oldDelegate.valuesPemasukan[i] != valuesPemasukan[i]) return true;
        }
        for (int i = 0; i < valuesPengeluaran.length; i++) {
            if (oldDelegate.valuesPengeluaran[i] != valuesPengeluaran[i]) return true;
        }
        return false;
    }
}
