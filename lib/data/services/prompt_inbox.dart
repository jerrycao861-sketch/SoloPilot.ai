import 'package:flutter/foundation.dart';

/// A test prompt sent from the PC landing page into the embedded H5 app.
///
/// The landing posts `{type: 'solopilot:prompt', text: '...'}` to the iframe.
/// The web entry puts it here; the active conversation picks it up and sends it
/// as the next user turn. Keeping the queue outside the page lets a prompt
/// arrive while the guest login / conversation is still loading.
class PromptRequest {
  const PromptRequest(this.id, this.text);

  final int id;
  final String text;
}

final ValueNotifier<PromptRequest?> promptInbox = ValueNotifier(null);

int _nextPromptId = 0;

void enqueuePrompt(String text) {
  final value = text.trim();
  if (value.isEmpty) return;
  promptInbox.value = PromptRequest(++_nextPromptId, value);
}
