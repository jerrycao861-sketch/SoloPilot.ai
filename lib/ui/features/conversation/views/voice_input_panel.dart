import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../../data/services/oss_image.dart';
import '../../../../data/services/tencent_asr.dart';
import '../../../core/rpx.dart';
import 'cards/card_style.dart';

/// 语音输入面板：1:1 还原 earned-2c-app `homeVoiceInput.vue`。
///
/// 返回值为识别出的文字（用户上滑取消 / 关闭 / 未听清时为 null）。
Future<String?> showVoiceInputPanel(
  BuildContext context, {
  required TencentAsr recognizer,
  int maxSeconds = 60,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xa3101010),
    builder: (_) =>
        VoiceInputPanel(recognizer: recognizer, maxSeconds: maxSeconds),
  );
}

enum _State {
  idle,
  authorizing,
  preparing,
  recording,
  processing,
  success,
  error,
}

class VoiceInputPanel extends StatefulWidget {
  const VoiceInputPanel({
    super.key,
    required this.recognizer,
    this.maxSeconds = 60,
  });

  final TencentAsr recognizer;
  final int maxSeconds;

  @override
  State<VoiceInputPanel> createState() => _VoiceInputPanelState();
}

class _VoiceInputPanelState extends State<VoiceInputPanel>
    with SingleTickerProviderStateMixin {
  static const _waveHeights = [
    6,
    20,
    6,
    24,
    10,
    6,
    18,
    22,
    14,
    26,
    20,
    14,
    9,
    20,
    14,
    9,
    20,
    14,
    20,
    14,
    9,
  ];

  final AudioRecorder _recorder = AudioRecorder();
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  _State _state = _State.idle;
  var _transcript = '';
  var _remaining = 0;
  var _cancelPending = false;
  var _errorMessage = '抱歉，未听清';
  var _originY = 0.0;
  String? _recordingPath;
  Timer? _clock;
  var _generation = 0;

  @override
  void dispose() {
    _clock?.cancel();
    _wave.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _press(double originY) async {
    if (_state == _State.recording ||
        _state == _State.processing ||
        _state == _State.authorizing ||
        _state == _State.preparing) {
      return;
    }
    HapticFeedback.lightImpact();
    final gen = ++_generation;
    _originY = originY;
    setState(() {
      _state = _State.authorizing;
      _transcript = '';
      _remaining = 0;
      _cancelPending = false;
    });
    final granted = await Permission.microphone.request();
    if (!mounted || gen != _generation) return;
    if (!granted.isGranted) {
      _showPermissionGuide();
      return;
    }
    await _startRecording(gen);
  }

  Future<void> _startRecording(int gen) async {
    setState(() => _state = _State.preparing);
    try {
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted || gen != _generation) {
        try {
          await _recorder.stop();
        } catch (_) {}
        return;
      }
      _recordingPath = path;
      if (!mounted) return;
      setState(() => _state = _State.recording);
      _wave.repeat(reverse: true);
      _clock?.cancel();
      final started = DateTime.now();
      _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
        final elapsed = DateTime.now().difference(started).inSeconds;
        final remaining = (widget.maxSeconds - elapsed).clamp(
          0,
          widget.maxSeconds,
        );
        if (!mounted) return;
        setState(() => _remaining = remaining);
        if (remaining <= 0) {
          timer.cancel();
          _finish();
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _state = _State.error;
        _errorMessage = '录音启动失败，请重试';
      });
    }
  }

  void _move(double dy) {
    if (_state != _State.recording && _state != _State.preparing) return;
    final cancel = _originY - dy > rpx(160);
    if (cancel != _cancelPending) {
      HapticFeedback.lightImpact();
      setState(() => _cancelPending = cancel);
    }
  }

  Future<void> _release() async {
    if (_state != _State.recording && _state != _State.preparing) {
      _reset();
      return;
    }
    if (_cancelPending) {
      _reset();
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    if (_state != _State.recording && _state != _State.preparing) return;
    _clock?.cancel();
    _wave.stop();
    setState(() => _state = _State.processing);
    final path = _recordingPath;
    try {
      // 即便还停在 preparing，也先停掉录音，避免后台继续采音。
      await _recorder.stop();
    } catch (_) {
      // 未真正开始前 stop 可能失败，忽略。
    }
    if (path == null) {
      _fail('抱歉，未听清');
      return;
    }
    try {
      final file = File(path);
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _fail('抱歉，未听清');
        return;
      }
      final text = await widget.recognizer.sentenceRecognition(
        audio: bytes,
        format: 'wav',
      );
      if (!mounted) return;
      if (text.trim().isEmpty) {
        _fail('抱歉，未听清');
        return;
      }
      setState(() => _state = _State.success);
      // 识别完成短暂停留后带回文字，和「识别完成」提示一起给到反馈。
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.of(context).pop(text.trim());
    } catch (error) {
      _fail(error is AsrFailure ? error.message : '语音识别暂不可用，请稍后再试');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _state = _State.error;
      _errorMessage = message;
    });
  }

  void _reset() {
    _generation++;
    _clock?.cancel();
    _wave.stop();
    _recorder.stop();
    _recordingPath = null;
    if (mounted) {
      setState(() {
        _state = _State.idle;
        _transcript = '';
        _remaining = 0;
        _cancelPending = false;
      });
    }
  }

  void _close() {
    _reset();
    Navigator.of(context).pop(null);
  }

  void _showPermissionGuide() {
    if (!mounted) return;
    setState(() => _state = _State.error);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('需要麦克风权限'),
        content: const Text('请在设置中开启麦克风权限后，重新按住说话'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              openAppSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    return Container(
      height: math.min(
        rpx(812) + safeBottom,
        MediaQuery.of(context).size.height * 0.9,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(48)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: SvgPicture.network(
              ossImage('new-home-v5.0.4/voice-background.svg'),
              fit: BoxFit.fill,
            ),
          ),
          Positioned(
            top: rpx(20),
            right: rpx(20),
            child: GestureDetector(
              onTap: _close,
              child: SizedBox(
                width: rpx(64),
                height: rpx(64),
                child: Center(
                  child: SvgPicture.network(
                    ossImage('new-home-v5.0.4/voice-close.svg'),
                    width: rpx(44),
                    height: rpx(44),
                  ),
                ),
              ),
            ),
          ),
          ..._buildBody(),
          _buildHold(safeBottom),
        ],
      ),
    );
  }

  List<Widget> _buildBody() {
    switch (_state) {
      case _State.idle:
      case _State.authorizing:
      case _State.preparing:
        return [_welcome()];
      case _State.recording:
      case _State.processing:
      case _State.success:
        return [
          _transcriptArea(),
          if (_state == _State.recording) _waves(),
          _hint(),
        ];
      case _State.error:
        return [
          Positioned(
            top: rpx(176),
            left: rpx(24),
            right: rpx(24),
            child: Column(
              children: [
                Text(
                  _errorMessage,
                  style: TextStyle(
                    fontSize: rpx(32),
                    fontWeight: FontWeight.w500,
                    color: Pa.text,
                  ),
                ),
                SizedBox(height: rpx(32)),
                Text(
                  '请长按下方按钮重试',
                  style: TextStyle(fontSize: rpx(28), color: Pa.secondary),
                ),
              ],
            ),
          ),
        ];
    }
  }

  Widget _welcome() {
    final text = switch (_state) {
      _State.authorizing => '请允许使用麦克风，授权后按住说话',
      _State.preparing => '正在准备麦克风…',
      _ => '你要找什么任务，可以试试用「普通话」这样和我说',
    };
    return Positioned(
      top: rpx(24),
      left: rpx(24),
      right: rpx(24),
      child: Column(
        children: [
          SizedBox(
            width: rpx(300),
            height: rpx(300),
            child: Stack(
              children: [
                Positioned(
                  left: rpx(62),
                  top: rpx(238),
                  width: rpx(196),
                  height: rpx(34),
                  child: SvgPicture.network(
                    ossImage('new-home-v5.0.4/home-voice/robot-shadow.svg'),
                    fit: BoxFit.contain,
                  ),
                ),
                Positioned.fill(
                  child: Image.network(
                    ossImage('new-home-v5.0.4/today/robot-mac1.gif'),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: rpx(48)),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: rpx(28),
              height: 40 / 28,
              color: Pa.secondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _transcriptArea() {
    return Positioned(
      top: rpx(84),
      left: rpx(24),
      right: rpx(24),
      height: rpx(280),
      child: Align(
        alignment: Alignment.center,
        child: Text(
          _transcript.isEmpty ? '正在听你说…' : _transcript,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: rpx(28), height: 40 / 28, color: Pa.text),
        ),
      ),
    );
  }

  Widget _waves() {
    return Positioned(
      bottom: rpx(310),
      left: 0,
      right: 0,
      height: rpx(52),
      child: Center(
        child: AnimatedBuilder(
          animation: _wave,
          builder: (_, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _waveHeights.length; i++) ...[
                if (i > 0) SizedBox(width: rpx(8)),
                Transform.scale(
                  scaleY:
                      0.3 + 0.7 * math.sin((_wave.value + i * 0.09) * math.pi),
                  child: Container(
                    width: rpx(6),
                    height: rpx(_waveHeights[i] * 2),
                    decoration: BoxDecoration(
                      color: _cancelPending
                          ? const Color(0xffe34234)
                          : const Color(0xffb6a7ff),
                      borderRadius: BorderRadius.circular(rpx(5)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _hint() {
    final text = switch (_state) {
      _State.processing => '正在识别…',
      _State.success => '识别完成',
      _ =>
        _cancelPending
            ? '松手取消'
            : _remaining > 0 && _remaining <= 10
            ? '还可说 $_remaining 秒，松手发送'
            : '松手发送 上滑取消',
    };
    return Positioned(
      bottom: rpx(226),
      left: rpx(24),
      right: rpx(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: rpx(24), color: const Color(0xff898989)),
      ),
    );
  }

  Widget _buildHold(double safeBottom) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      height: rpx(188) + safeBottom,
      child: Listener(
        onPointerDown: (event) => _press(event.position.dy),
        onPointerMove: (event) => _move(event.position.dy),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _reset(),
        child: Stack(
          children: [
            Positioned(
              left: rpx(-48),
              top: 0,
              width: MediaQuery.of(context).size.width + rpx(96),
              height: rpx(608),
              child: IgnorePointer(
                child: SvgPicture.network(
                  ossImage('new-home-v5.0.4/voice-glow.svg'),
                  fit: BoxFit.fill,
                ),
              ),
            ),
            Positioned(
              top: rpx(48),
              left: 0,
              right: 0,
              child: Center(
                child: SvgPicture.network(
                  ossImage('new-home-v5.0.4/voice-mic.svg'),
                  width: rpx(64),
                  height: rpx(64),
                ),
              ),
            ),
            if (_state == _State.idle || _state == _State.error)
              Positioned(
                top: rpx(128),
                left: 0,
                right: 0,
                child: Text(
                  '按住 说话',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: rpx(28),
                    fontWeight: FontWeight.w500,
                    color: Pa.text,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
