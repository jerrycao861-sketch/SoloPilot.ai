import 'package:material_ui/material_ui.dart';

import '../../../../data/services/tencent_asr.dart';

/// H5 走浏览器语音识别（见 conversation_page 的 `_browser`），不展示原生录音面板。
Future<String?> showVoiceInputPanel(
  BuildContext context, {
  required TencentAsr recognizer,
  int maxSeconds = 60,
}) async => null;
