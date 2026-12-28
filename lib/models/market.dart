import 'package:flutter/foundation.dart';

import 'bouquet.dart';
import 'catalog.dart';
import 'flower_info.dart';
import 'recommend.dart';

/// 이 기기를 쓰는 사람이 쓴 글과 주문의 작성자 번호.
const myId = 'me';

typedef Json = Map<String, Object?>;

T _enum<T extends Enum>(List<T> values, Object? name) =>
    values.firstWhere((v) => v.name == name, orElse: () => values.first);

Bouquet bouquetOf(Json json) => Bouquet()..load(json);

@immutable
class Comment {
  const Comment({
    required this.id,
    required this.authorId,
    required this.author,
    required this.text,
    required this.at,
  });

  factory Comment.fromJson(Json j) => Comment(
    id: j['id']! as String,
    authorId: j['authorId']! as String,
    author: j['author']! as String,
    text: j['text']! as String,
    at: DateTime.fromMillisecondsSinceEpoch(j['at']! as int),
  );

  final String id;
  final String authorId;
  final String author;
  final String text;
  final DateTime at;

  Json toJson() => {
    'id': id,
    'authorId': authorId,
    'author': author,
    'text': text,
    'at': at.millisecondsSinceEpoch,
  };
}

@immutable
class Post {
  const Post({
    required this.id,
    required this.authorId,
    required this.author,
    required this.title,
    required this.text,
    required this.occasion,
    required this.bouquet,
    required this.at,
    this.likes = 0,
    this.liked = false,
    this.orders = 0,
    this.comments = const [],
  });

  factory Post.fromJson(Json j) => Post(
    id: j['id']! as String,
    authorId: j['authorId']! as String,
    author: j['author']! as String,
    title: j['title']! as String,
    text: j['text']! as String,
    occasion: _enum(Occasion.values, j['occasion']),
    bouquet: j['bouquet']! as Json,
    at: DateTime.fromMillisecondsSinceEpoch(j['at']! as int),
    likes: j['likes']! as int,
    liked: j['liked']! as bool,
    orders: j['orders']! as int,
    comments: [
      for (final c in j['comments']! as List) Comment.fromJson(c as Json),
    ],
  );

  final String id;
  final String authorId;
  final String author;
  final String title;
  final String text;
  final Occasion occasion;
  final Json bouquet;
  final DateTime at;

  /// 내 좋아요를 뺀 수.
  final int likes;
  final bool liked;

  /// 이 디자인으로 들어간 주문 수.
  final int orders;
  final List<Comment> comments;

  int get totalLikes => likes + (liked ? 1 : 0);
  bool get mine => authorId == myId;

  Post copyWith({
    String? author,
    bool? liked,
    int? orders,
    List<Comment>? comments,
  }) => Post(
    id: id,
    authorId: authorId,
    author: author ?? this.author,
    title: title,
    text: text,
    occasion: occasion,
    bouquet: bouquet,
    at: at,
    likes: likes,
    liked: liked ?? this.liked,
    orders: orders ?? this.orders,
    comments: comments ?? this.comments,
  );

  Json toJson() => {
    'id': id,
    'authorId': authorId,
    'author': author,
    'title': title,
    'text': text,
    'occasion': occasion.name,
    'bouquet': bouquet,
    'at': at.millisecondsSinceEpoch,
    'likes': likes,
    'liked': liked,
    'orders': orders,
    'comments': [for (final c in comments) c.toJson()],
  };
}

/// 꽃이 부족할 때 꽃집이 따를 규칙. 고객이 주문 전에 고른다.
enum Substitution {
  sameTone('같은 색의 다른 꽃', '색 느낌을 지켜요'),
  similar('비슷하게 생긴 꽃', '모양을 지켜요'),
  never('바꾸지 않기', '하나라도 없으면 받을 수 없어요');

  const Substitution(this.label, this.hint);
  final String label;
  final String hint;
}

/// 꽃집이 디자인을 만들 수 있는지 따져 본 결과.
typedef Fit = ({
  /// 모자란 꽃과 그 대신 쓸 꽃.
  Map<Flower, Flower> swaps,

  /// 대신할 것도 찾지 못한 재료의 이름.
  List<String> missing,
});

