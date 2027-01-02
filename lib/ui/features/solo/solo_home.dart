import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pa_bottom_nav.dart';
import '../../../data/services/browser_theme.dart';
import '../../../data/services/prompt_inbox.dart';
import '../../../data/solo_store.dart';
import 'solo_chat.dart';
import 'solo_pages.dart';
import 'solo_ui.dart';

/// The P0 five-tab shell: 有余 / 日程 / 任务 / 钱包 / 我的.
///
/// All tabs hold no private copies of business data; they render [soloStore]
/// directly. The landing page's three script prompts still arrive through the
/// same `promptInbox` bridge; they are queued until the chat is idle, so a
/// click while a reply is being prepared never interleaves two runs.
class SoloHomeShell extends StatefulWidget {
  const SoloHomeShell({super.key, required this.onLogout});
  final Future<void> Function() onLogout;

  @override
  State<SoloHomeShell> createState() => _SoloHomeShellState();
}

class _SoloHomeShellState extends State<SoloHomeShell> {
  final List<PromptRequest> _queue = [];
  int _tab = 0;

  SoloStore get store => soloStore;

  @override
  void initState() {
    super.initState();
    promptInbox.addListener(_onPrompt);
    store.addListener(_drain);
    _syncThemeColor();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncThemeColor(resample: true);
      _onPrompt();
      _drain();
    });
  }

  @override
  void dispose() {
    // Login / splash sit on a white canvas; never leave Safari's status bar
    // sampling the tool-tab warm grey after the shell goes away.
    setBrowserThemeColor('#FFFFFF');
    promptInbox.removeListener(_onPrompt);
    store.removeListener(_drain);
    _queue.clear();
    super.dispose();
  }

  void _onPrompt() {
    final request = promptInbox.value;
    if (request == null) return;
    promptInbox.value = null;
    _queue.add(request);
    _drain();
  }

  void _drain() {
    if (_queue.isEmpty || store.chatBusy) return;
    final text = _queue.removeAt(0).text;
    unawaited(_sendQueued(text));
  }

  Future<void> _sendQueued(String text) async {
    await store.submitText(text);
    if (mounted) _drain();
  }

  void _selectTab(int index) {
    if (_tab == index) return;
    setState(() => _tab = index);
    _syncThemeColor(resample: true);
  }

  void _syncThemeColor({bool resample = false}) => setBrowserThemeColor(
    _tab == 0 ? '#FFFFFF' : '#F7F6F3',
    resample: resample,
  );

  Future<void> _openTask(String taskId) async {
    // Task detail is gallery-white, unlike the tool tabs that open it.
    setBrowserThemeColor('#FFFFFF', resample: true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SoloTaskDetailPage(
          store: store,
          taskId: taskId,
          onBack: () => Navigator.of(context).pop(),
        ),
      ),
    );
    if (mounted) _syncThemeColor(resample: true);
  }

  Future<void> _openBills() async {
    // Bills is the warm-canvas wallet detail page.
    setBrowserThemeColor('#F7F6F3', resample: true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnimatedBuilder(
          animation: store,
          builder: (_, _) => SoloBillsPage(
            store: store,
            onOpenTask: _openTask,
            onBack: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
    if (mounted) _syncThemeColor(resample: true);
  }

  Future<void> _openDelegation() async {
    setBrowserThemeColor('#FFFFFF', resample: true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnimatedBuilder(
          animation: store,
          builder: (_, _) => SoloDelegationPage(
            store: store,
            onBack: () => Navigator.of(context).pop(),
            onAdjust: () => showSoloSlotsSheet(context, store),
          ),
        ),
      ),
    );
    if (mounted) _syncThemeColor(resample: true);
  }

  Future<void> _openAbout() async {
    setBrowserThemeColor('#FFFFFF', resample: true);
    await context.push('/pages/about');
    if (mounted) _syncThemeColor(resample: true);
  }

  void _openSlots() {
    showSoloSlotsSheet(context, store);
  }

  Future<void> _logout() async {
    await widget.onLogout();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      // 有余 chat stays gallery-white; the four tool tabs sit on a whisper of
      // warm grey so their pure-white cards can float.
      backgroundColor: _tab == 0 ? Colors.white : SoloColor.tabCanvas,
      resizeToAvoidBottomInset: false,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: IndexedStack(
            index: _tab,
            children: [
              SoloChatPage(
                store: store,
                onOpenTask: _openTask,
                onOpenSchedule: () => _selectTab(1),
              ),
              SoloSchedulePage(
                store: store,
                onOpenTask: _openTask,
                onAdjust: _openSlots,
                onDelegation: _openDelegation,
              ),
              SoloTasksPage(store: store, onOpenTask: _openTask),
              SoloWalletPage(
                store: store,
                onOpenTask: _openTask,
                onOpenBills: _openBills,
              ),
              SoloMinePage(
                store: store,
                onOpenDelegation: _openDelegation,
                onAdjust: _openSlots,
                onOpenAbout: _openAbout,
                onLogout: _logout,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: PaBottomNav(index: _tab, onTap: _selectTab),
    ),
  );
}
