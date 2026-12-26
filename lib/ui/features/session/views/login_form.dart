import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../../data/demo/demo_account.dart';
import '../../../../routing/panel_transitions.dart' show slidePageFromLeft;
import '../../../../routing/zhuanle_routes.dart' show homePath;
import '../../conversation/views/cards/card_style.dart';
import '../view_models/pa_view_model.dart';
import 'login_agreement.dart';
import 'login_posters.dart';
import '../../../core/pa_icon.dart';

class LoginForm extends StatefulWidget {
  const LoginForm(this.vm, {super.key});
  final PaViewModel vm;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    // 用着用着登录失效被送回来的：直接拉起登录窗口，不用再点「登录」。
    if (widget.vm.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open();
      });
    }
  }

  Future<bool?> _showSheet({required bool oneTap}) {
    final navigator = Navigator.of(context);
    final localizations = MaterialLocalizations.of(context);
    final route = ModalBottomSheetRoute<bool>(
      builder: (_) => _LoginSheet(widget.vm, oneTap: oneTap),
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      barrierLabel: localizations.modalBarrierDismissLabel,
      modalBarrierColor: const Color(0x39262432),
      backgroundColor: const Color(0xfffffefd),
      constraints: const BoxConstraints(maxWidth: 402),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(54))),
      ),
    );
    navigator.push(route);
    return route.completed;
  }

  Future<void> _open() async {
    if (_sheetOpen) return;
    final vm = widget.vm;
    setState(() => _sheetOpen = true);
    try {
      final useSms = await _showSheet(oneTap: true);
      if (mounted && useSms == true) await _showSheet(oneTap: false);
    } finally {
      if (mounted) {
        vm.dismissExpiry();
        setState(() => _sheetOpen = false);
      }
    }
  }

  /// 作品集演示入口：不需要短信验证码，直接以虚构账号进入。
  Future<void> _enterDemo() async {
    if (widget.vm.busy) return;
    await widget.vm.loginByPhone(
      demoPhone,
      demoSmsCode,
      kIsWeb
          ? 'h5'
          : defaultTargetPlatform == TargetPlatform.iOS
          ? 'ios'
          : 'android',
      agreed: true,
    );
    if (mounted && widget.vm.username != null) context.go(homePath);
  }

  @override
  Widget build(BuildContext context) => ImageFiltered(
    enabled: _sheetOpen,
    imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
    child: LoginPosters(onLogin: _open, onDemo: () => unawaited(_enterDemo())),
  );
}

class _LoginSheet extends StatefulWidget {
  const _LoginSheet(this.vm, {required this.oneTap});
  final PaViewModel vm;
  final bool oneTap;

  @override
  State<_LoginSheet> createState() => _LoginSheetState();
}

class _LoginSheetState extends State<_LoginSheet> {
  final phone = TextEditingController();
  final smsCode = TextEditingController();
  String? sentPhone;
  int phoneRevision = 0;
  String? validation;
  bool agreed = false;
  int seconds = 0;
  Timer? cooldown;
  late final _mockNumber = widget.vm.repository.mockDeviceNumber();

  String get platform => kIsWeb
      ? 'h5'
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ios'
      : 'android';
  bool get validPhone =>
      RegExp(r'^1[3-9][0-9]{9}$').hasMatch(phone.text.trim());

