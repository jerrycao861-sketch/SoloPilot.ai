import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/services/photo_pick.dart';
import '../../../../data/services/open_url.dart';
import '../../../../domain/models/session.dart';
import '../../../../routing/zhuanle_routes.dart' show loginPath;
import '../../../core/page_kit.dart';
import '../../../core/rpx.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/zhuanle/fulfill_cards.dart'
    show paPhoto, photoPicker;
import 'fulfill_pages.dart' show PhotoThumb, contactSupport;
import 'liveness_page.dart';
import 'skill_certification_page.dart';
import '../../../core/pa_icon.dart';

/// 实名认证、签约、更换手机号、完成注册、平台规则 / 我的评价 / 技能认证。

/* ---------------- 实名 ---------------- */

enum _Realname { overview, info, upload, face, success }

/// 演示场景实名页预填的示例资料；走完后会话里的实名卡按它脱敏显示（账号本身的实名资料不动）。
const demoIdentitySample = <String, dynamic>{
  'name': '王磊',
  'cardNum': '310101199001011234',
};

class RealnamePage extends StatefulWidget {
  const RealnamePage({
    super.key,
    required this.biz,
    this.forFindWork = false,
    this.demoIdentity = false,
  });
  final BizRepository biz;
  final bool forFindWork;
  final bool demoIdentity;
  @override
  State<RealnamePage> createState() => _RealnamePageState();
}

class _RealnamePageState extends State<RealnamePage> {
  final _name = TextEditingController(), _card = TextEditingController();
  late _Realname _view = widget.forFindWork
      ? _Realname.info
      : _Realname.overview;
  String? _front, _back;
  var _agreed = false, _filled = false;

  @override
  void dispose() {
    _name.dispose();
    _card.dispose();
    super.dispose();
  }

  void _go(_Realname view) => setState(() => _view = view);

