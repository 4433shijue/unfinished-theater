import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

Future<Directory> _directory() async {
  final d = await getApplicationSupportDirectory();
  return Directory('${d.path}/edition_media').create(recursive: true);
}

Future<Uint8List?> mediaRead(String id) async {
  final file = File('${(await _directory()).path}/$id');
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<void> mediaWrite(String id, Uint8List bytes) async {
  final path = '${(await _directory()).path}/$id';
  final file = await File('$path.part').writeAsBytes(bytes, flush: true);
  await file.rename(path);
}

Future<void> mediaDelete(String id) async {
  final file = File('${(await _directory()).path}/$id');
  if (await file.exists()) await file.delete();
}
