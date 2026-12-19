import 'dart:typed_data';
import 'package:idb_shim/idb_browser.dart';

final _db = idbFactoryBrowser.open('wwjc-edition-media',
    version: 1,
    onUpgradeNeeded: (event) => event.database.createObjectStore('files'));
Future<Uint8List?> mediaRead(String id) async {
  final value = await (await _db)
      .transaction('files', 'readonly')
      .objectStore('files')
      .getObject(id);
  if (value is ByteBuffer) return value.asUint8List();
  return value as Uint8List?;
}

Future<void> mediaWrite(String id, Uint8List bytes) async {
  final tx = (await _db).transaction('files', 'readwrite');
  await tx.objectStore('files').put(bytes, id);
  await tx.completed;
}

Future<void> mediaDelete(String id) async {
  final tx = (await _db).transaction('files', 'readwrite');
  await tx.objectStore('files').delete(id);
  await tx.completed;
}
