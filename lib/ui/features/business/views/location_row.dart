import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/repositories/pa_repository.dart' show searchPlaces;
import '../../../../data/services/device_location.dart';
import '../../../../data/services/gateway.dart';
import '../../../../domain/models/session.dart';
import '../../../core/page_kit.dart';
import '../../../core/pa_icon.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/place_pick.dart';

/// 当前定位过了这么久，进「我的」页时重新取一次。
const _stale = Duration(minutes: 10);

/// 位置设置（`/agent/location`）：用当前定位还是常用出发地，以及各自的地标名。
class LocationSetting {
  const LocationSetting(this.mode, this.current, this.origin);

  factory LocationSetting.fromJson(Json json) => LocationSetting(
    json['mode'] == 'current' ? 'current' : 'origin',
    json['current'] is Map ? Json.from(json['current'] as Map) : null,
    json['origin'] is Map ? Json.from(json['origin'] as Map) : null,
  );

  final String mode;
  final Json? current;
  final Json? origin;

  bool get usesCurrent => mode == 'current';
  String? get currentLabel => current?['label'] as String?;
  String? get originName => origin?['name'] as String?;

  DateTime? get locatedAt => DateTime.tryParse(current?['at'] as String? ?? '');
  bool get stale {
    final at = locatedAt;
    return at == null || DateTime.now().difference(at) > _stale;
  }
}

/// 读写位置设置、取设备定位；资料卡上那一行和选择面板共用一份。
class LocationController extends ChangeNotifier {
  LocationController(this.biz);
  final BizRepository biz;

  LocationSetting? setting;
  bool locating = false;

  /// 定位不成时的说法；成功一次就清掉。
  String? failure;
  bool loaded = false;

  Gateway get _gateway => biz.gateway;
  LoginSession get _session => biz.session;

  Future<void> load() async {
    try {
      setting = LocationSetting.fromJson(
        await _gateway.request('GET', '/agent/location', token: _session.token),
      );
    } on GatewayFailure {
      setting = null;
    }
    loaded = true;
    notifyListeners();
    final shown = setting;
    if (shown == null || !shown.usesCurrent) return;
    // 选的是当前定位：授权过就静默刷新过期的定位；被拒了就直说，不弹授权。
    switch (await locationAccess()) {
      case LocationAccess.granted when shown.stale:
        await locate();
      case LocationAccess.denied || LocationAccess.unsupported:
        failure = '定位未开启';
        notifyListeners();
      default:
        break;
    }
  }

  /// 取一次设备定位交给服务端换地标；成功返回 true。
  Future<bool> locate() async {
    locating = true;
    notifyListeners();
    try {
      final fix = await locateDevice();
      setting = LocationSetting.fromJson(
        await _gateway.request(
          'POST',
          '/agent/location/resolve',
          token: _session.token,
          data: fix.toJson(),
        ),
      );
      failure = null;
      return true;
    } on LocationFailure catch (error) {
      failure = error.message;
      return false;
    } on GatewayFailure {
      failure = '定位换不出地点，稍后再试。';
      return false;
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  /// 选用当前定位或常用出发地；带 [originPlaceId] 时顺带改常用出发地。
  Future<bool> choose(String mode, {String? originPlaceId}) async {
    try {
      setting = LocationSetting.fromJson(
        await _gateway.request(
          'PUT',
          '/agent/location',
          token: _session.token,
          data: {'mode': mode, 'originPlaceId': ?originPlaceId},
        ),
      );
      notifyListeners();
      // 常用出发地也是委托条件：别的页面要跟着刷新。
      if (originPlaceId != null) biz.invalidate();
      return true;
    } on GatewayFailure {
      return false;
    }
  }
}

/// 资料卡上手机号下面那一行：定位小图标 + 地标名，点开选位置。
class LocationRow extends StatefulWidget {
  const LocationRow({super.key, required this.biz});
  final BizRepository biz;

  @override
  State<LocationRow> createState() => _LocationRowState();
}

class _LocationRowState extends State<LocationRow> {
  late final location = LocationController(widget.biz);

  @override
  void initState() {
    super.initState();
    unawaited(location.load());
  }

  @override
  void dispose() {
    location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: location,
    builder: (context, _) {
      if (!location.loaded) return const SizedBox(height: 19);
      final (icon, text) = _shown(location);
      return Semantics(
        button: true,
        label: '选择位置：$text',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showLocationSheet(context, location),
          child: Row(
            children: [
              PaIcon(icon, size: 14, color: Pa.muted),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.55,
                    color: Pa.muted,
                  ),
                ),
              ),
              const PaIcon(Icons.chevron_right, size: 14, color: Pa.muted),
            ],
          ),
        ),
      );
    },
  );
}

