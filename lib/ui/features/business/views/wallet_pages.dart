import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../domain/models/order.dart';
import '../../../../domain/models/session.dart';
import '../../../../routing/zhuanle_routes.dart';
import '../../../core/page_kit.dart';
import '../../../core/rpx.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../../core/pa_icon.dart';

/// 钱包面板、提现、收款方式、收支明细、收入明细。

String _amount(num value) => value.toStringAsFixed(2);

class WalletPage extends StatelessWidget {
  const WalletPage({super.key, required this.biz, this.embedded = false});
  final BizRepository biz;
  final bool embedded;

  Future<void> _account(BuildContext context) => showPaSheet<void>(
    context,
    title: '收款账户',
    subtitle: '请填写收款人本人账户',
    builder: (context) => MethodForm(
      biz: biz,
      label: '保存收款账户',
      done: '收款账户已保存',
      onSaved: () => Navigator.pop(context),
    ),
  );

  @override
  Widget build(BuildContext context) => PaPage(
    title: '钱包',
    showBack: !embedded,
    body: BizLoader<Json>(
      biz: biz,
      load: () => biz.map('wallet'),
      build: (context, wallet) {
        num of(String key) => wallet[key] as num? ?? 0;
        final account = wallet['account'] as String? ?? '';
        // 一张白卡两行：左边名称，右边金额，小数小一号（walletPanel.vue）。
        Widget total(String label, num value, IconData icon, {int turn = 0}) {
          final parts = moneyFixed(value).split('.');
          return ConstrainedBox(
            constraints: BoxConstraints(minHeight: rpx(112)),
            child: Row(
              children: [
                Transform.rotate(
                  angle: turn * math.pi / 180,
                  child: PaIcon(icon, size: rpx(32), color: Pa.muted),
                ),
                SizedBox(width: rpx(18)),
                Text(
                  label,
                  style: TextStyle(fontSize: rpx(26), color: Pa.text),
                ),
                SizedBox(width: rpx(16)),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: parts.first,
                      children: [
                        TextSpan(
                          text: '.${parts.last}',
                          style: TextStyle(
                            fontSize: rpx(28),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: paNumberFont,
                      fontFamilyFallback: paNumberFallback,
                      fontSize: rpx(44),
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: Pa.text,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return PaList(
          children: [
            Container(
              padding: EdgeInsets.all(rpx(32)),
              decoration: BoxDecoration(
                color: const Color(0xff222222),
                borderRadius: BorderRadius.circular(rpx(32)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PaNote('可以提现服务费', size: rpx(24), color: Colors.white70),
                  SizedBox(height: rpx(16)),
                  Text(
                    money(of('available')),
                    style: TextStyle(
                      fontFamily: paNumberFont,
                      fontFamilyFallback: paNumberFallback,
                      fontSize: rpx(60),
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: rpx(28)),
                  Row(
                    children: [
                      Expanded(
                        child: of('pending') > 0
                            ? PaNote(
                                '冻结金额 ${money(of('pending'))}',
                                color: Colors.white70,
                              )
                            : const SizedBox(),
                      ),
                      PaButton.small(
                        label: '提现',
                        kind: PaButtonKind.soft,
                        onPressed: () {
                          if (account.isEmpty) {
                            toast(context, '请先设置收款账户');
                            _account(context);
                          } else if (of('available') <= 0) {
                            toast(context, '暂无可提现余额');
                          } else {
                            context.push('/pages/wallet/withdraw');
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: rpx(32)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(rpx(36)),
              ),
              child: Column(
                children: [
                  total(
                    '累计收入',
                    of('earned'),
                    Icons.account_balance_wallet_outlined,
                  ),
                  const Divider(height: .5, thickness: .5, color: Pa.divider),
                  total('已提现', of('withdrawn'), Icons.arrow_upward, turn: 45),
                ],
              ),
            ),
            PaCells(
              children: [
                PaCell(
                  icon: Icons.account_balance_wallet_outlined,
                  title: '收款账户',
                  desc: account.isEmpty ? '尚未设置' : account,
                  onTap: () => account.isEmpty
                      ? _account(context)
                      : context.push('/pages/wallet/payment-methods'),
                ),
                PaCell(
                  icon: Icons.receipt_long_outlined,
                  title: '收支明细',
                  value: '${of('bills')} 笔',
                  onTap: () => context.push('/pages/wallet/bills'),
                ),
                PaCell(
                  icon: Icons.confirmation_number_outlined,
                  tone: 'gold',
                  title: '补贴券',
                  value: '0 张',
                  onTap: () => showPaSheet<void>(
                    context,
                    title: '补贴券',
                    builder: (_) => const PaEmpty(
                      icon: Icons.confirmation_number_outlined,
                      title: '暂无补贴券',
                      desc: '收到的补贴券会展示在这里',
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/* ---------------- 收款方式 ---------------- */

/// 银行卡 / 支付宝表单：钱包的收款账户抽屉和收款方式页共用。
class MethodForm extends StatefulWidget {
  const MethodForm({
    super.key,
    required this.biz,
    required this.label,
    required this.done,
    this.onSaved,
  });
  final BizRepository biz;
  final String label, done;
  final VoidCallback? onSaved;
  @override
  State<MethodForm> createState() => _MethodFormState();
}

class _MethodFormState extends State<MethodForm> {
  var _type = 'BANK_CARD';
  final _fields = {
    for (final key in [
      'accountHolderName',
      'bankAccountNumber',
      'openingBankName',
      'bankBranchName',
      'alipayAccountName',
      'alipayAccount',
    ])
      key: TextEditingController(),
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String hint, {TextInputType? keyboard}) =>
      PaField(controller: _fields[key]!, hint: hint, keyboard: keyboard);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: rpx(22),
    children: [
      PaSegment(
        items: const {'BANK_CARD': '银行卡', 'ALIPAY': '支付宝'},
        value: _type,
        onChanged: (v) => setState(() => _type = v),
      ),
      if (_type == 'BANK_CARD') ...[
        _field('accountHolderName', '持卡人姓名（须为本人）'),
        _field('bankAccountNumber', '银行卡号', keyboard: TextInputType.number),
        _field('openingBankName', '开户银行（如：招商银行）'),
        _field('bankBranchName', '开户支行（选填）'),
      ] else ...[
        _field('alipayAccountName', '支付宝姓名（须为本人）'),
        _field('alipayAccount', '支付宝账号'),
      ],
      SubmitButton(
        label: widget.label,
        onSubmit: () async {
          final ok = await submit(
            context,
            () => widget.biz.write('paymentMethodSave', {
              'methodType': _type,
              for (final MapEntry(:key, :value) in _fields.entries)
                key: value.text.trim(),
            }),
            done: widget.done,
          );
          if (!ok) return;
          for (final c in _fields.values) {
            c.clear();
          }
          widget.onSaved?.call();
        },
      ),
    ],
  );
}

class PaymentMethodsPage extends StatelessWidget {
  const PaymentMethodsPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  Widget build(BuildContext context) => PaPage(
    title: '收款方式',
    body: BizLoader<List<Json>>(
      biz: biz,
      load: () => biz.list('paymentMethods'),
      build: (context, methods) => PaList(
        children: [
          if (methods.isEmpty)
            const PaEmpty(
              icon: Icons.account_balance_wallet_outlined,
              title: '还没有收款方式',
              desc: '添加本人银行卡或支付宝，用于接收服务费',
            ),
          for (final m in methods)
            PaBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(8),
                children: [
                  PaTitle(
                    m['title'] as String? ?? '',
                    size: rpx(28),
                    trailing: m['isDefault'] == true
                        ? const StatusTag('默认', tone: 'success')
                        : null,
                  ),
                  PaNote(m['holder'] as String? ?? ''),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (m['isDefault'] != true)
                        TextButton(
                          onPressed: () => submit(
                            context,
                            () => biz.write('paymentMethodDefault', {
                              'id': m['id'],
                            }),
                            done: '已设为默认',
                          ),
                          child: const Text('设为默认'),
                        ),
                      TextButton(
                        onPressed: () async {
                          final sure = await ask(
                            context,
                            title: '删除这个收款方式？',
                            content: m['title'] as String? ?? '',
                            confirm: '删除',
                          );
                          if (!sure || !context.mounted) return;
                          await submit(
                            context,
                            () => biz.write('paymentMethodDelete', {
                              'id': m['id'],
                            }),
                            done: '已删除',
                          );
                        },
                        child: const Text(
                          '删除',
                          style: TextStyle(color: paDanger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          PaBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: rpx(22),
              children: [
                PaTitle('添加收款方式', size: rpx(28)),
                MethodForm(biz: biz, label: '保存收款方式', done: '已保存'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/* ---------------- 提现 ---------------- */

class WithdrawPage extends StatefulWidget {
  const WithdrawPage({super.key, required this.biz});
  final BizRepository biz;
  @override
  State<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends State<WithdrawPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _withdraw(num available, String account, String methodId) async {
    final amount = num.tryParse(_input.text.trim()) ?? 0;
    if (amount <= 0) return toast(context, '请输入提现金额');
    if (amount > available) return toast(context, '提现金额不能超过可提现余额');
    if (account.isEmpty) return toast(context, '请先添加收款方式');
    final sure = await ask(
      context,
      title: '提现',
      content: '${money(amount)} 将转入$account。',
      confirm: '确认提现',
    );
    if (!sure || !mounted) return;
    final ok = await submit(
      context,
      () => widget.biz.write('withdraw', {
        'amount': amount,
        'paymentMethodId': methodId,
      }),
      done: '提现申请已提交',
    );
    if (ok) _input.clear();
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '提现',
    body: BizLoader<(Json, List<Json>, String)>(
      biz: widget.biz,
      load: () async {
        final wallet = widget.biz.map('wallet');
        final bills = await widget.biz.list('bills');
        final methodId = await widget.biz.defaultPaymentMethodId();
        return (await wallet, bills, methodId);
      },
      build: (context, data) {
        final (wallet, bills, methodId) = data;
        final available = wallet['available'] as num? ?? 0;
        final account = wallet['account'] as String? ?? '';
        final records = bills
            .where((b) => (b['amount'] as num) < 0)
            .take(3)
            .toList();
        return PaList(
          children: [
            PaBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(22),
                children: [
                  PaNote('可提现余额', size: rpx(24)),
                  Text(
                    '¥${_amount(available)}',
                    style: TextStyle(
                      fontSize: rpx(56),
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Pa.text,
                    ),
                  ),
                  PaField(
                    label: '提现金额',
                    controller: _input,
                    hint: '输入提现金额',
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    suffix: TextButton(
                      onPressed: () => _input.text = '$available',
                      child: const Text('全部'),
                    ),
                  ),
                  SubmitButton(
                    label: '确认提现',
                    onSubmit: () => _withdraw(available, account, methodId),
                  ),
                ],
              ),
            ),
            PaBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(18),
                children: [
                  PaTitle('到账说明', size: rpx(28)),
                  PaNote(
                    '提现到已绑定的默认收款方式；实际到账时间与手续费以平台结算规则为准。未绑定收款方式请先到「收款方式」添加。',
                    size: rpx(24),
                    color: Pa.secondary,
                  ),
                  Row(
                    children: [
                      PaNote('默认收款方式', size: rpx(24)),
                      Expanded(
                        child: Text(
                          account.isEmpty ? '未绑定，请先添加' : account,
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: rpx(24), color: Pa.text),
                        ),
                      ),
                    ],
                  ),
                  PaButton(
                    label: '管理收款方式',
                    kind: PaButtonKind.soft,
                    onPressed: () =>
                        context.push('/pages/wallet/payment-methods'),
                  ),
                ],
              ),
            ),
            PaBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(14),
                children: [
                  PaTitle(
                    '最近提现记录',
                    size: rpx(28),
                    trailing: TextButton(
                      onPressed: () => context.push('/pages/wallet/bills'),
                      child: const Text('全部明细'),
                    ),
                  ),
                  if (records.isEmpty) PaNote('暂无提现记录', size: rpx(24)),
                  for (final r in records)
                    Row(
                      children: [
                        Expanded(
                          child: PaNote(
                            r['time'] as String? ?? '',
                            size: rpx(24),
                          ),
                        ),
                        Text(
                          '-¥${_amount((r['amount'] as num).abs())}',
                          style: TextStyle(fontSize: rpx(24), color: Pa.text),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

/* ---------------- 收支明细、收入明细 ---------------- */

class BillsPage extends StatelessWidget {
  const BillsPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  Widget build(BuildContext context) => PaPage(
    title: '收支明细',
    body: BizLoader<List<Json>>(
      biz: biz,
      load: () => biz.list('bills'),
      build: (context, bills) => bills.isEmpty
          ? const PaEmpty(
              icon: Icons.receipt_long_outlined,
              title: '暂无收支记录',
              desc: '收入到账、提现记录会显示在这里',
            )
          : PaList(
              children: [
                PaCells(
                  children: [
                    for (final b in bills)
                      if (b['amount'] case final num value)
                        PaCell(
                          title: b['title'] as String? ?? '收支记录',
                          desc: [
                            b['time'] as String? ?? '',
                            b['status'] as String? ?? '',
                          ].where((s) => s.isNotEmpty).join(' · '),
                          trailing: Text(
                            '${value < 0 ? '−' : '+'}${money(value.abs())}',
                            style: TextStyle(
                              fontFamily: paNumberFont,
                              fontFamilyFallback: paNumberFallback,
                              fontSize: rpx(30),
                              fontWeight: FontWeight.w600,
                              color: value < 0 ? Pa.text : paSuccess,
                            ),
                          ),
                        ),
                  ],
                ),
              ],
            ),
    ),
  );
}

class IncomePage extends StatefulWidget {
  const IncomePage({super.key, required this.biz, this.tab = 'settled'});
  final BizRepository biz;
  final String tab;
  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  late var _tab = widget.tab == 'pending' ? 'pending' : 'settled';
  var _period = 'week';

  Future<void> _pick(List<IncomePeriod> periods) async {
    final next = await showPaSheet<String>(
      context,
      title: '选择时间',
      builder: (context) => Column(
        children: [
          for (final p in periods)
            PaCell(
              title: p.label,
              value: p.range,
              onTap: () => Navigator.pop(context, p.key),
            ),
        ],
      ),
    );
    if (next != null && mounted) setState(() => _period = next);
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '收入明细',
    body: BizLoader<List<IncomePeriod>>(
      biz: widget.biz,
      load: widget.biz.income,
      build: (context, periods) {
        if (periods.isEmpty) return _empty;
        final active = periods.firstWhere(
          (p) => p.key == _period,
          orElse: () => periods.first,
        );
        final paid = _tab == 'settled';
        final items = paid ? active.settled : active.pending;
        // 已到账按到账日分组，待结算平铺。
        final groups = <String, List<IncomeItem>>{};
        for (final item in items) {
          (groups[paid ? '${item.paidAt} 到账' : '待结算任务'] ??= []).add(item);
        }
        return PaList(
          children: [
            _IncomeTabs(
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: periods.length < 2 ? null : () => _pick(periods),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: rpx(24),
                  vertical: rpx(20),
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(rpx(16)),
                  border: Border.all(color: _hairline, width: .5),
                ),
                child: Row(
                  children: [
                    Text(
                      active.label,
                      style: TextStyle(
                        fontSize: rpx(28),
                        fontWeight: FontWeight.w600,
                        color: Pa.text,
                      ),
                    ),
                    PaIcon(
                      Icons.arrow_drop_down,
                      size: rpx(34),
                      color: Pa.text,
                    ),
                    Container(
                      width: .5,
                      height: rpx(28),
                      margin: EdgeInsets.symmetric(horizontal: rpx(20)),
                      color: const Color(0x1f141414),
                    ),
                    Expanded(
                      child: Text(
                        active.range.isEmpty
                            ? '—'
                            : active.range.replaceFirst(
                                RegExp(r'^本周\s*·\s*'),
                                '',
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: rpx(24), color: _soft),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: rpx(24),
                vertical: rpx(32),
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(rpx(20)),
              ),
              child: Column(
                children: [
                  Text(
                    paid ? '${active.label}已到账' : '当前待结算',
                    style: TextStyle(fontSize: rpx(26), color: _soft),
                  ),
                  SizedBox(height: rpx(10)),
                  Text(
                    money(items.fold<num>(0, (sum, i) => sum + i.amount)),
                    style: TextStyle(
                      fontSize: rpx(68),
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Pa.primary,
                    ),
                  ),
                  SizedBox(height: rpx(8)),
                  Text(
                    paid ? '来自 ${items.length} 项任务' : '共 ${items.length} 项任务',
                    style: TextStyle(fontSize: rpx(24), color: _soft),
                  ),
                ],
              ),
            ),
            if (groups.isEmpty) _empty,
            for (final MapEntry(key: title, value: list) in groups.entries) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: rpx(4)),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: rpx(28),
                    fontWeight: FontWeight.w600,
                    color: Pa.text,
                  ),
                ),
              ),
              for (final item in list) _IncomeRow(item: item, paid: paid),
            ],
          ],
        );
      },
    ),
  );

  static const _empty = PaEmpty(
    icon: Icons.account_balance_wallet_outlined,
    title: '还没有明细',
    desc: '完成的任务会在验收后进入这里',
  );
}

const _hairline = Color(0x0f141414), _soft = Color(0xff6f6f6f);

/// 已到账 / 待结算：文字下面一条短横线（income.vue 的 inc-tabs）。
class _IncomeTabs extends StatelessWidget {
  const _IncomeTabs({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _hairline, width: .5)),
    ),
    child: Row(
      children: [
        for (final (key, name) in const [
          ('settled', '已到账'),
          ('pending', '待结算'),
        ])
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              selected: key == value,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(key),
                child: Column(
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: rpx(30),
                        fontWeight: key == value
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: key == value ? Pa.primary : _soft,
                      ),
                    ),
                    Container(
                      width: rpx(96),
                      height: rpx(6),
                      margin: EdgeInsets.only(top: rpx(10), bottom: rpx(14)),
                      decoration: BoxDecoration(
                        color: key == value ? Pa.primary : null,
                        borderRadius: BorderRadius.circular(rpx(3)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _IncomeRow extends StatelessWidget {
  const _IncomeRow({required this.item, required this.paid});
  final IncomeItem item;
  final bool paid;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(rpx(16)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: item.orderId.isEmpty
          ? null
          : () => context.push(Routes.fulfill(item.orderId)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: rpx(22), vertical: rpx(20)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: rpx(30),
                      fontWeight: FontWeight.w600,
                      color: Pa.text,
                    ),
                  ),
                  SizedBox(height: rpx(6)),
                  Text(
                    paid
                        ? '任务日期 ${item.taskDate}'
                        : '${item.taskDate} · ${item.status}',
                    style: TextStyle(fontSize: rpx(24), color: _soft),
                  ),
                ],
              ),
            ),
            Text(
              '${paid ? '+' : ''}${money(item.amount)}',
              style: TextStyle(
                fontSize: rpx(32),
                fontWeight: FontWeight.w700,
                color: Pa.primary,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: rpx(10)),
              child: const Text(
                '›',
                style: TextStyle(color: Color(0xffa0a0a0)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
