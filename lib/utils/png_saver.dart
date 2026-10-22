import 'dart:typed_data';
import 'png_saver_stub.dart'
    if (dart.library.html) 'png_saver_web.dart'
    if (dart.library.io) 'png_saver_io.dart' as impl;
Future<void> savePng(Uint8List bytes, String filename) {
    return impl.savePngImpl(bytes, filename);
}
Future<void> sharePng(Uint8List bytes, String filename, {String? phone, String? text}) {
    return impl.sharePngImpl(bytes, filename, phone: phone, text: text);
}