  @override
  Widget build(BuildContext context) => BizLoader<Json>(
    biz: widget.biz,
    load: () async {
      final info = widget.demoIdentity
          ? Map<String, dynamic>.of(demoIdentitySample)
          : await widget.biz.customerAuthStatus();
      if (!_filled) {
        _filled = true;
        _name.text = info['name'] as String? ?? '';
        _card.text = info['cardNum'] as String? ?? '';
      }
      return info;
    },
    build: (context, info) {
      final verified = info['verified'] == true;
      return PaPage(
        title: _view == _Realname.upload && verified
            ? '上传证件照'
            : verified
            ? '实名信息'
            : '实名认证',
        onBack: widget.forFindWork
            ? (_view == _Realname.face ? () => _go(_Realname.info) : null)
            : (_view == _Realname.overview
                  ? null
                  : () => _go(_Realname.overview)),
        body: PaList(
          children: [
            ...switch (_view) {
              _Realname.overview => _overview(info, verified),
              _Realname.info => _info(),
              _Realname.upload => _upload(info),
              _Realname.face => _face(),
              _Realname.success => _success(),
            },
            Center(
              child: TextButton(
                onPressed: () => contactSupport(context),
                child: Text(
                  '如有问题，你可以随时联系平台',
                  style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  List<Widget> _overview(Json info, bool verified) {
    final name = info['name'] as String? ?? '';
    final number = (info['cardNum'] as String? ?? '').trim();
    final masked = RegExp(r'^\d{4}[\d*•]{10}\d{3}[\dXx]$').hasMatch(number)
        ? '${number.substring(0, 4)} •••••••••• ${number.substring(14)}'
        : '—';
    final uploaded = info['uploaded'] == true;
    final photos = [
      for (final (key, label) in const [('front', '人像面'), ('back', '国徽面')])
        (info[key] as String? ?? '', label),
    ];
    return [
      Container(
        constraints: BoxConstraints(minHeight: rpx(300)),
        padding: EdgeInsets.symmetric(horizontal: rpx(40), vertical: rpx(44)),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0, .52, 1],
            colors: [Color(0xfffff4e8), Color(0xffffe6d2), Color(0xffffd9c6)],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(rpx(40))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    verified ? '身份已认证' : '身份待认证',
                    style: TextStyle(
                      fontSize: rpx(56),
                      fontWeight: FontWeight.w800,
                      color: _dark,
                    ),
                  ),
                  SizedBox(height: rpx(20)),
                  Row(
                    spacing: rpx(8),
                    children: [
                      PaIcon(
                        Icons.check_circle_outline,
                        size: rpx(30),
                        color: Color(0xff5c5348),
                      ),
                      Text(
                        '隐私信息安全保障中',
                        style: TextStyle(
                          fontSize: rpx(26),
                          color: const Color(0xff5c5348),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const _Shield(),
          ],
        ),
      ),
      PaCells(
        children: [
          PaCell(
            title: '实名基本信息',
            value: name.isEmpty ? '未填写' : name,
            desc: verified ? masked : '',
            onTap: verified ? null : () => _go(_Realname.info),
          ),
          PaCell(
            title: '证件资料',
            value: uploaded ? '已上传' : '待完善',
            onTap: verified ? null : () => _go(_Realname.upload),
          ),
          if (name.isNotEmpty)
            Padding(
              padding: EdgeInsets.all(rpx(30)),
              child: Row(
                spacing: rpx(14),
                children: [
                  Expanded(
                    child: Text(
                      '对外显示',
                      style: TextStyle(fontSize: rpx(28), color: Pa.text),
                    ),
                  ),
                  for (final option in ['${name.substring(0, 1)}先生', name])
                    PaChip(
                      label: option,
                      selected: info['alias'] == option,
                      onTap: () => submit(
                        context,
                        () => widget.biz.write('updateCertifyAbout', {
                          'aliasName': option,
                        }),
                        done: '已更新对外显示',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      PaBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: rpx(22),
          children: [
            PaTitle('证件照片', size: rpx(28)),
            Row(
              spacing: rpx(22),
              children: [
                for (final (src, label) in photos)
                  Expanded(
                    child: Column(
                      spacing: rpx(12),
                      children: [
                        if (src.isNotEmpty)
                          PhotoThumb(src: src, size: rpx(180))
                        else
                          _IdCard(portrait: label == '人像面', done: uploaded),
                        PaNote(label),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _steps(int current) => Padding(
    padding: EdgeInsets.symmetric(horizontal: rpx(8), vertical: rpx(12)),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (i, name)
            in (widget.forFindWork
                    ? const ['填写身份信息', '人脸认证']
                    : const ['信息认证', '上传证件', '人脸识别'])
                .indexed)
          Column(
            spacing: rpx(6),
            children: [
              Text(
                'STEP${i + 1}',
                style: TextStyle(
                  fontSize: rpx(26),
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w700,
                  color: i == current ? _dark : const Color(0xffb5bac2),
                ),
              ),
              Container(
                padding: EdgeInsets.only(bottom: rpx(4)),
                decoration: i == current
                    ? const BoxDecoration(
                        border: Border(bottom: BorderSide(color: _dark)),
                      )
                    : null,
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: rpx(28),
                    fontWeight: FontWeight.w600,
                    color: i == current ? _dark : const Color(0xffb5bac2),
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );

  List<Widget> _info() => [
    _steps(0),
    PaBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: rpx(22),
        children: [
          PaTitle('填写实名信息', size: rpx(28)),
          if (widget.demoIdentity) const PaNote('演示认证 · 使用示例资料'),
          PaField(controller: _name, hint: '请输入真实姓名'),
          PaField(controller: _card, hint: '请输入身份证号', maxLength: 18),
          const PaNote('姓名与身份证号需与证件一致，认证后不可随意修改。'),
          SubmitButton(
            kind: widget.forFindWork ? PaButtonKind.primary : PaButtonKind.red,
            label: '下一步',
            onSubmit: () async {
              if (widget.demoIdentity) {
                _go(_Realname.face);
                return;
              }
              debugPrint(
                '[实名调试] customerName=${_name.text.trim()} cardNum=${_card.text.trim()}',
              );
              final ok = await submit(
                context,
                () => widget.biz.write('saveCertifyInfo', {
                  'customerName': _name.text.trim(),
                  'cardNum': _card.text.trim(),
                }),
              );
              if (ok && mounted) {
                _go(widget.forFindWork ? _Realname.face : _Realname.upload);
              }
            },
          ),
        ],
      ),
    ),
  ];

  Future<void> _choose(bool front) async {
    try {
      final picked = await photoPicker(max: 1);
      if (picked.isEmpty || !mounted) return;
      setState(() => front ? _front = picked.first : _back = picked.first);
    } on PhotoPickFailure catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  List<Widget> _upload(Json info) {
    Widget side(String label, String? picked, String saved, bool front) =>
        Semantics(
          button: true,
          label: '上传$label',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => _choose(front),
            child: Container(
              height: rpx(314),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Pa.card,
                borderRadius: BorderRadius.circular(rpx(38)),
              ),
              child: switch (picked ?? saved) {
                '' => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: rpx(14),
                  children: [
                    PaIcon(
                      Icons.photo_camera_outlined,
                      size: rpx(56),
                      color: paDanger,
                    ),
                    PaNote('点击上传 $label', size: rpx(24)),
                  ],
                ),
                final src => paPhoto(src, 152),
              },
            ),
          ),
        );
    return [
      _steps(1),
      side('人像面', _front, info['front'] as String? ?? '', true),
      side('国徽面', _back, info['back'] as String? ?? '', false),
      const PaNote('请上传证件原件照片，避免复印、扫描、截屏、屏幕翻拍', color: paWarning),
      const Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          PaNote('✓ 标准', color: paSuccess),
          PaNote('× 反光', color: paDanger),
          PaNote('× 模糊', color: paDanger),
          PaNote('× 残缺', color: paDanger),
        ],
      ),
      SubmitButton(
        kind: PaButtonKind.red,
        label: '下一步',
        onSubmit: () async {
          if (_front == null || _back == null) {
            if (info['uploaded'] == true) return _go(_Realname.face);
            return toast(context, '请上传身份证人像面和国徽面');
          }
          final ok = await submit(context, () async {
            for (final (side, data) in [('FRONT', _front), ('BACK', _back)]) {
              await widget.biz.uploadCertifyImage(
                cardSide: side,
                cardBase64: data!,
                cardNum: _card.text.trim(),
              );
            }
            return null;
          }, done: '认证信息已提交');
          if (ok && mounted) _go(_Realname.face);
        },
      ),
    ];
  }

  List<Widget> _face() => [
    _steps(widget.forFindWork ? 1 : 2),
    PaBox(
      padding: EdgeInsets.all(rpx(44)),
      child: Column(
        spacing: rpx(26),
        children: [
          Text(
            '为保障您的账户安全\n需采集您的人脸信息以核实身份',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: rpx(30),
              height: 1.6,
              fontWeight: FontWeight.w600,
              color: Pa.text,
            ),
          ),
          Container(
            width: rpx(276),
            height: rpx(276),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xfffff6f4),
              border: Border.all(color: paDanger, width: rpx(6)),
            ),
            child: PaIcon(
              Icons.face_retouching_natural,
              size: rpx(134),
              color: paDanger,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              PaNote('正对手机', size: rpx(24)),
              PaNote('光线充足', size: rpx(24)),
              PaNote('完成动作', size: rpx(24)),
            ],
          ),
          Row(
            children: [
              Semantics(
                label: '同意人脸识别用户协议',
                child: Checkbox(
                  value: _agreed,
                  activeColor: paDanger,
                  onChanged: (v) => setState(() => _agreed = v!),
                ),
              ),
              const PaNote('我已阅读并同意'),
              Expanded(
                child: GestureDetector(
                  onTap: () => ask(
                    context,
                    title: '人脸识别用户协议',
                    content:
                        '本次人脸识别仅用于核验你与证件持有人为同一人，认证信息由平台与电子认证服务商加密保存，不会用于其他用途。',
                    confirm: '知道了',
                    cancel: null,
                  ),
                  child: const PaNote('《人脸识别用户协议》', color: paDanger),
                ),
              ),
            ],
          ),
          SubmitButton(
            kind: widget.forFindWork ? PaButtonKind.primary : PaButtonKind.red,
            label: widget.demoIdentity ? '模拟人脸认证' : '开始人脸识别',
            onSubmit: () async {
              if (!_agreed) return toast(context, '请先阅读并同意《人脸识别用户协议》');
              if (widget.demoIdentity) {
                if (context.canPop()) context.pop(true);
                return;
              }
              final ok = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) =>
                      LivenessPage(biz: widget.biz, cardNum: _card.text.trim()),
                ),
              );
              if (ok == true && mounted) {
                if (widget.forFindWork && context.canPop()) {
                  context.pop();
                } else {
                  _go(_Realname.success);
                }
              }
            },
          ),
        ],
      ),
    ),
  ];

  List<Widget> _success() => [
    PaBox(
      padding: EdgeInsets.all(rpx(52)),
      child: Column(
        spacing: rpx(22),
        children: [
          PaIcon(Icons.verified, size: rpx(164), color: paDanger),
          Text(
            '已通过!',
            style: TextStyle(
              fontSize: rpx(42),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          PaNote('为切实保障您的个人权益，请完成服务协议线上签约。', size: rpx(24)),
          SizedBox(
            width: double.infinity,
            child: PaButton(
              label: '去签署 »',
              kind: PaButtonKind.red,
              height: rpx(82),
              onPressed: () {
                _go(_Realname.overview);
                context.push('/pages/account/contracts');
              },
            ),
          ),
          TextButton(
            onPressed: () => _go(_Realname.overview),
            child: const Text('返回'),
          ),
        ],
      ),
    ),
  ];
}

/// 已上传但不回传原图时的证件示意。
class _IdCard extends StatelessWidget {
  const _IdCard({required this.portrait, required this.done});
  final bool portrait, done;

  @override
  Widget build(BuildContext context) => Container(
    height: rpx(164),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xffeef1f6),
      borderRadius: BorderRadius.circular(rpx(18)),
    ),
    child: PaIcon(
      !done
          ? Icons.add_a_photo_outlined
          : portrait
          ? Icons.badge_outlined
          : Icons.shield_outlined,
      size: rpx(64),
      color: const Color(0xffa3aec0),
    ),
  );
}

/* ---------------- 签约 ---------------- */

class ContractsPage extends StatelessWidget {
  const ContractsPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  Widget build(BuildContext context) => PaPage(
    title: '我的签约',
    body: BizLoader<List<Json>>(
      biz: biz,
      load: () => biz.contracts(),
      build: (context, list) => list.isEmpty
          ? const PaEmpty(
              icon: Icons.description_outlined,
              title: '暂无签约',
              desc: '完成实名认证后可在这里签署平台服务协议',
            )
          : PaList(children: [for (final c in list) _ContractCard(c, biz)]),
    ),
  );
}

class ContractDetailPage extends StatelessWidget {
  const ContractDetailPage({super.key, required this.biz, required this.id});
  final BizRepository biz;
  final String id;

  @override
  Widget build(BuildContext context) => BizLoader<Json>(
    biz: biz,
    load: () => biz.contractDetail(),
    build: (context, c) {
      if (c.isEmpty) {
        return const PaPage(
          title: '文件详情',
          body: PaEmpty(
            icon: Icons.description_outlined,
            title: '没有找到合同',
            desc: '合同可能已失效，返回列表刷新试试',
          ),
        );
      }
      final signed = c['signed'] == true;
      Future<bool> detail() => ask(
        context,
        title: '合同详情',
        content: [
          '合同编号：${c['contractNumber'] ?? '—'}',
          '签署状态：${signed ? '已签署' : '待签署'}',
          if (c['signTime'] != null) '签署时间：${c['signTime']}',
          if (c['companyName'] != null) '签约方：${c['companyName']}',
        ].join('\n'),
        confirm: '知道了',
        cancel: null,
      );
      return PaPage(
        title: '文件详情',
        footer: Row(
          children: [
            TextButton.icon(
              onPressed: detail,
              icon: PaIcon(Icons.info_outline, size: rpx(34)),
              label: const Text('详情'),
            ),
            SizedBox(width: rpx(22)),
            Expanded(
              child: SubmitButton(
                kind: PaButtonKind.red,
                label: signed ? '已签署' : '签署文件',
                onSubmit: signed
                    ? null
                    : () async {
                        final sure = await ask(
                          context,
                          title: '签署这份文件？',
                          content: '签署后立即生效，请确认已看过文件内容。',
                          confirm: '确认签署',
                        );
                        if (!sure || !context.mounted) return;
                        await submit(context, () async {
                          final url = await biz.launchContract();
                          if (url.isNotEmpty) openExternal(url);
                          return url;
                        }, done: '已发起签署');
                      },
              ),
            ),
          ],
        ),
        body: PaList(
          children: [
            PaBox(
              padding: EdgeInsets.all(rpx(44)),
              child: Column(
                spacing: rpx(30),
                children: [
                  Text(
                    c['contractName'] as String? ?? '平台服务合作协议',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: rpx(34),
                      fontWeight: FontWeight.w700,
                      color: Pa.text,
                    ),
                  ),
                  PaNote(
                    '本合同由平台与自由职业者通过电子签名方式签署，具体条款以签署页面展示为准。',
                    size: rpx(26),
                    color: Pa.secondary,
                  ),
                ],
              ),
            ),
            const Center(child: PaNote('由 e签宝提供技术支持')),
          ],
        ),
      );
    },
  );
}

/* ---------------- 更换手机号 ---------------- */

class ChangePhonePage extends StatefulWidget {
  const ChangePhonePage({super.key, required this.biz, required this.onLogout});
  final BizRepository biz;
  final Future<void> Function() onLogout;
  @override
  State<ChangePhonePage> createState() => _ChangePhonePageState();
}

class _ChangePhonePageState extends State<ChangePhonePage> {
  final _current = TextEditingController(),
      _currentCode = TextEditingController();
  final _next = TextEditingController(), _nextCode = TextEditingController();
  final _left = <TextEditingController, int>{};
  Timer? _timer;
  var _verified = false;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_current, _currentCode, _next, _nextCode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<Json> _post(String name, Json data) => widget.biz.gateway.request(
    'POST',
    '/api/auth/$name',
    token: widget.biz.session.token,
    data: data,
  );

  Future<void> _send(TextEditingController phone) async {
    if ((_left[phone] ?? 0) > 0) return;
    if (!RegExp(r'^1\d{10}$').hasMatch(phone.text)) {
      return toast(context, '请填写正确的手机号');
    }
    final ok = await submit(
      context,
      () => _post('sms-code', {'phone': phone.text, 'platform': 'h5'}),
      done: '验证码已发送',
    );
    if (!ok || !mounted) return;
    setState(() => _left[phone] = 60);
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _left.updateAll((_, n) => n > 0 ? n - 1 : 0));
    });
  }

  Widget _step(
    String title,
    TextEditingController phone,
    TextEditingController code,
    String which,
    Widget button,
  ) => PaBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(22),
      children: [
        PaTitle(title, size: rpx(28)),
        PaField(
          controller: phone,
          hint: '$which手机号',
          keyboard: TextInputType.phone,
          maxLength: 11,
        ),
        PaField(
          controller: code,
          hint: '$which手机号验证码',
          keyboard: TextInputType.number,
          maxLength: 6,
          suffix: TextButton(
            onPressed: () => _send(phone),
            child: Text((_left[phone] ?? 0) > 0 ? '${_left[phone]}s' : '获取验证码'),
          ),
        ),
        button,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PaPage(
    title: '更换手机号',
    body: PaList(
      children: [
        _step(
          '第 1 步：验证当前手机号',
          _current,
          _currentCode,
          '当前',
          SubmitButton(
            label: '验证当前手机号',
            onSubmit: () async {
              final ok = await submit(
                context,
                () => _post('verify-phone', {
                  'phone': _current.text,
                  'smsCode': _currentCode.text,
                }),
                done: '当前手机号验证通过，请继续绑定新手机号',
              );
              if (ok && mounted) setState(() => _verified = true);
            },
          ),
        ),
        Opacity(
          opacity: _verified ? 1 : .5,
          child: _step(
            '第 2 步：绑定新手机号',
            _next,
            _nextCode,
            '新',
            SubmitButton(
              label: '确认更换并重新登录',
              onSubmit: !_verified
                  ? null
                  : () async {
                      final ok = await submit(
                        context,
                        () => _post('change-phone', {
                          'phone': _next.text,
                          'smsCode': _nextCode.text,
                        }),
                        done: '手机号已更换，请用新手机号登录',
                      );
                      if (ok) await widget.onLogout();
                    },
            ),
          ),
        ),
        const PaNote('更换后需要用新手机号重新登录；原账号的订单、收入与合同会保留。'),
      ],
    ),
  );
}

/* ---------------- 完成注册 ---------------- */

class RegisterGuidePage extends StatelessWidget {
  const RegisterGuidePage({super.key, this.phone = ''});
  final String phone;

  @override
  Widget build(BuildContext context) => PaPage(
    title: '完成注册',
    body: PaList(
      children: [
        PaBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(14),
            children: [
              const PaTitle('这个手机号还没有注册'),
              PaNote(
                '手机号 ${phone.isEmpty ? '（未填写）' : phone} 还没有 SoloPilot--有余账号。完成注册并实名认证后，就能开始接任务。',
                size: rpx(24),
                color: Pa.secondary,
              ),
            ],
          ),
        ),
        PaBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(14),
            children: [
              PaTitle('注册需要准备', size: rpx(28)),
              PaNote(
                '1. 本人手机号（接收验证码）\n2. 本人身份证（实名认证）\n3. 本人收款方式（结算提现）',
                size: rpx(24),
                color: Pa.secondary,
              ),
            ],
          ),
        ),
        PaBox(
          child: PaNote(
            '请先联系平台运营开通账号，或稍后重试登录；如已注册，请返回登录页重新获取验证码。',
            size: rpx(24),
            color: Pa.secondary,
          ),
        ),
        PaButton(
          label: '返回登录',
          height: rpx(82),
          onPressed: () => context.go(loginPath),
        ),
      ],
    ),
  );
}

/* ---------------- 平台规则、我的评价、技能认证 ---------------- */

class FeaturesPage extends StatelessWidget {
  const FeaturesPage({super.key, required this.biz, required this.section});
  final BizRepository biz;
  final String section;

  @override
  Widget build(BuildContext context) => switch (section) {
    'reviews' => _list(
      '我的评价',
      'evaluations',
      const PaEmpty(icon: Icons.star_outline, title: '暂无收到的评价'),
      (r) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: rpx(8),
        children: [
          PaTitle(
            r['jobName'] as String? ?? '',
            size: rpx(28),
            trailing: Text(
              '${r['score']} 分',
              style: TextStyle(fontSize: rpx(24), color: Pa.primary),
            ),
          ),
          if ((r['merchant'] as String? ?? '').isNotEmpty)
            PaNote(r['merchant'] as String, size: rpx(22), color: Pa.secondary),
          PaNote(
            r['content'] as String? ?? '',
            size: rpx(24),
            color: Pa.secondary,
          ),
          for (final img in (r['images'] as List? ?? const []))
            paPhoto('$img', rpx(140)),
          PaNote(r['at'] as String? ?? ''),
        ],
      ),
    ),
    'certificates' => SkillCertificationPage(biz: biz),
    _ => PaPage(
      title: '平台规则',
      body: PaList(
        children: [
          PaCells(
            children: [
              PaCell(
                icon: Icons.shield_outlined,
                title: '用户隐私政策',
                onTap: () =>
                    context.push('/pages/account/agreement?type=privacy'),
              ),
              PaCell(
                icon: Icons.description_outlined,
                title: '平台服务协议',
                onTap: () => context.push('/pages/account/agreement?type=user'),
              ),
            ],
          ),
        ],
      ),
    ),
  };

  Widget _list(
    String title,
    String route,
    Widget empty,
    Widget Function(Json) row,
  ) => PaPage(
    title: title,
    body: BizLoader<List<Json>>(
      biz: biz,
      load: () => biz.list(route),
      build: (context, rows) => rows.isEmpty
          ? empty
          : PaList(
              children: [
                PaCells(
                  children: [
                    for (final r in rows)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: rpx(30),
                          vertical: rpx(26),
                        ),
                        child: row(r),
                      ),
                  ],
                ),
              ],
            ),
    ),
  );
}

const _dark = Color(0xff1f2229);

/// 实名概览右侧的金色盾牌。
class _Shield extends StatelessWidget {
  const _Shield();

  BorderRadius _radius(int top, int bottom) => BorderRadius.vertical(
    top: Radius.circular(rpx(top)),
    bottom: Radius.circular(rpx(bottom)),
  );

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(150),
    height: rpx(144),
    padding: EdgeInsets.all(rpx(10)),
    decoration: BoxDecoration(
      borderRadius: _radius(18, 44),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, .55, 1],
        colors: [Color(0xffffe9a8), Color(0xfff7c65a), Color(0xffe9a93f)],
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0x47c98f25),
          offset: Offset(0, rpx(10)),
          blurRadius: rpx(22),
        ),
      ],
    ),
    child: Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: _radius(14, 38),
        border: Border.all(color: Colors.white60, width: rpx(3)),
      ),
      child: PaIcon(Icons.check, size: rpx(56), color: Colors.white),
    ),
  );
}

