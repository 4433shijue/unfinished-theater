part of 'library.dart';

Future<void> showEditionPoster(BuildContext context, String title, String text,
    String id, String label, int art) async {
  final key = GlobalKey();
  final app = context.read<AppStateController>();
  final bg = editionArt(app.settings.themeId, art);
  await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                RepaintBoundary(
                    key: key,
                    child: ColoredBox(
                        color: const Color(0xfffff9f1),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AspectRatio(
                                  aspectRatio: 1.55,
                                  child: EditionPicture(id: id, fallback: bg)),
                              Padding(
                                  padding: const EdgeInsets.all(26),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(label,
                                            style: const TextStyle(
                                                color: _ruby,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 14),
                                        Text(title,
                                            style:
                                                _heading.copyWith(color: _ink)),
                                        const SizedBox(height: 13),
                                        Text(text,
                                            style: const TextStyle(
                                                color: _ink,
                                                fontSize: 16,
                                                fontFamily: 'EditionSerif',
                                                height: 1.65)),
                                        const Divider(
                                            height: 36,
                                            color: Color(0xffd4b697)),
                                        Row(children: [
                                          Image.asset('assets/edition/logo.png',
                                              height: 22),
                                          const SizedBox(width: 10),
                                          const Text('未完剧场',
                                              style: TextStyle(
                                                  color: _ruby,
                                                  fontWeight: FontWeight.bold))
                                        ])
                                      ]))
                            ]))),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('关闭')),
                  IconButton(
                      tooltip: '保存图片',
                      icon: const Icon(Icons.download_outlined),
                      onPressed: () => _guard(c, () async {
                            await WidgetsBinding.instance.endOfFrame;
                            final boundary = key.currentContext!
                                .findRenderObject() as RenderRepaintBoundary;
                            final image = await boundary.toImage(pixelRatio: 2);
                            try {
                              final bytes = await image.toByteData(
                                  format: ui.ImageByteFormat.png);
                              await savePoster(bytes!.buffer.asUint8List());
                            } finally {
                              image.dispose();
                            }
                          }))
                ])
              ])))));
}

Future<String?> _ask(BuildContext context, String title,
    {String initial = '', int max = 100}) async {
  var text = initial;
  return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
              title: Text(title),
              content: TextFormField(
                  initialValue: text,
                  maxLength: max,
                  maxLines: max > 100 ? 4 : 2,
                  autofocus: true,
                  onChanged: (s) => text = s),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c), child: const Text('取消')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, text.trim()),
                    child: const Text('确定'))
              ]));
}

String _excerpt(ChatMessage m) => (m.role == ChatRole.user
        ? m.content
        : MessageContentParser.parseStructured(m.content)
            .blocks
            .where((b) => b.type == MessageContentBlockType.markdown)
            .map((b) => b.content)
            .join('\n'))
    .trim()
    .characters
    .take(260)
    .toString();

