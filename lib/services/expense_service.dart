import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../models/expense.dart';

/// Service pengeluaran. Sumber tunggal: `users_data/{uid}/expenses`.
/// Ekspos SEMUA expense termasuk yang is_hidden — filter di halaman.
class ExpenseService {
    final String uid;
    final DatabaseReference _root = FirebaseDatabase.instance.ref();

    ExpenseService({required this.uid});

    final _controller = StreamController<List<Expense>>.broadcast();
    Stream<List<Expense>> get expenses => _controller.stream;

    List<Expense> _current = [];
    List<Expense> get current => _current;

    StreamSubscription<DatabaseEvent>? _sub;

    /// Mulai listener. Panggil sekali di initState.
    void initialize() {
        if (uid.isEmpty) return;
        _sub?.cancel();
        _sub = _root
            .child('users_data/$uid/expenses')
            .onValue
            .listen((event) {
                final raw = (event.snapshot.value as Map<dynamic, dynamic>?) ?? {};
                final list = <Expense>[];
                raw.forEach((key, val) {
                    if (val is Map) {
                        list.add(Expense.fromMap(val, key.toString()));
                    }
                });
                list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                _current = list;
                if (!_controller.isClosed) _controller.add(list);
            });
    }

    /// Sembunyikan pengeluaran dari perhitungan (soft-delete).
    Future<void> hide(Expense expense) async {
        if (uid.isEmpty || expense.expenseId.isEmpty) return;
        try {
            await _root
                .child('users_data/$uid/expenses/${expense.expenseId}')
                .update({
                    'is_hidden': true,
                    'hidden_at': ServerValue.timestamp,
                });
        } catch (e) {
            debugPrint('ExpenseService.hide error: $e');
            rethrow;
        }
    }

    /// Batalkan sembunyikan.
    Future<void> unhide(Expense expense) async {
        if (uid.isEmpty || expense.expenseId.isEmpty) return;
        try {
            await _root
                .child('users_data/$uid/expenses/${expense.expenseId}')
                .update({
                    'is_hidden': false,
                    'hidden_at': null,
                });
        } catch (e) {
            debugPrint('ExpenseService.unhide error: $e');
            rethrow;
        }
    }

    void dispose() {
        _sub?.cancel();
        _controller.close();
    }
}