extension FitFacts on Fit {
  bool get exact => swaps.isEmpty && missing.isEmpty;
  bool get possible => missing.isEmpty;
}

/// 소재, 포장지, 리본을 꽃집 목록에서 가리키는 이름.
String foliageKey(Flower f) => 'f:${f.id}';
String wrapKey(WrapStyle w) => 'w:${w.id}';
String ribbonKey(RibbonStyle r) => 'r:${r.id}';

/// 가격표에서 꽃과 제작비를 가리키는 이름. 나머지는 위의 이름을 그대로 쓴다.
String flowerKey(Flower f) => 'f:${f.id}';
String laborKey(BouquetSize s) => 's:${s.name}';

@immutable
class Shop {
  const Shop({
    required this.id,
    required this.name,
    required this.area,
    required this.intro,
    required this.signature,
    required this.lat,
    required this.lng,
    required this.stems,
    required this.materials,
    this.rate = 100,
    this.prices = const {},
    this.deals = const {},
    required this.stockAt,
    this.dailyLimit = 5,
    this.closedWeekdays = const {},
  });

  factory Shop.fromJson(Json j) => Shop(
    id: j['id']! as String,
    name: j['name']! as String,
    area: j['area']! as String,
    intro: j['intro']! as String,
    signature: j['signature']! as Json,
    lat: (j['lat']! as num).toDouble(),
    lng: (j['lng']! as num).toDouble(),
    stems: (j['stems']! as Json).cast<String, int>(),
    materials: (j['materials']! as Json).cast<String, bool>(),
    rate: j['rate']! as int,
    // 가격을 적기 전에 저장한 데이터에는 없다.
    prices: (j['prices'] as Json? ?? const {}).cast<String, int>(),
    deals: {...(j['deals']! as List).cast<String>()},
    stockAt: DateTime.fromMillisecondsSinceEpoch(j['stockAt']! as int),
    dailyLimit: j['dailyLimit']! as int,
    closedWeekdays: {...(j['closedWeekdays']! as List).cast<int>()},
  );

  final String id;
  final String name;
  final String area;
  final String intro;

  /// 대표로 보여 줄 꽃다발.
  final Json signature;
  final double lat;
  final double lng;

  /// 파는 꽃과 남은 송이 수. 여기에 없는 꽃은 팔지 않는다.
  final Map<String, int> stems;

  /// 파는 소재, 포장지, 리본. 다 떨어졌으면 false이고, 팔지 않으면 없다.
  final Map<String, bool> materials;

  /// 가격을 정하지 않은 것에 쓰는, 앱의 예시 가격에 대한 비율(%).
  final int rate;

  /// 꽃집이 직접 정한 가격(원).
  final Map<String, int> prices;

  /// 오늘 20% 싸게 파는 꽃.
  final Set<String> deals;
  final DateTime stockAt;
  final int dailyLimit;

  /// 쉬는 요일. 월요일이 1이다.
  final Set<int> closedWeekdays;

  static const dealPercent = 20;

  bool carries(Flower f) => f.kind == FlowerKind.flower
      ? stems.containsKey(f.id)
      : materials.containsKey(foliageKey(f));

  /// 남은 송이 수. 소재는 세지 않으므로 있으면 넉넉한 것으로 본다.
  int leftOf(Flower f) => f.kind == FlowerKind.flower
      ? stems[f.id] ?? 0
      : materials[foliageKey(f)] ?? false
      ? 1000
      : 0;

  bool has(String materialKey) => materials[materialKey] ?? false;

  /// 하루 넘게 갱신하지 않은 재고는 믿기 어렵다.
  bool stockIsOld(DateTime now) => now.difference(stockAt).inHours >= 24;

  /// 꽃집이 정한 값. 정하지 않았으면 예시 가격이다.
  int _set(String key, int sample) =>
      prices[key] ?? (sample * rate / 10000).round() * 100;

  /// 할인하기 전 한 송이 값.
  int listPriceOf(Flower f) => _set(flowerKey(f), f.price);

