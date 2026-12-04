import 'package:ai_roleplay_chat/models/bubble_style.dart';
import 'package:ai_roleplay_chat/widgets/chat/bubble_appearance.dart' as skin;
import 'package:ai_roleplay_chat/widgets/chat_message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('assistant preview, message and export use the same background',
      (tester) async {
    const custom = BubbleStyleSpec(
      userBackgroundColor: Colors.orange,
      assistantBackgroundColor: Colors.teal,
      assistantTextColor: Colors.white,
      borderRadius: 12,
      decorationText: '印',
    );
    for (final spec in [null, custom]) {
      for (final frame in ['frame_default', 'frame_moon_ticket']) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Column(children: [
            BubbleFramePreview(frameId: frame, customStyle: spec, label: '预览'),
            skin.AssistantTextBubble(
              frameId: frame,
              stickerId: 'sticker_none',
              customStyle: spec,
              child: const Text('正文'),
            ),
          ])),
        ));
        List<Color> gradient(Type type) {
          final decoration = tester
              .widget<DecoratedBox>(find
                  .descendant(
                    of: find.byType(type),
                    matching: find.byType(DecoratedBox),
                  )
                  .first)
              .decoration as BoxDecoration;
          return decoration.gradient!.colors;
        }

        expect(gradient(skin.BubbleFramePreview),
            gradient(skin.AssistantTextBubble));
        expect(ChatMessageBubble.assistantBackgrounds(frame, spec),
            gradient(skin.AssistantTextBubble));
        if (spec != null) {
          expect(find.text('印'), findsOneWidget);
          expect(
              tester.widget<Text>(find.text('预览')).style!.color, Colors.white);
        }
      }
    }
  });
}
