import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/services/gateway.dart';
import '../../../../domain/models/session.dart';
import '../../../core/page_kit.dart';
import '../../../core/pa_icon.dart';
import '../../../core/rpx.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/zhuanle/fulfill_cards.dart'
    show paPhoto, photoPicker;

/// 技能认证页（只做「技能证书」；「知识认证」暂未实现）。
///
/// 数据读取走 `/api/biz/certificates`；增删改在当前页本地状态完成（演示模式）。
class SkillCertificationPage extends StatefulWidget {
  const SkillCertificationPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  State<SkillCertificationPage> createState() => _SkillCertificationPageState();
}

class _SkillCertificationPageState extends State<SkillCertificationPage> {
  final _items = <Json>[];
  final _options = <({String code, String name})>[];
  var _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.biz.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.biz.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final (rows, options) = await (
        widget.biz.list('certificates'),
        widget.biz.certificateOptions(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(rows);
        _options
          ..clear()
          ..addAll(options);
        _loaded = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  Future<void> _openEditor([Json? item]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x7a101010),
      backgroundColor: Pa.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(38))),
      ),
      builder: (_) =>
          CertificateEditor(biz: widget.biz, initial: item, options: _options),
    );
    if (saved != true || !mounted) return;
    await _reload();
  }

  Future<void> _confirmDelete(Json item) async {
    final ok = await ask(
      context,
      title: '删除证书',
      content: '确认删除该证书吗？',
      confirm: '删除',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _items.removeWhere((c) => '${c['id']}' == '${item['id']}'));
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Hero(),
        Expanded(child: _body()),
      ],
    ),
    footer: _loaded && _items.isNotEmpty
        ? Padding(
            padding: EdgeInsets.fromLTRB(rpx(20), rpx(8), rpx(20), rpx(8)),
            child: _AddBar(onTap: () => _openEditor()),
          )
        : null,
  );

  Widget _body() {
    if (_error != null) {
      return PaEmpty(
        icon: Icons.error_outline,
        title: '证书加载失败',
        action: '重新加载',
        onAction: _reload,
      );
    }
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return PaEmpty(
        icon: Icons.workspace_premium_outlined,
        title: '暂无证书',
        desc: '添加您的第一张证书，开始管理您的专业资质',
        action: '添加证书',
        onAction: () => _openEditor(),
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(rpx(32), rpx(16), rpx(32), rpx(16)),
      children: [
        for (final item in _items)
          _CertificateTile(
            item: item,
            onEdit: () => _openEditor(item),
            onDelete: () => _confirmDelete(item),
          ),
      ],
    );
  }
}

