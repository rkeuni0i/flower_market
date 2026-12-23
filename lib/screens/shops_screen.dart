import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/market.dart';
import '../models/regions.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/kakao_map.dart';
import '../widgets/map_link.dart';
import 'order_screen.dart';
import 'shop_screen.dart';

/// 지금 위치를 묻는다. 허락하지 않았거나 알 수 없으면 null이다.
Future<LatLng?> locateMe() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    // 가까운 꽃집을 찾는 데에는 대략의 위치면 충분하다.
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return LatLng(p.latitude, p.longitude);
  } on Object catch (e) {
    debugPrint('위치를 알 수 없음: $e');
    return null;
  }
}

/// 카카오맵에서 찾은 실제 꽃집. 저장하지 않고 화면에서만 쓴다.
class Place {
  Place(Map<String, Object?> json)
    : id = 'kakao-${json['id']}',
      name = '${json['name'] ?? ''}',
      address = '${json['address'] ?? ''}',
      phone = '${json['phone'] ?? ''}',
      url = Uri.tryParse(
        '${json['url'] ?? ''}'.replaceFirst('http://', 'https://'),
      ),
      at = LatLng(
        (json['lat']! as num).toDouble(),
        (json['lng']! as num).toDouble(),
      );

  final String id;
  final String name;
  final String address;
  final String phone;
  final Uri? url;
  final LatLng at;
}

/// 지도에서 꽃집을 찾는 화면.
class ShopsScreen extends StatefulWidget {
  const ShopsScreen({
    super.key,
    required this.store,
    required this.market,
    this.locate = locateMe,
    this.tiles,
    this.kakao = kakaoMapReady ? _kakaoMap : null,
  });

  static Widget _kakaoMap(MapLink link) => KakaoMap(link: link);

  final DesignStore store;
  final MarketStore market;
  final Future<LatLng?> Function() locate;

  /// 테스트에서 인터넷 대신 쓸 지도 그림.
  final TileProvider? tiles;

  /// 카카오맵을 쓸 수 없으면 null이고, 그때는 OpenStreetMap을 보여 준다.
  final Widget Function(MapLink link)? kakao;

  @override
  State<ShopsScreen> createState() => _ShopsScreenState();
}

class _ShopsScreenState extends State<ShopsScreen> {
  static const _distance = Distance();

  final _map = MapController();
  final _pages = PageController(viewportFraction: 0.88);
  var _region = regions.first;

  /// 이 지점에서 가까운 순서로 꽃집을 늘어놓는다.
  late LatLng _from = _region.at;
  LatLng? _me;
  int _index = 0;
  bool _moved = false;
  bool _locating = false;

  late final MapLink? _link = widget.kakao == null ? null : MapLink(_onKakao);
  bool _kakaoFailed = false;
  bool _searching = false;
  var _places = <Place>[];

  /// 지금 보고 있는 지도 한가운데.
  late LatLng _center = _region.at;

  MapLink? get _kakao => _kakaoFailed ? null : _link;

  @override
  void initState() {
    super.initState();
    _move(_region.at, _region.zoom);
    _askKakao();
  }

  void _askKakao() {
    if (_kakao == null) return;
    _searching = true;
    _sendSpots();
    _kakao!.send('search', _json(_from));
  }

  static Map<String, Object?> _json(LatLng p) => {
    'lat': p.latitude,
    'lng': p.longitude,
  };

  void _sendSpots() {
    final spots = _spots;
    _kakao?.send('spots', {
      'items': [
        for (final s in spots)
          {'id': s.id, 'name': s.name, 'shop': s.shop != null, ..._json(s.at)},
      ],
      'selected': spots.isEmpty ? null : spots[_index].id,
      if (_me case final me?) 'me': _json(me),
    });
  }

