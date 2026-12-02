import 'dart:async';
import 'dart:html';
import 'dart:typed_data';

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

Future<PickedAttachment?> pickAttachment() {
  final completer = Completer<PickedAttachment?>();
  final input = FileUploadInputElement()
    ..accept = '.jpg,.jpeg,.png,.webp,.pdf,.doc,.docx,.xls,.xlsx,.txt,image/*'
    ..multiple = false;
  var completed = false;

  void finish(PickedAttachment? value) {
    if (completed) return;
    completed = true;
    input.remove();
    completer.complete(value);
  }

  input.onChange.listen((_) {
    final file = input.files?.first;
    if (file == null) return finish(null);
    if (file.size > 20 * 1024 * 1024) {
      finish(null);
      return;
    }
    final reader = FileReader();
    reader.onError.listen((_) => finish(null));
    reader.onLoad.listen((_) {
      final result = reader.result;
      if (result is ByteBuffer) {
        finish(
          PickedAttachment(
            name: file.name,
            bytes: result.asUint8List(),
            contentType: file.type.isEmpty
                ? 'application/octet-stream'
                : file.type,
          ),
        );
      } else if (result is Uint8List) {
        finish(
          PickedAttachment(
            name: file.name,
            bytes: result,
            contentType: file.type.isEmpty
                ? 'application/octet-stream'
                : file.type,
          ),
        );
      } else {
        finish(null);
      }
    });
    reader.readAsArrayBuffer(file);
  });

  document.body?.append(input);
  input.click();
  return completer.future;
}
