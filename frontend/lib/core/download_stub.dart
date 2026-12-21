import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Android, Windows and other non-web builds: saves the file on the device and opens it
/// with the default app (PDF viewer, spreadsheet app).
Future<void> saveFile(Uint8List bytes, String filename, String mime, {bool open = false}) async {
  Directory? dir;
  try {
    dir = await getDownloadsDirectory();
  } catch (_) {}
  dir ??= await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}$filename');
  await file.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
  await OpenFilex.open(file.path, type: mime);
}
