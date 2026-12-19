import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';

Future<void> savePoster(Uint8List bytes) async {
  await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'image/png')],
      fileNameOverrides: ['未完剧场.png']));
}
