import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../models/payment.dart';

/// Service untuk pembayaran. Menggabungkan dua sumber:
///   - `users_data/{uid}/payments` — sudah verified / rejected
///   - `public_data/{code}/incoming_payments` — masuk dari web publik, masih pending
///
/// Service ini mengekspos SEMUA payment termasuk yang sudah diarsip.
/// Halaman yang butuh filter archived harus melakukannya sendiri —
/// supaya service tetap generik untuk keperluan berbeda.
class PaymentService {
    final String uid;
    final DatabaseReference _root = FirebaseDatabase.instance.ref();

    PaymentService({required this.uid});

    final _controller = StreamController<List<Payment>>.broadcast();
    Stream<List<Payment>> get payments => _controller.stream;

    List<Payment> _current = [];
    List<Payment> get current => _current;

    Map<String, dynamic> _ownerRaw = {};
    Map<String, dynamic> _publicRaw = {};
    String _propertyCode = '';

    StreamSubscription<DatabaseEvent>? _profileSub;
    StreamSubscription<DatabaseEvent>? _ownerSub;
    StreamSubscription<DatabaseEvent>? _publicSub;

    /// Mulai semua listener. Panggil sekali di initState.
    void initialize() {
        if (uid.isEmpty) return;
        _listenProfile();
        _listenOwner();
    }

    // ============================================================
    // MUTASI
    // ============================================================

    /// Verifikasi pembayaran. Untuk public incoming, memindahkan record
    /// ke `payments` + menghapus dari `incoming_payments` secara atomik.
    Future<void> verify(Payment payment) => _changeStatus(payment, 'verified');

    /// Tolak pembayaran. Sama seperti verify, tapi status menjadi rejected.
    Future<void> reject(Payment payment) => _changeStatus(payment, 'rejected');

    Future<void> _changeStatus(Payment payment, String newStatus) async {
        if (uid.isEmpty || payment.paymentId.isEmpty) return;

        if (!payment.isFromPublic) {
            // Owner payment yang sudah ada: cukup update field status.
            try {
                await _root
                    .child('users_data/$uid/payments/${payment.paymentId}')
                    .update({
                        'status': newStatus,
                        'verified_at': ServerValue.timestamp,
                        'verified_by': uid,
                    });
            } catch (e) {
                debugPrint('PaymentService._changeStatus(owner) error: $e');
                rethrow;
            }
            return;
        }
// Public incoming tidak menyimpan tenant_id / tenant_name / room_name.
// Lookup dari rooms/{roomId} dulu. Rules payments mewajibkan tenant_id
// exist di users_data/{uid}/tenants/{tenant_id}, dan room_id exist di
// users_data/{uid}/rooms/{room_id}. Tanpa lookup, write akan ditolak.
Map<dynamic, dynamic> room = {};
try {
    final snap = await _root
        .child('users_data/$uid/rooms/${payment.roomId}')
        .get();
    if (snap.exists && snap.value is Map) {
        room = snap.value as Map<dynamic, dynamic>;
    }
} catch (e) {
    debugPrint('PaymentService._changeStatus(public) lookup room error: $e');
    rethrow;
}

final String tenantId = (room['active_tenant_id']?.toString().isNotEmpty ?? false)
    ? room['active_tenant_id'].toString()
    : (room['tenant_id']?.toString() ?? '');
if (tenantId.isEmpty) {
    throw Exception(
        'Kamar ${payment.roomId} belum punya penyewa aktif. '
        'Daftarkan penyewa dulu sebelum verifikasi.',
    );
}

final String tenantName = room['tenant_name']?.toString() ?? '';
final String roomName = room['room_name']?.toString() ?? '';

final batch = <String, dynamic>{
    'users_data/$uid/payments/${payment.paymentId}': {
        'payment_id': payment.paymentId,
        'owner_id': uid,
        'tenant_id': tenantId,
        'room_id': payment.roomId,
        'room_name': roomName,
        'tenant_name': tenantName,
        'amount': payment.amount.toString(),
        'payment_period': payment.period,
        'payment_method': payment.method,
        'proof_url': payment.proofUrl,
        'status': newStatus,
        'timestamp': payment.timestamp.toString(),
        'created_at': payment.timestamp.toString(),
        'created_by': 'public_web',
        'verified_at': ServerValue.timestamp,
        'verified_by': uid,
        'type': 'pemasukan',
        'source': 'public_web',
    },
    'public_data/${payment.propertyCode}/incoming_payments/${payment.paymentId}': null,
};

try {
    await _root.update(batch);
} catch (e) {
    debugPrint('PaymentService._changeStatus(public) error: $e');
    rethrow;
}
    }

    /// Arsipkan pembayaran (soft-delete). Hanya untuk owner payments.
    Future<void> archive(Payment payment) async {
        if (payment.isFromPublic) return;
        try {
            await _root
                .child('users_data/$uid/payments/${payment.paymentId}')
                .update({
                    'is_archived': true,
                    'archived_at': ServerValue.timestamp,
                });
        } catch (e) {
            debugPrint('PaymentService.archive error: $e');
            rethrow;
        }
    }

    /// Batalkan arsip.
    Future<void> unarchive(Payment payment) async {
        if (payment.isFromPublic) return;
        try {
            await _root
                .child('users_data/$uid/payments/${payment.paymentId}')
                .update({
                    'is_archived': false,
                    'archived_at': null,
                });
        } catch (e) {
            debugPrint('PaymentService.unarchive error: $e');
            rethrow;
        }
    }

    // ============================================================
    // LISTENER
    // ============================================================

    void _listenProfile() {
        _profileSub?.cancel();
        _profileSub = _root
            .child('users_data/$uid/profile/public_code')
            .onValue
            .listen((event) {
                final code = event.snapshot.value?.toString() ?? '';
                if (code.isNotEmpty && code != _propertyCode) {
                    _propertyCode = code;
                    _listenPublic();
                }
            });
    }

    void _listenOwner() {
        _ownerSub?.cancel();
        _ownerSub = _root
            .child('users_data/$uid/payments')
            .onValue
            .listen((event) {
                _ownerRaw = Map<String, dynamic>.from(
                    (event.snapshot.value as Map<dynamic, dynamic>?) ?? {},
                );
                _rebuild();
            });
    }

    void _listenPublic() {
        _publicSub?.cancel();
        _publicRaw = {};
        _publicSub = _root
            .child('public_data/$_propertyCode/incoming_payments')
            .onValue
            .listen((event) {
                _publicRaw = Map<String, dynamic>.from(
                    (event.snapshot.value as Map<dynamic, dynamic>?) ?? {},
                );
                _rebuild();
            });
    }

    void _rebuild() {
        final list = <Payment>[];
        _ownerRaw.forEach((key, val) {
            if (val is Map) {
                list.add(Payment.fromMap(val, key.toString()));
            }
        });
        _publicRaw.forEach((key, val) {
            if (val is Map) {
                list.add(Payment.fromPublicMap(val, key.toString(), _propertyCode));
            }
        });
        list.sort((a, b) => b.effectiveTs.compareTo(a.effectiveTs));
        _current = list;
        if (!_controller.isClosed) _controller.add(list);
    }

    void dispose() {
        _profileSub?.cancel();
        _ownerSub?.cancel();
        _publicSub?.cancel();
        _controller.close();
    }
}
