import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import '../../controllers/app_state_controller.dart';
import '../../models/character_profile.dart';
import '../../models/chat_message.dart';
import '../../models/edition.dart';
import '../../models/gamification.dart';
import '../../models/npc_profile.dart';

import '../../services/message_content_parser.dart';
import '../../services/theme_font_service.dart';
import '../../theme/app_theme.dart';
import '../npc_chats_screen.dart';
import '../chat_screen.dart' show openEditionMailbox;
import '../../widgets/character_editor_dialog.dart';
import 'poster_native.dart' if (dart.library.js_interop) 'poster_web.dart';

part 'collection.dart';
part 'media.dart';
part 'reader.dart';

const _themes = <String>{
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
};
String editionArt(String theme, [int? index]) =>
    'assets/edition/${_themes.contains(theme) ? theme : 'sakura'}${index == null ? '' : '-$index'}.webp';
String _title(CharacterProfile c) =>
    c.isStoryBranch && c.branchName.isNotEmpty ? c.branchName : c.name;
int _variant(String id) =>
    id.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) % 997) % 3;
const _ink = Color(0xff342532), _ruby = Color(0xff873249);
const _heading = TextStyle(
    fontFamily: 'AbyssSerif', fontSize: 25, fontWeight: FontWeight.w700);
void _notice(BuildContext c, Object e) {
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));
  }
}

Future<void> _guard(BuildContext c, Future<void> Function() task) async {
  try {
    await task();
  } catch (e) {
    if (c.mounted) _notice(c, e);
  }
}

class TheaterLibrary extends StatefulWidget {
  const TheaterLibrary({super.key, required this.open, required this.onSearch});
  final VoidCallback onSearch;
  final ValueChanged<int> open;
  @override
  State<TheaterLibrary> createState() => _LibraryState();
}

