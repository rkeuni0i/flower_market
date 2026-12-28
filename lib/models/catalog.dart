import 'package:material_ui/material_ui.dart';

import 'art_metrics.dart';

enum FlowerKind { flower, foliage }

class Flower {
  const Flower(
    this.id,
    this.name,
    this.price,
    this.bloom, {
    this.kind = FlowerKind.flower,
    this.lean = 0,
  });

  final String id;
  final String name;

  /// 한 송이 예시 가격(원). 실제 시세가 아니며, 꽃집이 정한 가격이 있으면 그것을 쓴다.
  final int price;

  /// 그림 너비에 대한 꽃송이 너비의 비율.
  final double bloom;
  final FlowerKind kind;

  /// 사진 속 꽃이 기운 방향. 왼쪽 -1, 오른쪽 1, 곧으면 0.
  final int lean;

  FlowerArt get art => flowerArt[id]!;
  String get asset => 'assets/flowers/$id.webp';
}

class WrapStyle {
  const WrapStyle(
    this.id,
    this.name,
    this.price, {
    required this.scene,
    required this.ribbonId,
    this.dark = false,
  });

  final String id;
  final String name;
  final int price;

  /// 이 포장지와 어울리는 배경색.
  final Color scene;
  final bool dark;

  /// 따로 고르지 않았을 때 묶는 리본.
  final String ribbonId;

  WrapArt get art => wrapArt[id]!;
  String get backAsset => 'assets/wraps/$id.webp';
  String get frontAsset => 'assets/wraps/${id}_front.webp';
}

class RibbonStyle {
  const RibbonStyle(this.id, this.name, this.price);

  final String id;
  final String name;
  final int price;

  RibbonArt get art => ribbonArt[id]!;
  String get asset => 'assets/ribbons/$id.webp';
}

enum BouquetSize {
  small('작게', 7, 5000, 0.80),
  medium('보통', 12, 8000, 0.90),
  large('크게', 20, 12000, 0.95);

  const BouquetSize(this.label, this.maxStems, this.laborPrice, this.scale);

  final String label;
  final int maxStems;
  final int laborPrice;

  /// 가장 큰 꽃다발에 대한 그림 크기의 비율.
  final double scale;
}

const flowers = <Flower>[
  Flower('gerbera', '거베라', 3500, 0.22),
  Flower('calla', '칼라', 6000, 0.17, lean: 1),
  Flower('rose', '카푸치노 장미', 5500, 0.19),
  Flower('sunflower_noir', '흑해바라기', 6500, 0.20),
  Flower('lily', '백합', 7000, 0.25),
  Flower('ranunculus', '라넌큘러스', 5000, 0.17),
  Flower('anemone', '아네모네', 5000, 0.17),
  Flower('dahlia', '카페오레 달리아', 8000, 0.23),
  Flower('anthurium', '안스리움', 7000, 0.19),
  Flower('tulip', '패럿 튤립', 5000, 0.16),
  Flower('curcuma', '쿠르쿠마', 5500, 0.13),
  Flower('delphinium', '델피늄', 6000, 0.13),
  Flower('marigold', '금잔화', 3500, 0.20),
  Flower('allium', '알리움', 5500, 0.14),
  Flower('scabiosa', '스카비오사', 4500, 0.14),
  Flower('foxtail', '수크령', 3000, 0.24, kind: FlowerKind.foliage, lean: -1),
  Flower('sanguisorba', '오이풀', 3500, 0.22, kind: FlowerKind.foliage),
  Flower('cordyline', '코르딜리네', 4000, 0.40, kind: FlowerKind.foliage),
  Flower('fern', '아스파라거스 펀', 3000, 0.26, kind: FlowerKind.foliage),
  Flower('eucalyptus', '유칼립투스', 3000, 0.26, kind: FlowerKind.foliage),
];

const wrapStyles = <WrapStyle>[
  WrapStyle(
    'organza',
    '주름 오간자',
    8000,
    scene: Color(0xFFAAB4A6),
    ribbonId: 'chiffon',
  ),
  WrapStyle(
    'stripe',
    '캔디 스트라이프',
    5500,
    scene: Color(0xFFC6C8C7),
    ribbonId: 'ivory',
  ),
  WrapStyle(
    'noir',
    '무광 블랙',
    5000,
    scene: Color(0xFF2B2829),
    ribbonId: 'cobalt',
    dark: true,
  ),
  WrapStyle(
    'plum',
    '플럼 투톤',
    6000,
    scene: Color(0xFFD9C9CA),
    ribbonId: 'burgundy',
  ),
  WrapStyle(
    'butter',
    '버터 한지',
    7000,
    scene: Color(0xFFB9C3CC),
    ribbonId: 'gingham',
  ),
  WrapStyle(
    'frost',
    '프로스트 필름',
    6500,
    scene: Color(0xFF8E8FA0),
    ribbonId: 'silver',
  ),
];

const ribbonStyles = <RibbonStyle>[
  RibbonStyle('ivory', '아이보리 그로그랭', 1500),
  RibbonStyle('cobalt', '코발트 새틴', 1500),
  RibbonStyle('chiffon', '화이트 시폰', 2500),
  RibbonStyle('burgundy', '버건디 벨벳', 2500),
  RibbonStyle('gingham', '깅엄 체크', 2000),
  RibbonStyle('silver', '실버 코드', 2000),
];

T byId<T>(List<T> items, String Function(T) idOf, Object? id) =>
    items.firstWhere((e) => idOf(e) == id, orElse: () => items.first);
