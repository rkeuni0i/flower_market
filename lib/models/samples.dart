import 'bouquet.dart';
import 'catalog.dart';

/// 작업대가 비어 있을 때 보여 주는 시작 예시.
typedef Sample = ({String name, String wrap, List<String> flowers});

const samples = <Sample>[
  (
    name: '바람결',
    wrap: 'organza',
    flowers: [
      'gerbera', 'scabiosa', 'gerbera', 'gerbera', 'anemone', //
      'curcuma', 'sanguisorba', 'foxtail', 'fern',
    ],
  ),
  (
    name: '한낮의 줄무늬',
    wrap: 'stripe',
    flowers: [
      'gerbera', 'calla', 'lily', 'marigold', 'anthurium', //
      'allium', 'tulip', 'fern', 'cordyline', 'foxtail',
    ],
  ),
  (
    name: '밤의 정원',
    wrap: 'noir',
    flowers: [
      'sunflower_noir', 'calla', 'calla', 'curcuma', 'calla', //
      'allium', 'rose', 'cordyline', 'sanguisorba', 'foxtail',
    ],
  ),
];

Bouquet buildSample(Sample sample) {
  final bouquet = Bouquet()
    ..setWrap(byId(wrapStyles, (w) => w.id, sample.wrap));
  for (final id in sample.flowers) {
    bouquet.add(flowers.firstWhere((f) => f.id == id));
  }
  return bouquet;
}
