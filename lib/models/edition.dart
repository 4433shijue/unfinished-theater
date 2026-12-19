import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../services/edition_media_io.dart'
    if (dart.library.js_interop) '../services/edition_media_web.dart' as disk;
import 'story_continuity.dart';

typedef EditionMap = Map<String, dynamic>;
const panelNames = ['文学手账', '古风卷轴', '现代手机', '悬疑档案', '末日终端'];

class ReadingPreferences {
  ReadingPreferences(this.data);
  final EditionMap data;
  bool get novel => data['bubbles'] != true;
  bool get motion => data['motion'] != false;
  double _size(String key, double fallback, double lo, double hi) {
    final n = double.tryParse('${data[key]}');
    return n != null && n.isFinite ? n.clamp(lo, hi) : fallback;
  }

  double get size => _size('size', 17, 14, 26);
  double get height => _size('height', 1.8, 1.35, 2.4);
  double get spacing => _size('spacing', 12, 4, 30);
  String get font =>
      ['EditionSerif', 'EditionSans', 'EditionKai'].contains(data['font'])
          ? data['font']
          : 'EditionSerif';

  // Keep the saved IDs stable but share fonts already loaded by the theme.
  static const families = {
    'EditionSerif': 'AbyssSerif',
    'EditionSans': 'RiftSans',
    'EditionKai': 'VinylWenkai',
  };
  String get family => families[font]!;
}

class WorldPresentation {
  WorldPresentation(this.data);
  final EditionMap data;
  bool get archived => data['archived'] == true;
  bool get favorite => data['favorite'] == true;
  String get cover => data['cover']?.toString() ?? '';
  int get look => storyInt(data['look']).clamp(0, 4);
  int get visited => storyInt(data['visited']);
  List<EditionMap> get tickets => storyMaps(data['tickets']);
  List<EditionMap> get album => storyMaps(data['album']);
  CharacterArtwork person(String id) =>
      CharacterArtwork(storyMap(data['npc:$id']));
}

class CharacterArtwork {
  CharacterArtwork(this.data);
  final EditionMap data;
  String get portrait => data['portrait']?.toString() ?? '';
  String get background => data['background']?.toString() ?? '';
  String get signature => data['signature']?.toString() ?? '';
  String get frame => data['frame']?.toString() ?? '';
  List<EditionMap> get media => storyMaps(data['media']);
}

class EndingTicket {
  static EditionMap create(
      {required String name,
      required String note,
      required String title,
      required String messageId,
      required int turns,
      required String cover}) {
    if (title.trim().isEmpty || messageId.isEmpty) {
      throw const FormatException('请选择回合并填写结局名称。');
    }
    return {
      'id': const Uuid().v4(),
      'date': DateTime.now().toIso8601String().split('T').first,
      'world': name,
      'title': title.trim(),
      'note': note.trim(),
      'turns': turns,
      'message': messageId,
      'cover': cover
    };
  }
}

class ChatMediaAttachment {
  const ChatMediaAttachment(this.id);
  final String id;
  bool get audio =>
      !id.endsWith('.jpg') && !id.endsWith('.png') && !id.endsWith('.webp');
  static bool valid(String key) =>
      RegExp(r'^[a-f0-9-]{36}\.(jpg|webp|png|mp3|wav|m4a|ogg|webm|aac)$')
          .hasMatch(key);
  Future<Uint8List?> read() async =>
      valid(id) ? await disk.mediaRead(id) : null;
  static Future<ChatMediaAttachment> save(String ext, Uint8List bytes) async {
    final id = '${const Uuid().v4()}.$ext';
    if (!valid(id) || bytes.isEmpty || bytes.length > 12582912) {
      throw const FormatException('媒体格式不支持或超过 12 MB。');
    }
    await disk.mediaWrite(id, bytes);
    return ChatMediaAttachment(id);
  }
}

class StoryCollection {
  StoryCollection([this.data = const {}]);
  final EditionMap data;
  WorldPresentation world(String id) => WorldPresentation(storyMap(data[id]));
  ReadingPreferences get reading =>
      ReadingPreferences(storyMap(data['@reader']));
  StoryCollection change(String id, EditionMap patch) => StoryCollection({
        ...data,
        id: {...storyMap(data[id]), ...patch}
      });
  StoryCollection subset(Set<String> ids) => StoryCollection({
        for (final k in ids)
          if (data[k] != null) k: data[k],
        if (data['@reader'] != null) '@reader': data['@reader']
      });
  static Set<String> links(Object? value) {
    final result = <String>{};
    void visit(Object? item) {
      if (item is List) {
        item.forEach(visit);
      }
      if (item is Map) {
        for (final e in item.entries) {
          if (const {'cover', 'portrait', 'background', 'attachment', 'mediaId'}
                  .contains(e.key) &&
              e.value is String &&
              ChatMediaAttachment.valid(e.value)) {
            result.add(e.value);
          }
          if (e.value is List || e.value is Map) visit(e.value);
        }
      }
    }

    visit(value);
    return result;
  }

  static Future<EditionMap> pack(EditionMap archive) async {
    final out = <String, dynamic>{};
    for (final id in links(archive)) {
      final bytes = await disk.mediaRead(id);
      if (bytes == null) throw StateError('素材缺失，请选择轻量备份。');
      out[id] = base64Encode(bytes);
    }
    return out;
  }

  static Future<List<String>> stage(EditionMap archive) async {
    if (!archive.containsKey('editionFiles')) return [];
    final attachments = storyMap(archive['editionFiles']);
    final allowed = links({...archive}..remove('editionFiles'));
    if (!setEquals(allowed, attachments.keys.toSet())) {
      throw const FormatException('媒体清单不完整');
    }
    final created = <String>[];
    try {
      for (final e in attachments.entries) {
        if (e.value is! String || (e.value as String).length > 16777216) {
          throw const FormatException('无效媒体文件');
        }
        final bytes = base64Decode(e.value);
        if (bytes.isEmpty) throw const FormatException('空文件');
        final old = await disk.mediaRead(e.key);
        if (old != null) {
          if (!listEquals(old, bytes)) throw const FormatException('同名媒体内容冲突');
          continue;
        }
        await disk.mediaWrite(e.key, bytes);
        created.add(e.key);
      }
      return created;
    } catch (_) {
      await discard(created);
      rethrow;
    }
  }

  static Future<void> discard(Iterable<String> ids) async {
    for (final id in ids.where(ChatMediaAttachment.valid)) {
      await disk.mediaDelete(id);
    }
  }
}