(IconData, String) _shown(LocationController location) {
  final setting = location.setting;
  if (setting == null) return (Icons.location_on_outlined, '设置位置');
  if (setting.usesCurrent) {
    if (location.locating) return (Icons.location_on_outlined, '正在定位…');
    if (location.failure != null && setting.currentLabel == null) {
      return (Icons.location_off_outlined, '定位未开启，点击选择位置');
    }
    if (setting.currentLabel case final String label) {
      return (Icons.location_on_outlined, label);
    }
  }
  if (setting.originName case final String name) {
    return (Icons.home_outlined, '$name（常用出发地）');
  }
  return (Icons.location_on_outlined, '设置位置');
}

/// 位置选择面板：二选一，选好就保存并关掉。
Future<void> showLocationSheet(
  BuildContext context,
  LocationController location,
) => showPaSheet<void>(
  context,
  title: '选择位置',
  builder: (context) => _LocationSheet(location: location),
);

class _LocationSheet extends StatelessWidget {
  const _LocationSheet({required this.location});
  final LocationController location;

  Future<void> _useCurrent(BuildContext context) async {
    final setting = location.setting;
    final hasFix = setting?.currentLabel != null && !(setting?.stale ?? true);
    if (!hasFix && !await location.locate()) return;
    if (!context.mounted) return;
    if (await location.choose('current') && context.mounted) {
      Navigator.of(context).pop();
    } else if (context.mounted) {
      toast(context, '没存上，稍后再试');
    }
  }

  Future<void> _useOrigin(BuildContext context) async {
    if (location.setting?.originName == null) return _editOrigin(context);
    if (await location.choose('origin') && context.mounted) {
      Navigator.of(context).pop();
    } else if (context.mounted) {
      toast(context, '没存上，稍后再试');
    }
  }

  /// 改常用出发地：去地图里搜一个；改完就用它。
  Future<void> _editOrigin(BuildContext context) async {
    final biz = location.biz;
    final place = await showMapPickSheet(
      context,
      null,
      (keyword) => searchPlaces(biz.gateway, biz.session, keyword),
    );
    if (place == null || !context.mounted) return;
    if (await location.choose('origin', originPlaceId: place.id) &&
        context.mounted) {
      Navigator.of(context).pop();
      toast(context, '常用出发地已更新，从下一单开始按这里算路程');
    } else if (context.mounted) {
      toast(context, '没存上，稍后再试');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: location,
    builder: (context, _) {
      final setting = location.setting;
      final current = setting?.usesCurrent ?? false;
      final at = setting?.locatedAt?.toLocal();
      final currentNote = location.locating
          ? '正在定位…'
          : location.failure ?? setting?.currentLabel ?? '用你现在所在的位置';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Option(
            icon: Icons.my_location,
            title: '使用当前位置',
            note: currentNote,
            warn: location.failure != null && !location.locating,
            chosen: current,
            onTap: location.locating ? null : () => _useCurrent(context),
            extra: setting?.currentLabel == null || location.locating
                ? null
                : _Link(
                    '${at == null ? '' : '${_hhmm(at)} 定位 · '}重新定位',
                    onTap: () => location.locate(),
                  ),
          ),
          const Divider(height: 1, color: Pa.divider),
          _Option(
            icon: Icons.home_outlined,
            title: '使用常用出发地',
            note: setting?.originName ?? '还没有设置',
            chosen: !current && setting?.originName != null,
            onTap: () => _useOrigin(context),
            // 已有常用出发地就不在这里改，到「我的赚钱偏好」里改。
            extra: setting?.originName == null
                ? _Link('去设置 ›', onTap: () => _editOrigin(context))
                : null,
          ),
        ],
      );
    },
  );
}

String _hhmm(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.note,
    required this.chosen,
    required this.onTap,
    this.extra,
    this.warn = false,
  });
  final IconData icon;
  final String title;
  final String note;
  final bool chosen;
  final bool warn;
  final VoidCallback? onTap;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Pa.primary1,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: PaIcon(icon, size: 18, color: Pa.primary),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Pa.text,
                    ),
                  ),
                  Text(
                    note,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: warn ? Pa.error : Pa.secondary,
                    ),
                  ),
                  ?extra,
                ],
              ),
            ),
            if (chosen) const PaIcon(Icons.check, size: 20, color: Pa.primary),
          ],
        ),
      ),
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link(this.text, {required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: Pa.primary),
        ),
      ),
    ),
  );
}
