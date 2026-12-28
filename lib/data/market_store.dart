import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../models/recommend.dart';
import 'market_samples.dart';

/// 커뮤니티, 꽃집, 주문을 다룬다.
///
/// 지금은 예시 데이터와 함께 이 기기에만 저장한다. 서버를 연결할 때는
/// 화면은 그대로 두고 이 클래스의 안쪽만 바꾼다.
class MarketStore extends ChangeNotifier {
  MarketStore._(this._prefs, this.clock);

  static const _key = 'market.v2';

  final SharedPreferences _prefs;
  final DateTime Function() clock;

  String _nickname = '';
  bool _agreed = false;
  var _posts = <Post>[];
  var _shops = <Shop>[];
  var _orders = <Order>[];
  final _hidden = <String>{};
  final _blocked = <String, String>{};
  final _reports = <Json>[];

  static Future<MarketStore> open({
    DateTime Function() clock = DateTime.now,
  }) async {
    final store = MarketStore._(await SharedPreferences.getInstance(), clock);
    if (!store._read()) store._seed();
    return store;
  }

  void _seed() {
    final now = clock();
    _nickname = '';
    _agreed = false;
    _posts = samplePosts(now);
    _shops = sampleShops(now);
    _orders = sampleOrders(now);
    _hidden.clear();
    _blocked.clear();
    _reports.clear();
  }

  bool _read() {
    try {
      final text = _prefs.getString(_key);
      if (text == null) return false;
      final j = jsonDecode(text) as Json;
      List<T> list<T>(String key, T Function(Json) parse) => [
        for (final e in j[key]! as List) parse(e as Json),
      ];
      _posts = list('posts', Post.fromJson);
      _shops = list('shops', Shop.fromJson);
      _orders = list('orders', Order.fromJson);
      _reports.addAll(list('reports', (e) => e));
      _nickname = j['nickname']! as String;
      _agreed = j['agreed']! as bool;
      _hidden.addAll((j['hidden']! as List).cast<String>());
      _blocked.addAll((j['blocked']! as Json).cast<String, String>());
      return true;
    } on Object catch (e) {
      debugPrint('커뮤니티 데이터를 읽지 못함: $e');
      return false;
    }
  }

  /// 바꾼 내용을 저장한다. 저장하지 못하면 화면도 되돌린다.
  Future<bool> _change(VoidCallback change) async {
    final before = (
      _nickname,
      _agreed,
      _posts,
      _shops,
      _orders,
      {..._hidden},
      {..._blocked},
      [..._reports],
    );
    change();
    notifyListeners();
    var saved = false;
    try {
      saved = await _prefs.setString(
        _key,
        jsonEncode({
          'nickname': _nickname,
          'agreed': _agreed,
          'posts': [for (final p in _posts) p.toJson()],
          'shops': [for (final s in _shops) s.toJson()],
          'orders': [for (final o in _orders) o.toJson()],
          'hidden': [..._hidden],
          'blocked': _blocked,
          'reports': _reports,
        }),
      );
    } on Object catch (e) {
      // 브라우저 저장 공간이 가득 차면 Exception이 아닌 오류가 난다.
      debugPrint('커뮤니티 데이터 저장 실패: $e');
    }
    if (saved) return true;
    final (nickname, agreed, posts, shops, orders, hidden, blocked, reports) =
        before;
    _nickname = nickname;
    _agreed = agreed;
    _posts = posts;
    _shops = shops;
    _orders = orders;
    _hidden
      ..clear()
      ..addAll(hidden);
    _blocked
      ..clear()
      ..addAll(blocked);
    _reports
      ..clear()
      ..addAll(reports);
    notifyListeners();
    return false;
  }

  int _serial = 0;
  String _newId() => '${clock().microsecondsSinceEpoch}-${_serial++}';

  // 내 정보

  String get nickname => _nickname;
  bool get agreed => _agreed;

  Future<bool> setNickname(String name) => _change(() {
    _nickname = name;
    _posts = [for (final p in _posts) p.mine ? p.copyWith(author: name) : p];
  });

  Future<bool> agree() => _change(() => _agreed = true);

  /// 내가 남긴 것을 모두 지우고 처음 상태로 돌린다.
  Future<bool> reset() => _change(_seed);

  // 커뮤니티

  /// 숨기거나 차단한 것을 뺀 게시물. 최신순이다.
  List<Post> get posts =>
      _posts
          .where(
            (p) => !_hidden.contains(p.id) && !_blocked.containsKey(p.authorId),
          )
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  Post? post(String id) => _posts.where((p) => p.id == id).firstOrNull;

  List<Comment> commentsOf(Post post) => [
    for (final c in post.comments)
      if (!_hidden.contains(c.id) && !_blocked.containsKey(c.authorId)) c,
  ];

  Map<String, String> get blocked => Map.unmodifiable(_blocked);

