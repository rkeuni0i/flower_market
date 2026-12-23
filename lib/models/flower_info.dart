import 'catalog.dart';

/// 찾기와 대체에 쓰는 색 계열.
enum Tone {
  pink('분홍'),
  red('빨강, 자주'),
  orange('주황, 살구'),
  white('흰색'),
  purple('보라'),
  blue('파랑'),
  green('초록');

  const Tone(this.label);
  final String label;
}

/// 비슷한 꽃으로 바꿀 때 기준이 되는 생김새.
enum Form { daisy, layered, elegant, spike, foliage }

typedef FlowerInfo = ({
  Tone tone,
  Form form,

  /// 비교적 구하기 쉬운 첫 달과 마지막 달. 일반적인 참고값이다. null이면 연중.
  (int, int)? season,

  /// 선물에 곁들이기 어울리지 않는 꽃말은 비워 둔다.
  String? meaning,
});

const flowerInfo = <String, FlowerInfo>{
  'gerbera': (tone: Tone.pink, form: Form.daisy, season: null, meaning: '희망'),
  'calla': (
    tone: Tone.pink,
    form: Form.elegant,
    season: (11, 6),
    meaning: '순수',
  ),
  'rose': (tone: Tone.orange, form: Form.layered, season: null, meaning: '사랑'),
  'sunflower_noir': (
    tone: Tone.red,
    form: Form.daisy,
    season: (5, 10),
    meaning: '당신만을 바라봐요',
  ),
  'lily': (
    tone: Tone.white,
    form: Form.elegant,
    season: null,
    meaning: '변함없는 사랑',
  ),
  'ranunculus': (
    tone: Tone.orange,
    form: Form.layered,
    season: (11, 4),
    meaning: '매력',
  ),
  'anemone': (
    tone: Tone.white,
    form: Form.daisy,
    season: (11, 4),
    meaning: '기대',
  ),
  'dahlia': (
    tone: Tone.orange,
    form: Form.layered,
    season: (6, 11),
    meaning: '감사',
  ),
  'anthurium': (
    tone: Tone.red,
    form: Form.elegant,
    season: null,
    meaning: null,
  ),
  'tulip': (
    tone: Tone.orange,
    form: Form.elegant,
    season: (12, 4),
    meaning: '사랑의 고백',
  ),
  'curcuma': (
    tone: Tone.pink,
    form: Form.spike,
    season: (6, 10),
    meaning: null,
  ),
  'delphinium': (
    tone: Tone.blue,
    form: Form.spike,
    season: (10, 6),
    meaning: '당신을 행복하게 해 줄게요',
  ),
  'marigold': (
    tone: Tone.orange,
    form: Form.daisy,
    season: (3, 10),
    meaning: null,
  ),
  'allium': (
    tone: Tone.purple,
    form: Form.spike,
    season: (4, 7),
    meaning: null,
  ),
  'scabiosa': (
    tone: Tone.purple,
    form: Form.daisy,
    season: (4, 11),
    meaning: null,
  ),
  'foxtail': (
    tone: Tone.red,
    form: Form.foliage,
    season: (8, 11),
    meaning: null,
  ),
  'sanguisorba': (
    tone: Tone.red,
    form: Form.foliage,
    season: (7, 10),
    meaning: null,
  ),
  'cordyline': (
    tone: Tone.red,
    form: Form.foliage,
    season: null,
    meaning: null,
  ),
  'fern': (tone: Tone.green, form: Form.foliage, season: null, meaning: null),
  'eucalyptus': (
    tone: Tone.green,
    form: Form.foliage,
    season: null,
    meaning: '추억',
  ),
};

extension FlowerFacts on Flower {
  FlowerInfo get info => flowerInfo[id]!;

  bool inSeason(int month) => switch (info.season) {
    null => true,
    (final from, final to) when from <= to => month >= from && month <= to,
    (final from, final to) => month >= from || month <= to,
  };

  String? get seasonLabel => switch (info.season) {
    null => null,
    (final from, final to) => '$from~$to월',
  };
}

const careTips = [
  '포장을 풀고 줄기 끝을 비스듬히 1~2cm 잘라 주세요.',
  '물에 잠기는 잎은 떼고, 깨끗한 물에 꽂아 주세요.',
  '물은 매일 갈고, 그때마다 줄기 끝을 조금씩 잘라 주세요.',
  '햇볕, 난방기, 과일 가까이는 피하고 서늘한 곳에 두세요.',
];

const lilyWarning = '백합은 고양이에게 매우 위험해요. 고양이가 있는 집이라면 닿지 않게 해 주세요.';
