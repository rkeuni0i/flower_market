import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../models/recommend.dart';

/// 서버를 연결하기 전까지 커뮤니티와 꽃집을 채우는 예시.
/// 실제 사람이나 가게가 아니다.

Json _bouquet(
  String wrap,
  List<String> ids, {
  BouquetSize size = BouquetSize.medium,
  String? ribbon,
}) {
  final b = Bouquet()
    ..setSize(size)
    ..setWrap(byId(wrapStyles, (w) => w.id, wrap));
  if (ribbon != null) b.setRibbon(byId(ribbonStyles, (r) => r.id, ribbon));
  for (final id in ids) {
    b.add(flowers.firstWhere((f) => f.id == id));
  }
  return b.toJson();
}

final _white = _bouquet('frost', [
  'lily', 'anemone', 'delphinium', 'anemone', 'scabiosa', //
  'delphinium', 'lily', 'eucalyptus', 'eucalyptus', 'fern',
]);
final _toffee = _bouquet('butter', [
  'dahlia', 'rose', 'marigold', 'rose', 'tulip', //
  'ranunculus', 'marigold', 'eucalyptus', 'fern',
]);
final _night = _bouquet('noir', [
  'anthurium', 'sunflower_noir', 'rose', 'calla', 'sunflower_noir', //
  'calla', 'cordyline', 'sanguisorba', 'foxtail',
], ribbon: 'burgundy');
final _sherbet = _bouquet('organza', [
  'ranunculus', 'gerbera', 'tulip', 'gerbera', 'ranunculus', //
  'calla', 'curcuma', 'fern', 'fern',
], ribbon: 'cobalt');
final _field = _bouquet('plum', [
  'scabiosa', 'allium', 'anemone', 'delphinium', 'scabiosa', //
  'curcuma', 'allium', 'fern', 'sanguisorba', 'foxtail',
], ribbon: 'ivory');
final _single = _bouquet(
  'stripe',
  [
    'gerbera', 'gerbera', 'gerbera', 'fern', //
  ],
  size: BouquetSize.small,
  ribbon: 'gingham',
);
final _party = _bouquet('stripe', [
  'gerbera', 'marigold', 'dahlia', 'anthurium', 'lily', 'marigold', //
  'allium', 'tulip', 'calla', 'gerbera', 'delphinium', 'rose',
  'cordyline', 'fern', 'eucalyptus', 'foxtail',
], size: BouquetSize.large);

List<Post> samplePosts(DateTime now) {
  Comment comment(String id, String who, String text, int hours) => Comment(
    id: id,
    authorId: 'sample-$who',
    author: who,
    text: text,
    at: now.subtract(Duration(hours: hours)),
  );
  Post post(
    int n,
    String who,
    String title,
    String text,
    Occasion occasion,
    Json bouquet, {
    required int hours,
    required int likes,
    int orders = 0,
    List<Comment> comments = const [],
  }) => Post(
    id: 'sample-$n',
    authorId: 'sample-$who',
    author: who,
    title: title,
    text: text,
    occasion: occasion,
    bouquet: bouquet,
    at: now.subtract(Duration(hours: hours)),
    likes: likes,
    orders: orders,
    comments: comments,
  );
  return [
    post(
      1,
      '늦은오후',
      '셔벗 같은 분홍',
      '친구 생일에 주려고 만들었어요. 코발트 리본이 생각보다 잘 어울려요.',
      Occasion.birthday,
      _sherbet,
      hours: 3,
      likes: 24,
      orders: 3,
      comments: [
        comment('c1', '두부', '리본 색 조합 배워 가요', 2),
        comment('c2', '초여름', '저도 이걸로 바꿔서 만들어 봤어요!', 1),
      ],
    ),
    post(
      2,
      '두부',
      '새벽 두 시',
      '흑해바라기를 가운데에 두고 안스리움으로 무게를 줬어요.',
      Occasion.proposal,
      _night,
      hours: 20,
      likes: 41,
      orders: 6,
      comments: [comment('c3', '늦은오후', '포장지랑 벨벳 리본 최고예요', 9)],
    ),
    post(
      3,
      '초여름',
      '할머니 정원',
      '금잔화와 달리아로 따뜻한 색만 모았어요.',
      Occasion.thanks,
      _toffee,
      hours: 31,
      likes: 18,
      orders: 2,
    ),
    post(
      4,
      '모란역',
      '괜찮아, 천천히',
      '쉬고 있는 동생에게 보낸 꽃이에요. 향이 세지 않게 골랐어요.',
      Occasion.comfort,
      _white,
      hours: 54,
      likes: 33,
      orders: 4,
    ),
    post(
      5,
      '종이배',
      '딱 세 송이',
      '큰 꽃다발이 부담스러울 때 추천해요.',
      Occasion.daily,
      _single,
      hours: 76,
      likes: 52,
      orders: 9,
      comments: [comment('c4', '모란역', '가격도 부담 없고 귀여워요', 60)],
    ),
    post(
      6,
      '두부',
      '들판에서 온 편지',
      '스카비오사와 알리움으로 바람 부는 느낌을 내 봤어요.',
      Occasion.anniversary,
      _field,
      hours: 98,
      likes: 27,
      orders: 1,
    ),
    post(
      7,
      '늦은오후',
      '문 여는 날',
      '작업실 개업 축하로 크게 만들었어요.',
      Occasion.opening,
      _party,
      hours: 150,
      likes: 15,
      orders: 2,
    ),
  ];
}