class _LibraryState extends State<TheaterLibrary> {
  Future<void> _inbox() async {
    final app = context.read<AppStateController>();
    final action = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: const Text('剧场邮箱'),
                  trailing: Text('${app.mailboxUnreadCount}'),
                  onTap: () => Navigator.pop(c, 1)),
              ListTile(
                  leading: const Icon(Icons.forum_outlined),
                  title: const Text('人物来信与私聊'),
                  trailing: Text('${app.currentNpcUnreadCount}'),
                  onTap: () => Navigator.pop(c, 2)),
              if (app.hasPendingUserMessages ||
                  app.unreadTurnSettlement != null)
                ListTile(
                    leading: const Icon(Icons.bookmark_border),
                    title: Text(app.hasPendingUserMessages ? '等待回复' : '回合结算'),
                    subtitle: Text(app.currentCharacter?.name ?? ''),
                    onTap: () => Navigator.pop(c, 0)),
            ])));
    if (!mounted || action == null) return;
    if (action == 1) {
      await openEditionMailbox(context);
    } else {
      widget.open(action);
    }
  }

  Future<void> _newStory() async {
    final app = context.read<AppStateController>();
    final action = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              Image.asset(editionArt(app.settings.themeId, 7),
                  height: 136, fit: BoxFit.cover),
              ListTile(title: Text('新建故事', style: _heading)),
              ListTile(
                  leading: const Icon(Icons.history_edu_outlined),
                  title: const Text('原创剧本与模拟器生成'),
                  onTap: () => Navigator.pop(c, 0)),
              ListTile(
                  leading: const Icon(Icons.auto_stories_outlined),
                  title: const Text('预设剧本与角色'),
                  onTap: () => Navigator.pop(c, 1)),
              ListTile(
                  leading: const Icon(Icons.file_open_outlined),
                  title: const Text('前往设置导入存档'),
                  onTap: () => Navigator.pop(c, 4)),
            ])));
    if (!mounted || action == null) return;
    if (action != 0) {
      widget.open(action);
      return;
    }
    final draft = await showDialog<CharacterDraft>(
        barrierDismissible: false,
        context: context,
        builder: (_) => CharacterEditorDialog(
            initialCharacter: null,
            onSave: app.createCharacter,
            onGenerateSimulatorPrompt: app.generateSimulatorPrompt));
    if (mounted && draft != null && app.currentCharacter != null) {
      await _read(app.currentCharacter!);
    }
  }

  int section = 0, order = 0;
  bool grid = true, search = false, busy = false;
  String query = '';
  Future<void> _read(CharacterProfile book, {int tab = 0}) async {
    if (busy) return;
    final app = context.read<AppStateController>();
    setState(() => busy = true);
    try {
      await app.selectCharacter(book.id);
      if (!mounted) return;
      if (app.currentCharacter?.id != book.id) throw StateError('请等待当前回复完成。');
      await app.updateEdition(
          book.id, {'visited': DateTime.now().millisecondsSinceEpoch});
      if (mounted) widget.open(tab);
    } catch (e) {
      if (mounted) _notice(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppStateController>(), lib = app.edition;
    final w = MediaQuery.sizeOf(context).width;
    final small = w < 700;
    final inset = small
        ? 18.0
        : w > 1450
            ? (w - 1320) / 2
            : 48.0;
    final theme = app.settings.themeId;
    final all = app.allCharacters;
    final recent = all.where((b) => !lib.world(b.id).archived).toList()
      ..sort(
          (a, b) => lib.world(b.id).visited.compareTo(lib.world(a.id).visited));
    final current = app.currentCharacter;
    final book = recent.isNotEmpty && lib.world(recent.first.id).visited > 0
        ? recent.first
        : current != null && !lib.world(current.id).archived
            ? current
            : recent.firstOrNull;
    final books = all.where((b) {
      final data = lib.world(b.id);
      return (section == 2
              ? data.archived
              : !data.archived && (section != 1 || data.favorite)) &&
          (section != 0 ||
              !b.isStoryBranch ||
              query.isNotEmpty ||
              lib.world(b.rootCharacterId).archived) &&
          '${b.name} ${b.branchName} ${b.description}'
              .toLowerCase()
              .contains(query.toLowerCase());
    }).toList();
    books.sort((a, b) => switch (order) {
          1 => b.createdAt.compareTo(a.createdAt),
          2 => a.name.compareTo(b.name),
          _ => lib.world(b.id).visited.compareTo(lib.world(a.id).visited)
        });
    final selected = book != null && book.id == current?.id;
    final chapter = selected ? app.currentContinuity.chapters.lastOrNull : null;
    final unread = app.mailboxUnreadCount + app.currentNpcUnreadCount;
    void collection() => openCollection(context);
    return Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xff221e29)
            : const Color(0xfffffbf8),
        body: SafeArea(
            child: CustomScrollView(slivers: [
          SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset, vertical: 12),
              sliver: SliverToBoxAdapter(
                  child: Row(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/edition/logo.png',
                        width: 36, height: 36)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('未完剧场',
                        style: _heading.copyWith(fontSize: small ? 20 : 24),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis)),
                if (!small)
                  TextButton.icon(
                      onPressed: _newStory,
                      icon: const Icon(Icons.auto_stories_outlined),
                      label: const Text('新建故事')),
                IconButton(
                    tooltip: '人物与收藏',
                    onPressed: collection,
                    icon: const Icon(Icons.collections_bookmark_outlined)),
                IconButton(
                    tooltip: '等待回应',
                    onPressed: _inbox,
                    icon: Badge.count(
                        count: unread,
                        isLabelVisible: unread > 0,
                        child: const Icon(Icons.mail_outline))),
                IconButton(
                    tooltip: '设置',
                    onPressed: () => widget.open(4),
                    icon: const Icon(Icons.tune)),
              ]))),
          SliverToBoxAdapter(
              child: Stack(alignment: Alignment.centerLeft, children: [
            Positioned.fill(
                child: Image.asset(editionArt(theme),
                    fit: BoxFit.cover,
                    alignment:
                        small ? const Alignment(.62, 0) : Alignment.center,
                    cacheWidth: 1600)),
            if (small)
              const Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                Color(0xfffffaf5),
                Color(0xebfffaf5),
                Color(0x00fffaf5)
              ], stops: [
                0,
                .34,
                .8
              ])))),
            Padding(
                padding: EdgeInsets.fromLTRB(
                    inset,
                    small ? 26 : w.clamp(720, 1600) * .07,
                    w * (small ? .43 : .58),
                    small ? 30 : w.clamp(720, 1600) * .07),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(book == null ? '新篇' : '最近阅读',
                          style: const TextStyle(
                              fontSize: 13,
                              color: _ruby,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Text(book == null ? '未完剧场' : _title(book),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _heading.copyWith(
                              color: _ink,
                              fontSize: small ? 26 : 39,
                              height: 1.3)),
                      const SizedBox(height: 10),
                      if (book != null)
                        Text(
                            '${chapter?['title'] ?? (book.description.isEmpty ? (book.isStoryBranch ? book.name : '序章') : book.description)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: _ink, fontSize: 15, height: 1.6)),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: _ruby,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6))),
                          onPressed: busy
                              ? null
                              : book == null
                                  ? _newStory
                                  : () => _read(book),
                          icon:
                              const Icon(Icons.auto_stories_outlined, size: 19),
                          label: Text(book == null ? '新建故事' : '继续阅读')),
                    ])),
          ])),
          SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 18, inset, 14),
              sliver: SliverToBoxAdapter(
                  child: Column(children: [
                Row(children: [
                  Expanded(
                      child: Text('我的书架',
                          style: _heading.copyWith(fontSize: small ? 20 : 25))),
                  if (small)
                    IconButton(
                        tooltip: '新建故事',
                        onPressed: _newStory,
                        icon: const Icon(Icons.add)),
                  IconButton(
                      tooltip: '搜索书架',
                      icon: Icon(search ? Icons.close : Icons.search),
                      onPressed: () => setState(() {
                            search = !search;
                            query = '';
                          })),
                  PopupMenuButton<int>(
                      tooltip: '排序',
                      initialValue: order,
                      icon: const Icon(Icons.sort),
                      onSelected: (v) => setState(() => order = v),
                      itemBuilder: (_) => [
                            for (final e in ['最近阅读', '创建时间', '故事名称'].indexed)
                              PopupMenuItem(value: e.$1, child: Text(e.$2))
                          ]),
                  IconButton(
                      tooltip: grid ? '列表' : '网格',
                      icon: Icon(
                          grid ? Icons.view_list_outlined : Icons.grid_view),
                      onPressed: () => setState(() => grid = !grid)),
                ]),
                if (search)
                  TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                          hintText: '搜索故事或平行世界',
                          suffixIcon: IconButton(
                              tooltip: '全局搜索',
                              icon: const Icon(Icons.travel_explore),
                              onPressed: widget.onSearch)),
                      onChanged: (s) => setState(() => query = s.trim())),
                Row(children: [
                  for (final item in ['全部', '收藏', '归档'].indexed)
                    TextButton(
                        onPressed: () => setState(() => section = item.$1),
                        child: Text(item.$2,
                            style: TextStyle(
                                fontWeight: section == item.$1
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: section == item.$1
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).hintColor,
                                decoration: section == item.$1
                                    ? TextDecoration.underline
                                    : null)))
                ]),
              ]))),
          if (books.isEmpty)
            SliverToBoxAdapter(
                child: Column(children: [
              Image.asset(editionArt(theme, 8), height: 105),
              const SizedBox(height: 12),
              Text(search
                  ? '没有匹配的故事'
                  : section == 0
                      ? '书架空空，等待第一篇故事。'
                      : '这里还没有故事。'),
              if (section == 0)
                TextButton(onPressed: _newStory, child: const Text('新建故事'))
            ])),
          SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 0, inset, 40),
              sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: grid
                          ? ((w - inset * 2) / 174).round().clamp(2, 6)
                          : 1,
                      crossAxisSpacing: small ? 14 : 28,
                      mainAxisSpacing: 22,
                      mainAxisExtent: grid ? (small ? 248 : 326) : 116),
                  itemCount: books.length,
                  itemBuilder: (c, i) {
                    final b = books[i],
                        d = lib.world(b.id),
                        branches = app.storyBranchesFor(b.rootCharacterId);
                    final cover = ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Stack(fit: StackFit.expand, children: [
                          EditionPicture(
                              id: d.cover,
                              fallback: editionArt(theme, _variant(b.id))),
                          const Positioned(
                              left: 6,
                              top: 0,
                              bottom: 0,
                              child: VerticalDivider(
                                  width: 3,
                                  thickness: 1,
                                  color: Colors.white38)),
                          if (d.favorite)
                            const Positioned(
                                top: 0,
                                right: 10,
                                child: Icon(Icons.bookmark,
                                    color: Color(0xffffd783))),
                        ]));
                    final details = Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                            Text(_title(b),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _heading.copyWith(fontSize: 17)),
                            Text(
                                b.isStoryBranch
                                    ? '分支 · ${b.name}'
                                    : branches.isNotEmpty
                                        ? '${branches.length} 个平行世界'
                                        : d.tickets.isNotEmpty
                                            ? '${d.tickets.length} 张结局票根'
                                            : b.description.isNotEmpty
                                                ? b.description
                                                : '序章',
                                maxLines: grid ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(c).textTheme.bodySmall),
                          ])),
                      IconButton(
                          tooltip: '管理 · ${_title(b)}',
                          onPressed: () => _manage(b),
                          icon: const Icon(Icons.more_horiz))
                    ]);
                    return InkWell(
                        onTap: () => _read(b),
                        onLongPress: () => _manage(b),
                        child: grid
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                    Expanded(child: cover),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                        height: MediaQuery.textScalerOf(c)
                                            .scale(56)
                                            .clamp(55, 108),
                                        child: details)
                                  ])
                            : Row(children: [
                                SizedBox(width: 86, child: cover),
                                const SizedBox(width: 16),
                                Expanded(child: details)
                              ]));
                  })),
        ])));
  }

  Future<void> _manage(CharacterProfile b) async {
    final app = context.read<AppStateController>(), d = app.edition.world(b.id);
    final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (c) => SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  title: Text(_title(b), style: _heading),
                  subtitle: Text(b.description,
                      maxLines: 3, overflow: TextOverflow.ellipsis)),
              for (final e in <(String, IconData, String)>[
                (
                  'favorite',
                  Icons.bookmark_border,
                  d.favorite ? '取消收藏' : '收藏故事'
                ),
                ('cover', Icons.photo_outlined, '自定义封面'),
                if (d.cover.isNotEmpty) ('reset', Icons.restore, '恢复原封面'),
                (
                  'archive',
                  Icons.archive_outlined,
                  d.archived ? '移回书架' : '归档故事'
                ),
                ('share', Icons.ios_share, '世界海报'),
                ('edit', Icons.edit_outlined, '角色与剧本'),
              ])
                ListTile(
                    leading: Icon(e.$2),
                    title: Text(e.$3),
                    onTap: () => Navigator.pop(c, e.$1)),
              for (final item in app.allCharacters.where((x) =>
                  x.rootCharacterId == b.rootCharacterId && x.id != b.id))
                ListTile(
                    leading: const Icon(Icons.alt_route),
                    title: Text(_title(item)),
                    subtitle:
                        Text(item.isStoryBranch ? '平行世界 · ${item.name}' : '原作'),
                    onTap: () => Navigator.pop(c, 'book:${item.id}')),
            ])));
    if (!mounted || action == null) return;
    await _guard(context, () async {
      if (action == 'edit') return _read(b, tab: 1);
      if (action.startsWith('book:')) {
        return _read(
            app.allCharacters.firstWhere((x) => x.id == action.substring(5)));
      }
      if (action == 'share') {
        return showEditionPoster(
            context, _title(b), b.description, d.cover, '世界封面', _variant(b.id));
      }
      if (action == 'cover' || action == 'reset') {
        final file = action == 'reset' ? '' : await choosePicture(context);
        if (file == null) return;
        await app.updateEdition(b.id, {'cover': file});
        if (d.cover.isNotEmpty) await app.cleanEditionFiles([d.cover]);
      } else {
        await app.updateEdition(
            b.id,
            action == 'favorite'
                ? {'favorite': !d.favorite}
                : {'archived': !d.archived});
      }
    });
  }
}
