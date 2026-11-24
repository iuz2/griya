import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/invoice.dart';
import '../utils/period.dart';

/// Semua logic database untuk invoice ada di sini.
/// UI (tagihan_page) cukup listen ke [invoices] dan panggil method public.
///
/// Lifecycle:
///   final service = InvoiceService(uid: FirebaseAuth.instance.currentUser!.uid);
///   service.initialize();
///   service.invoices.listen((list) => setState(...));
///   service.dispose(); // di State.dispose()
class InvoiceService {
    final String uid;
    final DatabaseReference _root = FirebaseDatabase.instance.ref();

    InvoiceService({required this.uid});

    final _controller = StreamController<List<Invoice>>.broadcast();
    Stream<List<Invoice>> get invoices => _controller.stream;

    List<Invoice> _current = [];
    List<Invoice> get currentInvoices => _current;

    Map<String, dynamic> _futureInvoicesRaw = {};
    Map<String, dynamic> _unpaidInvoicesRaw = {};
    Map<dynamic, dynamic> _lastRoomsRaw = {};
    final List<Map<String, dynamic>> _lastPaidPayments = [];
    bool _paymentsLoaded = false;
    bool _invoicesLoaded = false;
    bool _isGenerating = false;

    StreamSubscription<DatabaseEvent>? _paymentsSub;
    StreamSubscription<DatabaseEvent>? _invoicesFutureSub;
    StreamSubscription<DatabaseEvent>? _invoicesUnpaidSub;
    StreamSubscription<DatabaseEvent>? _roomsSub;

    /// Mulai semua listener + trigger generate awal.
    void initialize() {
        if (uid.isEmpty) return;
        _listenPayments();
        _listenInvoices();
        _listenRooms();
    }
Future<void> markAsSent(String invoiceId) async {
    if (invoiceId.isEmpty) return;
    try {
        await _root
            .child('users_data/$uid/invoices/$invoiceId')
            .update({'status_kirim': 'Sudah dikirim'});
            } catch (e) {
            debugPrint('[invoice_service] markAsSent gagal: $e');
            }
}

/// Nomor WhatsApp penyewa untuk kamar tertentu. Return '-' kalau kosong.
String phoneForRoom(String roomId) {
    final raw = _lastRoomsRaw[roomId];
    if (raw is! Map) return '-';
    final phone = raw['tenant_phone']?.toString() ?? '';
    return phone.isEmpty ? '-' : phone;
}

    void dispose() {
        _paymentsSub?.cancel();
        _invoicesFutureSub?.cancel();
        _invoicesUnpaidSub?.cancel();
        _roomsSub?.cancel();
        _controller.close();
    }

    // ============================================================
    // LISTENER
    // ============================================================

