import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes downloaded bytes (PDF receipt / CSV report) to a temporary file and opens
/// the native share/export sheet.
Future<void> shareExportedFile({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  if (kIsWeb) {
    throw UnsupportedError('File saving is supported on mobile/desktop builds.');
  }
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType, name: filename)],
      text: filename,
    ),
  );
}
