import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Service untuk mirror rooms dari `users_data/{uid}/rooms` ke
/// `public_data/{publicCode}/rooms`.
///
/// Web publik (griya.biz.id) query ke `public_data/{code}/rooms` untuk
/// daftar kamar. App harus menjaga node ini tetap sinkron.
///
/// Field yang di-mirror (AMAN untuk publik):
///   - room_id, room_name, price
///   - is_occupied (dari availability_status == 'occupied')
///   - last_paid_period
///
/// Field yang TIDAK di-mirror (privasi):
///   - tenant_name, tenant_phone, tenant_address, notes,
///     active_tenant_id, start_date, pending_amount, status_kirim
///
/// Service ini diff-based: hanya write kalau ada perubahan.
class RoomMirrorService {
    final String uid;
    final DatabaseReference _root = FirebaseDatabase.instance.ref();

    RoomMirrorService({required this.uid});

    String _publicCode = '';
    Map<dynamic, dynamic> _roomsRaw = {};
    bool _isSyncing = false;
    bool _needsResync = false;

    StreamSubscription<DatabaseEvent>? _profileSub;
    StreamSubscription<DatabaseEvent>? _roomsSub;

    /// Mulai listener. Panggil sekali di initState.
    void initialize() {
        if (uid.isEmpty) return;
        _listenProfile();
    }

    void _listenProfile() {
        _profileSub?.cancel();
        _profileSub = _root
            .child('users_data/$uid/profile/public_code')
            .onValue
            .listen((event) {
                final code = event.snapshot.value?.toString() ?? '';
                if (code.isEmpty) return;
                if (code != _publicCode) {
                    _publicCode = code;
                    _listenRooms();
                }
            });
    }

    void _listenRooms() {
        _roomsSub?.cancel();
        _roomsSub = _root
            .child('users_data/$uid/rooms')
            .onValue
            .listen((event) {
                _roomsRaw = (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
                _scheduleSync();
            });
    }

    void _scheduleSync() {
        if (_isSyncing) {
            _needsResync = true;
            return;
        }
        Future.microtask(_sync);
    }

    Future<void> _sync() async {
        if (_isSyncing) return;
        if (_publicCode.isEmpty) return;
        if (_roomsRaw.isEmpty) return;
        _isSyncing = true;

        try {
            final targetPath = 'public_data/$_publicCode/rooms';
            DataSnapshot? currentSnap;
            try {
                currentSnap = await _root.child(targetPath).get();
            } catch (e) {
                debugPrint('RoomMirrorService: gagal baca public rooms: $e');
                return;
            }

            final currentPublic = (currentSnap.value as Map<dynamic, dynamic>?) ?? {};
            final batch = <String, dynamic>{};

            _roomsRaw.forEach((key, val) {
                if (val is! Map) return;
                final roomId = key.toString();
                final mapped = _mapRoom(val);
                final existing = currentPublic[roomId];
                if (!_isEqual(mapped, existing)) {
                    batch['$targetPath/$roomId'] = mapped;
                }
            });

            currentPublic.forEach((key, _) {
                final roomId = key.toString();
                if (!_roomsRaw.containsKey(roomId)) {
                    batch['$targetPath/$roomId'] = null;
                }
            });

            if (batch.isEmpty) return;
            await _root.update(batch);
        } catch (e) {
            debugPrint('RoomMirrorService._sync error: $e');
        } finally {
            _isSyncing = false;
            if (_needsResync) {
                _needsResync = false;
                _scheduleSync();
            }
        }
    }

    Map<String, dynamic> _mapRoom(Map<dynamic, dynamic> raw) {
        final status = raw['availability_status']?.toString() ?? 'empty';
        return {
            'room_id': raw['room_id']?.toString() ?? '',
            'room_name': raw['room_name']?.toString() ?? '',
            'price': raw['price'] ?? 0,
            'is_occupied': status == 'occupied',
            'last_paid_period': raw['last_paid_period']?.toString() ?? '',
        };
    }

    bool _isEqual(Map<String, dynamic> a, dynamic b) {
        if (b is! Map) return false;
        return a['room_id'] == b['room_id']?.toString() &&
            a['room_name'] == b['room_name']?.toString() &&
            a['price'].toString() == (b['price'] ?? 0).toString() &&
            a['is_occupied'] == (b['is_occupied'] == true) &&
            a['last_paid_period'] == (b['last_paid_period']?.toString() ?? '');
    }

    void dispose() {
        _profileSub?.cancel();
        _roomsSub?.cancel();
    }
}
