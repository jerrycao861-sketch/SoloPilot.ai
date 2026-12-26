import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/conversation.dart';
import '../../../core/pa_icon.dart';
import '../../../core/rpx.dart';
import 'cards/card_style.dart';

/// 顶部消息提醒的「下拉工作台」：委托动态、系统消息和履约任务收在一张卡片里。
class WorkbenchPanel extends StatelessWidget {
  const WorkbenchPanel({
    super.key,
    required this.delegated,
    required this.system,
    required this.resume,
    required this.busy,
    required this.onDelegated,
    required this.onSystem,
    required this.onResume,
    this.onMessages,
  });

  final DelegatedNotice? delegated;
  final SystemNotice? system;
  final List<ResumeItem> resume;
  final bool busy;
  final VoidCallback? onDelegated;
  final VoidCallback? onSystem;
  final ValueChanged<ResumeItem>? onResume;
  final VoidCallback? onMessages;

  @override
  Widget build(BuildContext context) {
    final delegated = this.delegated;
    final system = this.system;
    final count =
        (delegated == null ? 0 : 1) + (system == null ? 0 : 1) + resume.length;
    if (count == 0) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: '消息提醒工作台',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Pa.card,
          borderRadius: BorderRadius.circular(rpx(24)),
          border: Border.all(color: const Color(0x14000000), width: rpx(1)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1f1e1537),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(rpx(18), rpx(16), rpx(14), rpx(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(left: rpx(8), right: rpx(8)),
                child: Row(
                  children: [
                    Text(
                      '工作台',
                      style: TextStyle(
                        fontSize: rpx(28),
                        fontWeight: FontWeight.w700,
                        color: Pa.text,
                      ),
                    ),
                    SizedBox(width: rpx(12)),
                    Text(
                      '$count 件事',
                      style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                    ),
                  ],
                ),
              ),
              SizedBox(height: rpx(8)),
              if (delegated != null)
                _WorkbenchRow(
                  key: const ValueKey('workbench-delegated'),
                  icon: Icons.lightbulb_outline,
                  iconColor: const Color(0xffb57a00),
                  iconBackground: const Color(0xfffff3d6),
                  title: delegated.notice,
                  subtitle: 'AI 正在处理 · 查看调整建议',
                  onTap: busy ? null : onDelegated,
                ),
              if (system != null)
                _WorkbenchRow(
                  key: const ValueKey('workbench-system'),
                  icon: Icons.notifications_none,
                  title: system.title,
                  subtitle: '系统消息',
                  onTap: busy ? null : onSystem,
                ),
              for (final item in resume.take(3))
                _WorkbenchRow(
                  icon: Icons.assignment_outlined,
                  title: item.title,
                  subtitle: [
                    if (item.schedule != null) item.schedule!,
                    item.status,
                  ].join(' · '),
                  onTap: busy || onResume == null
                      ? null
                      : () => onResume!(item),
                ),
              if (resume.length > 3)
                Padding(
                  padding: EdgeInsets.fromLTRB(rpx(8), rpx(8), rpx(8), rpx(4)),
                  child: Text(
                    '还有 ${resume.length - 3} 个履约中的任务',
                    style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                  ),
                ),
              if (onMessages != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : onMessages,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      rpx(8),
                      rpx(14),
                      rpx(8),
                      rpx(12),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '全部消息',
                          style: TextStyle(
                            fontSize: rpx(26),
                            fontWeight: FontWeight.w600,
                            color: Pa.primary,
                          ),
                        ),
                        const Spacer(),
                        PaIcon(
                          Icons.arrow_forward_ios,
                          size: rpx(22),
                          color: Pa.primary,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkbenchRow extends StatelessWidget {
  const _WorkbenchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = Pa.primary,
    this.iconBackground = Pa.primary1,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color iconBackground;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: '$title，$subtitle',
    child: Opacity(
      opacity: onTap == null ? .5 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: rpx(8), vertical: rpx(10)),
          child: Row(
            children: [
              Container(
                width: rpx(62),
                height: rpx(62),
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                child: PaIcon(icon, size: rpx(30), color: iconColor),
              ),
              SizedBox(width: rpx(16)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: rpx(26),
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: Pa.text,
                      ),
                    ),
                    SizedBox(height: rpx(4)),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: rpx(22),
                        height: 1.3,
                        color: Pa.muted,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: rpx(8)),
              PaIcon(
                Icons.keyboard_arrow_right,
                size: rpx(30),
                color: Pa.muted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