  void _onKakao(String type, Map<String, Object?> data) {
    if (!mounted) return;
    switch (type) {
      case 'error':
        setState(() {
          _kakaoFailed = true;
          _searching = false;
        });
      case 'idle':
        _center = LatLng(
          (data['lat']! as num).toDouble(),
          (data['lng']! as num).toDouble(),
        );
        if (data['hand'] == true && !_moved) setState(() => _moved = true);
      case 'tap':
        final spots = _spots;
        final i = spots.indexWhere((s) => s.id == data['id']);
        if (i < 0) return;
        i == _index ? _open(spots[i]) : _slideTo(i);
      case 'places':
        setState(() {
          _searching = false;
          _places = [
            for (final p in data['items']! as List)
              Place(p as Map<String, Object?>),
          ];
          _index = 0;
        });
        _toFirstCard();
        _sendSpots();
        if (data['failed'] == true) {
          showMessage(context, '실제 꽃집을 불러오지 못했어요. 잠시 뒤 다시 찾아 주세요');
        }
      case 'found':
        final found = data['place'];
        if (found == null) {
          showMessage(context, '‘${data['query']}’을(를) 찾지 못했어요. 다르게 적어 보세요');
          return;
        }
        final place = Place(found as Map<String, Object?>);
        _region = (name: place.name, at: place.at, zoom: 15);
        _search(place.at);
        _move(place.at, 15);
    }
  }

  /// 지도를 옮긴다. 카카오맵은 숫자가 작을수록 가깝게 보인다.
  void _move(LatLng at, double zoom) {
    _center = at;
    if (_kakao case final kakao?) {
      kakao.send('view', {
        ..._json(at),
        'level': (19.5 - zoom).round().clamp(1, 12),
      });
    } else if (_mapShown) {
      _map.move(at, zoom);
    }
  }

  bool _mapShown = false;

  /// 첫 카드로 돌아가되, 지도는 찾은 자리에 그대로 둔다.
  void _toFirstCard() {
    if (!_pages.hasClients) return;
    _keepMap = true;
    _pages.jumpToPage(0);
    _keepMap = false;
  }

  bool _keepMap = false;

  void _slideTo(int i) => _pages.animateToPage(
    i,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  /// 창이 떠 있는 동안에는 뒤의 지도가 손짓을 가져가지 않게 한다.
  Future<T?> _sheet<T>(WidgetBuilder builder) async {
    _kakao?.send('touch', {'on': false});
    final result = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: builder,
    );
    _kakao?.send('touch', {'on': true});
    return result;
  }

  @override
  void dispose() {
    _map.dispose();
    _pages.dispose();
    super.dispose();
  }

  List<Shop> get _shops =>
      [...widget.market.shops]
        ..sort((a, b) => _meters(_from, a).compareTo(_meters(_from, b)));

  /// 주문할 수 있는 가까운 꽃집을 앞에, 그다음 실제 꽃집을 놓는다.
  List<_Spot> get _spots {
    final shops = [for (final s in _shops) _Spot.shop(s)];
    if (_kakao == null) return shops;
    bool near(_Spot s) => _distance.as(LengthUnit.Meter, _from, s.at) < 10000;
    return [
      ...shops.where(near),
      for (final p in _places) _Spot.place(p),
      if (_places.isEmpty && !_searching) ...shops.where((s) => !near(s)),
    ];
  }

  void _open(_Spot spot) {
    if (spot.shop case final shop?) {
      _openShop(shop);
    } else {
      _openPlace(spot.place!);
    }
  }

  Future<void> _openPlace(Place place) => _sheet<void>(
    (context) => _PlaceSheet(
      place: place,
      distance: _me == null
          ? null
          : _distance.as(LengthUnit.Meter, _me!, place.at),
    ),
  );

  double _meters(LatLng from, Shop s) =>
      _distance.as(LengthUnit.Meter, from, LatLng(s.lat, s.lng));

  void _search(LatLng from) {
    setState(() {
      _from = from;
      _index = 0;
      _moved = false;
      _places = [];
    });
    _askKakao();
    _toFirstCard();
  }

