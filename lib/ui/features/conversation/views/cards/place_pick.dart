import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import '../../../../../domain/models/conversation.dart';
import 'card_style.dart';

typedef PlaceSearch = Future<PlaceResults> Function(String keyword);

/// 「你常用出发地一般在哪？」: picking on the map answers the question; no bubble is added.
class PlacePick extends StatelessWidget {
  const PlacePick({
    super.key,
    required this.place,
    required this.confirmed,
    required this.enabled,
    required this.search,
    required this.onPick,
  });
  final Place? place;
  final bool confirmed, enabled;
  final PlaceSearch search;
  final ValueChanged<Place> onPick;

  Future<void> _open(BuildContext context) async {
    final picked = await showMapPickSheet(context, place, search);
    if (picked != null) onPick(picked);
  }

  @override
  Widget build(BuildContext context) {
    final tappable = enabled && !confirmed;
    return PaCard(
      children: [
        const CardHead(title: '你常用出发地一般在哪？'),
        Semantics(
          container: true,
          excludeSemantics: true,
          label: place?.name ?? '通过地图搜索',
          button: !confirmed,
          enabled: tappable,
          onTap: tappable ? () => _open(context) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tappable ? () => _open(context) : null,
            child: Padding(
              padding: EdgeInsets.fromLTRB(rpx(30), rpx(34), rpx(30), rpx(4)),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: rpx(30),
                    color: Pa.text,
                  ),
                  SizedBox(width: rpx(11)),
                  Expanded(
                    child: Text(
                      place?.name ?? '通过地图搜索',
                      style: TextStyle(
                        fontSize: rpx(26),
                        fontWeight: FontWeight.w600,
                        color: Pa.text,
                      ),
                    ),
                  ),
                  if (!confirmed)
                    Text(
                      '›',
                      style: TextStyle(
                        fontSize: rpx(37),
                        height: 1,
                        color: Pa.secondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<Place?> showMapPickSheet(
  BuildContext context,
  Place? current,
  PlaceSearch search,
) => showModalBottomSheet<Place>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: Colors.black54,
  backgroundColor: Pa.card,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(30))),
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: MapPickSheet(current: current, search: search),
    ),
  ),
);

/// Search and pick a starting place. The first nearby place counts as chosen until the user
/// taps another, so 「选好了」 works right away.
class MapPickSheet extends StatefulWidget {
  const MapPickSheet({super.key, required this.current, required this.search});
  final Place? current;
  final PlaceSearch search;

  @override
  State<MapPickSheet> createState() => _MapPickSheetState();
}

class _MapPickSheetState extends State<MapPickSheet> {
  final _keyword = TextEditingController();
  Timer? _debounce;
  int _query = 0;
  List<Place> _matches = const [];
  Place? _nearby;
  late Place? _picked = widget.current;
  bool _loading = true;
  String? _error;

  Place? get _chosen {
    final id = (_picked ?? _nearby)?.id;
    if (_typed.isEmpty) {
      return _matches.where((p) => p.id == id).firstOrNull ??
          _picked ??
          _nearby;
    }
    return _matches.where((p) => p.id == id).firstOrNull;
  }

  String get _typed => _keyword.text.trim();
  List<Place> get _results {
    final picked = _picked;
    return _typed.isEmpty &&
            picked != null &&
            !_matches.any((p) => p.id == picked.id)
        ? [picked, ..._matches]
        : _matches;
  }

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    final query = ++_query, keyword = _typed;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final found = await widget.search(keyword);
      if (!mounted || query != _query) return;
      setState(() {
        _matches = found.places;
        if (found.nearby && found.places.isNotEmpty) {
          _nearby ??= found.places.first;
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted || query != _query) return;
      setState(() {
        _loading = false;
        _error = '地点暂时查不到，请稍后再试。';
      });
    }
  }

  void _typedChanged() {
    ++_query;
    setState(() {
      _matches = const [];
      _loading = true;
      _error = null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  @override
  Widget build(BuildContext context) {
    final results = _results, chosen = _chosen;
    return FractionallySizedBox(
      heightFactor: .85,
      child: Padding(
        padding: EdgeInsets.fromLTRB(rpx(37), rpx(17), rpx(37), rpx(22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DelegationSheetHeader(title: '搜索并选择出发地'),
            SizedBox(height: rpx(22)),
            Container(
              height: rpx(75),
              padding: EdgeInsets.only(left: rpx(22), right: rpx(7)),
              decoration: BoxDecoration(
                color: const Color(0xfff3f4f5),
                borderRadius: BorderRadius.circular(rpx(19)),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: rpx(28), color: Pa.secondary),
                  SizedBox(width: rpx(11)),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('place-search'),
                      controller: _keyword,
                      maxLength: 20,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => _typedChanged(),
                      style: TextStyle(fontSize: rpx(26), color: Pa.text),
                      decoration: InputDecoration(
                        hintText: '搜索小区、写字楼、街道',
                        hintStyle: TextStyle(
                          fontSize: rpx(26),
                          color: Pa.muted,
                        ),
                        border: InputBorder.none,
                        counterText: '',
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_keyword.text.isNotEmpty)
                    IconButton(
                      tooltip: '清空',
                      iconSize: rpx(26),
                      onPressed: () {
                        _keyword.clear();
                        _typedChanged();
                      },
                      icon: const Icon(Icons.cancel, color: Pa.muted),
                    ),
                ],
              ),
            ),
            SizedBox(height: rpx(22)),
            if (MediaQuery.viewInsetsOf(context).bottom == 0)
              _SchematicMap(places: results, chosen: chosen),
            SizedBox(height: rpx(22)),
            Text(
              _typed.isEmpty ? '附近地址' : '搜索结果',
              style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
            ),
            Expanded(
              child: _error != null
                  ? _Note(_error!)
                  : results.isEmpty
                  ? (_loading
                        ? const _Note('正在查找…')
                        : _Note('没找到「$_typed」，换个关键词试试'))
                  : ListView(
                      children: [
                        for (final place in results)
                          _PlaceRow(
                            place: place,
                            selected: place.id == chosen?.id,
                            onTap: () => setState(() => _picked = place),
                          ),
                      ],
                    ),
            ),
            const Divider(height: 1, color: Pa.divider),
            SizedBox(height: rpx(22)),
            PaButton(
              label: '选好了',
              height: rpx(93),
              minWidth: double.infinity,
              onPressed: chosen == null || _loading || _error != null
                  ? null
                  : () => Navigator.pop(context, chosen),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _keyword.dispose();
    super.dispose();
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
      style: TextStyle(fontSize: rpx(24), color: Pa.muted),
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
        decoration: const BoxDecoration(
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
                      fontSize: rpx(26),
                      fontWeight: FontWeight.w600,
                      color: selected ? Pa.primary : Pa.text,
                    ),
                  ),
                  SizedBox(height: rpx(4)),
                  Text(
                    '${place.district}${place.street}',
                    style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              Container(
                width: rpx(34),
                height: rpx(34),
                decoration: const BoxDecoration(
                  color: Pa.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check, size: rpx(22), color: Colors.white),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Decorative: roads, water and a park, with a pin for the chosen place.
class _SchematicMap extends StatelessWidget {
  const _SchematicMap({required this.places, required this.chosen});
  final List<Place> places;
  final Place? chosen;

  @override
  Widget build(BuildContext context) {
    final located = places
        .where((p) => p.latitude != null && p.longitude != null)
        .toList();
    final latitudes = located.map((p) => p.latitude!).toList()..sort();
    final longitudes = located.map((p) => p.longitude!).toList()..sort();
    double axis(double value, List<double> bounds) {
      final range = bounds.last - bounds.first;
      return range > 0 ? ((value - bounds.first) / range * 2 - 1) * .78 : 0;
    }

    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(rpx(22)),
        child: SizedBox(
          height: rpx(373),
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _Streets())),
              for (final place in located)
                Align(
                  key: ValueKey('pin-${place.id}'),
                  alignment: Alignment(
                    axis(place.longitude!, longitudes),
                    -axis(place.latitude!, latitudes),
                  ),
                  child: place.id == chosen?.id
                      ? const _MapPin()
                      : Container(
                          width: rpx(13),
                          height: rpx(13),
                          decoration: BoxDecoration(
                            color: const Color(0xff82918a),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: rpx(3),
                            ),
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

class _Streets extends CustomPainter {
  const _Streets();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffedf1e7),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * .62, h)
        ..quadraticBezierTo(w * .82, h * .62, w, h * .55)
        ..lineTo(w, h)
        ..close(),
      Paint()..color = const Color(0xffcbe0ee),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * .04,
        h * .46,
        w * .26,
        h * .72,
        Radius.circular(rpx(11)),
      ),
      Paint()..color = const Color(0xffd3e7cd),
    );
    final road = Paint()..color = Colors.white;
    for (final (y, main) in [(.24, false), (.4, true), (.66, false)]) {
      canvas.drawRect(
        Rect.fromLTWH(
          0,
          h * y - (main ? rpx(7) : rpx(5)),
          w,
          main ? rpx(15) : rpx(9),
        ),
        road,
      );
    }
    for (final (x, main) in [(.22, false), (.48, true), (.74, false)]) {
      canvas.drawRect(
        Rect.fromLTWH(
          w * x - (main ? rpx(7) : rpx(5)),
          0,
          main ? rpx(15) : rpx(9),
          h,
        ),
        road,
      );
    }
  }

  @override
  bool shouldRepaint(_Streets oldDelegate) => false;
}

class _MapPin extends StatelessWidget {
  const _MapPin();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: rpx(56),
        height: rpx(56),
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Pa.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.location_on_outlined,
          size: rpx(34),
          color: Colors.white,
        ),
      ),
      SizedBox(
        width: rpx(4),
        height: rpx(15),
        child: ColoredBox(color: Pa.primary),
      ),
    ],
  );
}
