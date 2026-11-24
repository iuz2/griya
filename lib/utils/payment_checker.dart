import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import 'period.dart';

/// Cek apakah ada payment `verified` (not archived) untuk `roomId` yang
/// periodenya OVERLAP dengan `newPeriod`.
///
/// Return `paymentId` existing kalau ada konflik, atau `null` kalau aman.
/// Dipakai sebelum mencatat/verifikasi payment baru, untuk mencegah
/// double-entry dari web + app.
///
/// Contoh overlap:
///   - existing "Oktober 2026 (3 Bulan)" vs new "November 2026" → KONFLIK
///   - existing "Oktober 2026" vs new "Oktober 2026" → KONFLIK
///   - existing "Oktober 2026" vs new "November 2026" → AMAN
/// Hitung ulang `rooms/{roomId}/last_paid_period` dari payment aktif
/// (verified + not archived). Set ke periode terjauh, atau "" kalau kosong.
Future<void> recalcLastPaidPeriod({
    required String uid,
    required String roomId,
}) async {
    if (uid.isEmpty || roomId.isEmpty) return;
    try {
        final snap = await FirebaseDatabase.instance
            .ref('users_data/$uid/payments')
            .orderByChild('room_id')
            .equalTo(roomId)
            .get();
        int maxAbs = 0;
        if (snap.exists && snap.value != null) {
            final map = snap.value as Map<dynamic, dynamic>;
            map.forEach((_, val) {
                if (val is! Map) return;
                if (val['is_archived'] == true) return;
                final status = (val['status'] ?? '').toString();
                if (status != 'verified' && status != 'success') return;
                final pStr = (val['payment_period'] ?? '').toString();
                if (pStr.isEmpty) return;
                final start = parsePeriodToAbsMonth(pStr);
                if (start == 0) return;
                final end = start + durationFromPeriod(pStr) - 1;
                if (end > maxAbs) maxAbs = end;
            });
        }
        final newLabel = maxAbs > 0
            ? periodLabelFromKey(periodKey(absMonthToDate(maxAbs)))
            : '';
        await FirebaseDatabase.instance
            .ref('users_data/$uid/rooms/$roomId/last_paid_period')
            .set(newLabel);
            } catch (e) {
            debugPrint('[payment_checker] simpan last_paid_period gagal: $e');
            }
}
/// Ambil `public_code` properti dari profile owner.
Future<String> fetchPublicCode(String uid) async {
    if (uid.isEmpty) return '';
    try {
        final snap = await FirebaseDatabase.instance
            .ref('users_data/$uid/profile/public_code').get();
        return snap.exists ? (snap.value ?? '').toString() : '';
    } catch (_) {
        return '';
    }
}

/// Stream jumlah pembayaran web yang menunggu verifikasi.
Stream<int> watchPendingCount(String publicCode) {
    if (publicCode.isEmpty) return Stream.value(0);
    return FirebaseDatabase.instance
        .ref('public_data/$publicCode/incoming_payments')
        .onValue
        .map((event) {
            final raw = event.snapshot.value as Map<dynamic, dynamic>?;
            if (raw == null) return 0;
            int count = 0;
            raw.forEach((_, val) {
                if (val is! Map) return;
                final s = (val['status'] ?? '').toString();
                if (s == 'pending' ||
                    s == 'processing' ||
                    s == 'awaiting_payment' ||
                    s == 'awaiting_verification') {
                    count++;
                }
            });
            return count;
        });
}

/// Stream `room_id` yang punya pembayaran web pending.
Stream<Set<String>> watchPendingRoomIds(String publicCode) {
    if (publicCode.isEmpty) return Stream.value(<String>{});
    return FirebaseDatabase.instance
        .ref('public_data/$publicCode/incoming_payments')
        .onValue
        .map((event) {
            final raw = event.snapshot.value as Map<dynamic, dynamic>?;
            final set = <String>{};
            if (raw == null) return set;
            raw.forEach((_, val) {
                if (val is! Map) return;
                final s = (val['status'] ?? '').toString();
                if (s == 'pending' ||
                    s == 'processing' ||
                    s == 'awaiting_payment' ||
                    s == 'awaiting_verification') {
                    final rid = (val['room_id'] ?? '').toString();
                    if (rid.isNotEmpty) set.add(rid);
                }
            });
            return set;
        });
}

Future<String?> findConflictingPayment({
    required String uid,
    required String roomId,
    required String newPeriod,
}) async {
    if (uid.isEmpty || roomId.isEmpty || newPeriod.isEmpty) return null;
    final newStart = parsePeriodToAbsMonth(newPeriod);
    if (newStart == 0) return null;
    final newEnd = newStart + durationFromPeriod(newPeriod) - 1;

    try {
        final snap = await FirebaseDatabase.instance
            .ref('users_data/$uid/payments')
            .orderByChild('room_id')
            .equalTo(roomId)
            .get();
        if (!snap.exists || snap.value == null) return null;

        final map = snap.value as Map<dynamic, dynamic>;
        String? conflict;
        map.forEach((key, val) {
            if (conflict != null) return;
            if (val is! Map) return;
            if (val['is_archived'] == true) return;
            final status = (val['status'] ?? '').toString();
            if (status != 'verified' && status != 'success') return;
            final existingPeriod = (val['payment_period'] ?? '').toString();
            if (existingPeriod.isEmpty) return;
            final exStart = parsePeriodToAbsMonth(existingPeriod);
            if (exStart == 0) return;
            final exEnd = exStart + durationFromPeriod(existingPeriod) - 1;
            // overlap: [newStart, newEnd] ∩ [exStart, exEnd] ≠ ∅
            if (newStart <= exEnd && exStart <= newEnd) {
                conflict = key.toString();
            }
        });
        return conflict;
    } catch (_) {
        return null;
    }
}
