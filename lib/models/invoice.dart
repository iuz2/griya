/// Model data Invoice. Merepresentasikan satu tagihan bulanan per kamar.
/// Key di RTDB: `users_data/{uid}/invoices/{invoice_id}`.
class Invoice {
    final String invoiceId;
    final String roomId;
    final String tenantId;
    final String tenantName;
    final String roomName;
    final String period; // format "YYYY-MM", contoh "2026-10"
    final int amount;
    final String status; // "paid" | "unpaid"
    final int dueDate;   // ms epoch
    final int createdAt; // ms epoch
    final String statusKirim; // "Sudah dikirim" | "Belum dikirim"

    const Invoice({
        required this.invoiceId,
        required this.roomId,
        required this.tenantId,
        required this.tenantName,
        required this.roomName,
        required this.period,
        required this.amount,
        required this.status,
        required this.dueDate,
        required this.createdAt,
        required this.statusKirim,
    });

    /// Parse dari Map RTDB. Aman terhadap field yang tidak ada / tipe beda.
    factory Invoice.fromMap(Map<dynamic, dynamic> map) {
        int parseTs(dynamic v) => int.tryParse(v?.toString() ?? '0') ?? 0;
        int parseAmt(dynamic v) {
            final clean = (v ?? 0).toString().replaceAll(RegExp(r'[^\d]'), '');
            return int.tryParse(clean) ?? 0;
        }
        return Invoice(
            invoiceId: map['invoice_id']?.toString() ?? '',
            roomId: map['room_id']?.toString() ?? '',
            tenantId: map['tenant_id']?.toString() ?? '',
            tenantName: map['tenant_name']?.toString() ?? '-',
            roomName: map['room_name']?.toString() ?? '-',
            period: map['period']?.toString() ?? '',
            amount: parseAmt(map['amount']),
            status: map['status']?.toString() ?? 'unpaid',
            dueDate: parseTs(map['due_date']),
            createdAt: parseTs(map['created_at']),
            statusKirim: map['status_kirim']?.toString() ?? 'Belum dikirim',
        );
    }

    bool get isPaid => status == 'paid';
    bool get isOverdue => !isPaid && dueDate > 0 && DateTime.now().millisecondsSinceEpoch > dueDate;
    bool get isSent => statusKirim == 'Sudah dikirim';

    /// Konversi balik ke Map untuk update parsial (kalau perlu).
    Map<String, dynamic> toMap() => {
        'invoice_id': invoiceId,
        'room_id': roomId,
        'tenant_id': tenantId,
        'tenant_name': tenantName,
        'room_name': roomName,
        'period': period,
        'amount': amount,
        'status': status,
        'due_date': dueDate,
        'created_at': createdAt,
        'status_kirim': statusKirim,
    };
}
