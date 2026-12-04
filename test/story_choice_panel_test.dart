import 'package:ai_roleplay_chat/services/message_content_parser.dart';
import 'package:ai_roleplay_chat/widgets/chat/story_choice_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final choices = List.generate(6, (i) {
    final index = String.fromCharCode(65 + i);
    return MessageChoice(index: index, label: 'Route $index');
  });
  final changes = <List<String>>[];
  final previews = <String>[];
  var resets = 0;
  var refreshes = 0;

  setUp(() {
    changes.clear();
    previews.clear();
    resets = 0;
    refreshes = 0;
  });

  Widget panel(String key, {int count = 6, bool enabled = true}) =>
      StoryChoicePanel(
        key: ValueKey(key),
        choices: choices.take(count).toList(),
        onChoicesSelected: enabled ? changes.add : null,
        onPreviewChoice: enabled ? (c) async => previews.add(c.index) : null,
        onRefresh: enabled ? () => refreshes++ : null,
        onResetChoices: enabled ? () => resets++ : null,
      );

  Widget host(List<Widget> children) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: Column(children: children)),
        ),
      );

  testWidgets(
      'selection follows display order and survives folding and preview',
      (tester) async {
    await tester.pumpWidget(host([panel('turn')]));
    await tester.tap(find.text('Route C'));
    await tester.tap(find.text('Route A'));
    expect(changes.last, ['Route A', 'Route C']);
    await tester.tap(find.text('收起'));
    await tester.pump();
    expect(find.text('Route A'), findsNothing);
    await tester.tap(find.text('展开'));
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.route_outlined).at(1));
    await tester.tap(find.byIcon(Icons.refresh));
    expect(previews, ['B']);
    expect(refreshes, 1);
    expect(changes, hasLength(2));
    await tester.tap(find.text('Route A'));
    await tester.pump();
    expect(changes.last, ['Route C']);
    await tester.tap(find.text('重置'));
    await tester.pump();
    expect(resets, 1);
    expect(changes, hasLength(3));
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('history and tutorial panels keep independent per-message state',
      (tester) async {
    await tester.pumpWidget(host([panel('old', count: 3), panel('new')]));
    final old = find.byKey(const ValueKey('old'));
    final latest = find.byKey(const ValueKey('new'));
    expect(
        find.descendant(of: old, matching: find.byIcon(Icons.route_outlined)),
        findsNWidgets(3));
    expect(
        find.descendant(
            of: latest, matching: find.byIcon(Icons.route_outlined)),
        findsNWidgets(6));
    await tester.tap(find.descendant(of: old, matching: find.text('Route B')));
    await tester.pump();
    expect(
        find.descendant(of: latest, matching: find.text('重置')), findsNothing);
    await tester.pumpWidget(host([panel('replacement', enabled: false)]));
    expect(find.text('重置'), findsNothing);
    await tester.tap(find.text('Route A'));
    await tester.tap(find.byIcon(Icons.route_outlined).first);
    expect(changes, hasLength(1));
    expect(previews, isEmpty);
    expect(find.byIcon(Icons.refresh), findsNothing);
  });
}