  Future<void> _nearMe() async {
    setState(() => _locating = true);
    final me = await widget.locate();
    if (!mounted) return;
    setState(() => _locating = false);
    if (me == null) {
      showMessage(context, '위치를 알 수 없어요. 위치 사용을 허용하거나 지역을 골라 주세요');
      return;
    }
    _me = me;
    _search(me);
    final nearest = _meters(me, _shops.first);
    if (_kakao == null && nearest > 20000) {
      _move(LatLng(_shops.first.lat, _shops.first.lng), 13);
      showMessage(
        context,
        '가까운 예시 꽃집이 없어서 ${formatDistance(nearest)} 떨어진 곳을 보여 드려요',
      );
    } else {
      _move(me, 14);
    }
  }

  Future<void> _pickRegion() async {
    final picked = await _sheet<Object>(
      (_) => _RegionSheet(anywhere: _kakao != null),
    );
    if (picked == null || !mounted) return;
    if (picked is String) {
      _kakao?.send('find', {'query': picked});
      return;
    }
    final region = picked as Region;
    _region = region;
    _search(region.at);
    _move(region.at, region.zoom);
  }

  void _openShop(Shop shop) => openPage<void>(
    context,
    ShopScreen(store: widget.store, market: widget.market, shopId: shop.id),
  );

