import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/solo_store.dart';
import 'routing/zhuanle_routes.dart' show homePath, loginPath, splashPath;
import 'ui/core/solo_pilot_mascot.dart';
import 'ui/features/session/view_models/pa_view_model.dart';
import 'ui/features/session/views/entry_pages.dart';
import 'ui/features/session/views/login_agreement.dart';
import 'ui/features/session/views/login_form.dart';
import 'ui/features/session/views/splash_screen.dart';
import 'ui/features/solo/solo_home.dart';

const _tight = TextStyle(letterSpacing: 0);

class PaApp extends StatefulWidget {
  const PaApp({
    super.key,
    required this.model,
    this.fontFamily,
    this.fontFamilyFallback,
  });
  final PaViewModel model;
  final String? fontFamily;
  final List<String>? fontFamilyFallback;
  @override
  State<PaApp> createState() => _PaAppState();
}

class _PaAppState extends State<PaApp> {
  /// 演示站默认免登：手机裸链、主屏 start_url、二维码都直接进对话；
  /// 想走欢迎开屏 → 登录流程时显式加 ?guest=0。原生端保持原行为。
  ///
  /// PC 官网右侧真机用 `?guest=0&flow=login`：即使浏览器里还留着上次的
  /// 登录态，也先清掉并回到 欢迎开屏 → 登录 → 对话 的完整演示路径。
  bool get _forceLogin => kIsWeb && Uri.base.queryParameters['flow'] == 'login';

  late final bool _guestMode =
      !_forceLogin &&
      (kIsWeb
          ? Uri.base.queryParameters['guest'] != '0'
          : Uri.base.queryParameters['guest'] == '1');

  late final Future<void> _startup;
  var _ready = false;

  late final GoRouter _router = GoRouter(
    initialLocation: _guestMode ? homePath : splashPath,
    refreshListenable: widget.model,
    routes: [
      GoRoute(path: '/', redirect: (_, _) => homePath),
      GoRoute(
        path: homePath,
        pageBuilder: (_, _) => NoTransitionPage(child: _screen(login: false)),
      ),
      GoRoute(
        path: loginPath,
        pageBuilder: (_, _) => NoTransitionPage(child: _screen(login: true)),
      ),
      GoRoute(
        path: splashPath,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          return MaterialPage(
            child: SplashPage(
              onDone: () =>
                  context.go(query['mode'] == 'launch' ? homePath : loginPath),
              mode: query['mode'] == 'launch'
                  ? SplashMode.launch
                  : SplashMode.welcome,
              theme: query['theme'] == 'dark'
                  ? MascotTheme.dark
                  : MascotTheme.light,
              durationMs: int.tryParse(query['durationMs'] ?? '') ?? 1600,
            ),
          );
        },
      ),
      GoRoute(
        path: '/pages/about',
        pageBuilder: (_, _) => const MaterialPage(child: AboutPage()),
      ),
      GoRoute(
        path: '/pages/account/agreement',
        pageBuilder: (context, state) => MaterialPage(
          child: AgreementPage(
            privacy: state.uri.queryParameters['type'] == 'privacy',
          ),
        ),
      ),
    ],
    redirect: (context, state) {
      if (!_ready) return null;
      final path = state.uri.path;
      final signedIn = widget.model.username != null;
      // ?guest=1 / 默认免登：登录完成后直接落到对话。
      if (_guestMode && signedIn && (path == splashPath || path == loginPath)) {
        return homePath;
      }
      final public =
          path == splashPath ||
          path == loginPath ||
          path == '/pages/about' ||
          path == '/pages/account/agreement';
      if (!signedIn && !public) return loginPath;
      if (signedIn && path == loginPath) return homePath;
      return null;
    },
  );

  @override
  void initState() {
    super.initState();
    GoRouter.optionURLReflectsImperativeAPIs = true;
    _startup = widget.model
        .initialize()
        .then((_) async {
          if (_forceLogin && widget.model.session != null) {
            await widget.model.clearStoredSession();
          }
          // 网页端默认免登直达对话：手机裸链、主屏入口与扫码后根路径的
          // 轻量图解一致；PC 官网右侧真机 / 全屏新窗口用 flow=login 走
          // 欢迎开屏 → 登录完整流程；?guest=0 保留同一登录路径。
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
    // A fresh demo identity starts from the P0 seed, never from the previous
    // user's local schedule/ledger.
    soloStore.reset();
    if (mounted && widget.model.session == null) _router.go(loginPath);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'SoloPilot--有余 · 个人经营副驾',
    routerConfig: _router,
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff181a1f),
        primary: const Color(0xff181a1f),
      ),
      fontFamily: widget.fontFamily,
      fontFamilyFallback: widget.fontFamilyFallback,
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
      scaffoldBackgroundColor: Colors.white,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
    ),
  );

  Widget _screen({required bool login}) => FutureBuilder<void>(
    future: _startup,
    builder: (context, startup) => ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final vm = widget.model;
        if (startup.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final signedIn = vm.username != null;
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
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
                    (false, true) => SoloHomeShell(
                      key: ValueKey(vm.username),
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
}