  Future<bool> publish({
    required String title,
    required String text,
    required Occasion occasion,
    required Bouquet bouquet,
  }) => _change(() {
    // 예산은 만든 사람만 알면 된다.
    final design = bouquet.toJson()..remove('budget');
    _posts = [
      Post(
        id: _newId(),
        authorId: myId,
        author: _nickname,
        title: title,
        text: text,
        occasion: occasion,
        bouquet: design,
        at: clock(),
      ),
      ..._posts,
    ];
  });

  void _replace(String id, Post Function(Post) change) {
    _posts = [for (final p in _posts) p.id == id ? change(p) : p];
  }

  Future<bool> toggleLike(String id) =>
      _change(() => _replace(id, (p) => p.copyWith(liked: !p.liked)));

  Future<bool> comment(String id, String text) => _change(
    () => _replace(
      id,
      (p) => p.copyWith(
        comments: [
          ...p.comments,
          Comment(
            id: _newId(),
            authorId: myId,
            author: _nickname,
            text: text,
            at: clock(),
          ),
        ],
      ),
    ),
  );

  Future<bool> deleteComment(String postId, String commentId) => _change(
    () => _replace(
      postId,
      (p) => p.copyWith(
        comments: p.comments.where((c) => c.id != commentId).toList(),
      ),
    ),
  );

  Future<bool> deletePost(String id) =>
      _change(() => _posts = _posts.where((p) => p.id != id).toList());

  /// 신고한 글과 댓글은 나에게 바로 보이지 않는다.
  Future<bool> report(String targetId, String reason) => _change(() {
    _reports.add({
      'target': targetId,
      'reason': reason,
      'at': clock().millisecondsSinceEpoch,
    });
    _hidden.add(targetId);
  });

  Future<bool> hide(String targetId) => _change(() => _hidden.add(targetId));

  Future<bool> block(String authorId, String name) =>
      _change(() => _blocked[authorId] = name);

  Future<bool> unblock(String authorId) =>
      _change(() => _blocked.remove(authorId));

  // 꽃집

  List<Shop> get shops => List.unmodifiable(_shops);
  Shop shop(String id) => _shops.firstWhere((s) => s.id == id);

  Future<bool> updateShop(Shop shop) => _change(
    () => _shops = [for (final s in _shops) s.id == shop.id ? shop : s],
  );

  /// 남은 송이 수를 적는다. null이면 파는 꽃에서 내린다.
  Future<bool> setStems(Shop shop, Flower flower, int? count) {
    final stems = {...shop.stems};
    count == null
        ? stems.remove(flower.id)
        : stems[flower.id] = count.clamp(0, 999);
    return updateShop(
      shop.copyWith(
        stems: stems,
        stockAt: clock(),
        // 없는 꽃을 할인할 수는 없다.
        deals: (count ?? 0) == 0
            ? ({...shop.deals}..remove(flower.id))
            : shop.deals,
      ),
    );
  }

  /// 가격을 정한다. 이미 받은 주문의 가격은 바뀌지 않는다.
  Future<bool> setPrice(Shop shop, String key, int won) => updateShop(
    shop.copyWith(prices: {...shop.prices, key: won.clamp(0, 999999)}),
  );

  /// 소재, 포장지, 리본이 있는지 적는다. null이면 목록에서 내린다.
  Future<bool> setMaterial(Shop shop, String key, bool? available) {
    final materials = {...shop.materials};
    available == null ? materials.remove(key) : materials[key] = available;
    return updateShop(shop.copyWith(materials: materials, stockAt: clock()));
  }

  /// 주문에 든 꽃을 재고에서 빼거나(-1) 돌려놓는다(+1).
  void _moveStems(Order order, int sign) {
    _shops = [
      for (final shop in _shops)
        if (shop.id != order.shopId) shop else _withStems(shop, order, sign),
    ];
  }

  static Shop _withStems(Shop shop, Order order, int sign) {
    final stems = {...shop.stems};
    for (final s in bouquetOf(order.bouquet).stems) {
      final id = order.swaps[s.flower.id] ?? s.flower.id;
      // 그사이 목록에서 내린 꽃은 다시 올리지 않는다.
      if (stems[id] case final n?) stems[id] = (n + sign).clamp(0, 999);
    }
    return shop.copyWith(stems: stems);
  }

  List<Order> reviewsOf(Shop shop) =>
      _orders.where((o) => o.shopId == shop.id && o.review != null).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  double? starsOf(Shop shop) {
    final reviews = reviewsOf(shop);
    if (reviews.isEmpty) return null;
    return reviews.fold(0, (sum, o) => sum + o.review!.stars) / reviews.length;
  }

  // 주문

  List<Order> get myOrders =>
      _orders.where((o) => o.mine).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  /// 받을 날이 가까운 순서.
  List<Order> ordersFor(Shop shop) =>
      _orders.where((o) => o.shopId == shop.id).toList()
        ..sort((a, b) => a.pickup.compareTo(b.pickup));

  Order? order(String id) => _orders.where((o) => o.id == id).firstOrNull;

