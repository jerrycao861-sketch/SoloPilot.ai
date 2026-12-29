import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories/biz_repository.dart';
import '../ui/core/red_dots.dart';
import '../ui/core/solo_pilot_mascot.dart';
import '../ui/features/business/views/account_pages.dart';
import '../ui/features/business/views/fulfill_pages.dart';
import '../ui/features/business/views/panels.dart';
import '../ui/features/business/views/preference_pages.dart';
import '../ui/features/business/views/wallet_pages.dart';
import '../ui/features/conversation/views/cards/card_style.dart';
import '../ui/features/session/views/entry_pages.dart';
import '../ui/features/session/views/splash_screen.dart';
import '../ui/features/session/views/login_agreement.dart';
import 'panel_transitions.dart';

/// SoloPilot--有余 H5 的页面清单。路径沿用原型的 `#/pages/...` 形式，
/// 业务页面登录后才有数据。
class ZhuanlePage {
  const ZhuanlePage(this.path, this.title, {this.public = false});

  /// 不含前导斜杠，如 `pages/fulfill/fulfill`。
  final String path;

  /// 页面标题：`navigationBarTitleText`；没写的取页面自己标题栏上的字（收入明细、平台规则），
  /// 签到页是全屏相机没有标题栏，用 `routes.ts` 里的叫法「签到拍照」。
  final String title;

  /// 未登录也能打开。
  final bool public;

  String get location => '/$path';
}

const homePath = '/pages/index/index';
const loginPath = '/pages/login/login';
const splashPath = '/pages/splash/splash';

/// 顺序同 `src/pages.json`。
const zhuanlePages = [
  ZhuanlePage('pages/splash/splash', 'SoloPilot--有余', public: true),
  ZhuanlePage('pages/index/index', '有余'),
  ZhuanlePage('pages/assistant-function/assistant-function', 'SoloPilot--有余'),
  ZhuanlePage('pages/login/login', '登录', public: true),
  ZhuanlePage('pages/fulfill/fulfill', '任务详情'),
  ZhuanlePage('pages/checkin/checkin', '签到拍照'),
  ZhuanlePage('pages/mine/mine', '我的'),
  ZhuanlePage('pages/entrust/entrust', '我的赚钱偏好'),
  ZhuanlePage('pages/credit-records/credit-records', '计分明细'),
  ZhuanlePage('pages/preferences/preferences', '接单偏好'),
  ZhuanlePage('pages/memory/memory', '有余记住了什么'),
  ZhuanlePage('pages/notices/notices', '系统消息'),
  ZhuanlePage('pages/about', '关于这个作品', public: true),
  ZhuanlePage('pages/income/income', '收入明细'),
  ZhuanlePage('pages/account/agreement', '协议', public: true),
  ZhuanlePage('pages/account/features', '平台规则'),
  ZhuanlePage('pages/account/realname', '实名认证'),
  ZhuanlePage('pages/account/contracts', '我的签约'),
  ZhuanlePage('pages/account/contract-detail', '文件详情'),
  ZhuanlePage('pages/account/change-phone', '更换手机号'),
  ZhuanlePage('pages/account/register-guide', '完成注册', public: true),
  ZhuanlePage('pages/wallet/payment-methods', '收款方式'),
  ZhuanlePage('pages/wallet/withdraw', '提现'),
  ZhuanlePage('pages/wallet/bills', '收支明细'),
  ZhuanlePage('pages/fulfill/appeal', '申诉'),
  ZhuanlePage('pages/fulfill/insurance', '保险'),
  ZhuanlePage('pages/account/off-schedule', '休工档期'),
  ZhuanlePage('pages/account/fulfill-tools', '履约工具'),
];

/// 业务页面需要的服务：登录后由会话设置，退出时清空。
class AppServices extends ChangeNotifier {
  /// 页面改了业务数据：打开着的对话静默刷新。
  VoidCallback? onWrote;

  /// 会话里某张卡的位置（从卡片放大打开页面时用）。
  CardRect? cardRect;

  /// 入口和筛选上的红点，跟着登录的用户走。
  RedDots? dots;

  BizRepository? _biz;
  BizRepository? get biz => _biz;
  set biz(BizRepository? value) {
    if (identical(value, _biz)) return;
    _biz = value;
    value?.onWrote = () => onWrote?.call();
    notifyListeners();
  }
}

/// 打开某个页面的地址（参数名同 `src/demo/routes.ts`）。
abstract final class Routes {
  static String fulfill(String id, {bool insurance = false}) => Uri(
    path: '/pages/fulfill/fulfill',
    queryParameters: {'id': id, if (insurance) 'focus': 'insurance'},
  ).toString();
  static String income([String tab = 'settled']) => Uri(
    path: '/pages/income/income',
    queryParameters: {'tab': tab},
  ).toString();
  static String assistantFunction(String tab, {String? filter}) => Uri(
    path: '/pages/assistant-function/assistant-function',
    queryParameters: {'tab': tab, 'filter': ?filter},
  ).toString();
}