    void _listenPayments() {
        _paymentsSub?.cancel();
        _paymentsSub = _root
            .child('users_data/$uid/payments')
            .onValue
            .listen((event) {
                _lastPaidPayments.clear();
                final raw = (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
                raw.forEach((_, val) {
                    if (val is! Map) return;
                    if (val['is_archived'] == true) return;
                    if (val['status'] != 'verified') return;
                    final roomId = val['room_id']?.toString() ?? '';
                    if (roomId.isEmpty) return;
                    final period = val['payment_period']?.toString() ?? '';
                    if (period.isEmpty) return;
                    if (parsePeriodToAbsMonth(period) == 0) return;
                    final ts = int.tryParse(val['verified_at']?.toString() ?? '0') ?? 0;
                    _lastPaidPayments.add({
                        'room_id': roomId,
                        'period': period,
                        'verified_at': ts,
                    });
                });
                _paymentsLoaded = true;
                _scheduleReconcile();
            });
    }

    void _listenInvoices() {
        _invoicesFutureSub?.cancel();
        _invoicesUnpaidSub?.cancel();
        _futureInvoicesRaw = {};
        _unpaidInvoicesRaw = {};

        final String period = periodKey(DateTime.now());

        _invoicesFutureSub = _root
            .child('users_data/$uid/invoices')
            .orderByKey()
            .startAt('${period}_')
            .onValue
            .listen((event) {
                _futureInvoicesRaw =
                    Map<String, dynamic>.from((event.snapshot.value as Map<dynamic, dynamic>?) ?? {});
                _rebuildMerged();
            });

        _invoicesUnpaidSub = _root
            .child('users_data/$uid/invoices')
            .orderByChild('status')
            .equalTo('unpaid')
            .onValue
            .listen((event) {
                _unpaidInvoicesRaw =
                    Map<String, dynamic>.from((event.snapshot.value as Map<dynamic, dynamic>?) ?? {});
                _rebuildMerged();
            });
    }

    void _listenRooms() {
        _roomsSub?.cancel();
        _roomsSub = _root
            .child('users_data/$uid/rooms')
            .onValue
            .listen((event) {
                final raw = event.snapshot.value;
                if (raw is Map) {
                    _lastRoomsRaw = raw;
                }
                _scheduleGenerate();
            });
    }

    // ============================================================
    // MERGE & NOTIFY
    // ============================================================

    void _rebuildMerged() {
        final merged = <String, Map<String, dynamic>>{};
        _unpaidInvoicesRaw.forEach((k, v) {
            if (v is Map) merged[k.toString()] = Map<String, dynamic>.from(v);
        });
        _futureInvoicesRaw.forEach((k, v) {
            if (v is Map) merged[k.toString()] = Map<String, dynamic>.from(v);
        });

        final list = merged.values.map(Invoice.fromMap).toList();
        list.sort((a, b) => b.period.compareTo(a.period));

        _current = list;
        _invoicesLoaded = true;

        if (!_controller.isClosed) _controller.add(list);
        _scheduleReconcile();
    }

    void _scheduleGenerate() {
        Future.microtask(() => _generateIfNeeded());
    }

    void _scheduleReconcile() {
        Future.microtask(() => _reconcile());
    }

    // ============================================================
    // GENERATE
    // ============================================================

    Future<void> _generateIfNeeded() async {
        if (_isGenerating || uid.isEmpty) return;
        if (!_invoicesLoaded) return;
        if (_lastRoomsRaw.isEmpty) return;

        final period = periodKey(DateTime.now());

        final Map<String, Set<String>> paidMonthsByRoom = {};
        for (final p in _lastPaidPayments) {
            final roomId = p['room_id'] as String? ?? '';
            if (roomId.isEmpty) continue;
            final absMonth = parsePeriodToAbsMonth(p['period'] as String? ?? '');
            if (absMonth == 0) continue;
            final count = durationFromPeriod(p['period'] as String? ?? '');
            for (int i = 0; i < count; i++) {
                final pk = periodKey(absMonthToDate(absMonth + i));
                paidMonthsByRoom.putIfAbsent(roomId, () => {}).add(pk);
            }
        }

        final Set<String> allPeriods = {period};
        for (final s in paidMonthsByRoom.values) {
            allPeriods.addAll(s);
        }

        final existingKeys = <String>{
            for (final inv in _current) inv.invoiceId,
        };

        final Map<String, dynamic> batch = {};
        _lastRoomsRaw.forEach((key, val) {
            if (val is! Map) return;
            if (val['availability_status'] != 'occupied') return;
            final roomId = key.toString();
            final paid = paidMonthsByRoom[roomId] ?? const <String>{};
            for (final p in allPeriods) {
                final invKey = '${p}_$roomId';
                if (existingKeys.contains(invKey)) continue;
                batch['users_data/$uid/invoices/$invKey'] = {
                    'invoice_id': invKey,
                    'room_id': roomId,
                    'tenant_id': val['active_tenant_id']?.toString() ?? '',
                    'tenant_name': val['tenant_name']?.toString() ?? '-',
                    'room_name': val['room_name']?.toString() ?? '-',
                    'period': p,
                    'amount': val['price'] ?? 0,
                    'status': paid.contains(p) ? 'paid' : 'unpaid',
                    'due_date': dueDateForPeriod(p),
                    'created_at': ServerValue.timestamp,
                };
            }
        });

        if (batch.isEmpty) return;
        _isGenerating = true;
        try {
            await _root.update(batch);
        } catch (e) {
            debugPrint('[invoice_service] generate batch gagal: $e');
        }
        _isGenerating = false;
        }

        // ============================================================
        // RECONCILE
    // ============================================================

    Future<void> _reconcile() async {
        if (_isGenerating || uid.isEmpty) return;
        if (!_paymentsLoaded || !_invoicesLoaded) return;
        if (_current.isEmpty) return;

        final Map<String, Set<String>> paidPeriodsByRoom = {};
        for (final p in _lastPaidPayments) {
            final roomId = p['room_id'] as String? ?? '';
            if (roomId.isEmpty) continue;
            final absMonth = parsePeriodToAbsMonth(p['period'] as String? ?? '');
            if (absMonth == 0) continue;
            final count = durationFromPeriod(p['period'] as String? ?? '');
            for (int i = 0; i < count; i++) {
                final pk = periodKey(absMonthToDate(absMonth + i));
                paidPeriodsByRoom.putIfAbsent(roomId, () => {}).add(pk);
            }
        }
final Map<String, dynamic> batch = {};
for (final inv in _current) {
    if (inv.invoiceId.isEmpty || inv.roomId.isEmpty || inv.period.isEmpty) continue;

    final paidPeriods = paidPeriodsByRoom[inv.roomId] ?? const <String>{};
    final bool shouldBePaid = paidPeriods.contains(inv.period);
    final bool currentlyPaid = inv.status == 'paid';

    if (shouldBePaid != currentlyPaid) {
        batch['users_data/$uid/invoices/${inv.invoiceId}/status'] =
            shouldBePaid ? 'paid' : 'unpaid';
        batch['users_data/$uid/invoices/${inv.invoiceId}/reconciled_at'] =
            ServerValue.timestamp;
    }
}

        if (batch.isEmpty) return;
        _isGenerating = true;
        try {
            await _root.update(batch);
        } catch (e) {
            debugPrint('[invoice_service] reconcile batch gagal: $e');
        }
        _isGenerating = false;
        }
        }
