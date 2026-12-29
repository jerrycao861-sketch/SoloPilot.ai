import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/repositories/biz_repository.dart';
import 'routing/panel_transitions.dart';
import 'routing/zhuanle_routes.dart';
import 'data/services/photo_pick.dart';
import 'data/services/prompt_inbox.dart';
import 'ui/core/pa_bottom_nav.dart';
import 'ui/core/red_dots.dart';
import 'ui/core/page_kit.dart' show ask, toast;
import 'ui/features/business/views/account_pages.dart' show demoIdentitySample;
import 'ui/features/business/views/panels.dart';
import 'ui/features/business/views/wallet_pages.dart';
import 'ui/features/conversation/view_models/conversation_view_model.dart';
import 'ui/features/conversation/views/cards/card_style.dart';
import 'ui/features/conversation/views/cards/pa_catalog.dart';
import 'ui/features/conversation/views/cards/zhuanle/zhuanle_catalog.dart';
import 'ui/features/conversation/views/conversation_page.dart';
import 'ui/features/session/view_models/pa_view_model.dart';
import 'ui/features/session/views/login_form.dart';

const _tight = TextStyle(letterSpacing: 0);

class PaApp extends StatefulWidget {
  const PaApp({super.key, required this.model, this.fontFamily});
  final PaViewModel model;
  final String? fontFamily;
  @override
  State<PaApp> createState() => _PaAppState();
}

class _PaAppState extends State<PaApp> {
  final _services = AppServices();

  /// 演示站默认免登：手机裸链、主屏 start_url、二维码都直接进对话；
  /// 想走欢迎开屏 → 登录流程时显式加 ?guest=0。原生端保持原行为。
  final _guestMode = kIsWeb
      ? Uri.base.queryParameters['guest'] != '0'
      : Uri.base.queryParameters['guest'] == '1';
  late final Future<void> _startup;
  var _ready = false;
  late final GoRouter _router = GoRouter(
    navigatorKey: photoNavigator,
    initialLocation: _guestMode ? homePath : splashPath,
    refreshListenable: widget.model,
    routes: zhuanleRoutes(
      services: _services,
      home: (_) => _screen(login: false),
      login: (_) => _screen(login: true),
      onLogout: _logout,
    ),
    // 未登录只能停在公开页（登录、协议、下载）；登录后离开登录页（index.vue onLoad / login.vue）。
    redirect: (context, state) {
      if (!_ready) return null;
      final path = state.uri.path;
      final signedIn = widget.model.username != null;
      // ?guest=1：免短信验证码载入体验账号，直接落到对话页。
      if (_guestMode && signedIn && (path == splashPath || path == loginPath)) {
        return homePath;
      }
      final public = zhuanlePages.any((p) => p.public && p.location == path);
      if (!signedIn && !public) return loginPath;
      if (signedIn && path == loginPath) return homePath;
      return null;
    },
  );

  @override
  void initState() {
    super.initState();
    GoRouter.optionURLReflectsImperativeAPIs = true;
    widget.model.addListener(_syncBusinessSession);
    _syncBusinessSession();
    _startup = widget.model
        .initialize()
        .then((_) async {
          // 网页端默认免登直达对话：PC iframe、二维码、手机裸链和主屏入口
          // 行为一致；?guest=0 才保留欢迎开屏 → 登录流程。
          if (_guestMode && widget.model.session == null) {
            await widget.model.loginByMockDevice(agreed: true);
          }
        })
        .whenComplete(() {
          if (!mounted) return;
          setState(() => _ready = true);
          _router.refresh();
        });
  }

  Future<void> _logout() async {
    await widget.model.logout();
    if (mounted && widget.model.session == null) _router.go(loginPath);
  }

