part of 'library.dart';

class EditionPicture extends StatefulWidget {
  const EditionPicture(
      {super.key, required this.id, required this.fallback, this.avatar = ''});
  final String id, fallback, avatar;
  @override
  State<EditionPicture> createState() => _PictureState();
}

class _PictureState extends State<EditionPicture> {
  late Future<Uint8List?> file = ChatMediaAttachment(widget.id).read();
  @override
  void didUpdateWidget(EditionPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) file = ChatMediaAttachment(widget.id).read();
  }

  Widget _fallback() {
    if (widget.avatar.startsWith('data:image/')) {
      try {
        return Image.memory(base64Decode(widget.avatar.split(',').last),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Image.asset(widget.fallback, fit: BoxFit.cover));
      } catch (_) {}
    }
    return Image.asset(widget.fallback, fit: BoxFit.cover);
  }

  @override
  Widget build(BuildContext context) => widget.id.isEmpty
      ? _fallback()
      : FutureBuilder<Uint8List?>(
          key: ValueKey(widget.id),
          future: file,
          builder: (c, s) => s.data == null
              ? _fallback()
              : Image.memory(s.data!,
                  fit: BoxFit.cover,
                  cacheWidth: 760,
                  errorBuilder: (_, __, ___) => _fallback()));
}

Future<Uint8List?> _pick(List<String> types) async {
  final files = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: types, withData: true);
  return files?.files.single.bytes;
}

Future<String?> choosePicture(BuildContext c) async {
  final bytes = await _pick(['jpg', 'jpeg', 'png', 'webp']);
  if (bytes == null || !c.mounted) return null;
  if (bytes.length > 12582912) throw const FormatException('图片超过 12 MB');
  final key = GlobalKey();
  final cropped = await showDialog<Uint8List>(
      context: c,
      builder: (c) => AlertDialog(
              scrollable: true,
              title: const Text('裁切与预览'),
              content: SizedBox(
                  width: 360,
                  child: AspectRatio(
                      aspectRatio: 1,
                      child: RepaintBoundary(
                          key: key,
                          child: InteractiveViewer(
                              maxScale: 5,
                              child: Image.memory(bytes,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Center(child: Text('图片无法解码'))))))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c), child: const Text('取消')),
                FilledButton(
                    onPressed: () => _guard(c, () async {
                          await WidgetsBinding.instance.endOfFrame;
                          final boundary = key.currentContext!
                              .findRenderObject() as RenderRepaintBoundary;
                          final image = await boundary.toImage(
                              pixelRatio: 850 / boundary.size.width);
                          try {
                            final data = await image.toByteData(
                                format: ui.ImageByteFormat.png);
                            if (c.mounted && data != null) {
                              Navigator.pop(c, data.buffer.asUint8List());
                            }
                          } finally {
                            image.dispose();
                          }
                        }),
                    child: const Text('使用图片'))
              ]));
  if (cropped == null) return null;
  return (await ChatMediaAttachment.save('png', cropped)).id;
}

class MediaAttachmentView extends StatefulWidget {
  const MediaAttachmentView(this.id, {super.key});
  final String id;
  @override
  State<MediaAttachmentView> createState() => _MediaState();
}

class _MediaState extends State<MediaAttachmentView> {
  late Future<Uint8List?> data = ChatMediaAttachment(widget.id).read();
  @override
  void didUpdateWidget(MediaAttachmentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != oldWidget.id) data = ChatMediaAttachment(widget.id).read();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
      key: ValueKey(widget.id),
      future: data,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        final bytes = s.data;
        if (bytes == null) return const Text('本机缺少这份媒体');
        if (ChatMediaAttachment(widget.id).audio) {
          return _Voice(bytes, widget.id, key: ValueKey(widget.id));
        }
        return InkWell(
            onTap: () => showDialog<void>(
                context: context,
                builder: (c) => Dialog(
                    child: InteractiveViewer(
                        maxScale: 6, child: Image.memory(bytes)))),
            child: Image.memory(bytes,
                fit: BoxFit.contain,
                width: 180,
                height: 144,
                cacheWidth: 380,
                errorBuilder: (_, __, ___) => const Text('无法显示图片')));
      });
}

class _Voice extends StatefulWidget {
  const _Voice(this.bytes, this.id, {super.key});
  final Uint8List bytes;
  final String id;
  @override
  State<_Voice> createState() => _VoiceState();
}

class _VoiceState extends State<_Voice> {
  final player = AudioPlayer();
  bool loaded = false, starting = false;
  @override
  void dispose() {
    unawaited(player.dispose());
    super.dispose();
  }

  Future<void> toggle() async {
    if (starting) return;
    if (player.playing && player.processingState != ProcessingState.completed) {
      await player.pause();
      return;
    }
    starting = true;
    try {
      if (!loaded) {
        final ext = widget.id.split('.').last;
        final mime = const {'mp3': 'mpeg', 'm4a': 'mp4'}[ext] ?? ext;
        await player.setUrl(
            Uri.dataFromBytes(widget.bytes, mimeType: 'audio/$mime')
                .toString());
        loaded = true;
      }
      if (!mounted) return;
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      }
      if (mounted) unawaited(_guard(context, player.play));
    } finally {
      starting = false;
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
      width: 216,
      child: StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          builder: (c, s) {
            final playing = player.playing &&
                player.processingState != ProcessingState.completed;
            return Row(children: [
              IconButton(
                  tooltip: playing ? '暂停' : '播放',
                  onPressed: () => _guard(c, toggle),
                  icon: Icon(playing
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline)),
              Expanded(
                  child: StreamBuilder<Duration>(
                      stream: player.positionStream,
                      builder: (c, s) {
                        final total =
                            player.duration?.inMilliseconds.toDouble() ?? 1;
                        return Slider(
                            max: total,
                            value: (s.data?.inMilliseconds.toDouble() ?? 0)
                                .clamp(0, total),
                            onChanged: loaded
                                ? (v) => player
                                    .seek(Duration(milliseconds: v.round()))
                                : null);
                      }))
            ]);
          }));
}

