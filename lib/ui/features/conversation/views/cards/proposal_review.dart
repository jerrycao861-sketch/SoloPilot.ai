import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

/// 接单设置的变更确认卡：服务端把一次待执行的变更（可接时段、服务地址或自动接单
/// 开关）交给用户确认，模型只负责提出，用户点「确认保存」后才由执行层写入并读回。
///
/// 卡上不能就地编辑，只有确认与取消两个按钮；[state] 为 `history` 时，服务端已经
/// 处理过这张卡（保存成功、用户放弃或被新卡替换），只保留内容，不再渲染按钮。
class ProposalReview extends StatelessWidget {
  const ProposalReview({
    super.key,
    required this.title,
    required this.lines,
    required this.confirmLabel,
    required this.cancelLabel,
    this.state = 'open',
    this.enabled = true,
    this.onConfirm,
    this.onCancel,
  });

  /// 卡片标题，例如「更新可接时段」；缺失时整块标题不占位。
  final String title;

  /// 变更内容，逐行展示；空行会被忽略，超过服务端上限的行直接丢掉。
  final List<String> lines;

  /// `open` 时可点按钮；`history` 表示已处理/已被替换，只展示内容。
  final String state;

  /// 两个按钮的文案；服务端漏给时用默认文案，避免出现空按钮。
  final String confirmLabel, cancelLabel;

  /// 有回合在跑时按钮置灰，等待这一回合结束。
  final bool enabled;
  final VoidCallback? onConfirm, onCancel;

  /// Schema 的 `maxItems`；多出来的行忽略，而不是让卡片过高。
  static const _maxLines = 8;

  bool get _open => state != 'history';

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (final line in this.lines.take(_maxLines))
        if (line.trim().isNotEmpty) line,
    ];
    return Container(
      padding: EdgeInsets.only(top: rpx(34), bottom: rpx(30)),
      decoration: BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(37)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            _side(
              Container(
                padding: EdgeInsets.only(bottom: rpx(22)),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Pa.divider)),
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: rpx(32),
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: Pa.text,
                  ),
                ),
              ),
            ),
          if (lines.isNotEmpty)
            _side(
              Padding(
                padding: EdgeInsets.only(top: rpx(22)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, line) in lines.indexed)
                      Padding(
                        padding: EdgeInsets.only(top: index == 0 ? 0 : rpx(15)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: rpx(9),
                              height: rpx(9),
                              margin: EdgeInsets.only(
                                top: rpx(13),
                                left: rpx(2),
                                right: rpx(15),
                              ),
                              decoration: const BoxDecoration(
                                color: Pa.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                line,
                                style: TextStyle(
                                  fontSize: rpx(24),
                                  height: 1.6,
                                  color: Pa.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (_open)
            _side(
              Padding(
                padding: EdgeInsets.only(top: rpx(30)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PaButton(
                      label: _label(confirmLabel, '确认保存'),
                      height: rpx(78),
                      minWidth: double.infinity,
                      onPressed: enabled ? onConfirm : null,
                    ),
                    SizedBox(height: rpx(15)),
                    PaButton(
                      label: _label(cancelLabel, '先不改'),
                      kind: PaButtonKind.soft,
                      height: rpx(78),
                      minWidth: double.infinity,
                      onPressed: enabled ? onCancel : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _side(Widget child) => Padding(
    padding: EdgeInsets.symmetric(horizontal: rpx(30)),
    child: child,
  );

  static String _label(String label, String fallback) =>
      label.trim().isEmpty ? fallback : label;
}
