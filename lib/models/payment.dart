/// Model pembayaran. Bisa berasal dari dua sumber:
///   - `users_data/{uid}/payments/{id}` — sudah diverifikasi owner / gateway
///   - `public_data/{code}/incoming_payments/{id}` — masuk dari web publik
///
/// Field `isFromPublic` membedakan sumber. Field `propertyCode` hanya diisi
/// kalau `isFromPublic == true`, dipakai untuk hapus dari `incoming_payments`
/// saat diverifikasi.
class Payment {
    final String paymentId;
    final String roomId;
    final String roomName;
    final String tenantId;
    final String tenantName;
    final int amount;
    final String period;
    final String status; // "verified" | "rejected" | "pending"
    final String method;
    final String proofUrl;
    final int timestamp;
    final int verifiedAt;
    final bool isArchived;
    final bool isFromPublic;
    final String propertyCode;

    const Payment({
        required this.paymentId,
        required this.roomId,
        required this.roomName,
        required this.tenantId,
        required this.tenantName,
        required this.amount,
        required this.period,
        required this.status,
        required this.method,
        required this.proofUrl,
        required this.timestamp,
        required this.verifiedAt,
        required this.isArchived,
        required this.isFromPublic,
        required this.propertyCode,
    });

    /// Parse dari `payments/{id}` (sudah diverifikasi / dari gateway).
    /// Field lama mungkin tidak konsisten: amount bisa String atau int,
    /// timestamp bisa String atau int. Semua dinormalisasi ke int.
    factory Payment.fromMap(Map<dynamic, dynamic> map, String paymentId) {
        return Payment(
            paymentId: paymentId,
            roomId: map['room_id']?.toString() ?? '',
            roomName: map['room_name']?.toString() ?? '',
            tenantId: map['tenant_id']?.toString() ?? '',
            tenantName: map['tenant_name']?.toString() ?? map['penyewa']?.toString() ?? '',
            amount: _parseAmount(map['amount']),
            period: map['payment_period']?.toString() ?? '',
            status: _normalizeStatus(map['status']?.toString() ?? ''),
            method: map['payment_method']?.toString() ?? 'Tunai',
            proofUrl: map['proof_url']?.toString() ?? '',
            timestamp: _parseTs(map['timestamp']),
            verifiedAt: _parseTs(map['verified_at']) != 0
                ? _parseTs(map['verified_at'])
                : _parseTs(map['timestamp']),
            isArchived: map['is_archived'] == true,
            isFromPublic: false,
            propertyCode: '',
        );
    }

    /// Parse dari `public_data/{code}/incoming_payments/{id}`.
    /// Memerlukan `propertyCode` (public_code properti) untuk keperluan hapus.
    factory Payment.fromPublicMap(
        Map<dynamic, dynamic> map,
        String paymentId,
        String propertyCode,
    ) {
        return Payment(
            paymentId: paymentId,
            roomId: map['room_id']?.toString() ?? '',
            roomName: '',
            tenantId: map['tenant_id']?.toString() ?? '',
            tenantName: map['tenant_name']?.toString() ?? '',
            amount: _parseAmount(map['amount']),
            period: map['payment_period']?.toString() ?? '',
            status: _normalizeStatus(map['status']?.toString() ?? 'pending'),
            method: map['payment_method']?.toString() ?? 'Gateway',
            proofUrl: map['proof_url']?.toString() ?? '',
            timestamp: _parseTs(map['timestamp']),
            verifiedAt: 0,
            isArchived: false,
            isFromPublic: true,
            propertyCode: propertyCode,
        );
    }

    bool get isVerified => status == 'verified';
    bool get isRejected => status == 'rejected';
    bool get isPending => status == 'pending';

    /// Filter berdasarkan periode kalender.
    bool isInPeriod({required String period, required DateTime reference}) {
        final ts = isFromPublic ? timestamp : verifiedAt;
        if (ts <= 0) return false;
        final dt = DateTime.fromMillisecondsSinceEpoch(ts);
        if (period == 'Bulan Ini') {
            return dt.year == reference.year && dt.month == reference.month;
        }
        if (period == 'Bulan Lalu') {
            final prev = DateTime(reference.year, reference.month - 1);
            return dt.year == prev.year && dt.month == prev.month;
        }
        if (period == 'Tahun Ini') {
            return dt.year == reference.year;
        }
        return true;
    }

    /// Timestamp efektif untuk sorting (verifiedAt fallback timestamp).
    int get effectiveTs => verifiedAt != 0 ? verifiedAt : timestamp;

    // ============================================================
    // Parser helper (private)
    // ============================================================

    static int _parseAmount(dynamic v) {
        if (v is int) return v;
        if (v == null) return 0;
        final clean = v.toString().replaceAll(RegExp(r'[^\d]'), '');
        return int.tryParse(clean) ?? 0;
    }

    static int _parseTs(dynamic v) {
        if (v is int) return v;
        return int.tryParse(v?.toString() ?? '0') ?? 0;
    }

    static String _normalizeStatus(String raw) {
        switch (raw) {
            case 'verified':
            case 'success':
                return 'verified';
            case 'cancelled':
            case 'rejected':
                return 'rejected';
            case 'pending':
            case 'processing':
            case 'awaiting_payment':
            case 'awaiting_verification':
                return 'pending';
            default:
                return raw.isEmpty ? 'pending' : raw;
        }
    }
}
