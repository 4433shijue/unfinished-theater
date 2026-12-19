import 'dart:typed_data';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<void> savePoster(Uint8List bytes) async {
  final url = web.URL.createObjectURL(
      web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/png')));
  web.HTMLAnchorElement()
    ..href = url
    ..download = '未完剧场.png'
    ..click();
  Future.delayed(
      const Duration(seconds: 10), () => web.URL.revokeObjectURL(url));
}
