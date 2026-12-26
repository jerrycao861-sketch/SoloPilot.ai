import 'package:flutter/widgets.dart';

import 'rpx.dart';
import 'solo_pilot_mascot.dart';

/// 兼容旧调用：现在统一走新的 SoloPilot · 有余品牌形象。
@Deprecated('Use SoloPilotMascot instead.')
class AssistantAvatar extends StatelessWidget {
  const AssistantAvatar({super.key, this.size, this.live = false});
  final double? size;

  /// 会眨眼和呼吸（旧的 AiAvatar live）。
  final bool live;

  @override
  Widget build(BuildContext context) => SoloPilotMascot(
    variant: MascotVariant.icon,
    size: size ?? rpx(82),
    interactive: live,
  );
}