  Future<void> _showOrders() => _sheet<void>(
    (context) => SafeArea(
      child: ListenableBuilder(
        listenable: widget.market,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
              child: Text('내 주문', style: headingStyle),
            ),
            for (final o in widget.market.myOrders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OrderCard(
                  order: o,
                  title: widget.market.shop(o.shopId).name,
                  onTap: () => openPage<void>(
                    context,
                    OrderScreen(
                      store: widget.store,
                      market: widget.market,
                      orderId: o.id,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: widget.market,
      builder: (context, _) {
        final spots = _spots;
        final kakao = _kakao;
        final cards = 76 + MediaQuery.textScalerOf(context).scale(56);
        return Stack(
          children: [
            // 카카오 로고가 카드에 가려지지 않게 지도를 카드 위까지만 그린다.
            Positioned.fill(
              bottom: kakao == null ? 0 : cards + 20,
              child: kakao == null ? _buildMap(_shops) : widget.kakao!(kakao),
            ),
            SafeArea(
              child: Column(
                children: [
                  _top(),
                  const Spacer(),
                  if (_moved)
                    PointerInterceptor(
                      child: FilledButton.icon(
                        onPressed: () => _search(_center),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('이 지역에서 찾기'),
                      ),
                    ),
                  if (kakao != null) const SizedBox(height: 44),
                  if (kakao == null)
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(0, 6, 14, 6),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xCCFFFFFF),
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '© OpenStreetMap contributors',
                              style: TextStyle(fontSize: 10, color: ink),
                            ),
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    height: cards,
                    child: spots.isEmpty
                        ? Center(
                            child: Text(
                              _searching ? '꽃집을 찾고 있어요' : '이 근처에는 꽃집이 없어요',
                              style: noteStyle,
                            ),
                          )
                        : PageView.builder(
                            controller: _pages,
                            itemCount: spots.length,
                            onPageChanged: (i) {
                              setState(() => _index = i);
                              if (_keepMap) return;
                              if (kakao != null) {
                                kakao
                                  ..send('select', {'id': spots[i].id})
                                  ..send('pan', _json(spots[i].at));
                              } else {
                                final zoom = _map.camera.zoom;
                                _move(spots[i].at, zoom < 12 ? 12 : zoom);
                              }
                            },
                            itemBuilder: (_, i) => Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: _SpotCard(
                                spot: spots[i],
                                stars: spots[i].shop == null
                                    ? null
                                    : widget.market.starsOf(spots[i].shop!),
                                distance: _me == null
                                    ? null
                                    : _distance.as(
                                        LengthUnit.Meter,
                                        _me!,
                                        spots[i].at,
                                      ),
                                onTap: () => _open(spots[i]),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _buildMap(List<Shop> shops) => FlutterMap(
    mapController: _map,
    options: MapOptions(
      initialCenter: _center,
      initialZoom: _region.zoom,
      minZoom: 6,
      maxZoom: 18,
      backgroundColor: const Color(0xFFEDE8E8),
      interactionOptions: const InteractionOptions(
        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
      ),
      onMapReady: () {
        _mapShown = true;
        _center = _map.camera.center;
      },
      onPositionChanged: (camera, byHand) {
        _center = camera.center;
        if (byHand && !_moved) setState(() => _moved = true);
      },
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'dev.flowermarket.flower_market',
        tileProvider: widget.tiles,
        // 꽃과 어울리도록 지도 색을 옅고 따뜻하게 낮춘다.
        tileBuilder: (_, tile, _) =>
            ColorFiltered(colorFilter: _softMap, child: tile),
      ),
      MarkerLayer(
        markers: [
          if (_me case final me?)
            Marker(
              point: me,
              width: 22,
              height: 22,
              child: Semantics(
                label: '내 위치',
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF3F6FB5),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                ),
              ),
            ),
          // 고른 꽃집을 맨 위에 그린다.
          for (final (i, s) in shops.indexed)
            if (i != _index) _marker(s, i),
          _marker(shops[_index], _index),
        ],
      ),
    ],
  );

  static const _softMap = ColorFilter.matrix(<double>[
    .50, .32, .08, 0, 28, //
    .20, .60, .08, 0, 24,
    .20, .34, .34, 0, 28,
    0, 0, 0, 1, 0,
  ]);

  Marker _marker(Shop shop, int i) {
    final selected = i == _index;
    return Marker(
      point: LatLng(shop.lat, shop.lng),
      width: 132,
      height: 92,
      alignment: Alignment.topCenter,
      child: Semantics(
        label: '${shop.name} 지도 표시',
        button: true,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => selected ? _openShop(shop) : _slideTo(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: selected ? 58 : 44,
                height: selected ? 58 : 44,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: selected ? ink : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: softShadow,
                ),
                child: BouquetTile(bouquet: shop.signature, radius: 40),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: selected ? ink : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  shop.name,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _top() {
    final orders = widget.market.myOrders.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: PointerInterceptor(
        intercepting: _kakao != null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              color: Colors.white,
              elevation: 3,
              shadowColor: const Color(0x40000000),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickRegion,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 15, 8, 15),
                        child: Row(
                          children: [
                            const Icon(Icons.search, size: 21),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _from == _me ? '내 주변' : _region.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: strongStyle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '내 주변 꽃집 찾기',
                    onPressed: _locating ? null : _nearMe,
                    icon: _locating
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location, color: ink),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _Pill(
                  _kakao == null
                      ? '예시 꽃집이라 실제로 주문되지 않아요'
                      : '노란 표시는 예시, 점은 실제 꽃집이에요',
                  color: pop,
                ),
                if (orders > 0)
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      onTap: _showOrders,
                      child: _Pill('내 주문 $orders건 보기', color: Colors.white),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 지도에 놓을 한 곳. 주문할 수 있는 꽃집이거나 카카오맵의 실제 꽃집이다.
class _Spot {
  _Spot.shop(Shop this.shop)
    : place = null,
      id = shop.id,
      name = shop.name,
      at = LatLng(shop.lat, shop.lng);
  _Spot.place(Place this.place)
    : shop = null,
      id = place.id,
      name = place.name,
      at = place.at;

  final Shop? shop;
  final Place? place;
  final String id;
  final String name;
  final LatLng at;
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
  );
}

class _RegionSheet extends StatefulWidget {
  const _RegionSheet({required this.anywhere});

  /// 목록에 없는 동네나 역도 카카오맵에서 찾을 수 있는지.
  final bool anywhere;

  @override
  State<_RegionSheet> createState() => _RegionSheetState();
}

class _RegionSheetState extends State<_RegionSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final words = _query.split(' ').where((w) => w.isNotEmpty);
    final found = regions.where((r) => words.every(r.name.contains)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                textInputAction: TextInputAction.search,
                onSubmitted: (v) {
                  if (widget.anywhere && v.trim().isNotEmpty) {
                    Navigator.pop(context, v.trim());
                  }
                },
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.anywhere ? '동네, 역, 주소' : '지역 이름 (예: 성수, 부산)',
                ),
              ),
            ),
            if (widget.anywhere && _query.isNotEmpty)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                leading: const Icon(Icons.place_outlined),
                title: Text('‘$_query’ 지도에서 찾기', style: strongStyle),
                onTap: () => Navigator.pop(context, _query),
              ),
            Expanded(
              child: found.isEmpty && widget.anywhere
                  ? const SizedBox()
                  : found.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '찾는 지역이 없어요. 가까운 시나 구 이름으로 찾아보세요.',
                        style: noteStyle,
                      ),
                    )
                  : ListView(
                      children: [
                        for (final r in found)
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 26,
                            ),
                            title: Text(r.name, style: bodyStyle),
                            onTap: () => Navigator.pop(context, r),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotCard extends StatelessWidget {
  const _SpotCard({
    required this.spot,
    required this.stars,
    required this.distance,
    required this.onTap,
  });

  final _Spot spot;
  final double? stars;
  final double? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(6),
    clipBehavior: Clip.antiAlias,
    elevation: 4,
    shadowColor: const Color(0x40000000),
    child: InkWell(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (spot.shop case final shop?)
            SizedBox(
              width: 108,
              child: BouquetTile(bouquet: shop.signature, radius: 0),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spot.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: headingStyle,
                  ),
                  Text(
                    [
                      spot.shop?.area ?? spot.place!.address,
                      if (distance case final d?) formatDistance(d),
                      if (stars case final s?) '별점 ${s.toStringAsFixed(1)}',
                    ].join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: noteStyle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    switch (spot.shop) {
                      final shop? =>
                        '꽃 ${shop.stems.values.where((n) => n > 0).length}종이 있어요',
                      null => '실제 꽃집, 앱 주문은 아직 안 돼요',
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: noteStyle.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 실제 꽃집의 연락처. 앱에 가입한 곳이 아니라 전화와 카카오맵으로 이어 준다.
class _PlaceSheet extends StatelessWidget {
  const _PlaceSheet({required this.place, required this.distance});

  final Place place;
  final double? distance;

  Future<void> _go(BuildContext context, Uri uri) async {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    ).onError((_, _) => false);
    if (!opened && context.mounted) showMessage(context, '열지 못했어요');
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(place.name, style: headingStyle.copyWith(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            [
              place.address,
              if (distance case final d?) formatDistance(d),
            ].join(', '),
            style: noteStyle,
          ),
          const SizedBox(height: 14),
          Text(
            '아직 이 앱에 가입하지 않은 꽃집이라 재고를 알 수 없어요. '
            '${place.phone.isEmpty ? '카카오맵에서 정보를 확인해 주세요.' : '전화로 물어보세요.'}',
            style: bodyStyle,
          ),
          const SizedBox(height: 18),
          if (place.phone.isNotEmpty)
            FilledButton(
              onPressed: () => _go(
                context,
                Uri(
                  scheme: 'tel',
                  path: place.phone.replaceAll(RegExp('[^0-9+]'), ''),
                ),
              ),
              child: Text('전화하기 (${place.phone})'),
            ),
          if (place.url case final url?
              when url.host.endsWith('kakao.com')) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _go(context, url),
              child: const Text('카카오맵에서 보기'),
            ),
          ],
        ],
      ),
    ),
  );
}

/// 주문 한 건의 요약. 고객과 사장님 화면이 함께 쓴다.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.title,
    required this.onTap,
  });

  final Order order;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Row(
      children: [
        SizedBox(
          width: 60,
          height: 72,
          child: BouquetTile(bouquet: order.bouquet, radius: 6),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: strongStyle),
              Text(formatPickup(order.pickup), style: noteStyle),
              Text(
                order.status.label,
                style: noteStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
  );
}