/// 一份合同：右上角盖着状态章。
class _ContractCard extends StatelessWidget {
  const _ContractCard(this.c, this.biz);
  final Json c;
  final BizRepository biz;

  Widget _meta(String label, Object? value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(10),
      children: [
        Text(
          label,
          style: TextStyle(fontSize: rpx(24), color: const Color(0xff9aa0ac)),
        ),
        Text(
          '${value ?? '—'}',
          style: TextStyle(
            fontSize: rpx(26),
            height: 1.5,
            color: const Color(0xff3b3f47),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final signed = c['signed'] == true;
    final status = c['statusText'] as String? ?? '';
    void open() => context.push('/pages/account/contract-detail?id=${c['id']}');
    Future<void> sign() async {
      await submit(context, () async {
        final url = await biz.launchContract();
        if (url.isNotEmpty) openExternal(url);
        return url;
      }, done: '已发起签署');
    }

    Widget button(
      String label, {
      bool primary = false,
      VoidCallback? onPressed,
    }) => Expanded(
      child: OutlinedButton(
        onPressed: onPressed ?? open,
        style: OutlinedButton.styleFrom(
          minimumSize: Size.fromHeight(rpx(80)),
          padding: EdgeInsets.zero,
          shape: const StadiumBorder(),
          side: BorderSide(
            color: primary ? const Color(0xffe8402e) : const Color(0xffe6e8ee),
          ),
          backgroundColor: primary ? const Color(0xffe8402e) : Colors.white,
          foregroundColor: primary ? Colors.white : const Color(0xff3b3f47),
          textStyle: TextStyle(fontSize: rpx(28)),
        ),
        child: Text(label),
      ),
    );
    return PaBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(16),
            children: [
              Expanded(
                child: Text(
                  c['contractName'] as String? ?? '平台服务合作协议',
                  style: TextStyle(
                    fontSize: rpx(34),
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: _dark,
                  ),
                ),
              ),
              if (status.isNotEmpty)
                _Stamp(
                  status,
                  signed
                      ? const Color(0xff2f76f0)
                      : status.contains('过期') || status.contains('失效')
                      ? const Color(0xffb9bec8)
                      : const Color(0xffff6a3d),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: rpx(26)),
            child: const Divider(
              height: 1,
              thickness: 1,
              color: Color(0xfff0f1f4),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(24),
            children: [
              _meta('合同编号', c['contractNumber']),
              _meta('发起时间', c['createTime']),
            ],
          ),
          SizedBox(height: rpx(26)),
          Row(
            spacing: rpx(20),
            children: [
              button('查看合同'),
              if (!signed) button('去签署', primary: true, onPressed: sign),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.314,
    child: Opacity(
      opacity: .9,
      child: Container(
        width: rpx(132),
        height: rpx(132),
        padding: EdgeInsets.all(rpx(6)),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: rpx(4)),
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: rpx(2)),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: rpx(28),
              fontWeight: FontWeight.w800,
              letterSpacing: rpx(2),
              color: color,
            ),
          ),
        ),
      ),
    ),
  );
}
