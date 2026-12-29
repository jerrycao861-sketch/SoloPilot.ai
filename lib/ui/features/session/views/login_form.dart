import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/solo_pilot_mascot.dart';
import '../../../../routing/zhuanle_routes.dart' show homePath, splashPath;
import '../view_models/pa_view_model.dart';
import 'login_agreement.dart';

/// 登录页：直接进入手机号登录，不再经过三屏介绍。
///
/// 手机号 —「发送验证码」— 验证码 —「登录」。底部保留「演示账号一键登录」，
/// 不需要手机号/验证码，直接进入体验账号。
class LoginForm extends StatefulWidget {
  const LoginForm(this.vm, {super.key});
  final PaViewModel vm;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _phoneFocus = FocusNode();
  final _codeFocus = FocusNode();

  var _agreed = false;
  var _codeStep = false;
  var _seconds = 0;
  Timer? _timer;
  String? _validation;
  String? _sentPhone;
  var _phoneRevision = 0;

  String get _platform => kIsWeb
      ? 'h5'
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ios'
      : 'android';

  bool get _validPhone =>
      RegExp(r'^1[3-9][0-9]{9}$').hasMatch(_phone.text.trim());

  bool get _canSend =>
      _validPhone && _agreed && !widget.vm.busy && _seconds <= 0;

