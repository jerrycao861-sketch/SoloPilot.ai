import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'speech.dart';

/// H5 voice input through the browser's speech recognition, as 原设计稿's
/// src/demo/useVoiceInput.ts does: Chinese, one utterance, final result only.
SpeechInput platformSpeech() => _BrowserSpeech();

class _BrowserSpeech implements SpeechInput {
  JSObject? _active;

  JSFunction? get _constructor {
    final ctor =
        globalContext['SpeechRecognition'] ??
        globalContext['webkitSpeechRecognition'];
    return ctor.isA<JSFunction>() ? ctor as JSFunction : null;
  }

  @override
  bool get available => _constructor != null;

  @override
  Future<String?> listen() {
    final ctor = _constructor;
    if (ctor == null) {
      return Future.error(const SpeechFailure('当前浏览器不支持语音输入，请使用文字输入。'));
    }
    final recognition = ctor.callAsConstructor<JSObject>();
    recognition['lang'] = 'zh-CN'.toJS;
    recognition['continuous'] = false.toJS;
    recognition['interimResults'] = false.toJS;
    final done = Completer<String?>();
    var text = '';
    recognition['onresult'] = ((JSObject event) {
      final results = event['results']! as JSObject;
      final count = (results['length']! as JSNumber).toDartInt;
      final out = StringBuffer();
      for (var i = 0; i < count; i++) {
        final result = results.callMethod<JSObject>('item'.toJS, i.toJS);
        final best = result.callMethod<JSObject>('item'.toJS, 0.toJS);
        out.write((best['transcript']! as JSString).toDart);
      }
      text = out.toString();
    }).toJS;
    recognition['onerror'] = ((JSObject event) {
      final code = (event['error'] as JSString?)?.toDart;
      if (!done.isCompleted) {
        done.completeError(
          SpeechFailure(switch (code) {
            'not-allowed' => '麦克风未授权，可以使用文字输入或在浏览器设置中授权。',
            'no-speech' => '没有听清，请再说一次，或直接输入文字。',
            _ => '语音识别暂不可用，请使用文字输入。',
          }),
        );
      }
    }).toJS;
    recognition['onend'] = ((JSObject _) {
      _active = null;
      if (!done.isCompleted) done.complete(text.trim().isEmpty ? null : text);
    }).toJS;
    try {
      recognition.callMethod<JSAny?>('start'.toJS);
      _active = recognition;
    } catch (_) {
      return Future.error(const SpeechFailure('无法启动语音输入，请稍后重试或使用文字输入。'));
    }
    return done.future;
  }

  @override
  void finish() => _active?.callMethod<JSAny?>('stop'.toJS);
}
