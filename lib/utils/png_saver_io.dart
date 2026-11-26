import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';
Future<void> savePngImpl(Uint8List bytes, String filename) async {
    final xFile = XFile.fromData(bytes, mimeType: 'image/png', name: filename);
    await SharePlus.instance.share(
        ShareParams(
            files: [xFile],
            subject: 'Kwitansi Pembayaran',
            text: 'Bukti pembayaran sewa.',
        ),
    );
}
Future<void> sharePngImpl(Uint8List bytes, String filename, {String? phone, String? text}) async {
    final xFile = XFile.fromData(bytes, mimeType: 'image/png', name: filename);
    await SharePlus.instance.share(
        ShareParams(
            files: [xFile],
            subject: 'Kwitansi Pembayaran',
            text: text ?? 'Bukti pembayaran sewa.',
        ),
    );
}
