import 'dart:convert';
import 'dart:typed_data';

import 'package:web/web.dart';

Future<String?> saveDownloadedFile({
  required String fileName,
  required String contentType,
  required Uint8List bytes,
}) async {
  final anchor = document.createElement('a') as HTMLAnchorElement;
  anchor.href = 'data:$contentType;base64,${base64Encode(bytes)}';
  anchor.download = fileName;
  anchor.style.display = 'none';
  document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  return fileName;
}
