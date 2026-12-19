part of 'library.dart';

Future<void> showReadingSettings(BuildContext context) async {
  final app = context.read<AppStateController>(), book = app.currentCharacter!;
  final data = {...app.edition.reading.data};
  int look = app.edition.world(book.id).look;
  final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
            final prefs = ReadingPreferences(data);
            Widget slider(String label, String key, double value, double min,
                    double max, int divisions) =>
                Row(children: [
                  Text(label),
                  Expanded(
                      child: Slider(
                          min: min,
                          max: max,
                          value: value,
                          divisions: divisions,
                          onChanged: (v) => set(() => data[key] = v))),
                  Text(value.toStringAsFixed(key == 'height' ? 2 : 0))
                ]);
            return AlertDialog(
                scrollable: true,
                title: const Text('阅读与装帧'),
                content: SizedBox(
                    width: 410,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: true, label: Text('小说')),
                            ButtonSegment(value: false, label: Text('气泡'))
                          ],
                          selected: {
                            prefs.novel
                          },
                          onSelectionChanged: (v) =>
                              set(() => data['bubbles'] = !v.first)),
                      const SizedBox(height: 12),
                      if (prefs.novel) ...[
                        Text('风翻过一页，故事还没有写完。',
                            style: TextStyle(
                                fontFamily: prefs.family,
                                fontSize: prefs.size,
                                height: prefs.height)),
                        DropdownButton<String>(
                            isExpanded: true,
                            value: prefs.font,
                            items: [
                              for (final f in {
                                'EditionSerif': '思源宋体',
                                'EditionSans': '思源黑体',
                                'EditionKai': '霞鹜文楷'
                              }.entries)
                                DropdownMenuItem(
                                    value: f.key,
                                    child: Text(f.value,
                                        style: TextStyle(
                                            fontFamily: ReadingPreferences
                                                .families[f.key])))
                            ],
                            onChanged: (v) {
                              if (v == null) return;
                              set(() => data['font'] = v);
                              unawaited(_guard(
                                  c,
                                  () => ThemeFontService.instance.ensure(
                                      ReadingPreferences(data).family)));
                            }),
                        slider('字号', 'size', prefs.size, 14, 26, 12),
                        slider('行高', 'height', prefs.height, 1.35, 2.4, 21),
                        slider('段距', 'spacing', prefs.spacing, 4, 30, 26)
                      ],
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('动态效果'),
                          value: prefs.motion,
                          onChanged: (v) => set(() => data['motion'] = v)),
                      DropdownButtonFormField<int>(
                          decoration:
                              const InputDecoration(labelText: '当前世界的游戏面板'),
                          initialValue: look,
                          items: [
                            for (final e in panelNames.indexed)
                              DropdownMenuItem(value: e.$1, child: Text(e.$2))
                          ],
                          onChanged: (v) => set(() => look = v!))
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('应用'))
                ]);
          }));
  if (ok != true || !context.mounted) return;
  await _guard(context, () async {
    await app.updateEdition('@reader', data);
    await app.updateEdition(book.id, {'look': look});
  });
}

class EditionPanel extends StatelessWidget {
  const EditionPanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) {
    final app = c.watch<AppStateController>();
    final look = app.edition.world(app.currentCharacter?.id ?? '').look;
    final art = [
      app.settings.themeId,
      'flower_not_flower',
      'mint',
      'rain_radio',
      'rift_relay'
    ][look];
    final color = const [
      _ruby,
      Color(0xff997033),
      Color(0xff347f78),
      Color(0xff855230),
      Color(0xff3c87a5)
    ][look];
    return DecoratedBox(
        decoration: BoxDecoration(
            color: AppTheme.panel,
            borderRadius: BorderRadius.circular(look == 2 ? 22 : 8),
            border: Border.all(color: color, width: look == 1 ? 3 : 1),
            image: DecorationImage(
                image: AssetImage(editionArt(art, 9)),
                opacity: .13,
                fit: BoxFit.cover)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Icon(
                    const [
                      Icons.auto_stories,
                      Icons.history_edu,
                      Icons.smartphone,
                      Icons.folder_open,
                      Icons.terminal
                    ][look],
                    color: color),
                const SizedBox(width: 8),
                Text(panelNames[look],
                    style: TextStyle(
                        fontFamily: look == 4 ? 'monospace' : 'AbyssSerif',
                        fontWeight: FontWeight.bold))
              ])),
          Flexible(child: child)
        ]));
  }
}

class ChapterPlate extends StatelessWidget {
  const ChapterPlate({super.key, required this.chapter, required this.theme});
  final EditionMap chapter;
  final String theme;
  @override
  Widget build(BuildContext c) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: 140,
            width: double.infinity,
            child: Image.asset(editionArt(theme, _variant('${chapter['id']}')),
                fit: BoxFit.cover)),
        const SizedBox(height: 12),
        Text('${chapter['title'] ?? "序章"}', style: _heading),
        Text([chapter['time'], chapter['location']]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' · ')),
      ]));
}
