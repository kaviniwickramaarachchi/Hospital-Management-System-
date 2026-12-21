import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Saves (or opens in a new tab, for PDFs to print) a file in the browser.
Future<void> saveFile(Uint8List bytes, String filename, String mime, {bool open = false}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  if (open) {
    web.window.open(url, '_blank');
  } else {
    final a = web.HTMLAnchorElement()
      ..href = url
      ..download = filename;
    web.document.body!.append(a);
    a.click();
    a.remove();
  }
  Future.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
