// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';
Future<void> savePngImpl(Uint8List bytes, String filename) async {
    final blob = html.Blob([bytes], 'image/png');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
        ..download = filename
        ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
}
Future<void> sharePngImpl(Uint8List bytes, String filename, {String? phone, String? text}) async {
    if (phone != null && phone.isNotEmpty) {
        final clean = phone.replaceAll(RegExp(r'[^\d]'), '');
        final normalized = clean.startsWith('0') ? '62${clean.substring(1)}' : clean;
        final encoded = text != null ? '?text=${Uri.encodeComponent(text)}' : '';
        html.window.open('https://wa.me/$normalized$encoded', '_blank');
    }
    await savePngImpl(bytes, filename);
}
