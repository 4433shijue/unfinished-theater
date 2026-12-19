import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_roleplay_chat/models/edition.dart';
import 'package:ai_roleplay_chat/models/npc_profile.dart';
import 'package:ai_roleplay_chat/models/save_envelope.dart';
import 'package:ai_roleplay_chat/screens/edition/library.dart';
import 'package:flutter/services.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'story_workflow_test.dart' as fixtures;

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reading limits, alternate modes and branch isolation', () {
    final lib = StoryCollection().change('world', {'favorite': true}).change(
        '@reader', {'size': 100, 'bubbles': true});
    expect(lib.world('world').favorite, isTrue);
    expect(lib.world('if').favorite, isFalse);
    expect(lib.reading.size, 26);
    expect(lib.reading.novel, isFalse);
    expect(lib.subset({'if'}).data.containsKey('world'), isFalse);
  });
  test('all built in skin assets exist', () async {
    const names = [
      'sakura',
      'sunset',
      'daybreak',
      'mint',
      'moon_lemon',
      'forest_berry',
      'april_fools',
      'cthulhu',
      'rift_relay',
      'flower_not_flower',
      'mechanical_city',
      'rain_radio',
      'sky_pasture',
      'vinyl_memories'
    ];
    for (final n in names) {
      for (final file in [
        editionArt(n),
        for (int i = 0; i <= 9; i++) editionArt(n, i)
      ]) {
        expect(file, contains(n));
        expect((await rootBundle.load(file)).lengthInBytes, greaterThan(2048));
      }
    }
  });
  test('voice output is a PCM WAV and attachment never enters model input', () {
    final bytes = wavFromPcm(Uint8List(1600));
    expect(ascii.decode(bytes.take(4).toList()), 'RIFF');
    expect(ByteData.sublistView(bytes).getUint32(40, Endian.little), 1600);
    final m = NpcChatMessage.fromJson(
        {'attachment': 'private.wav', 'content': '一段录音'});
    expect(m.copyWith().toJson()['attachment'], 'private.wav');
    expect(m.modelContent, '一段录音');
  });
  test('ticket is durable, optional and never closes the world', () async {
    final c = await fixtures.fixture(fixtures.ScriptedClient());
    final t = EndingTicket.create(
        name: '剧场',
        note: '下一次',
        title: '黄昏',
        messageId: 'm',
        turns: 4,
        cover: '');
    await c.updateEdition('world', {
      'tickets': [t]
    });
    final archive = await c.exportAllDataArchive();
    await c.updateEdition('world', {'tickets': []});
    expect(await c.importDataArchive(archive, replaceExisting: true), isNull);
    expect(c.edition.world('world').tickets.single['title'], '黄昏');
    expect(await c.queueUserMessage('继续'), isNull);
  });
  test('old v5 archive without collection remains readable', () async {
    final c = await fixtures.fixture(fixtures.ScriptedClient());
    final legacy = SaveEnvelopeCodec.unwrapArchive(
            jsonDecode(await c.exportAllDataArchive()))
        .payload;
    legacy['schemaVersion'] = 5;
    legacy['data'].remove('edition');
    expect(await c.importDataArchive(jsonEncode(legacy), replaceExisting: true),
        isNull);
    expect(c.edition.reading.novel, isTrue);
  });
  test(
      'full media restores bytes in empty storage and rejects invalid file keys',
      () async {
    final paths = PathProviderPlatform.instance;
    final d = await Directory.systemTemp.createTemp('theater-media');
    PathProviderPlatform.instance = _Paths(d.path);
    addTearDown(() async {
      PathProviderPlatform.instance = paths;
      await d.delete(recursive: true);
    });
    final c = await fixtures.fixture(fixtures.ScriptedClient());
    final media =
        await ChatMediaAttachment.save('wav', wavFromPcm(Uint8List(1000)));
    expect(
        await c.queueNpcUserMessage('a', '语音', attachment: media.id), isNull);
    final full = await c.exportMediaArchive();
    expect(full, contains('editionFiles'));
    expect(await c.exportAllDataArchive(), isNot(contains('editionFiles')));
    await StoryCollection.discard([media.id]);
    expect(await media.read(), isNull);
    expect(await c.importDataArchive(full, replaceExisting: true), isNull);
    expect(await media.read(), hasLength(1044));
    await expectLater(
        StoryCollection.stage({
          'editionFiles': {'../bad': 'YQ=='}
        }),
        throwsFormatException);
  });
}
