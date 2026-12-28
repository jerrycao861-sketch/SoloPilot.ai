import 'package:material_ui/material_ui.dart';

/// Color System v2.1 for the main conversation stream.
///
/// The canvas is a gallery white in light mode and #141519 in dark mode. AI
/// replies are unframed text on that canvas; user utterances sit in a
/// hue-free warm-grey bubble. Floating chrome (header avatar, top capsule and
/// the bottom voice bar) gets the same hairline + soft warm shadow.
///
/// A2UI / decision cards are intentionally outside this palette for now —
/// they keep their existing colours until the card pass.
@immutable
class ConversationStyle {
  const ConversationStyle({
    required this.isDark,
    required this.canvas,
    required this.ink,
    required this.secondary,
    required this.muted,
    required this.subtle,
    required this.userBubble,
    required this.hairline,
    required this.chrome,
    required this.headerTint,
    required this.composerTint,
    required this.chromeBorder,
    required this.chromeShadow,
    required this.sendBackground,
    required this.onSend,
    required this.sendDisabledBackground,
    required this.sendDisabledForeground,
    required this.placeholder,
    required this.accentCoral,
    required this.accentTeal,
    required this.goldTint,
    required this.goldInk,
    required this.typingOrb,
    required this.card,
    required this.cardBorder,
    required this.cardShadow,
  });

  final bool isDark;
  final Color canvas;
  final Color ink;
  final Color secondary;
  final Color muted;
  final Color subtle;
  final Color userBubble;
  final Color hairline;
  final Color chrome;
  final Color headerTint;
  final Color composerTint;
  final Color chromeBorder;
  final Color chromeShadow;
  final Color sendBackground;
  final Color onSend;
  final Color sendDisabledBackground;
  final Color sendDisabledForeground;
  final Color placeholder;
  final Color accentCoral;
  final Color accentTeal;
  final Color goldTint;
  final Color goldInk;
  final Color typingOrb;

  /// Dark/light card tokens are carried for the follow-up card pass only.
  final Color card;
  final Color cardBorder;
  final Color cardShadow;

  static const light = ConversationStyle(
    isDark: false,
    canvas: Color(0xffffffff),
    ink: Color(0xff181a1f),
    secondary: Color(0xff5e626b),
    muted: Color(0xff94918a),
    subtle: Color(0xfff6f4f0),
    userBubble: Color(0xfff4f2ee),
    hairline: Color(0xffefece6),
    chrome: Color(0xffffffff),
    headerTint: Color(0xebffffff),
    composerTint: Color(0xf2ffffff),
    chromeBorder: Color(0x0f181a1f),
    chromeShadow: Color(0x14201c16),
    sendBackground: Color(0xff181a1f),
    onSend: Color(0xffffffff),
    sendDisabledBackground: Color(0xffefece6),
    sendDisabledForeground: Color(0xffa8a296),
    placeholder: Color(0xff94918a),
    accentCoral: Color(0xffd45743),
    accentTeal: Color(0xff2d9b95),
    goldTint: Color(0xfffef6e8),
    goldInk: Color(0xffb06a10),
    typingOrb: Color(0xff181a1f),
    card: Color(0xffffffff),
    cardBorder: Color(0xffefece6),
    cardShadow: Color(0x0c201c16),
  );

  static const dark = ConversationStyle(
    isDark: true,
    canvas: Color(0xff141519),
    ink: Color(0xfff5f4f0),
    secondary: Color(0xffa9adb7),
    muted: Color(0xff7c808a),
    subtle: Color(0xff252831),
    userBubble: Color(0xff252831),
    hairline: Color(0xff2a2e38),
    chrome: Color(0xff1d2028),
    headerTint: Color(0xeb141519),
    composerTint: Color(0xf21d2028),
    chromeBorder: Color(0xff2a2e38),
    chromeShadow: Color(0x47000000),
    sendBackground: Color(0xfff5f4f0),
    onSend: Color(0xff141519),
    sendDisabledBackground: Color(0xff2a2e38),
    sendDisabledForeground: Color(0xff6f7480),
    placeholder: Color(0xff7c808a),
    accentCoral: Color(0xffd45743),
    accentTeal: Color(0xff2d9b95),
    goldTint: Color(0xff2b251c),
    goldInk: Color(0xffe8b56a),
    typingOrb: Color(0xfff5f4f0),
    card: Color(0xff1d2028),
    cardBorder: Color(0xff2a2e38),
    cardShadow: Color(0x47000000),
  );

  /// `?theme=dark` / `?theme=light` win over the platform brightness so the
  /// stream can be checked deterministically in a browser.
  static ConversationStyle of(BuildContext context) {
    final theme = Uri.base.queryParameters['theme'];
    if (theme == 'dark') return dark;
    if (theme == 'light') return light;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark
        ? dark
        : light;
  }
}
