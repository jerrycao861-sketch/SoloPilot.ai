import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/services/live_face_camera.dart';

/// 活体动作码 → 提示文案（腾讯人脸核身动作模式）。
const _actionLabels = <int, String>{1: '请张嘴', 2: '请眨眼'};

/// 活体视频人脸核身页：前置摄像头圆形取景，按动作序列录一段视频并上传。
///
/// UI 对齐 H5 `faceAuthentication`：圆形取景框 + 蓝渐变按钮 + 三个小图标。
/// 成功 `Navigator.pop(context, true)`，失败留在页面提示重试。
class LivenessPage extends StatefulWidget {
  const LivenessPage({super.key, required this.biz, required this.cardNum});
  final BizRepository biz;
  final String cardNum;

  @override
  State<LivenessPage> createState() => _LivenessPageState();
}

class _LivenessPageState extends State<LivenessPage> {
  final _camera = LiveFaceCamera();
  List<int> _actions = const [];
  int _secondsPerAction = 2;
  int _step = 0;
  String _validateData = '';
  var _recording = false;
  var _busy = false;
  String? _error;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final started = await _camera.start();
    if (!mounted) return;
    if (!started) {
      setState(() => _error = '无法打开摄像头，请先授权');
      return;
    }
    try {
      final seq = await widget.biz.getActionSequence();
      final raw = (seq['actionSequence'] as String? ?? '').trim();
      final actions = raw
          .split(',')
          .map((s) => int.tryParse(s.trim()) ?? 0)
          .where((a) => a > 0)
          .toList();
      final sec = (seq['second'] as num?)?.toInt();
      if (actions.isEmpty) throw StateError('动作序列为空');
      if (!mounted) return;
      setState(() {
        _validateData = raw;
        _actions = actions;
        if (sec != null && sec > 0) _secondsPerAction = sec;
      });
    } on Object {
      if (mounted) setState(() => _error = '获取动作序列失败，请重试');
    }
  }

  Future<void> _start() async {
    if (_recording || _busy || _actions.isEmpty) return;
    setState(() {
      _recording = true;
      _busy = true;
      _error = null;
      _step = 0;
    });
    try {
      await _camera.startRecording();
      final total = _actions.length * _secondsPerAction;
      var index = 0;
      _ticker = Timer.periodic(Duration(seconds: _secondsPerAction), (timer) {
        index++;
        if (index >= _actions.length) {
          timer.cancel();
        } else if (mounted) {
          setState(() => _step = index);
        }
      });
      await Future<void>.delayed(Duration(seconds: total));
      _ticker?.cancel();
      final file = await _camera.stopRecording();
      if (file == null) throw StateError('录像失败');
      final bytes = await file.readAsBytes();
      final ok = await widget.biz.uploadCertifyVideo(
        videoBytes: bytes,
        videoType: 'mp4',
        livenessType: 'ACTION',
        validateData: _validateData,
        source: '2',
        cardNum: widget.cardNum,
      );
      if (!mounted) return;
      if (ok == true) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _recording = false;
          _busy = false;
          _error = '活体检测未通过，请重试';
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _recording = false;
          _busy = false;
          _error = '活体检测失败，请重试';
        });
      }
    } finally {
      _ticker?.cancel();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = _actions.isNotEmpty ? _actions[_step] : null;
    return Scaffold(
      backgroundColor: const Color(0xfff5f7fa),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xffeaf2ff), Color(0xfff8fafc)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _title,
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _faceFrame(action),
                    SizedBox(height: rpx(28)),
                    _demandHint,
                  ],
                ),
              ),
              _startButton,
            ],
          ),
        ),
      ),
    );
  }

  Widget get _title => Padding(
    padding: EdgeInsets.symmetric(vertical: rpx(24)),
    child: Text(
      '实名认证',
      style: TextStyle(
        fontSize: rpx(34),
        fontWeight: FontWeight.w700,
        color: const Color(0xff232323),
      ),
    ),
  );

  /// 圆形取景框：前置摄像头画面镜像（自拍视角）+ 淡蓝描边。
  Widget _faceFrame(int? action) => Container(
    width: rpx(560),
    height: rpx(560),
    padding: EdgeInsets.all(rpx(10)),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xff99c4ff), width: rpx(3)),
      color: Colors.black,
    ),
    child: ClipOval(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.flip(flipX: true, child: _camera.view()),
          if (_recording && action != null)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _actionLabels[action] ?? '请按提示完成动作',
                    style: TextStyle(
                      fontSize: rpx(40),
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: rpx(12)),
                  Text(
                    '${_step + 1} / ${_actions.length}',
                    style: TextStyle(fontSize: rpx(24), color: Colors.white70),
                  ),
                  SizedBox(height: rpx(16)),
                  SizedBox(
                    width: rpx(320),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(rpx(6)),
                      child: LinearProgressIndicator(
                        value: (_step + 1) / _actions.length,
                        minHeight: rpx(10),
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_error != null)
            Center(
              child: Padding(
                padding: EdgeInsets.all(rpx(20)),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.redAccent, fontSize: rpx(26)),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// 三个小图标：正对手机 / 光线充足 / 完成动作。
  Widget get _demandHint => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _demand(Icons.smartphone, '正对手机'),
      SizedBox(width: rpx(56)),
      _demand(Icons.wb_sunny_outlined, '光线充足'),
      SizedBox(width: rpx(56)),
      _demand(Icons.motion_photos_on_outlined, '完成动作'),
    ],
  );

  Widget _demand(IconData icon, String label) => Column(
    children: [
      Icon(icon, size: rpx(44), color: const Color(0xff595959)),
      SizedBox(height: rpx(10)),
      Text(
        label,
        style: TextStyle(fontSize: rpx(24), color: const Color(0xff595959)),
      ),
    ],
  );

  /// 蓝色渐变「开始识别」按钮。
  Widget get _startButton => Padding(
    padding: EdgeInsets.fromLTRB(rpx(40), rpx(16), rpx(40), rpx(32)),
    child: SizedBox(
      width: double.infinity,
      height: rpx(88),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xff00a2ff), Color(0xff006bff)],
          ),
          borderRadius: BorderRadius.circular(rpx(44)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: (_busy || _actions.isEmpty) ? null : _start,
            borderRadius: BorderRadius.circular(rpx(44)),
            child: Center(
              child: Text(
                _recording ? '录制中…' : '开始识别',
                style: TextStyle(
                  fontSize: rpx(30),
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