  bool get _canLogin =>
      _code.text.trim().length == 6 && _agreed && !widget.vm.busy;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _phoneFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _seconds = math.max(0, _seconds - 1));
      if (_seconds <= 0) timer.cancel();
    });
  }

  void _phoneChanged(String _) {
    setState(() {
      _validation = null;
      _phoneRevision++;
      if (_seconds > 0) {
        _timer?.cancel();
        _seconds = 0;
      }
    });
  }

  Future<void> _sendCode() async {
    if (widget.vm.busy || _seconds > 0) return;
    final phone = _phone.text.trim();
    if (!RegExp(r'^1[3-9][0-9]{9}$').hasMatch(phone)) {
      setState(() => _validation = '请填写正确的 11 位手机号。');
      return;
    }
    if (!_agreed) {
      setState(() => _validation = '请先阅读并同意服务协议和隐私政策。');
      return;
    }
    final revision = _phoneRevision;
    setState(() => _validation = null);
    await widget.vm.sendSms(phone, _platform);
    if (!mounted || revision != _phoneRevision || widget.vm.error != null) {
      return;
    }
    setState(() {
      _sentPhone = phone;
      _seconds = 60;
      _codeStep = true;
    });
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _codeFocus.requestFocus();
    });
  }

  Future<void> _verify() async {
    if (widget.vm.busy) return;
    final phone = _phone.text.trim();
    final error = phone != _sentPhone
        ? '请先获取验证码。'
        : _code.text.trim().length != 6
        ? '请输入 6 位验证码。'
        : !_agreed
        ? '请先阅读并同意服务协议和隐私政策。'
        : null;
    setState(() => _validation = error);
    if (error != null) return;
    await widget.vm.loginByPhone(
      phone,
      _code.text.trim(),
      _platform,
      agreed: _agreed,
    );
    _finishLogin();
  }

  /// 保留原来「演示账号一键登录」：不需要手机号或验证码，直接进入演示账号。
  Future<void> _demoLogin() async {
    if (widget.vm.busy) return;
    setState(() => _validation = null);
    await widget.vm.loginByMockDevice(agreed: true);
    _finishLogin();
  }

  void _finishLogin() {
    if (!mounted || widget.vm.username == null) return;
    widget.vm.dismissExpiry();
    context.go(homePath);
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_codeStep) {
      _timer?.cancel();
      setState(() {
        _codeStep = false;
        _seconds = 0;
        _code.clear();
        _validation = null;
      });
      return;
    }
    context.go(splashPath);
  }

  void _showAgreement(AgreementPage agreement) {
    FocusScope.of(context).unfocus();
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => agreement,
        transitionsBuilder: (context, animation, secondary, child) =>
            SlideTransition(
              position: Tween(begin: const Offset(-1, 0), end: Offset.zero)
                  .animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.vm,
    builder: (context, _) {
      final error = _validation ?? widget.vm.error;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: _LoginPalette.background),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, viewport) {
                final pageW = math.min(viewport.maxWidth, 430.0);
                final s = pageW / 390.0;
                final side = (viewport.maxWidth - pageW) / 2 + 22 * s;
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: viewport.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: side),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _topBar(s),
                            SizedBox(height: 10 * s),
                            const Spacer(flex: 2),
                            _hero(s),
                            SizedBox(height: 10 * s),
                            _heading(s),
                            SizedBox(height: 22 * s),
                            _formCard(s, error),
                            const Spacer(flex: 3),
                            SizedBox(height: 18 * s),
                            _footer(s),
                            SizedBox(height: 8 * s),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );

  Widget _topBar(double s) => SizedBox(
    height: 44 * s,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: Center(child: _backButton(s)),
        ),
        _brandMark(s),
      ],
    ),
  );

  Widget _backButton(double s) => Container(
    width: 44 * s,
    height: 44 * s,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xccfffdf9),
      border: Border.all(color: _LoginPalette.cardBorder),
      boxShadow: [
        BoxShadow(
          color: _LoginPalette.cardShadow,
          blurRadius: 12 * s,
          offset: Offset(0, 4 * s),
        ),
      ],
    ),
    child: IconButton(
      tooltip: '返回',
      onPressed: _back,
      padding: EdgeInsets.zero,
      iconSize: 18 * s,
      color: _LoginPalette.inkSoft,
      icon: const Icon(Icons.arrow_back_ios_new),
    ),
  );

  Widget _brandMark(double s) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'SoloPilot',
        style: TextStyle(
          color: _LoginPalette.ink,
          fontSize: 18 * s,
          fontWeight: FontWeight.w800,
          letterSpacing: -.45 * s,
          height: 1.15,
        ),
      ),
      SizedBox(width: 5 * s),
      Text(
        '·',
        style: TextStyle(
          color: const Color(0xffd4c6b5),
          fontSize: 15 * s,
          fontWeight: FontWeight.w600,
          height: 1.15,
        ),
      ),
      SizedBox(width: 5 * s),
      Text(
        '有余',
        style: TextStyle(
          color: _LoginPalette.accent,
          fontSize: 17.5 * s,
          fontWeight: FontWeight.w800,
          letterSpacing: .65 * s,
          height: 1.15,
        ),
      ),
    ],
  );

  Widget _hero(double s) => SizedBox(
    height: 110 * s,
    child: Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(child: _aura(s)),
        SoloPilotMascot(
          mood: MascotMood.proposing,
          size: 110 * s,
          variant: MascotVariant.mascot,
          interactive: false,
          semanticLabel: 'SoloPilot 有余',
        ),
      ],
    ),
  );

  Widget _aura(double s) => SizedBox.square(
    dimension: 360 * s,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [Color(0x9cffd68e), Color(0x30f4ad8a), Color(0x00f4ad8a)],
          stops: [0, .48, .8],
        ),
      ),
    ),
  );

  Widget _heading(double s) => Column(
    children: [
      Text(
        _codeStep ? '输入验证码' : '你的手机号码是？',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 27.5 * s,
          height: 1.25,
          fontWeight: FontWeight.w800,
          letterSpacing: -.4 * s,
          color: _LoginPalette.ink,
        ),
      ),
      SizedBox(height: 7 * s),
      Text(
        _codeStep
            ? '验证码已发送至 +86 ${_sentPhone ?? _phone.text.trim()}'
            : '仅支持中国大陆手机号',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5 * s,
          height: 1.45,
          fontWeight: FontWeight.w500,
          color: _LoginPalette.body,
        ),
      ),
    ],
  );

  Widget _formCard(double s, String? error) => Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB(16 * s, 18 * s, 16 * s, 16 * s),
    decoration: BoxDecoration(
      color: _LoginPalette.card,
      borderRadius: BorderRadius.circular(28 * s),
      border: Border.all(color: _LoginPalette.cardBorder),
      boxShadow: [
        BoxShadow(
          color: _LoginPalette.cardShadow,
          blurRadius: 30 * s,
          offset: Offset(0, 12 * s),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_codeStep) _codeField(s) else _phoneField(s),
        if (_codeStep) _codeMeta(s),
        if (error != null)
          Padding(
            padding: EdgeInsets.only(top: 9 * s, bottom: 2 * s),
            child: Center(child: _errorMessage(s, error)),
          ),
        SizedBox(height: 10 * s),
        Center(child: _agreementRow(s)),
        SizedBox(height: 12 * s),
        _primaryButton(s),
        SizedBox(height: 13 * s),
        _orDivider(s),
        SizedBox(height: 11 * s),
        _demoButton(s),
      ],
    ),
  );

  Widget _phoneField(double s) => ListenableBuilder(
    listenable: _phoneFocus,
    builder: (context, _) => _fieldShell(
      s,
      focused: _phoneFocus.hasFocus,
      child: Row(
        children: [
          Text(
            '+86',
            style: TextStyle(
              fontSize: 18.5 * s,
              fontWeight: FontWeight.w700,
              color: _LoginPalette.ink,
              letterSpacing: .2,
            ),
          ),
          Container(
            width: 1,
            height: 26 * s,
            margin: EdgeInsets.symmetric(horizontal: 13 * s),
            color: const Color(0xffe7d7c5),
          ),
          Expanded(
            child: TextField(
              key: const ValueKey('login-phone'),
              controller: _phone,
              focusNode: _phoneFocus,
              keyboardType: TextInputType.phone,
              autocorrect: false,
              autofillHints: const [AutofillHints.telephoneNumber],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              textInputAction: TextInputAction.done,
              onChanged: _phoneChanged,
              cursorColor: _LoginPalette.accent,
              style: TextStyle(
                fontSize: 18.5 * s,
                fontWeight: FontWeight.w500,
                color: _LoginPalette.ink,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: '请输入手机号码',
                hintStyle: TextStyle(
                  fontSize: 17 * s,
                  fontWeight: FontWeight.w400,
                  color: _LoginPalette.hint,
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _codeField(double s) => ListenableBuilder(
    listenable: _codeFocus,
    builder: (context, _) => _fieldShell(
      s,
      focused: _codeFocus.hasFocus,
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 19 * s,
            color: const Color(0xffbca88f),
          ),
          SizedBox(width: 10 * s),
          Expanded(
            child: TextField(
              key: const ValueKey('login-code'),
              controller: _code,
              focusNode: _codeFocus,
              keyboardType: TextInputType.number,
              autocorrect: false,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _validation = null),
              cursorColor: _LoginPalette.accent,
              style: TextStyle(
                fontSize: 22 * s,
                fontWeight: FontWeight.w700,
                letterSpacing: 7 * s,
                color: _LoginPalette.ink,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: '请输入验证码',
                hintStyle: TextStyle(
                  fontSize: 17 * s,
                  letterSpacing: .2,
                  fontWeight: FontWeight.w400,
                  color: _LoginPalette.hint,
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _fieldShell(
    double s, {
    required bool focused,
    required Widget child,
  }) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
    height: 58 * s,
    padding: EdgeInsets.symmetric(horizontal: 17 * s),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xfffffefb),
      borderRadius: BorderRadius.circular(20 * s),
      border: Border.all(
        color: focused ? const Color(0xffd6b28b) : _LoginPalette.fieldBorder,
        width: focused ? 1.4 : 1,
      ),
      boxShadow: [
        BoxShadow(
          color: focused ? const Color(0x1fe0a25a) : const Color(0x0a8a5a2b),
          blurRadius: focused ? 18 * s : 8 * s,
          offset: Offset(0, 5 * s),
        ),
      ],
    ),
    child: child,
  );

  Widget _codeMeta(double s) => Padding(
    padding: EdgeInsets.only(top: 8 * s),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '演示环境可填任意 6 位数字',
            style: TextStyle(
              fontSize: 11.5 * s,
              height: 1.4,
              color: _LoginPalette.body,
            ),
          ),
        ),
        TextButton(
          onPressed: _seconds > 0 || widget.vm.busy ? null : _sendCode,
          style: TextButton.styleFrom(
            foregroundColor: _LoginPalette.link,
            disabledForegroundColor: _LoginPalette.faint,
            minimumSize: Size(0, 28 * s),
            padding: EdgeInsets.symmetric(horizontal: 4 * s),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: TextStyle(
              fontSize: 12.5 * s,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(_seconds > 0 ? '$_seconds 秒后重发' : '重新发送'),
        ),
      ],
    ),
  );

  Widget _errorMessage(double s, String error) => Container(
    padding: EdgeInsets.symmetric(horizontal: 11 * s, vertical: 7 * s),
    decoration: BoxDecoration(
      color: const Color(0xfffbf0ea),
      borderRadius: BorderRadius.circular(10 * s),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.error_outline_rounded,
          size: 14 * s,
          color: _LoginPalette.error,
        ),
        SizedBox(width: 5 * s),
        Flexible(
          child: Text(
            error,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5 * s,
              height: 1.35,
              color: _LoginPalette.error,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _agreementRow(double s) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Semantics(
        checked: _agreed,
        label: '已阅读并同意服务协议和隐私政策',
        child: InkWell(
          key: const ValueKey('login-consent'),
          onTap: widget.vm.busy
              ? null
              : () => setState(() {
                  _agreed = !_agreed;
                  _validation = null;
                }),
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            width: 32 * s,
            height: 36 * s,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 18 * s,
                height: 18 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _agreed ? _LoginPalette.accent : null,
                  border: Border.all(
                    color: _agreed
                        ? _LoginPalette.accent
                        : const Color(0xffc9b7a4),
                    width: 1.2,
                  ),
                ),
                child: _agreed
                    ? Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 13 * s,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
      Text(
        '已阅读并同意 ',
        style: TextStyle(fontSize: 12.5 * s, color: _LoginPalette.body),
      ),
      _AgreementLink(
        '服务协议',
        s: s,
        onTap: () => _showAgreement(const AgreementPage(privacy: false)),
      ),
      Text(
        ' 和 ',
        style: TextStyle(fontSize: 12.5 * s, color: _LoginPalette.body),
      ),
      _AgreementLink(
        '隐私政策',
        s: s,
        onTap: () => _showAgreement(const AgreementPage(privacy: true)),
      ),
    ],
  );

  Widget _primaryButton(double s) {
    final label = _codeStep ? '登录' : '发送验证码';
    final onPressed = _codeStep
        ? (_canLogin ? _verify : null)
        : (_canSend ? _sendCode : null);
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 54 * s,
        decoration: BoxDecoration(
          gradient: enabled ? _LoginPalette.buttonGradient : null,
          color: enabled ? null : _LoginPalette.disabled,
          borderRadius: BorderRadius.circular(27 * s),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: _LoginPalette.buttonShadow,
                    blurRadius: 24 * s,
                    offset: Offset(0, 10 * s),
                  ),
                ]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(27 * s),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16.5 * s,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .2,
                  color: enabled ? Colors.white : _LoginPalette.disabledText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _orDivider(double s) => Row(
    children: [
      const Expanded(
        child: Divider(height: 1, thickness: 1, color: Color(0xffecdfce)),
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 11 * s),
        child: Text(
          '或',
          style: TextStyle(fontSize: 11.5 * s, color: _LoginPalette.faint),
        ),
      ),
      const Expanded(
        child: Divider(height: 1, thickness: 1, color: Color(0xffecdfce)),
      ),
    ],
  );

  Widget _demoButton(double s) {
    final enabled = !widget.vm.busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '演示账号一键登录',
      excludeSemantics: true,
      child: SizedBox(
        height: 46 * s,
        child: Material(
          color: const Color(0xfffff9f2),
          shape: StadiumBorder(
            side: BorderSide(color: _LoginPalette.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? _demoLogin : null,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 15 * s,
                    color: _LoginPalette.gold,
                  ),
                  SizedBox(width: 6 * s),
                  Text(
                    '演示账号一键登录',
                    style: TextStyle(
                      fontSize: 14 * s,
                      fontWeight: FontWeight.w600,
                      color: enabled
                          ? const Color(0xff6b4f39)
                          : _LoginPalette.faint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(double s) => Text(
    '时间归自己，收入更有余',
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 12.5 * s,
      letterSpacing: .3,
      color: _LoginPalette.footer,
    ),
  );
}

class _AgreementLink extends StatelessWidget {
  const _AgreementLink(this.label, {required this.onTap, required this.s});

  final String label;
  final VoidCallback onTap;
  final double s;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 1.5 * s, vertical: 7 * s),
        child: Text(
          label,
          style: TextStyle(
            color: _LoginPalette.link,
            fontSize: 12.5 * s,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
            decorationColor: const Color(0x80b24b38),
            decorationThickness: 1.1,
          ),
        ),
      ),
    ),
  );
}

class _LoginPalette {
  static const LinearGradient background = LinearGradient(
    begin: Alignment(-.2, -1),
    end: Alignment(.2, 1),
    stops: [0, .54, 1],
    colors: [Color(0xfffffdf9), Color(0xfffbf3e7), Color(0xfff7e8d5)],
  );

  static const LinearGradient buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xff24262c), Color(0xff15171b)],
  );

  static const ink = Color(0xff1b1e24);
  static const inkSoft = Color(0xff3e3a35);
  static const body = Color(0xff6a655e);
  static const footer = Color(0xff9a8f82);
  static const faint = Color(0xffa89c8e);
  static const accent = Color(0xffd45743);
  static const gold = Color(0xffe8a34e);
  static const error = Color(0xffc24a3d);
  static const link = Color(0xffb24b38);
  static const card = Color(0xf7fffcf8);
  static const cardBorder = Color(0xffead6be);
  static const fieldBorder = Color(0xffead6be);
  static const hint = Color(0xffb3a698);
  static const disabled = Color(0xffe9dfd2);
  static const disabledText = Color(0xffa99b8c);
  static const cardShadow = Color(0x128a5a2b);
  static const buttonShadow = Color(0x2e15171b);
}