class _Recorder extends StatefulWidget {
  const _Recorder();
  @override
  State<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<_Recorder> {
  final recorder = AudioRecorder();
  final data = BytesBuilder();
  Timer? timer;
  int seconds = 0;
  bool active = false, busy = false;
  final done = Completer<void>();
  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!active) {
        if (!await recorder.hasPermission()) {
          throw StateError('没有麦克风权限，可改用导入音频。');
        }
        final stream = await recorder.startStream(const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1));
        if (!mounted) return;
        stream.listen(data.add, onDone: done.complete, onError: (Object e) {
          if (mounted) _notice(context, e);
        });
        active = true;
        timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() => seconds++);
          if (seconds >= 120) unawaited(_guard(context, toggle));
        });
      } else {
        timer?.cancel();
        await recorder.stop();
        await done.future.timeout(const Duration(seconds: 4));
        if (mounted) Navigator.pop(context, wavFromPcm(data.takeBytes()));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    unawaited(recorder.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AlertDialog(title: Text(active ? '录音 · $seconds 秒' : '语音消息'), actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
            onPressed: busy ? null : () => _guard(context, toggle),
            child: Text(active ? '停止并试听' : '开始录音'))
      ]);
}

Uint8List wavFromPcm(Uint8List pcm) {
  final header = ByteData(44);
  void tag(int i, String s) {
    header.buffer.asUint8List().setAll(i, ascii.encode(s));
  }

  tag(0, 'RIFF');
  tag(8, 'WAVEfmt ');
  tag(36, 'data');
  for (final e in {
    4: 36 + pcm.length,
    16: 16,
    24: 16000,
    28: 32000,
    40: pcm.length
  }.entries) {
    header.setUint32(e.key, e.value, Endian.little);
  }
  for (final e in {20: 1, 22: 1, 32: 2, 34: 16}.entries) {
    header.setUint16(e.key, e.value, Endian.little);
  }
  return (BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(pcm))
      .takeBytes();
}

Future<void> editMedia(BuildContext context, NpcProfile npc,
        {bool library = false}) =>
    _guard(context, () async {
      final app = context.read<AppStateController>(),
          id = app.currentCharacter!.id;
      final items = app.edition.world(id).person(npc.id).media;
      final choice = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (c) => ListView(shrinkWrap: true, children: [
                for (final option in [
                  ('pic', '照片', Icons.photo_outlined),
                  ('file', '导入音频', Icons.audio_file_outlined),
                  ('rec', '录音', Icons.mic_none)
                ])
                  ListTile(
                      leading: Icon(option.$3),
                      title: Text(option.$2),
                      onTap: () => Navigator.pop(c, option.$1)),
                if (!library)
                  for (final item in items)
                    ListTile(
                        title: Text('${npc.name} · ${item['caption']}'),
                        subtitle: MediaAttachmentView(item['mediaId']),
                        onTap: () => Navigator.pop(c, item['mediaId'])),
              ]));
      if (choice == null || !context.mounted) return;
      final existing = items.where((x) => x['mediaId'] == choice).firstOrNull;
      String? file;
      if (existing != null) {
        file = choice;
      } else if (choice == 'pic') {
        file = await choosePicture(context);
      } else if (choice == 'rec') {
        final bytes = await showDialog<Uint8List>(
            context: context, builder: (_) => const _Recorder());
        if (bytes != null) {
          file = (await ChatMediaAttachment.save('wav', bytes)).id;
        }
      } else {
        final f = (await FilePicker.platform.pickFiles(
                withData: true,
                type: FileType.custom,
                allowedExtensions: ['mp3', 'wav', 'ogg', 'webm', 'm4a', 'aac']))
            ?.files
            .single;
        if (f?.bytes != null) {
          file = (await ChatMediaAttachment.save(
                  f!.extension!.toLowerCase(), f.bytes!))
              .id;
        }
      }
      if (file == null || !context.mounted) return;
      final media = file;
      String text = existing?['caption'] ?? '';
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                  scrollable: true,
                  title: Text(library
                      ? '收藏素材'
                      : existing == null
                          ? '发送给${npc.name}'
                          : '以${npc.name}的身份发送'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    MediaAttachmentView(media),
                    TextFormField(
                        initialValue: text,
                        maxLength: 240,
                        decoration:
                            const InputDecoration(labelText: '文字说明（发送给模型）'),
                        onChanged: (v) => text = v.trim())
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(library ? '收藏' : '发送'))
                  ]));
      if (ok != true || app.currentCharacter?.id != id) {
        if (existing == null) await StoryCollection.discard([media]);
        return;
      }
      if (text.isEmpty) {
        text = ChatMediaAttachment(media).audio ? '[语音]' : '[图片]';
      }
      if (library) {
        final art = app.edition.world(id).person(npc.id);
        await app.updateEdition(id, {
          'npc:${npc.id}': {
            ...art.data,
            'media': [
              ...art.media,
              {'mediaId': media, 'caption': text}
            ]
          }
        });
      } else {
        final error = await app.queueNpcUserMessage(npc.id, text,
            attachment: media, fromLibrary: existing != null);
        if (error != null) {
          if (existing == null) await StoryCollection.discard([media]);
          throw StateError(error);
        }
      }
    });
