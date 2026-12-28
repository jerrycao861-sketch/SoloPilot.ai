import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/conversation_style.dart';

void main() {
  test(
    'v2.1 conversation palette uses a pure white canvas and neutral bubbles',
    () {
      const s = ConversationStyle.light;
      expect(s.isDark, isFalse);
      expect(s.canvas, const Color(0xffffffff));
      expect(s.ink, const Color(0xff181a1f));
      expect(s.userBubble, const Color(0xfff4f2ee));
      expect(s.userBubble.r, greaterThan(s.userBubble.b));
      expect(s.hairline, const Color(0xffefece6));
      expect(s.chromeBorder, const Color(0x0f181a1f));
      expect(s.chromeShadow, const Color(0x14201c16));
      expect(s.card, const Color(0xffffffff));
      expect(s.cardBorder, const Color(0xffefece6));
      expect(s.cardShadow, const Color(0x0c201c16));
    },
  );

  test('v2.1 dark conversation palette carries the shared dark tokens', () {
    const s = ConversationStyle.dark;
    expect(s.isDark, isTrue);
    expect(s.canvas, const Color(0xff141519));
    expect(s.ink, const Color(0xfff5f4f0));
    expect(s.userBubble, const Color(0xff252831));
    expect(s.hairline, const Color(0xff2a2e38));
    expect(s.chrome, const Color(0xff1d2028));
    expect(s.card, const Color(0xff1d2028));
    expect(s.cardBorder, const Color(0xff2a2e38));
    expect(s.cardShadow, const Color(0x47000000));
    expect(s.sendBackground, const Color(0xfff5f4f0));
    expect(s.onSend, const Color(0xff141519));
  });

  test('brand accents are preserved for the conversation stream', () {
    for (final s in [ConversationStyle.light, ConversationStyle.dark]) {
      expect(s.accentCoral, const Color(0xffd45743));
      expect(s.accentTeal, const Color(0xff2d9b95));
    }
  });
}
