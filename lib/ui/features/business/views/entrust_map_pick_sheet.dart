/// 常用出发地选择（底部弹层）：真实腾讯地图 + WebService 周边搜索 + 选好了。
///
/// 来源：原设计稿/src/components/MapPickSheet/MapPickSheet.vue
/// （地图区由示意占位升级为 flutter_tencent_map，列表由本地固定地点升级为周边搜索）。
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart'
    show EagerGestureRecognizer, OneSequenceGestureRecognizer;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tencent_map/flutter_tencent_map.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../../domain/models/place.dart';
import '../../../../services/location_service.dart';
import '../../../../services/tencent_map_config.dart';
import '../../../../services/tencent_webservice.dart';
import '../../conversation/views/cards/card_style.dart';

/// 定位失败时的回退中心（上海市中心）。
const double _kFallbackLat = 31.2304;
const double _kFallbackLng = 121.4737;

Future<Place?> showEntrustMapPickSheet(
  BuildContext context, {
  required String selectedLocation,
}) => showModalBottomSheet<Place>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  backgroundColor: Pa.card,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(38))),
  ),
  builder: (_) => EntrustMapPickSheet(selectedLocation: selectedLocation),
);

class EntrustMapPickSheet extends StatefulWidget {
  const EntrustMapPickSheet({super.key, required this.selectedLocation});
  final String selectedLocation;

  @override
  State<EntrustMapPickSheet> createState() => _EntrustMapPickSheetState();
}

class _EntrustMapPickSheetState extends State<EntrustMapPickSheet> {
  final _keyword = TextEditingController();
  TencentMapController? _mapController;
  Timer? _debounce;
  int _query = 0;

  /// 初始相机中心；为 null 时还在定位，地图区显示「正在定位…」。
  LatLng? _center;

  /// 当前地图中心（随相机移动结束更新），关键词/清空时用它做周边搜索。
  LatLng _mapCenter = LatLng(_kFallbackLat, _kFallbackLng);

  /// 当前选中地点（地图上的 Marker + 「选好了」回传值）。
  Place? _picked;

  List<Place> _results = [];
  CurrentLocation? _location;
  bool _searching = false;
  String? _notice;

  Place _makePlace(double lat, double lng, String name, String address) =>
      Place(
        id: '$lat,$lng',
        name: name,
        address: address,
        latitude: lat,
        longitude: lng,
      );

  Place _fromTencent(TencentPlace p) =>
      _makePlace(p.latitude, p.longitude, p.name, p.address);

  @override
  void initState() {
    super.initState();
    _init();
  }

  /// 打开弹框：先定位拿当前坐标（失败回退上海中心），再反查地址并做一次周边搜索。
  Future<void> _init() async {
    var lat = _kFallbackLat;
    var lng = _kFallbackLng;
    var pickName = '当前位置';
    var pickAddress = '';

    CurrentLocation? loc;
    try {
      loc = await LocationService.ensure();
    } on LocationException catch (e) {
      _notice = e.message;
    } catch (_) {
      _notice = '定位失败，已回退到上海市中心';
    }
    if (loc != null) {
      _location = loc;
      lat = loc.latitude;
      lng = loc.longitude;
      pickName = loc.name.isNotEmpty ? loc.name : '当前位置';
      pickAddress = loc.address;
    }

    final center = LatLng(lat, lng);
    String? address;
    try {
      address = await TencentWebService.reverseGeocode(
        latitude: lat,
        longitude: lng,
      );
    } catch (_) {
      address = null;
    }
    if (address != null && address.isNotEmpty) {
      pickAddress = address;
    } else if (pickAddress.isEmpty &&
        widget.selectedLocation.trim().isNotEmpty) {
      // 反查不到地址时，退回上次保存的地址文字，保证「选好了」仍能带回结果。
      pickAddress = widget.selectedLocation.trim();
    }

    if (!mounted) return;
    setState(() {
      _center = center;
      _mapCenter = center;
      _picked = _makePlace(lat, lng, pickName, pickAddress);
    });

    // 蓝点：地图创建回调可能早于定位完成，这里补推一次当前位置。
    final controller = _mapController;
    if (controller != null && loc != null) {
      unawaited(
        controller.updateMyLocation(
          TencentMapLocation(latLng: LatLng(lat, lng)),
        ),
      );
    }

    await _searchAround(center);
  }