  int priceOf(Flower f) => deals.contains(f.id)
      ? (listPriceOf(f) * (100 - dealPercent) / 10000).round() * 100
      : listPriceOf(f);
  int wrapPrice(WrapStyle w) => _set(wrapKey(w), w.price);
  int ribbonPrice(RibbonStyle r) => _set(ribbonKey(r), r.price);
  int laborPrice(BouquetSize s) => _set(laborKey(s), s.laborPrice);

  /// 이 꽃다발에 드는 것을 모두 꽃집이 정한 가격으로 계산할 수 있는지.
  bool hasOwnPrices(Bouquet b) => [
    wrapKey(b.wrap),
    ribbonKey(b.ribbon),
    laborKey(b.size),
    for (final s in b.stems) flowerKey(s.flower),
  ].every(prices.containsKey);

  /// 대체된 꽃은 원래 꽃과 대신 쓸 꽃 중 싼 값으로 계산한다.
  int quote(Bouquet b, {Fit? fit}) {
    if (b.stems.isEmpty) return 0;
    return b.stems.fold(0, (sum, s) {
          final own = priceOf(s.flower);
          final swap = fit?.swaps[s.flower];
          if (swap == null) return sum + own;
          final other = priceOf(swap);
          return sum + (own < other ? own : other);
        }) +
        wrapPrice(b.wrap) +
        ribbonPrice(b.ribbon) +
        laborPrice(b.size);
  }

  Fit fit(Bouquet b, Substitution rule) {
    final swaps = <Flower, Flower>{};
    final missing = <String>[
      if (!has(wrapKey(b.wrap))) '${b.wrap.name} 포장지',
      if (!has(ribbonKey(b.ribbon))) '${b.ribbon.name} 리본',
    ];
    // 이 꽃다발에 쓸 몫을 먼저 떼어 두고, 남는 꽃에서만 대신할 것을 찾는다.
    final left = {for (final f in flowers) f.id: leftOf(f) - b.countOf(f)};
    for (final f in flowers) {
      final needed = b.countOf(f);
      if (needed == 0 || left[f.id]! >= 0) continue;
      final other = rule == Substitution.never
          ? null
          : flowers
                .where(
                  (o) =>
                      o.id != f.id &&
                      o.kind == f.kind &&
                      left[o.id]! >= needed &&
                      (rule == Substitution.sameTone
                          ? o.info.tone == f.info.tone
                          : o.info.form == f.info.form),
                )
                .firstOrNull;
      if (other == null) {
        missing.add(f.name);
      } else {
        swaps[f] = other;
        left[other.id] = left[other.id]! - needed;
      }
    }
    return (swaps: swaps, missing: missing);
  }

  Shop copyWith({
    Map<String, int>? stems,
    Map<String, bool>? materials,
    Map<String, int>? prices,
    Set<String>? deals,
    DateTime? stockAt,
    int? dailyLimit,
    Set<int>? closedWeekdays,
  }) => Shop(
    id: id,
    name: name,
    area: area,
    intro: intro,
    signature: signature,
    lat: lat,
    lng: lng,
    stems: stems ?? this.stems,
    materials: materials ?? this.materials,
    rate: rate,
    prices: prices ?? this.prices,
    deals: deals ?? this.deals,
    stockAt: stockAt ?? this.stockAt,
    dailyLimit: dailyLimit ?? this.dailyLimit,
    closedWeekdays: closedWeekdays ?? this.closedWeekdays,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'area': area,
    'intro': intro,
    'signature': signature,
    'lat': lat,
    'lng': lng,
    'stems': stems,
    'materials': materials,
    'rate': rate,
    'prices': prices,
    'deals': [...deals],
    'stockAt': stockAt.millisecondsSinceEpoch,
    'dailyLimit': dailyLimit,
    'closedWeekdays': [...closedWeekdays],
  };
}

enum OrderStatus {
  received('접수 대기'),
  making('제작 중'),
  ready('완성, 수령 대기'),
  done('수령 완료'),
  rejected('꽃집이 받지 못함'),
  cancelled('취소함');

  const OrderStatus(this.label);
  final String label;

