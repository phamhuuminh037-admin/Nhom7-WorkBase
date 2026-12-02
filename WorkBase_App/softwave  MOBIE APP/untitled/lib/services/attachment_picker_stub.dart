import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class PickedAttachment {
  const PickedAttachment({
    required this.name,
    required this.bytes,
    required this.contentType,
  });

  final String name;
  final Uint8List bytes;
  final String contentType;
}

Future<PickedAttachment?> pickAttachment() async {
  final result = await FilePicker.platform.pickFiles(
    withData: true,
    allowMultiple: false,
  );
  final file = result?.files.single;
  if (file?.bytes == null) return null;
  return PickedAttachment(
    name: file!.name,
    bytes: file.bytes!,
    contentType: file.extension == null
        ? 'application/octet-stream'
        : 'application/${file.extension}',
  );
}