  /// 以 [center] 为中心做周边搜索（关键词来自搜索框，空关键词即附近地址）。
  Future<void> _searchAround(LatLng center) async {
    final query = ++_query;
    setState(() => _searching = true);
    List<TencentPlace> list;
    try {
      list = await TencentWebService.nearbySearch(
        latitude: center.latitude,
        longitude: center.longitude,
        keyword: _keyword.text.trim(),
      );
    } catch (_) {
      list = const [];
    }
    if (!mounted || query != _query) return;
    setState(() {
      _results = [for (final p in list) _fromTencent(p)];
      _searching = false;
    });
  }

  void _onKeywordChanged() {
    ++_query; // 使在途搜索失效
    setState(() {
      _results = [];
      _searching = true;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _searchAround(_mapCenter);
    });
  }

  Future<void> _onMapTap(LatLng latLng) async {
    final lat = latLng.latitude;
    final lng = latLng.longitude;
    setState(() {
      _picked = _makePlace(lat, lng, '所选位置', '');
      _mapCenter = latLng;
    });

    String? address;
    try {
      address = await TencentWebService.reverseGeocode(
        latitude: lat,
        longitude: lng,
      );
    } catch (_) {
      address = null;
    }
    if (!mounted) return;
    setState(() {
      _picked = _makePlace(
        lat,
        lng,
        '所选位置',
        (address != null && address.isNotEmpty) ? address : '',
      );
    });

    await _searchAround(latLng);
  }