Future<void> _finishBook(BuildContext context) async {
  final app = context.read<AppStateController>(), book = app.currentCharacter;
  if (book == null || app.isSending) return;
  final turns = app.currentHistory.messages
      .where((m) => m.role == ChatRole.assistant)
      .toList();
  if (turns.isEmpty) {
    _notice(context, '还没有可以收官的回合。');
    return;
  }
  int turn = turns.length;
  String title = '', note = '', cover = app.edition.world(book.id).cover;
  final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
          builder: (c, set) => AlertDialog(
                  title: const Text('收藏结局'),
                  scrollable: true,
                  content: SizedBox(
                      width: 400,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        DropdownButton<int>(
                            isExpanded: true,
                            value: turn,
                            items: [
                              for (final e in turns.indexed)
                                DropdownMenuItem(
                                    value: e.$1 + 1,
                                    child: Text(
                                        '第 ${e.$1 + 1} 回 · ${_excerpt(e.$2)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: (v) => set(() => turn = v!)),
                        TextField(
                            maxLength: 32,
                            onChanged: (v) => set(() => title = v.trim()),
                            decoration:
                                const InputDecoration(labelText: '结局名称')),
                        TextField(
                            maxLength: 140,
                            maxLines: 3,
                            onChanged: (v) => note = v,
                            decoration: const InputDecoration(labelText: '寄语')),
                        TextButton.icon(
                            icon: const Icon(Icons.image_outlined),
                            label: Text(cover.isEmpty ? '选取封面' : '更换封面'),
                            onPressed: () => _guard(c, () async {
                                  final id = await choosePicture(c);
                                  if (id != null && c.mounted) {
                                    set(() => cover = id);
                                  }
                                })),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed:
                            title.isEmpty ? null : () => Navigator.pop(c, true),
                        child: const Text('确认收官'))
                  ])));
  if (ok != true || !context.mounted || book.id != app.currentCharacter?.id) {
    return;
  }
  final ticket = EndingTicket.create(
      name: _title(book),
      note: note,
      title: title,
      messageId: turns[turn - 1].id,
      turns: turn,
      cover: cover);
  await app.updateEdition(book.id, {
    'tickets': [ticket, ...app.edition.world(book.id).tickets]
  });
  if (context.mounted) await _ticket(context, ticket);
}

Future<void> _ticket(BuildContext c, EditionMap t) => showEditionPoster(
    c,
    '${t['title']}',
    '${t['world']}   /   第 ${t['turns']} 回\n${t['note']}\n\n${t['date']}    № ${t['id'].toString().characters.take(8)}',
    '${t['cover'] ?? ""}',
    '结局票根',
    7);

Future<void> openCollection(BuildContext context) async {
  await Navigator.push(
      context, MaterialPageRoute<void>(builder: (c) => const _Collection()));
}

class _Collection extends StatelessWidget {
  const _Collection();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppStateController>(),
        book = app.currentCharacter;
    if (book == null) {
      return Scaffold(
          appBar: AppBar(title: const Text('人物与收藏')),
          body: const Center(child: Text('暂无剧本')));
    }
    final world = app.edition.world(book.id), theme = app.settings.themeId;
    final people = app.currentWorldNpcProfiles;
    final marked =
        app.currentHistory.messages.where((m) => m.isBookmarked).toList();
    final chapters = app.currentContinuity.chapters;
    final items = app.currentContinuity.events;
    final tickets = [
      for (final b in app.allCharacters) ...app.edition.world(b.id).tickets
    ];
    return DefaultTabController(
        length: 3,
        child: Scaffold(
            appBar: AppBar(
                title: Text(_title(book)),
                bottom: const TabBar(tabs: [
                  Tab(text: '人物馆'),
                  Tab(text: '纪念册'),
                  Tab(text: '票根')
                ])),
            body: TabBarView(children: [
              people.isEmpty
                  ? _empty(theme, '还没有相遇的人物')
                  : GridView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: people.length,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 270,
                              mainAxisExtent: 286,
                              crossAxisSpacing: 18,
                              mainAxisSpacing: 18),
                      itemBuilder: (c, i) {
                        final npc = people[i], art = world.person(npc.id);
                        return InkWell(
                            onTap: () => openPerson(c, npc),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                      child: SizedBox(
                                          width: double.infinity,
                                          child: EditionPicture(
                                              id: art.portrait,
                                              fallback: editionArt(
                                                  theme, 3 + _variant(npc.id)),
                                              avatar: npc.avatarDataUri))),
                                  const SizedBox(height: 9),
                                  Text(npc.name,
                                      style: _heading.copyWith(fontSize: 18),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  Text(
                                      art.signature.isEmpty
                                          ? '好感度 · ${npc.affinity}'
                                          : art.signature,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)
                                ]));
                      }),
              ListView(padding: const EdgeInsets.all(16), children: [
                ListTile(
                    leading: const Icon(Icons.add_photo_alternate_outlined),
                    title: const Text('收藏插画或纪念物'),
                    onTap: () => _guard(context, () async {
                          final file = await choosePicture(context);
                          if (file == null || !context.mounted) return;
                          final note = await _ask(context, '纪念物名称');
                          if (note == null) {
                            await StoryCollection.discard([file]);
                            return;
                          }
                          await app.updateEdition(book.id, {
                            'album': [
                              {'title': note, 'cover': file},
                              ...world.album
                            ]
                          });
                        })),
                for (final m in world.album)
                  ListTile(
                      leading: SizedBox(
                          width: 60,
                          child: EditionPicture(
                              id: m['cover'], fallback: editionArt(theme, 8))),
                      title: Text('${m['title']}'),
                      onTap: () => showEditionPoster(context, '${m['title']}',
                          _title(book), m['cover'], '纪念物', 8),
                      trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: '移除纪念物',
                          onPressed: () => _guard(context, () async {
                                await app.updateEdition(book.id, {
                                  'album': world.album
                                      .where((x) => x['cover'] != m['cover'])
                                      .toList()
                                });
                                await app.cleanEditionFiles([m['cover']]);
                              }))),
                for (final m in marked)
                  ListTile(
                      leading: const Icon(Icons.bookmark),
                      title: Text(_excerpt(m),
                          maxLines: 3, overflow: TextOverflow.ellipsis),
                      onTap: () => showEditionPoster(context, _title(book),
                          _excerpt(m), world.cover, '剧情摘录', 1)),
                for (final chapter in chapters)
                  ListTile(
                      leading: const Icon(Icons.auto_stories),
                      title: Text('${chapter['title'] ?? "章节"}'),
                      subtitle: Text('${chapter['summary'] ?? ""}')),
                for (final event
                    in items.reversed.where((x) => x['title'] != null))
                  ListTile(
                      leading: const Icon(Icons.history),
                      title: Text('${event['title']}')),
              ]),
              ListView(padding: const EdgeInsets.all(14), children: [
                ListTile(
                    leading: const Icon(Icons.confirmation_number_outlined),
                    title: const Text('为当前故事收官'),
                    enabled: !app.isSending,
                    onTap: () => _guard(context, () => _finishBook(context))),
                if (tickets.isEmpty) _empty(theme, '还没有收藏的结局'),
                for (final t in tickets)
                  ListTile(
                      leading: SizedBox(
                          width: 60,
                          child: EditionPicture(
                              id: t['cover'] ?? '',
                              fallback: editionArt(theme, 7))),
                      title: Text('${t['title']}'),
                      subtitle: Text(
                          '${t['world']} · 第 ${t['turns']} 回 · ${t['date']}'),
                      trailing: const Icon(Icons.ios_share),
                      onTap: () => _ticket(context, t)),
              ])
            ])));
  }

  Widget _empty(String theme, String label) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(editionArt(theme, 6), height: 122),
        const SizedBox(height: 14),
        Text(label)
      ]));
}