/// 꽃 수는 꽃집마다 다르되 늘 같은 값이 나오게 만든다.
///
/// [without]은 팔지 않는 재료, [soldOut]은 다 떨어진 재료다.
Shop _shop(
  int n,
  DateTime now, {
  required String name,
  required String area,
  required double lat,
  required double lng,
  required String intro,
  required Json signature,
  Set<String> without = const {},
  Set<String> soldOut = const {},
  Set<String> deals = const {},
  int rate = 100,
  int hours = 2,
  int limit = 5,
  Set<int> closed = const {},
}) => Shop(
  id: 'shop-$n',
  name: name,
  area: area,
  lat: lat,
  lng: lng,
  intro: intro,
  signature: signature,
  rate: rate,
  deals: deals,
  stems: {
    for (final (i, f) in flowers.indexed)
      if (f.kind == FlowerKind.flower && !without.contains(f.id))
        f.id: soldOut.contains(f.id) ? 0 : 5 + (i * 7 + n * 5) % 23,
  },
  materials: {
    for (final key in [
      for (final f in flowers)
        if (f.kind == FlowerKind.foliage) foliageKey(f),
      ...wrapStyles.map(wrapKey),
      ...ribbonStyles.map(ribbonKey),
    ])
      if (!without.contains(key)) key: !soldOut.contains(key),
  },
  stockAt: now.subtract(Duration(hours: hours)),
  dailyLimit: limit,
  closedWeekdays: closed,
);