  void _pickPlace(Place place) {
    setState(() => _picked = place);
    final controller = _mapController;
    if (controller != null) {
      unawaited(
        controller.moveCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(place.latitude, place.longitude),
            16,
          ),
        ),
      );
    }
  }

  void _onMapCreated(TencentMapController controller) {
    _mapController = controller;
    final loc = _location;
    if (loc != null) {
      unawaited(
        controller.updateMyLocation(
          TencentMapLocation(latLng: LatLng(loc.latitude, loc.longitude)),
        ),
      );
    }
  }

  Set<Marker> _markers() {
    final picked = _picked;
    if (picked == null) return const <Marker>{};
    return <Marker>{
      Marker(id: 'picked', position: LatLng(picked.latitude, picked.longitude)),
    };
  }

  /// 关弹层：直接 pop（地图用 TextureView，可平滑跟随下滑动画）。
  void _confirmClose([Place? result]) => Navigator.pop(context, result);

  @override
  void dispose() {
    _debounce?.cancel();
    _keyword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: .86,
      child: Padding(
        padding: EdgeInsets.fromLTRB(rpx(30), rpx(22), rpx(30), rpx(30)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            _searchBox(),
            SizedBox(height: 12.h),
            if (_notice != null) ...[_noticeBanner(), SizedBox(height: 8.h)],
            _mapArea(),
            SizedBox(height: 4.h),
            _listTitle(),
            Expanded(child: _list()),
            SizedBox(height: 12.h),
            PaButton(
              label: '选好了',
              height: rpx(78),
              minWidth: double.infinity,
              onPressed: _picked == null ? null : () => _confirmClose(_picked),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Row(
    children: [
      Expanded(
        child: Text(
          '搜索并选择出发地',
          style: TextStyle(
            fontSize: rpx(30).sp,
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
      ),
      IconButton(
        tooltip: '关闭',
        onPressed: () => _confirmClose(),
        icon: Icon(Icons.close, size: rpx(38).w, color: Pa.secondary),
      ),
    ],
  );

  Widget _searchBox() => Container(
    height: rpx(74),
    padding: EdgeInsets.only(left: rpx(22), right: rpx(8)),
    decoration: BoxDecoration(
      color: const Color(0xfff5f6f8),
      borderRadius: BorderRadius.circular(10.r),
    ),
    child: Row(
      children: [
        Icon(Icons.search, size: rpx(28).w, color: Pa.muted),
        SizedBox(width: 6.w),
        Expanded(
          child: TextField(
            controller: _keyword,
            maxLength: 20,
            textInputAction: TextInputAction.search,
            onChanged: (_) => _onKeywordChanged(),
            onSubmitted: (_) {
              _debounce?.cancel();
              _searchAround(_mapCenter);
            },
            style: TextStyle(fontSize: rpx(26).sp, color: Pa.text),
            decoration: InputDecoration(
              hintText: '搜索小区、写字楼、街道',
              hintStyle: TextStyle(fontSize: rpx(26).sp, color: Pa.muted),
              border: InputBorder.none,
              counterText: '',
              isDense: true,
            ),
          ),
        ),
        if (_keyword.text.isNotEmpty)
          GestureDetector(
            onTap: () {
              _keyword.clear();
              _onKeywordChanged();
            },
            child: Container(
              width: rpx(34),
              height: rpx(34),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xffd9dde3),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: rpx(20).w, color: Colors.white),
            ),
          ),
      ],
    ),
  );

  Widget _noticeBanner() => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(18), vertical: rpx(12)),
    decoration: BoxDecoration(
      color: const Color(0xfffff7e6),
      borderRadius: BorderRadius.circular(8.r),
    ),
    child: Row(
      children: [
        Icon(
          Icons.info_outline,
          size: rpx(24).w,
          color: const Color(0xffad6800),
        ),
        SizedBox(width: 6.w),
        Expanded(
          child: Text(
            _notice!,
            style: TextStyle(
              fontSize: rpx(22).sp,
              color: const Color(0xffad6800),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _mapArea() {
    final center = _center;
    if (center == null) return _locatingPlaceholder();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12.r),
      child: SizedBox(
        height: 200.h,
        child: TencentMap(
          initialCameraPosition: CameraPosition(target: center, zoom: 15),
          androidViewMode: AndroidViewMode.textureView,
          apiKey: TencentMapApiKey(
            androidKey: TencentMapConfig.key,
            iosKey: TencentMapConfig.key,
          ),
          myLocationStyleOptions: _location != null
              ? MyLocationStyleOptions(true)
              : null,
          markers: _markers(),
          onMapCreated: _onMapCreated,
          onTap: _onMapTap,
          onCameraMoveEnd: (CameraPosition pos) {
            _mapCenter = pos.target;
          },
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(
              () => EagerGestureRecognizer(),
            ),
          },
        ),
      ),
    );
  }

  Widget _locatingPlaceholder() => ClipRRect(
    borderRadius: BorderRadius.circular(12.r),
    child: Container(
      height: 200.h,
      color: const Color(0xffeef2ea),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20.w,
            height: 20.w,
            child: CircularProgressIndicator(strokeWidth: 2, color: Pa.primary),
          ),
          SizedBox(height: 8.h),
          Text(
            '正在定位…',
            style: TextStyle(fontSize: rpx(22).sp, color: Pa.muted),
          ),
        ],
      ),
    ),
  );

  Widget _listTitle() => Text(
    _keyword.text.trim().isEmpty ? '附近地址' : '搜索结果',
    style: TextStyle(
      fontSize: rpx(22).sp,
      fontWeight: FontWeight.w400,
      color: Pa.muted,
    ),
  );

  Widget _list() {
    if (_searching && _results.isEmpty) return const _Note('正在查找…');
    if (_results.isEmpty) {
      final keyword = _keyword.text.trim();
      return _Note(keyword.isEmpty ? '附近暂未找到地点' : '没找到「$keyword」，换个关键词试试');
    }
    final pickedId = _picked?.id;
    return ListView(
      children: [
        for (final place in _results)
          _PlaceRow(
            place: place,
            selected: place.id == pickedId,
            onTap: () => _pickPlace(place),
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: rpx(30)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: rpx(24).sp, color: Pa.muted),
    ),
  );
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.selected,
    required this.onTap,
  });
  final Place place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: selected,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: rpx(22)),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Pa.divider)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    style: TextStyle(
                      fontSize: rpx(26).sp,
                      fontWeight: FontWeight.w600,
                      color: selected ? Pa.primary : Pa.text,
                    ),
                  ),
                  if (place.address.isNotEmpty) ...[
                    SizedBox(height: 2.h),
                    Text(
                      place.address,
                      style: TextStyle(fontSize: rpx(22).sp, color: Pa.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (selected)
              Container(
                width: rpx(34),
                height: rpx(34),
                decoration: BoxDecoration(
                  color: Pa.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check, size: rpx(22).w, color: Colors.white),
              ),
          ],
        ),
      ),
    ),
  );
}
