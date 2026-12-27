import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../routing/panel_transitions.dart' show slidePageFromLeft;
import '../../../../routing/zhuanle_routes.dart' show homePath, splashPath;
import '../view_models/pa_view_model.dart';
import 'login_agreement.dart';

/// 登录页：直接进入手机号登录，不再经过三屏介绍。
///
/// 手机号 —「发送验证码」— 验证码 —「登录」。底部保留「演示账号一键登录」，
/// 不需要手机号/验证码，直接进入旧演示账号。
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
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, _, _) => agreement,
        transitionsBuilder: (context, animation, secondary, child) =>
            slidePageFromLeft(context, animation, secondary, child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.vm,
    builder: (context, _) {
      final media = MediaQuery.of(context);
      final topInset = media.padding.top;
      final h = math.max(media.size.height, 760.0);
      final error = _validation ?? widget.vm.error;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .36, .76, 1],
              colors: [
                Color(0xffa9d1f5),
                Color(0xffc1ddf8),
                Color(0xffe8eef9),
                Color(0xfffcfdff),
              ],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final pageW = math.min(width, 430.0);
              final pageLeft = (width - pageW) / 2;
              final s = pageW / 430.0;
              final fieldH = h * .075;
              final fieldTop = h * .376;
              final buttonTop = h * .59;
              final buttonH = 38 * s;
              final agreementTop = h * .482;
              final errorTop = h * .545;
              final demoTop = h * .655;
              final rowW = pageW * .76;

              Widget centered(double top, Widget child) => Positioned(
                left: pageLeft,
                width: pageW,
                top: top,
                child: Center(child: child),
              );

              Widget field(double top, Widget child) => Positioned(
                left: pageLeft + pageW * .12,
                width: rowW,
                top: top,
                height: fieldH,
                child: child,
              );

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: SizedBox(
                  width: width,
                  height: h,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: topInset + h * .03,
                        left: pageLeft + pageW * .03,
                        child: IconButton(
                          tooltip: '返回',
                          onPressed: _back,
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(
                            minWidth: 44 * s,
                            minHeight: 44 * s,
                          ),
                          icon: Icon(
                            Icons.arrow_back_ios_new,
                            size: 22 * s,
                            color: const Color(0xff536676),
                          ),
                        ),
                      ),
                      centered(
                        h * .21,
                        ExcludeSemantics(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _dot(s),
                              SizedBox(width: 12 * s),
                              _dot(s),
                            ],
                          ),
                        ),
                      ),
                      centered(
                        h * .29,
                        Text(
                          _codeStep ? '输入验证码' : '你的手机号码是？',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26.5 * s,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.3,
                            color: const Color(0xff182d3d),
                          ),
                        ),
                      ),
                      centered(
                        h * .33,
                        Text(
                          _codeStep
                              ? '验证码已发送至 +86 ${_sentPhone ?? _phone.text.trim()}'
                              : '仅支持中国大陆手机号',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14 * s,
                            height: 1.3,
                            color: const Color(0xff526575),
                          ),
                        ),
                      ),
                      if (!_codeStep)
                        field(
                          fieldTop,
                          _whiteField(
                            s,
                            Row(
                              children: [
                                Text(
                                  '+86',
                                  style: TextStyle(
                                    fontSize: 19 * s,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xff182d3d),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 28 * s,
                                  margin: EdgeInsets.symmetric(
                                    horizontal: 14 * s,
                                  ),
                                  color: const Color(0xffcbd4de),
                                ),
                                Expanded(
                                  child: TextField(
                                    key: const ValueKey('login-phone'),
                                    controller: _phone,
                                    focusNode: _phoneFocus,
                                    keyboardType: TextInputType.phone,
                                    autocorrect: false,
                                    autofillHints: const [
                                      AutofillHints.telephoneNumber,
                                    ],
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(11),
                                    ],
                                    textInputAction: TextInputAction.done,
                                    onChanged: _phoneChanged,
                                    style: TextStyle(
                                      fontSize: 19 * s,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xff182d3d),
                                    ),
                                    decoration: InputDecoration(
                                      border: InputBorder.none,
                                      isDense: true,
                                      hintText: '请输入手机号码',
                                      hintStyle: TextStyle(
                                        fontSize: 19 * s,
                                        fontWeight: FontWeight.w400,
                                        color: const Color(0xff8b99a7),
                                      ),
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        field(
                          fieldTop,
                          _whiteField(
                            s,
                            TextField(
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
                              onChanged: (_) =>
                                  setState(() => _validation = null),
                              style: TextStyle(
                                fontSize: 22 * s,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 7 * s,
                                color: const Color(0xff182d3d),
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                hintText: '请输入验证码',
                                hintStyle: TextStyle(
                                  fontSize: 18 * s,
                                  letterSpacing: .5 * s,
                                  fontWeight: FontWeight.w400,
                                  color: const Color(0xff8b99a7),
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ),
                      if (_codeStep)
                        centered(
                          h * .468,
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '演示环境可填任意 6 位数字',
                                style: TextStyle(
                                  fontSize: 11.5 * s,
                                  color: const Color(0xff6e8294),
                                ),
                              ),
                              SizedBox(width: 10 * s),
                              TextButton(
                                onPressed: _seconds > 0 || widget.vm.busy
                                    ? null
                                    : _sendCode,
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xff2e60a1),
                                  disabledForegroundColor: const Color(
                                    0xff9baebe,
                                  ),
                                  minimumSize: Size(44 * s, 32 * s),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4 * s,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  textStyle: TextStyle(fontSize: 12 * s),
                                ),
                                child: Text(
                                  _seconds > 0 ? '$_seconds 秒后重发' : '重新发送',
                                ),
                              ),
                            ],
                          ),
                        ),
                      centered(
                        _codeStep ? h * .51 : agreementTop,
                        _agreementRow(s),
                      ),
                      if (error != null)
                        Positioned(
                          left: pageLeft + pageW * .08,
                          width: pageW * .84,
                          top: _codeStep ? h * .558 : errorTop,
                          child: Text(
                            error,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12 * s,
                              height: 1.4,
                              color: const Color(0xffc9443d),
                            ),
                          ),
                        ),
                      centered(
                        _codeStep ? h * .608 : buttonTop,
                        _primaryButton(
                          width: pageW * .29,
                          height: buttonH,
                          label: _codeStep ? '登录' : '发送验证码',
                          onPressed: _codeStep
                              ? (_canLogin ? _verify : null)
                              : (_canSend ? _sendCode : null),
                          s: s,
                        ),
                      ),
                      centered(
                        _codeStep ? h * .67 : demoTop,
                        _demoButton(width: pageW * .44, height: buttonH, s: s),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );

  Widget _dot(double s) => Container(
    width: 14 * s,
    height: 14 * s,
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Color(0x40FFFFFF), blurRadius: 8)],
    ),
  );

  Widget _whiteField(double s, Widget child) => Container(
    padding: EdgeInsets.symmetric(horizontal: 24 * s),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(
          color: const Color(0x1a6b95bd),
          blurRadius: 22 * s,
          offset: Offset(0, 8 * s),
        ),
      ],
    ),
    alignment: Alignment.center,
    child: child,
  );

  Widget _agreementRow(double s) => Row(
    mainAxisSize: MainAxisSize.min,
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
            width: 34 * s,
            height: 44 * s,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 17 * s,
                height: 17 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _agreed ? const Color(0xff2e6be6) : null,
                  border: Border.all(
                    color: _agreed
                        ? const Color(0xff2e6be6)
                        : const Color(0xff8394a4),
                    width: 1.2,
                  ),
                ),
                child: _agreed
                    ? Icon(Icons.check, color: Colors.white, size: 12 * s)
                    : null,
              ),
            ),
          ),
        ),
      ),
      Text(
        '已阅读并同意 ',
        style: TextStyle(fontSize: 12.5 * s, color: const Color(0xff566b7d)),
      ),
      _AgreementLink(
        '服务协议',
        s: s,
        onTap: () => _showAgreement(const AgreementPage(privacy: false)),
      ),
      Text(
        ' 和 ',
        style: TextStyle(fontSize: 12.5 * s, color: const Color(0xff566b7d)),
      ),
      _AgreementLink(
        '隐私政策',
        s: s,
        onTap: () => _showAgreement(const AgreementPage(privacy: true)),
      ),
    ],
  );

  Widget _primaryButton({
    required double width,
    required double height,
    required String label,
    required VoidCallback? onPressed,
    required double s,
  }) => SizedBox(
    width: width,
    height: height,
    child: Material(
      color: onPressed == null
          ? const Color(0xffc4cbd7)
          : const Color(0xff2e6be6),
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15 * s,
              fontWeight: FontWeight.w600,
              letterSpacing: .1,
              color: const Color(0xfff8fbff),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _demoButton({
    required double width,
    required double height,
    required double s,
  }) => SizedBox(
    width: width,
    height: height,
    child: Material(
      color: widget.vm.busy ? const Color(0x66ffffff) : const Color(0x99ffffff),
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.vm.busy ? null : _demoLogin,
        child: Center(
          child: Text(
            '演示账号一键登录',
            style: TextStyle(
              fontSize: 13 * s,
              fontWeight: FontWeight.w600,
              color: const Color(0xff2c557d),
            ),
          ),
        ),
      ),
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
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          label,
          style: TextStyle(
            color: const Color(0xff2a4e72),
            fontSize: 12.5 * s,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: const Color(0xff2a4e72),
          ),
        ),
      ),
    ),
  );
}