List<Shop> sampleShops(DateTime now) => [
  _shop(
    1,
    now,
    name: '온실 뒤편',
    area: '서울 연남동',
    lat: 37.5627,
    lng: 126.9254,
    intro: '계절 소재를 넉넉히 쓰는 작은 작업실이에요. 비대칭으로 풀어 묶는 꽃다발을 좋아합니다.',
    signature: _night,
    rate: 105,
    without: const {'marigold', 'allium', 'w:butter'},
    soldOut: const {'dahlia', 'w:plum', 'r:gingham'},
    deals: const {'gerbera'},
    limit: 4,
    closed: const {1},
  ),
  _shop(
    2,
    now,
    name: '버터플라워',
    area: '서울 망원동',
    lat: 37.5556,
    lng: 126.9019,
    intro: '부드러운 색과 한지 포장이 특기예요. 카드 문구는 손글씨로 적어 드려요.',
    signature: _toffee,
    rate: 95,
    without: const {'anthurium', 'curcuma', 'w:noir'},
    soldOut: const {'sunflower_noir', 'f:cordyline', 'r:silver'},
    deals: const {'rose', 'ranunculus'},
    hours: 5,
    limit: 6,
    closed: const {7},
  ),
  _shop(
    3,
    now,
    name: '스튜디오 여백',
    area: '서울 성수동',
    lat: 37.5446,
    lng: 127.0559,
    intro: '흰 꽃과 투명한 포장으로 덜어 내는 디자인을 해요.',
    signature: _white,
    rate: 115,
    without: const {'marigold', 'w:stripe', 'r:gingham', 'f:foxtail'},
    soldOut: const {'gerbera', 'f:cordyline'},
    hours: 40,
    limit: 3,
    closed: const {2, 3},
  ),
  _shop(
    4,
    now,
    name: '밤의 화병',
    area: '서울 신사동',
    lat: 37.5232,
    lng: 127.0228,
    intro: '저녁 아홉 시까지 열어요. 짙은 색 꽃을 늘 준비해 둡니다.',
    signature: _night,
    rate: 120,
    without: const {'marigold', 'scabiosa', 'w:butter', 'r:gingham'},
    soldOut: const {'w:frost'},
    hours: 1,
    limit: 8,
  ),
  _shop(
    5,
    now,
    name: '서촌꽃방',
    area: '서울 통의동',
    lat: 37.5779,
    lng: 126.9730,
    intro: '들꽃처럼 가벼운 꽃다발을 묶어요.',
    signature: _field,
    without: const {'anthurium', 'w:noir'},
    soldOut: const {'tulip'},
    deals: const {'scabiosa'},
    hours: 3,
    closed: const {1},
  ),
  _shop(
    6,
    now,
    name: '행궁 꽃수레',
    area: '수원 행궁동',
    lat: 37.2836,
    lng: 127.0151,
    intro: '한 송이도 정성껏 싸 드리는 동네 꽃집이에요.',
    signature: _single,
    rate: 90,
    without: const {'curcuma', 'w:frost', 'r:silver'},
    hours: 6,
  ),
  _shop(
    7,
    now,
    name: '송도 플라워랩',
    area: '인천 송도동',
    lat: 37.3925,
    lng: 126.6388,
    intro: '개업과 행사에 어울리는 큰 꽃다발을 자주 만들어요.',
    signature: _party,
    without: const {'w:plum'},
    hours: 4,
    limit: 10,
  ),
  _shop(
    8,
    now,
    name: '소제동 정원',
    area: '대전 소제동',
    lat: 36.3363,
    lng: 127.4381,
    intro: '오래된 골목의 온실 카페 겸 꽃집이에요.',
    signature: _toffee,
    rate: 90,
    without: const {'anthurium', 'w:stripe'},
    hours: 7,
    closed: const {2},
  ),
  _shop(
    9,
    now,
    name: '달구벌 다발',
    area: '대구 삼덕동',
    lat: 35.8660,
    lng: 128.6045,
    intro: '분홍 계열을 가장 많이 들여와요.',
    signature: _sherbet,
    rate: 90,
    without: const {'allium', 'w:noir'},
    hours: 2,
  ),
  _shop(
    10,
    now,
    name: '전포 스템',
    area: '부산 전포동',
    lat: 35.1556,
    lng: 129.0640,
    intro: '바다색 리본을 꼭 한 번 써 보세요.',
    signature: _sherbet,
    without: const {'marigold', 'w:butter'},
    soldOut: const {'r:burgundy'},
    hours: 3,
    limit: 7,
  ),
  _shop(
    11,
    now,
    name: '동명 꽃다방',
    area: '광주 동명동',
    lat: 35.1497,
    lng: 126.9246,
    intro: '따뜻한 색과 말린 소재를 섞어 묶어요.',
    signature: _toffee,
    rate: 90,
    without: const {'delphinium', 'w:frost'},
    hours: 8,
    closed: const {7},
  ),
  _shop(
    12,
    now,
    name: '귤밭 옆 꽃집',
    area: '제주 애월읍',
    lat: 33.4629,
    lng: 126.3108,
    intro: '제주에서 자란 소재로 바람 부는 느낌을 내요.',
    signature: _field,
    rate: 110,
    without: const {'anthurium', 'w:noir'},
    hours: 5,
    limit: 4,
    closed: const {3},
  ),
];

/// 사장님 화면이 비어 보이지 않도록 넣는 예시 주문.
List<Order> sampleOrders(DateTime now) {
  DateTime day(int offset, int hour) =>
      DateTime(now.year, now.month, now.day + offset, hour);
  return [
    Order(
      id: 'sample-o1',
      shopId: 'shop-1',
      customerId: 'sample-초여름',
      customer: '초여름',
      bouquet: _sherbet,
      pickup: day(2, 15),
      substitution: Substitution.sameTone,
      price: 57300,
      at: now.subtract(const Duration(minutes: 40)),
      card: '생일 축하해. 올해도 잘 부탁해!',
      request: '분홍이 더 많아 보이면 좋겠어요.',
    ),
    Order(
      id: 'sample-o2',
      shopId: 'shop-1',
      customerId: 'sample-모란역',
      customer: '모란역',
      bouquet: _night,
      pickup: day(1, 19),
      substitution: Substitution.similar,
      price: 61200,
      at: now.subtract(const Duration(hours: 7)),
      status: OrderStatus.making,
    ),
    Order(
      id: 'sample-o3',
      shopId: 'shop-1',
      customerId: 'sample-종이배',
      customer: '종이배',
      bouquet: _single,
      pickup: day(-3, 13),
      substitution: Substitution.never,
      price: 24000,
      at: now.subtract(const Duration(days: 5)),
      status: OrderStatus.done,
      review: (stars: 5, text: '화면에서 본 그대로였어요. 리본도 예쁘게 묶어 주셨어요.'),
    ),
    Order(
      id: 'sample-o4',
      shopId: 'shop-2',
      customerId: 'sample-늦은오후',
      customer: '늦은오후',
      bouquet: _toffee,
      pickup: day(-6, 11),
      substitution: Substitution.sameTone,
      price: 52000,
      at: now.subtract(const Duration(days: 8)),
      status: OrderStatus.done,
      review: (stars: 4, text: '색이 화면보다 조금 진했지만 마음에 들어요.'),
    ),
  ];
}
