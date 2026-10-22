import 'dart:typed_data';
Future<void> savePngImpl(Uint8List bytes, String filename) {
    throw UnsupportedError('Platform tidak mendukung simpan PNG');
}
Future<void> sharePngImpl(Uint8List bytes, String filename, {String? phone, String? text}) {
    throw UnsupportedError('Platform tidak mendukung share PNG');
}