  void _syncBusinessSession() {
    final session = widget.model.session;
    final previous = _services.biz;
    if (identical(previous?.session, session)) return;
    final dots = _services.dots;
    final repository = widget.model.repository;
    _services.dots = session == null
        ? null
        : RedDots(
            read: () => repository.redDots(session),
            write: (value) => repository.saveRedDots(session, value),
          );
    _services.biz = session == null
        ? null
        : BizRepository(widget.model.repository.gateway, session);
    // A mounted page releases its listener when the router updates.
    if (previous != null) Future.microtask(previous.dispose);
    if (dots != null) Future.microtask(dots.dispose);
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'SoloPilot--有余 · AI个人赚钱助手',
    routerConfig: _router,
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Pa.primary,
        primary: Pa.primary,
      ),
      fontFamily: widget.fontFamily,
      // 旧版 App 没有额外字距；Material 默认会加。
      textTheme: const TextTheme(
        titleLarge: _tight,
        titleMedium: _tight,
        titleSmall: _tight,
        bodyLarge: _tight,
        bodyMedium: _tight,
        bodySmall: _tight,
        labelLarge: _tight,
        labelMedium: _tight,
        labelSmall: _tight,
      ),
      scaffoldBackgroundColor: const Color(0xfff8f7fb),
    ),
  );

  /// 首页是对话，登录页是登录表单；登录状态变了由路由换页，换页时先空着。
  Widget _screen({required bool login}) => FutureBuilder<void>(
    future: _startup,
    builder: (context, startup) => ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final vm = widget.model;
        if (startup.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final signedIn = vm.username != null;
        return Scaffold(
          // 登录页（开屏）背景用白色，与海报图底色一致；对话页用页面底色。
          backgroundColor: signedIn ? Pa.page : const Color(0xffffffff),
          body: SafeArea(
            // 对话页的标题栏、输入区要铺到屏幕边，自己留安全区。
            top: false,
            bottom: false,
            child: Column(
              children: [
                // 登录失效的提示放在自动拉起的登录窗口里，这里不重复。
                if (vm.error case final error? when !login)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      width: double.infinity,
                      color: const Color(0xfffff0ed),
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        error,
                        style: const TextStyle(color: Color(0xff8f261b)),
                      ),
                    ),
                  ),
                Expanded(
                  child: switch ((login, signedIn)) {
                    (false, true) => _Conversation(
                      key: ValueKey(vm.username),
                      model: vm,
                      services: _services,
                      onLogout: _logout,
                    ),
                    (true, false) => LoginForm(vm),
                    _ => const SizedBox.shrink(),
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  void dispose() {
    widget.model.removeListener(_syncBusinessSession);
    _router.dispose();
    _services.biz?.dispose();
    _services.dots?.dispose();
    _services.dispose();
    super.dispose();
  }
}

/// One conversation per signed-in user; it goes away with the session.
class _Conversation extends StatefulWidget {
  const _Conversation({
    super.key,
    required this.model,
    required this.services,
    required this.onLogout,
  });
  final PaViewModel model;
  final AppServices services;
  final Future<void> Function() onLogout;

  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<_Conversation> {
  ConversationViewModel? _vm;
  final List<PromptRequest> _promptQueue = [];
  BizRepository? get _biz => widget.services.biz;

  /// 0 AI 助理、1 日程、2 任务、3 钱包、4 我的。
  int _tab = 0;
  String? _ordersFilter;

  static int? _tabFor(String target) => switch (target) {
    'schedule' => 1,
    'orders' => 2,
    'wallet' => 3,
    'me' => 4,
    _ => null,
  };

  void _selectTabFor(String target) {
    final index = _tabFor(target);
    if (index != null) _selectTab(index);
  }

  void _selectTab(int index, {String? filter}) {
    if (!mounted) return;
    setState(() {
      _tab = index;
      _ordersFilter = index == 2 && filter != null ? filter : null;
    });
    final dots = widget.services.dots;
    if (dots == null) return;
    if (index == 2) unawaited(dots.clear(RedDot.orders));
    if (index == 3) unawaited(dots.clear(RedDot.wallet));
  }

  Widget _tabPage(BuildContext context, int index) {
    final biz = _biz;
    if (biz == null) return const Center(child: CircularProgressIndicator());
    final dots = widget.services.dots;
    final Widget page = switch (index) {
      1 => SchedulePage(biz: biz, embedded: true),
      2 => SeenOnOpen(
        dots: dots,
        dot: RedDot.orders,
        child: OrdersPage(
          biz: biz,
          filter: _ordersFilter,
          dots: dots,
          embedded: true,
        ),
      ),
      3 => SeenOnOpen(
        dots: dots,
        dot: RedDot.wallet,
        child: WalletPage(biz: biz, embedded: true),
      ),
      4 => MinePage(biz: biz, onLogout: widget.onLogout, embedded: true),
      _ => const SizedBox.shrink(),
    };
    return MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: page,
    );
  }

  @override
  void initState() {
    super.initState();
    promptInbox.addListener(_onPromptInbox);
    _onPromptInbox();
    _start();
  }

  /// A recommended test prompt from the PC landing page. Prompts can arrive
  /// while guest login / the initial conversation is still loading, so queue
  /// them and send only when the conversation is ready and idle.
  void _onPromptInbox() {
    final request = promptInbox.value;
    if (request == null) return;
    promptInbox.value = null;
    _promptQueue.add(request);
    _drainPrompt();
  }

  void _drainPrompt() {
    final vm = _vm;
    if (vm == null || vm.loading || vm.busy || vm.threadId == null) return;
    if (_promptQueue.isEmpty) return;
    final request = _promptQueue.removeAt(0);
    unawaited(vm.send(request.text, source: InputSource.keyboard));
  }

  Future<void> _start() async {
    final catalog = await loadPaCatalog(rootBundle);
    final zhuanle = await loadZhuanleCatalog(rootBundle);
    final session = widget.model.session;
    if (!mounted || session == null) return;
    setState(() {
      _vm = ConversationViewModel(
        repository: widget.model.repository,
        session: session,
        catalog: catalog,
        extraCatalogs: [zhuanle],
        onClientAction: _clientAction,
        onSignal: _signal,
      );
      _vm!
        ..addListener(_syncDots)
        ..open();
    });
    widget.services.onWrote = _vm!.refresh;
    widget.services.cardRect = (id) => _vm?.cardRect?.call(id);
  }

  /// 挑到活的结果卡让「任务」和「待开始」亮红点，到账卡让「钱包」亮。
  void _syncDots() {
    final vm = _vm;
    if (vm == null || vm.loading) return;
    _drainPrompt();
    final cards = <RedDot, String>{};
    for (final entry in vm.entries) {
      final id = entry.surfaceId;
      if (id == null || entry.archived) continue;
      final root = vm.surface(id)?.componentsModel.get('root');
      final key = '${vm.threadId}/${entry.id}';
      switch (root?.type) {
        case 'TaskBundle':
          final promise = root!.properties['promise'];
          final started = promise is Map && promise['state'] == 'confirmed';
          // 确认开始第 1 单后，「任务」入口再亮一次。
          cards[RedDot.orders] = started ? '$key/started' : key;
          cards[RedDot.pending] = key;
        // 只挑到 1 单的结果卡能点开或开始；平时问订单出的同款卡不能，也不亮红点。
        case 'SingleTask'
            when root!.properties['open'] != null ||
                root.properties['start'] != null:
          cards[RedDot.orders] = cards[RedDot.pending] = key;
        case 'PaidReceipt':
          cards[RedDot.wallet] = key;
      }
    }
    unawaited(widget.services.dots?.show(cards));
  }

  /// Pages a card or the agent may open (路径同 原设计稿 `src/demo/routes.ts`).
  /// Targets outside the whitelist are ignored, as 原设计稿 does.
  void _open(String target, Map<String, dynamic> params, {Object? from}) {
    if (_biz == null || !mounted) return;
    final tab = _tabFor(target);
    if (tab != null) {
      _selectTab(
        tab,
        filter: target == 'orders' && params['filter'] is String
            ? params['filter'] as String
            : null,
      );
      return;
    }
    final location = switch (target) {
      'fulfill' when params['id'] is String => Routes.fulfill(
        params['id'] as String,
        insurance: params['focus'] == 'insurance',
      ),
      'income' => Routes.income('${params['tab'] ?? 'settled'}'),
      'orders' => Routes.assistantFunction(
        target,
        filter: params['filter'] as String?,
      ),
      'schedule' ||
      'wallet' ||
      'messages' ||
      'me' => Routes.assistantFunction(target),
      'notices' => '/pages/notices/notices',
      'preferences' => '/pages/preferences/preferences',
      'entrust' => '/pages/entrust/entrust',
      'memory' => '/pages/memory/memory',
      'realname' => '/pages/account/realname',
      _ => null,
    };
    if (location != null) context.push(location, extra: from);
  }

  /// 这几张卡上的入口由卡片放大成页面（旧版 App 的 openFromCard），其余照常跳转。
  static const _growing = {
    'FulfillStep': 'fulfill',
    'PaidReceipt': 'wallet',
    'TaskSchedule': 'orders',
  };

  Object? _fromCard(String surfaceId, Object? target) {
    final card = _vm?.surface(surfaceId)?.componentsModel.get('root')?.type;
    return _growing[card] == target && _vm?.cardRect?.call(surfaceId) != null
        ? PanelFrom.card(surfaceId)
        : null;
  }

  /// 会话里实名卡认证通过后要脱敏显示的资料。卡片已认证、账号自己却没有实名资料，
  /// 只会是演示场景（演示实名不写账号），这时用演示实名页的示例资料，刷新后也一样。
  Future<Map<String, dynamic>> _realname() async {
    final info = await _biz!.map('customerAuthStatus');
    return '${info['name'] ?? ''}'.isNotEmpty ? info : demoIdentitySample;
  }

  Future<void> _openFindWorkIdentity(
    String surfaceId, {
    required bool demo,
  }) async {
    final vm = _vm;
    if (_biz == null || vm == null || !mounted) return;
    final completed = await context.push<bool>(
      '/pages/account/realname?from=find-work${demo ? '&demo=1' : ''}',
      extra: PanelFrom.menu,
    );
    if (mounted && identical(vm, _vm)) {
      await vm.recheckFindWorkIdentity(
        completedDemoCard: demo && completed == true ? surfaceId : null,
      );
    }
  }

  void _clientAction(
    String name,
    Map<String, dynamic> context,
    String surfaceId,
  ) {
    switch (name) {
      case 'client.open':
        final target = context['target'];
        final card = _vm?.surface(surfaceId)?.componentsModel.get('root');
        if (target == 'realname' &&
            card?.type == 'VerifyCard' &&
            card?.properties['variant'] == 'find_work_identity') {
          unawaited(
            _openFindWorkIdentity(
              surfaceId,
              demo: context['demoIdentity'] == true,
            ),
          );
        } else {
          _open('$target', context, from: _fromCard(surfaceId, target));
        }
      case 'client.tab':
        _open('${context['tab']}', const {});
      case 'client.navigate' when context['keyword'] is String:
        // 演示版不打开真实导航。
        toast(this.context, '演示版：导航链接仅作展示');
      case 'client.alert':
        // 说明框（uni.showModal，只有一个按钮），如「核对健康证」的要求。
        unawaited(
          ask(
            this.context,
            title: '${context['title'] ?? ''}',
            content: '${context['content'] ?? ''}',
            confirm: '${context['confirm'] ?? '知道了'}',
            cancel: null,
          ),
        );
    }
  }

  void _signal(String name, Map<String, dynamic> value) {
    if (name == 'pa.invalidate') {
      _biz?.invalidate();
    } else if (name == 'pa.nav') {
      final params = value['params'];
      _open(
        '${value['target']}',
        params is Map ? Map<String, dynamic>.from(params) : const {},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    if (vm == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      backgroundColor: Pa.page,
      // 外层 _screen 的 Scaffold 已经避让键盘，这里不再二次收缩。
      resizeToAvoidBottomInset: false,
      body: IndexedStack(
        index: _tab,
        children: [
          MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: ConversationPage(
              vm: vm,
              dots: widget.services.dots,
              onOpenPanel: _selectTabFor,
              onOpenMessages: () => _open('messages', const {}),
              realname: _biz == null ? null : _realname,
            ),
          ),
          for (var i = 1; i < 5; i++)
            _tab == i ? _tabPage(context, i) : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: PaBottomNav(
        index: _tab,
        onTap: _selectTab,
        dots: widget.services.dots,
      ),
    );
  }

  @override
  void dispose() {
    promptInbox.removeListener(_onPromptInbox);
    _promptQueue.clear();
    widget.services.onWrote = null;
    widget.services.cardRect = null;
    _vm?.dispose();
    super.dispose();
  }
}