  /// 받을 수 없는 날이면 까닭을, 받을 수 있으면 null을 돌려준다.
  String? closedReason(Shop shop, DateTime day) {
    if (shop.closedWeekdays.contains(day.weekday)) return '휴무';
    final count = _orders.where(
      (o) =>
          o.shopId == shop.id &&
          o.status.active &&
          o.pickup.year == day.year &&
          o.pickup.month == day.month &&
          o.pickup.day == day.day,
    );
    return count.length >= shop.dailyLimit ? '마감' : null;
  }

  /// 주문 번호를 돌려준다. 그사이 재고나 일정이 바뀌어 받을 수 없으면 null이다.
  Future<String?> placeOrder({
    required Shop shop,
    required Bouquet bouquet,
    required DateTime pickup,
    required Substitution substitution,
    required String customer,
    String card = '',
    String request = '',
    String? postId,
  }) async {
    final fit = shop.fit(bouquet, substitution);
    if (!fit.possible || closedReason(shop, pickup) != null) return null;
    final design = bouquet.toJson()..remove('budget');
    final id = _newId();
    final saved = await _change(() {
      final order = Order(
        id: id,
        shopId: shop.id,
        customerId: myId,
        customer: customer,
        bouquet: design,
        pickup: pickup,
        substitution: substitution,
        price: shop.quote(bouquet, fit: fit),
        at: clock(),
        swaps: {for (final e in fit.swaps.entries) e.key.id: e.value.id},
        card: card,
        request: request,
      );
      _orders = [..._orders, order];
      _moveStems(order, -1);
      if (postId != null) {
        _replace(postId, (p) => p.copyWith(orders: p.orders + 1));
      }
    });
    return saved ? id : null;
  }

  Future<bool> _setOrder(String id, Order Function(Order) change) => _change(
    () => _orders = [for (final o in _orders) o.id == id ? change(o) : o],
  );

  Future<bool> accept(String id) =>
      _setOrder(id, (o) => o.copyWith(status: OrderStatus.making));

  Future<bool> reject(String id, String reason) async {
    if (order(id)?.status != OrderStatus.received) return false;
    return _setOrder(id, (o) {
      _moveStems(o, 1);
      return o.copyWith(status: OrderStatus.rejected, reason: reason);
    });
  }

  Future<bool> finish(String id, String? photo) =>
      _setOrder(id, (o) => o.copyWith(status: OrderStatus.ready, photo: photo));

  Future<bool> handOver(String id) =>
      _setOrder(id, (o) => o.copyWith(status: OrderStatus.done));

  /// 꽃집이 만들기 시작한 뒤에는 취소할 수 없다.
  Future<bool> cancel(String id) async {
    if (order(id)?.status != OrderStatus.received) return false;
    return _setOrder(id, (o) {
      _moveStems(o, 1);
      return o.copyWith(status: OrderStatus.cancelled);
    });
  }

  Future<bool> review(String id, Review review) =>
      _setOrder(id, (o) => o.copyWith(review: review));

  // 사장님을 위한 분석

  /// 커뮤니티 반응과 주문에서 많이 쓰인 꽃. (꽃, 점수) 내림차순.
  List<(Flower, int)> get trendingFlowers {
    final score = <String, int>{};
    void count(Json bouquet, int weight) {
      final b = bouquetOf(bouquet);
      for (final f in flowers.where((f) => b.countOf(f) > 0)) {
        score[f.id] = (score[f.id] ?? 0) + weight;
      }
    }

    for (final p in _posts) {
      count(p.bouquet, 1 + p.totalLikes ~/ 10 + p.orders * 2);
    }
    for (final o in _orders.where((o) => o.status.active)) {
      count(o.bouquet, 3);
    }
    return [
      for (final f in flowers)
        if (score[f.id] case final s?) (f, s),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// 앞으로 만들 주문에 쓸 꽃과, 비슷한 주문이 한 번 더 들어올 때 모자랄 양.
  ///
  /// 남은 수에서는 받은 주문의 몫이 이미 빠져 있다.
  List<({Flower flower, int needed, int buy})> supplyPlan(Shop shop) {
    final needed = <String, int>{};
    for (final o in ordersFor(shop)) {
      if (o.status != OrderStatus.received && o.status != OrderStatus.making) {
        continue;
      }
      for (final s in bouquetOf(o.bouquet).stems) {
        final id = o.swaps[s.flower.id] ?? s.flower.id;
        needed[id] = (needed[id] ?? 0) + 1;
      }
    }
    return [
      for (final f in flowers)
        if (needed[f.id] case final n?)
          (
            flower: f,
            needed: n,
            // 상하거나 꺾이는 줄기를 생각해 20% 넉넉히 잡는다.
            buy: math.max(0, (n * 1.2).ceil() - shop.leftOf(f)),
          ),
    ]..sort((a, b) => b.buy != a.buy ? b.buy - a.buy : b.needed - a.needed);
  }
}