Future<void> openPerson(BuildContext context, NpcProfile npc) async {
  final id = context.read<AppStateController>().currentCharacter!.id;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (c) {
    final app = c.watch<AppStateController>(), theme = app.settings.themeId;
    final art = app.edition.world(id).person(npc.id);
    Future<void> update(EditionMap patch) => app.updateEdition(id, {
          'npc:${npc.id}': {...art.data, ...patch}
        });
    final variant = 3 + _variant(npc.id);
    return Scaffold(
        appBar: AppBar(title: Text(npc.name), actions: [
          IconButton(
              tooltip: '角色名片',
              onPressed: () => showEditionPoster(
                  c, npc.name, art.signature, art.portrait, '人物名片', variant),
              icon: const Icon(Icons.ios_share))
        ]),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  SizedBox(
                      height: 300,
                      child: EditionPicture(
                          id: art.portrait,
                          fallback: editionArt(theme, variant),
                          avatar: npc.avatarDataUri)),
                  ListTile(
                      title: Text(npc.name, style: _heading),
                      subtitle: Text('好感度 ${npc.affinity}'),
                      trailing: IconButton(
                          icon: const Icon(Icons.chat_bubble_outline),
                          tooltip: '进入私聊',
                          onPressed: () => Navigator.push(
                              c,
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      NpcChatThreadScreen(npcId: npc.id))))),
                  ListTile(
                      title:
                          Text(art.signature.isEmpty ? '人物签名' : art.signature),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _guard(c, () async {
                            final v =
                                await _ask(c, '签名', initial: art.signature);
                            if (v != null) await update({'signature': v});
                          })),
                  ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: const Text('对话气泡'),
                      trailing: PopupMenuButton<String>(
                          tooltip: '对话气泡',
                          initialValue: art.frame,
                          onSelected: (id) =>
                              _guard(c, () => update({'frame': id})),
                          itemBuilder: (_) => [
                                const PopupMenuItem(
                                    value: '', child: Text('跟随剧场')),
                                const PopupMenuItem(
                                    value: 'plain', child: Text('素色')),
                                for (final frame in GameCatalog.cosmetics)
                                  if (frame.type == CosmeticType.frame &&
                                      app.gamification.ownsFrame(frame.id))
                                    PopupMenuItem(
                                        value: frame.id,
                                        child: Text(frame.name)),
                                for (final frame
                                    in app.gamification.customBubbleStyles)
                                  PopupMenuItem(
                                      value: frame.id, child: Text(frame.name)),
                              ])),
                  Wrap(children: [
                    for (final f
                        in {'portrait': '人物肖像', 'background': '聊天壁纸'}.entries)
                      TextButton.icon(
                          icon: const Icon(Icons.photo_outlined),
                          label: Text(f.value),
                          onPressed: () => _guard(c, () async {
                                final file = await choosePicture(c);
                                if (file != null) await update({f.key: file});
                              })),
                    TextButton(
                        onPressed: () =>
                            update({'portrait': '', 'background': ''}),
                        child: const Text('恢复主题装扮'))
                  ]),
                  if (npc.description.isNotEmpty)
                    ListTile(title: Text(npc.description)),
                  if (npc.impression.isNotEmpty)
                    ListTile(
                        title: const Text('人物印象'),
                        subtitle: Text(npc.impression)),
                  for (final e in npc.impressionHistory.take(10))
                    ListTile(
                        leading: const Icon(Icons.favorite_outline),
                        title: Text(e.summary),
                        subtitle: Text(
                            e.createdAt.toLocal().toString().split(' ').first)),
                  ListTile(
                      leading: const Icon(Icons.add),
                      title: const Text('加入人物相册或语音库'),
                      onTap: () =>
                          _guard(c, () => editMedia(c, npc, library: true))),
                  for (final m in art.media)
                    ListTile(
                        title: MediaAttachmentView(m['mediaId']),
                        subtitle: Text('${m['caption']}'),
                        trailing: IconButton(
                            tooltip: '移除素材',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _guard(c, () async {
                                  await update({
                                    'media': art.media
                                        .where(
                                            (e) => e['mediaId'] != m['mediaId'])
                                        .toList()
                                  });
                                  await app.cleanEditionFiles([m['mediaId']]);
                                }))),
                ]))));
  }));
}
