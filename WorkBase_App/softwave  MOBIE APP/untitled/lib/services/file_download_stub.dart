import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

Future<String?> saveDownloadedFile({
  required String fileName,
  required String contentType,
  required Uint8List bytes,
}) => FilePicker.platform.saveFile(fileName: fileName, bytes: bytes);