  Future<void> _sendCode() async {
    if (widget.vm.busy || seconds > 0) return;
    if (!validPhone) {
      setState(() => validation = '请填写正确的 11 位手机号。');
      return;
    }
    final requestedPhone = phone.text.trim();
    final revision = phoneRevision;
    setState(() => validation = null);
    await widget.vm.sendSms(requestedPhone, platform);
    if (!mounted || revision != phoneRevision || widget.vm.error != null) {
      return;
    }
    setState(() {
      sentPhone = requestedPhone;
      seconds = 60;
    });
    cooldown?.cancel();
    cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => seconds--);
      if (seconds <= 0) timer.cancel();
    });
  }

  Future<void> _submit() async {
    if (widget.vm.busy) return;
    final submittedPhone = phone.text.trim();
    final error = !validPhone
        ? '请填写正确的 11 位手机号。'
        : sentPhone != submittedPhone
        ? '请先获取验证码。'
        : smsCode.text.length != 6
        ? '请输入 6 位验证码。'
        : !agreed
        ? '请先阅读并同意用户协议和隐私政策。'
        : null;
    setState(() => validation = error);
    if (error != null) return;
    await widget.vm.loginByPhone(
      submittedPhone,
      smsCode.text,
      platform,
      agreed: agreed,
    );
    if (mounted && widget.vm.username != null) context.go(homePath);
  }

  Future<void> _submitMockDevice() async {
    if (!agreed) {
      setState(() => validation = '请先阅读并同意用户协议和隐私政策。');
      return;
    }
    setState(() => validation = null);
    await widget.vm.loginByMockDevice(agreed: agreed);
    if (mounted && widget.vm.username != null) context.go(homePath);
  }

  Widget _quickLogin(Widget? errorNotice) => FutureBuilder<String?>(
    future: _mockNumber,
    builder: (context, snapshot) {
      final number = snapshot.data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (number != null) ...[
            Text(
              number,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: rpx(58), fontWeight: FontWeight.w700),
            ),
            const Text(
              '演示环境提供登录服务',
              textAlign: TextAlign.center,
              style: TextStyle(color: Pa.secondary),
            ),
          ] else
            Text(
              snapshot.connectionState == ConnectionState.waiting
                  ? '正在读取演示账号…'
                  : '演示账号暂时无法登录',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Pa.secondary),
            ),
          if (validation == null) ?errorNotice,
          SizedBox(height: rpx(30)),
          LoginSheetButton(
            label: '一键登录',
            onPressed: number == null || widget.vm.busy
                ? null
                : _submitMockDevice,
          ),
          SizedBox(height: rpx(12)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Pa.secondary),
            onPressed: widget.vm.busy
                ? null
                : () => Navigator.of(context).pop(true),
            child: const Text('其他登录方式'),
          ),
          if (number != null) ...[
            SizedBox(height: rpx(40)),
            if (validation != null) ...[?errorNotice, SizedBox(height: rpx(8))],
            _consent(),
          ],
        ],
      );
    },
  );

  void _showAgreement(AgreementPage agreement) {
    FocusScope.of(context).unfocus();
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, _, _) => agreement,
        transitionsBuilder: (context, animation, secondary, child) =>
            slidePageFromLeft(context, animation, secondary, child),
      ),
    );
  }

  @override
  void dispose() {
    cooldown?.cancel();
    phone.dispose();
    smsCode.dispose();
    super.dispose();
  }

  Widget _field({
    required String keyName,
    required String hint,
    required TextEditingController controller,
    required bool number,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: ValueKey(keyName),
            controller: controller,
            keyboardType: TextInputType.number,
            autocorrect: false,
            autofillHints: [
              number
                  ? AutofillHints.telephoneNumber
                  : AutofillHints.oneTimeCode,
            ],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(number ? 11 : 6),
            ],
            textInputAction: number
                ? TextInputAction.next
                : TextInputAction.done,
            onChanged: (_) => setState(() {
              validation = null;
              if (number) {
                phoneRevision++;
                sentPhone = null;
                cooldown?.cancel();
                seconds = 0;
                smsCode.clear();
              }
            }),
            style: TextStyle(fontSize: rpx(28), color: const Color(0xff24252b)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(fontSize: rpx(28), color: Color(0xffb7afab)),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: rpx(26),
                vertical: rpx(30),
              ),
            ),
          ),
        ),
        if (!number)
          TextButton(
            onPressed: seconds > 0 || widget.vm.busy ? null : _sendCode,
            style: TextButton.styleFrom(
              foregroundColor: Pa.primary,
              disabledForegroundColor: const Color(0xffaaa29c),
              minimumSize: const Size(95, 44),
              textStyle: TextStyle(fontSize: rpx(22)),
            ),
            child: Text(seconds > 0 ? '$seconds秒后重试' : '获取验证码'),
          ),
      ],
    );
  }

  Widget _fieldBox(Widget child) => Container(
    height: rpx(102),
    decoration: BoxDecoration(
      color: const Color(0xfff5f3f1),
      borderRadius: BorderRadius.circular(rpx(26)),
    ),
    child: child,
  );

  Widget _consent() => Row(
    children: [
      Semantics(
        checked: agreed,
        label: '已阅读并同意用户协议和隐私政策',
        child: InkWell(
          key: const ValueKey('login-consent'),
          onTap: widget.vm.busy
              ? null
              : () => setState(() {
                  agreed = !agreed;
                  validation = null;
                }),
          borderRadius: BorderRadius.circular(rpx(34)),
          child: SizedBox(
            width: rpx(42),
            height: rpx(60),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: rpx(30),
                height: rpx(30),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: agreed ? Pa.primary : null,
                  border: Border.all(
                    color: agreed ? Pa.primary : const Color(0xffbbb2ac),
                  ),
                ),
                child: agreed
                    ? PaIcon(Icons.check, color: Colors.white, size: rpx(22))
                    : null,
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '已阅读并同意',
              style: TextStyle(color: Pa.secondary, fontSize: rpx(22)),
            ),
            _AgreementLink(
              '《用户协议》',
              onTap: () => _showAgreement(const AgreementPage(privacy: false)),
            ),
            Text(
              '和',
              style: TextStyle(color: Pa.secondary, fontSize: rpx(22)),
            ),
            _AgreementLink(
              '《隐私政策》',
              onTap: () => _showAgreement(const AgreementPage(privacy: true)),
            ),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.vm,
    builder: (context, _) {
      final error = validation ?? widget.vm.error;
      final errorNotice = error == null
          ? null
          : Padding(
              padding: EdgeInsets.only(top: rpx(22)),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(
                    fontSize: rpx(22),
                    height: 1.6,
                    color: const Color(0xffdc5a50),
                  ),
                ),
              ),
            );
      final inset = MediaQuery.viewInsetsOf(context).bottom;
      final safe = MediaQuery.viewPaddingOf(context).bottom;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          26,
          12,
          26,
          inset + math.max(24, safe + 16),
        ),
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LoginSheetHandle(),
              SizedBox(height: rpx(38)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '登录 SoloPilot--有余',
                      style: TextStyle(
                        fontSize: rpx(42),
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .3,
                        color: Color(0xff24252b),
                      ),
                    ),
                  ),
                  const LoginSheetClose(),
                ],
              ),
              SizedBox(height: rpx(44)),
              if (widget.oneTap)
                _quickLogin(errorNotice)
              else ...[
                _fieldBox(
                  _field(
                    keyName: 'phone',
                    hint: '请输入手机号',
                    controller: phone,
                    number: true,
                  ),
                ),
                SizedBox(height: rpx(22)),
                _fieldBox(
                  _field(
                    keyName: 'sms-code',
                    hint: '请输入 6 位验证码',
                    controller: smsCode,
                    number: false,
                  ),
                ),
                ?errorNotice,
                SizedBox(height: rpx(14)),
                Text(
                  '演示环境：验证码可填任意 6 位数字，不会发送真实短信。',
                  style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                ),
                SizedBox(height: rpx(14)),
                _consent(),
                SizedBox(height: rpx(18)),
                LoginSheetButton(
                  key: const ValueKey('login'),
                  label: widget.vm.busy ? '正在进入' : '登录 / 注册',
                  onPressed: widget.vm.busy ? null : _submit,
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _AgreementLink extends StatelessWidget {
  const _AgreementLink(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(8)),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: rpx(10)),
        child: Text(
          label,
          style: TextStyle(
            color: Pa.primary,
            fontSize: rpx(22),
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: Pa.primary,
          ),
        ),
      ),
    ),
  );
}