/// 顶部品牌插画。
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: rpx(390),
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: const [Color(0xfff0ecff), Colors.white],
              ),
            ),
          ),
        ),
        Positioned(
          right: -rpx(30),
          top: -rpx(80),
          child: Container(
            width: rpx(420),
            height: rpx(420),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Pa.primary.withValues(alpha: .07),
            ),
          ),
        ),
        Positioned(
          right: rpx(30),
          top: rpx(80),
          child: Image.asset(
            'assets/onboarding/brand-mark.png',
            width: rpx(190),
            height: rpx(190),
            excludeFromSemantics: true,
          ),
        ),
        Positioned(
          top: rpx(120),
          left: rpx(48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '技能认证',
                style: TextStyle(
                  fontSize: rpx(72),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
              SizedBox(height: rpx(12)),
              Text(
                '提升接单竞争力，解锁更多任务',
                style: TextStyle(fontSize: rpx(28), color: Pa.secondary),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 底部「添加证书」按钮。
class _AddBar extends StatelessWidget {
  const _AddBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Pa.primary,
    borderRadius: BorderRadius.circular(rpx(24)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: rpx(88),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: rpx(8),
          children: [
            PaIcon(Icons.add, size: rpx(30), color: Colors.white),
            Text(
              '添加证书',
              style: TextStyle(
                fontSize: rpx(26),
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 单条证书。
class _CertificateTile extends StatelessWidget {
  const _CertificateTile({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });
  final Json item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get _name => '${item['name'] ?? ''}';
  String get _image => '${item['imageUrl'] ?? ''}';
  String get _userName => '${item['userName'] ?? ''}';

  (String, Color) get _statusBadge {
    final s = item['status'];
    final String text;
    if (s is num) {
      text = switch (s.toInt()) {
        1 => '已通过',
        2 => '驳回',
        _ => '待审核',
      };
    } else {
      final raw = '$s';
      text = raw.contains('通过')
          ? '已通过'
          : raw.contains('驳回') || raw.contains('拒绝') || raw.contains('不通过')
          ? '驳回'
          : '待审核';
    }
    return switch (text) {
      '已通过' => ('已通过', const Color(0xff12b76a)),
      '驳回' => ('驳回', const Color(0xffd92d20)),
      _ => ('待审核', const Color(0xfff79009)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (label, color) = _statusBadge;
    return Padding(
      padding: EdgeInsets.only(bottom: rpx(16)),
      child: Material(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(24)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.all(rpx(24)),
          child: Row(
            spacing: rpx(20),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(rpx(12)),
                child: _image.isEmpty
                    ? Container(
                        width: rpx(112),
                        height: rpx(112),
                        color: Pa.surface,
                        child: const Icon(Icons.workspace_premium_outlined),
                      )
                    : paPhoto(_image, rpx(112)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: rpx(8),
                  children: [
                    Row(
                      spacing: rpx(12),
                      children: [
                        Expanded(
                          child: Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: rpx(26),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: rpx(12),
                            vertical: rpx(4),
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(rpx(999)),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(fontSize: rpx(20), color: color),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      spacing: rpx(12),
                      children: [
                        Expanded(
                          child: Text(
                            _userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: rpx(22),
                              color: Pa.secondary,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: onEdit,
                          child: Text(
                            '编辑',
                            style: TextStyle(
                              fontSize: rpx(22),
                              color: Pa.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 证书编辑弹层：证书分类 + 证书图片。
class CertificateEditor extends StatefulWidget {
  const CertificateEditor({
    super.key,
    required this.biz,
    this.initial,
    this.options = const [],
  });
  final BizRepository biz;
  final Json? initial;
  final List<({String code, String name})> options;

  @override
  State<CertificateEditor> createState() => _CertificateEditorState();
}

class _CertificateEditorState extends State<CertificateEditor> {
  late final Json _draft = Json.from(widget.initial ?? const {});
  var _picking = false;
  var _saving = false;

  bool get _editing => (_draft['id'] as String?)?.isNotEmpty == true;

  Future<void> _pickType() async {
    final options = widget.options;
    if (options.isEmpty) {
      toast(context, '证书分类加载中，请稍后再试');
      return;
    }
    final picked = await showModalBottomSheet<({String code, String name})>(
      context: context,
      backgroundColor: Pa.card,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(38))),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.all(rpx(24)),
              child: Text(
                '选择证书类型',
                style: TextStyle(
                  fontSize: rpx(26),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(
                      title: Text(
                        option.name,
                        style: TextStyle(fontSize: rpx(24)),
                      ),
                      onTap: () => Navigator.of(context).pop(option),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _draft['name'] = picked.name;
      _draft['certCode'] = picked.code;
    });
  }

  Future<void> _pickImage() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await photoPicker(max: 1);
      if (picked.isNotEmpty && mounted) {
        setState(() => _draft['imageUrl'] = picked.first);
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    final name = _draft['name'] as String? ?? '';
    final code = _draft['certCode'] as String? ?? '';
    if (name.isEmpty || code.isEmpty) {
      toast(context, '请选择证书分类');
      return;
    }
    final image = _draft['imageUrl'] as String? ?? '';
    if (image.isEmpty) {
      toast(context, '请上传证书图片');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final id = _editing ? int.tryParse('${_draft['id'] ?? ''}') : null;
      await widget.biz.uploadCertificate(
        certCode: code,
        certName: name,
        imageDataUrl: image,
        id: id,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        toast(
          context,
          error is GatewayFailure && error.message.isNotEmpty
              ? error.message
              : '上传没成功，请稍后再试。',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(rpx(38), rpx(28), rpx(38), rpx(38)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editing ? '编辑证书' : '添加新证书',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: rpx(28), fontWeight: FontWeight.w700),
          ),
          SizedBox(height: rpx(28)),
          _fieldLabel('证书分类'),
          _selectField(
            text: '${_draft['name'] ?? ''}',
            placeholder: '请选择证书分类',
            onTap: _pickType,
          ),
          SizedBox(height: rpx(24)),
          _fieldLabel('证书'),
          _imageField(),
          SizedBox(height: rpx(28)),
          Row(
            spacing: rpx(16),
            children: [
              Expanded(
                child: _pill('取消', onTap: () => Navigator.of(context).pop()),
              ),
              Expanded(child: _pill('确定', primary: true, onTap: _submit)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _fieldLabel(String text) => Padding(
    padding: EdgeInsets.only(bottom: rpx(12)),
    child: Text(
      text,
      style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
    ),
  );

  Widget _selectField({
    required String text,
    required String placeholder,
    required VoidCallback onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: rpx(88),
      padding: EdgeInsets.symmetric(horizontal: rpx(24)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(rpx(24)),
        border: Border.all(color: Pa.border),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.isEmpty ? placeholder : text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: rpx(24),
                color: text.isEmpty ? Pa.muted : Pa.text,
              ),
            ),
          ),
          PaIcon(Icons.keyboard_arrow_down, size: rpx(28), color: Pa.muted),
        ],
      ),
    ),
  );

  Widget _imageField() => GestureDetector(
    onTap: _pickImage,
    child: Container(
      height: rpx(320),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(rpx(24)),
        border: Border.all(color: Pa.border),
        color: Pa.card,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: (_draft['imageUrl'] as String?)?.isNotEmpty == true
          ? Stack(
              fit: StackFit.expand,
              children: [
                paPhoto('${_draft['imageUrl']}', double.infinity),
                Positioned(
                  top: rpx(16),
                  right: rpx(16),
                  child: GestureDetector(
                    onTap: () => setState(() => _draft['imageUrl'] = null),
                    child: Container(
                      width: rpx(40),
                      height: rpx(40),
                      decoration: const BoxDecoration(
                        color: Color(0x99000000),
                        shape: BoxShape.circle,
                      ),
                      child: PaIcon(
                        Icons.close,
                        size: rpx(20),
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: rpx(8),
              children: [
                PaIcon(
                  Icons.photo_camera_outlined,
                  size: rpx(48),
                  color: Pa.secondary,
                ),
                Text(
                  _picking ? '上传中…' : '点击上传',
                  style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                ),
              ],
            ),
    ),
  );

  Widget _pill(
    String label, {
    bool primary = false,
    required VoidCallback onTap,
  }) => Material(
    color: primary ? Pa.primary : const Color(0xffececec),
    borderRadius: BorderRadius.circular(rpx(999)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: rpx(80),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: rpx(26),
              fontWeight: FontWeight.w700,
              color: primary ? Colors.white : Pa.text,
            ),
          ),
        ),
      ),
    ),
  );
}
