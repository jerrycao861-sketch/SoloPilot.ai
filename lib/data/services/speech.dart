/// Voice input that ends in one final transcript the user can still edit before sending.
abstract interface class SpeechInput {
  /// The platform can recognise speech on its own (H5: the browser has SpeechRecognition).
  bool get available;

  /// Listens for one utterance; null when nothing was heard. Fails with [SpeechFailure].
  Future<String?> listen();

  /// Stops listening; the pending [listen] completes with what was heard.
  void finish();
}

class SpeechFailure implements Exception {
  const SpeechFailure(this.message);
  final String message;
}

/// Native builds use the `pa/speech` method channel in the conversation page.
class NoSpeech implements SpeechInput {
  const NoSpeech();
  @override
  bool get available => false;
  @override
  Future<String?> listen() =>
      Future.error(const SpeechFailure('请使用键盘上的语音输入，或直接输入文字。'));
  @override
  void finish() {}
}