/// 首页（对话）与登录页由调用方给出；[login] 只显示登录表单。
List<RouteBase> zhuanleRoutes({
  required AppServices services,
  required WidgetBuilder home,
  required WidgetBuilder login,
  required Future<void> Function() onLogout,
}) => [
  GoRoute(path: '/', redirect: (_, _) => homePath),
  for (final page in zhuanlePages)
    GoRoute(
      path: page.location,
      pageBuilder: (context, state) {
        final query = state.uri.queryParameters;
        return panelPage(
          state,
          (id) => services.cardRect?.call(id),
          switch (page.path) {
            'pages/index/index' => home(context),
            'pages/login/login' => login(context),
            // 未登录时首页会转去登录页。
            'pages/splash/splash' => SplashPage(
              // 欢迎开屏的唯一按钮「开启有余」进入登录页；自动闪屏仍回首页，
              // 未登录时首页路由的 redirect 会再落到登录页。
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
            'pages/about' => const AboutPage(),
            'pages/account/agreement' => AgreementPage(
              privacy: query['type'] == 'privacy',
            ),
            'pages/account/register-guide' => RegisterGuidePage(
              phone: query['phone'] ?? '',
            ),
            _ => ListenableBuilder(
              listenable: services,
              builder: (context, _) => switch (services.biz) {
                // 有的页面先读数据再决定标题栏，读的时候也要有底色。
                // 同一个页面换了参数（如「我的评价」换到「技能认证」）要重新读数据。
                final biz? => Material(
                  key: ValueKey(state.uri),
                  color: Pa.page,
                  child: _business(
                    page.path,
                    query,
                    biz,
                    services.dots,
                    onLogout,
                  ),
                ),
                null => const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
              },
            ),
          },
        );
      },
    ),
];

Widget _business(
  String path,
  Map<String, String> query,
  BizRepository biz,
  RedDots? dots,
  Future<void> Function() onLogout,
) {
  final id = query['id'] ?? '';
  return switch (path) {
    'pages/assistant-function/assistant-function' => switch (query['tab']) {
      'orders' => SeenOnOpen(
        dots: dots,
        dot: RedDot.orders,
        child: OrdersPage(biz: biz, filter: query['filter'], dots: dots),
      ),
      'wallet' => SeenOnOpen(
        dots: dots,
        dot: RedDot.wallet,
        child: WalletPage(biz: biz),
      ),
      'messages' => NoticesPage(biz: biz, panel: true),
      'me' => MinePage(biz: biz, onLogout: onLogout),
      _ => SchedulePage(biz: biz),
    },
    'pages/fulfill/fulfill' => FulfillPage(
      biz: biz,
      orderId: id,
      focusInsurance: query['focus'] == 'insurance',
    ),
    'pages/checkin/checkin' => CheckinPage(biz: biz, orderId: id),
    'pages/mine/mine' => MinePage(biz: biz, onLogout: onLogout),
    'pages/entrust/entrust' => EntrustPage(biz: biz),
    'pages/credit-records/credit-records' => CreditRecordsPage(biz: biz),
    'pages/preferences/preferences' => PreferencesPage(biz: biz),
    'pages/memory/memory' => MemoryPage(biz: biz),
    'pages/notices/notices' => NoticesPage(biz: biz),
    'pages/income/income' => IncomePage(
      biz: biz,
      tab: query['tab'] ?? 'settled',
    ),
    'pages/account/features' => FeaturesPage(
      biz: biz,
      section: query['section'] ?? 'rules',
    ),
    'pages/account/realname' => RealnamePage(
      biz: biz,
      forFindWork: query['from'] == 'find-work',
      demoIdentity: query['from'] == 'find-work' && query['demo'] == '1',
    ),
    'pages/account/contracts' => ContractsPage(biz: biz),
    'pages/account/contract-detail' => ContractDetailPage(biz: biz, id: id),
    'pages/account/change-phone' => ChangePhonePage(
      biz: biz,
      onLogout: onLogout,
    ),
    'pages/wallet/payment-methods' => PaymentMethodsPage(biz: biz),
    'pages/wallet/withdraw' => WithdrawPage(biz: biz),
    'pages/wallet/bills' => BillsPage(biz: biz),
    'pages/fulfill/appeal' => AppealPage(
      biz: biz,
      recordId: query['recordId'] ?? '',
    ),
    'pages/fulfill/insurance' => InsurancePage(biz: biz),
    'pages/account/off-schedule' => OffSchedulePage(biz: biz),
    'pages/account/fulfill-tools' => FulfillToolsPage(biz: biz),
    _ => throw StateError('没有这个页面：$path'),
  };
}
