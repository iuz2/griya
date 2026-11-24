import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';

class KwitansiDigital extends StatelessWidget {
    final String propertyName;
    final String propertyCode;
    final String paymentId;
    final String tenantName;
    final String roomName;
    final String period;
    final int amount;
    final String method;
    final String status;
    final int verifiedAtMs;
    final String qrData;

    const KwitansiDigital({
        Key? key,
        required this.propertyName,
        required this.propertyCode,
        required this.paymentId,
        required this.tenantName,
        required this.roomName,
        required this.period,
        required this.amount,
        required this.method,
        required this.status,
        required this.verifiedAtMs,
        required this.qrData,
    }) : super(key: key);

    @override
    Widget build(BuildContext context) {
        return Container(
            width: 720,
            color: Colors.white,
            child: Stack(
                children: [
                    Positioned.fill(
                        child: IgnorePointer(
                            child: CustomPaint(
                                painter: _WatermarkPainter(
                                    text: 'DOKUMEN ASLI - $propertyCode',
                                ),
                            ),
                        ),
                    ),
                    Padding(
                        padding: const EdgeInsets.all(40),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Text(
                                                        propertyName.isEmpty ? 'Griya' : propertyName,
                                                        style: const TextStyle(
                                                            fontSize: 22,
                                                            fontWeight: FontWeight.w600,
                                                            color: Color(0xFF1F2937),
                                                        ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    const Text(
                                                        'KWITANSI PEMBAYARAN SEWA',
                                                        style: TextStyle(
                                                            fontSize: 11,
                                                            letterSpacing: 1.5,
                                                            fontWeight: FontWeight.w500,
                                                            color: Color(0xFF6B7280),
                                                        ),
                                                    ),
                                                ],
                                            ),
                                        ),
                                        Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                                color: const Color(0xFF0F766E),
                                                borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                                'LUNAS',
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 1,
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                                const SizedBox(height: 20),
                                Container(height: 1, color: const Color(0xFFE5E7EB)),
                                const SizedBox(height: 24),
                                _row('No. Referensi', _shortRef(paymentId)),
                                const SizedBox(height: 14),
                                _row('Nama Penyewa', tenantName),
                                const SizedBox(height: 14),
                                _row('Unit Kamar', roomName),
                                const SizedBox(height: 14),
                                _row('Periode Sewa', period),
                                const SizedBox(height: 14),
                                _row('Metode Pembayaran', method),
                                const SizedBox(height: 14),
                                _row('Tanggal Verifikasi', _formatDate(verifiedAtMs)),
                                const SizedBox(height: 24),
                                Container(height: 1, color: const Color(0xFFE5E7EB)),
                                const SizedBox(height: 20),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                        const Text(
                                            'JUMLAH DIBAYAR',
                                            style: TextStyle(
                                                fontSize: 11,
                                                letterSpacing: 1.2,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF6B7280),
                                            ),
                                        ),
                                        Text(
                                            _formatRupiah(amount),
                                            style: const TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF111827),
                                            ),
                                        ),
                                    ],
                                ),
                                const SizedBox(height: 24),
                                Container(height: 1, color: const Color(0xFFE5E7EB)),
                                const SizedBox(height: 24),
                                Center(
                                    child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                            border: Border.all(color: const Color(0xFFE5E7EB)),
                                            borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: QrImageView(
                                            data: qrData,
                                            version: QrVersions.auto,
                                            size: 120,
                                            backgroundColor: Colors.white,
                                        ),
                                    ),
                                ),
                                const SizedBox(height: 20),
                                Container(height: 1, color: const Color(0xFFE5E7EB)),
                                const SizedBox(height: 16),
                                const Text(
                                    'Dokumen ini dibuat otomatis oleh sistem Griya dan sah tanpa tanda tangan basah. Simpan sebagai bukti pembayaran resmi.',
                                    style: TextStyle(
                                        fontSize: 10,
                                        height: 1.5,
                                        color: Color(0xFF9CA3AF),
                                    ),
                                    textAlign: TextAlign.center,
                                ),
                            ],
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _row(String label, String value) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                SizedBox(
                    width: 140,
                    child: Text(
                        label,
                        style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7280),
                        ),
                    ),
                ),
                Expanded(
                    child: Text(
                        value,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF111827),
                        ),
                    ),
                ),
            ],
        );
    }

    String _shortRef(String id) {
        if (id.length < 8) return id;
        return '${id.substring(0, 8).toUpperCase()}-${id.substring(id.length - 4).toUpperCase()}';
    }

    String _formatRupiah(int value) {
        final s = value.toString().replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]}.',
        );
        return 'Rp $s';
    }

    String _formatDate(int ms) {
        if (ms <= 0) return '-';
        final d = DateTime.fromMillisecondsSinceEpoch(ms);
        const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        return '${d.day} ${bulan[d.month - 1]} ${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
}

class _WatermarkPainter extends CustomPainter {
    final String text;
    _WatermarkPainter({required this.text});

    @override
    void paint(Canvas canvas, Size size) {
        final tp = TextPainter(
            text: TextSpan(
                text: text,
                style: const TextStyle(
                    color: Color(0xFFE5E7EB),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                ),
            ),
            textDirection: TextDirection.ltr,
        )..layout();

        canvas.save();
        canvas.clipRect(Offset.zero & size);
        canvas.rotate(-0.35);
        for (double y = -size.height * 2; y < size.height * 2; y += 120) {
            for (double x = -size.width * 2; x < size.width * 2; x += 220) {
                tp.paint(canvas, Offset(x, y));
            }
        }
        canvas.restore();
    }

    @override
    bool shouldRepaint(covariant _WatermarkPainter old) => old.text != text;
}

Future<Uint8List?> captureWidgetAsPng(GlobalKey key, {double pixelRatio = 3.0}) async {
    try {
        final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) return null;
        final image = await boundary.toImage(pixelRatio: pixelRatio);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        return byteData?.buffer.asUint8List();
        } catch (e) {
        debugPrint('captureWidgetAsPng gagal: $e');
        return null;
        }
}