  /// 꽃집의 하루 한도를 차지하는 주문인지.
  bool get active => index <= done.index;
}

typedef Review = ({int stars, String text});

@immutable
class Order {
  const Order({
    required this.id,
    required this.shopId,
    required this.customerId,
    required this.customer,
    required this.bouquet,
    required this.pickup,
    required this.substitution,
    required this.price,
    required this.at,
    this.swaps = const {},
    this.card = '',
    this.request = '',
    this.status = OrderStatus.received,
    this.reason = '',
    this.photo,
    this.review,
  });

  factory Order.fromJson(Json j) {
    final review = j['review'] as Json?;
    return Order(
      id: j['id']! as String,
      shopId: j['shopId']! as String,
      customerId: j['customerId']! as String,
      customer: j['customer']! as String,
      bouquet: j['bouquet']! as Json,
      pickup: DateTime.fromMillisecondsSinceEpoch(j['pickup']! as int),
      substitution: _enum(Substitution.values, j['substitution']),
      price: j['price']! as int,
      at: DateTime.fromMillisecondsSinceEpoch(j['at']! as int),
      swaps: (j['swaps']! as Json).cast<String, String>(),
      card: j['card']! as String,
      request: j['request']! as String,
      status: _enum(OrderStatus.values, j['status']),
      reason: j['reason']! as String,
      photo: j['photo'] as String?,
      review: review == null
          ? null
          : (stars: review['stars']! as int, text: review['text']! as String),
    );
  }

  final String id;
  final String shopId;
  final String customerId;
  final String customer;
  final Json bouquet;
  final DateTime pickup;
  final Substitution substitution;

  /// 주문할 때 정해진 가격. 나중에 꽃값이 바뀌어도 그대로다.
  final int price;
  final DateTime at;

  /// 주문할 때 정해진 대체. 원래 꽃 번호 → 대신 쓸 꽃 번호.
  final Map<String, String> swaps;

  /// 꽃다발에 꽂을 카드 문구.
  final String card;
  final String request;
  final OrderStatus status;

  /// 꽃집이 받지 못한 까닭.
  final String reason;

  /// 완성 사진(base64 JPEG).
  final String? photo;
  final Review? review;

  bool get mine => customerId == myId;

  Order copyWith({
    OrderStatus? status,
    String? reason,
    String? photo,
    Review? review,
  }) => Order(
    id: id,
    shopId: shopId,
    customerId: customerId,
    customer: customer,
    bouquet: bouquet,
    pickup: pickup,
    substitution: substitution,
    price: price,
    at: at,
    swaps: swaps,
    card: card,
    request: request,
    status: status ?? this.status,
    reason: reason ?? this.reason,
    photo: photo ?? this.photo,
    review: review ?? this.review,
  );

  Json toJson() => {
    'id': id,
    'shopId': shopId,
    'customerId': customerId,
    'customer': customer,
    'bouquet': bouquet,
    'pickup': pickup.millisecondsSinceEpoch,
    'substitution': substitution.name,
    'price': price,
    'at': at.millisecondsSinceEpoch,
    'swaps': swaps,
    'card': card,
    'request': request,
    'status': status.name,
    'reason': reason,
    'photo': ?photo,
    if (review case final r?) 'review': {'stars': r.stars, 'text': r.text},
  };
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String weekdayName(int weekday) => _weekdays[weekday - 1];

/// 12월 24일 (목)
String formatDay(DateTime d) =>
    '${d.month}월 ${d.day}일 (${weekdayName(d.weekday)})';

/// 12월 24일 (목) 오후 3시
String formatPickup(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${formatDay(d)} ${d.hour < 12 ? '오전' : '오후'} $hour시';
}

String formatAgo(DateTime at, DateTime now) {
  final gap = now.difference(at);
  if (gap.inMinutes < 1) return '방금';
  if (gap.inHours < 1) return '${gap.inMinutes}분 전';
  if (gap.inDays < 1) return '${gap.inHours}시간 전';
  if (gap.inDays < 30) return '${gap.inDays}일 전';
  return '${at.month}월 ${at.day}일';
}
