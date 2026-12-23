import 'bouquet.dart';
import 'catalog.dart';
import 'flower_info.dart';

enum Occasion {
  birthday('생일'),
  anniversary('기념일'),
  proposal('고백'),
  graduation('졸업, 입학'),
  thanks('감사'),
  opening('개업 축하'),
  comfort('위로'),
  daily('그냥');

  const Occasion(this.label);
  final String label;
}

/// 추천 조합. 꽃은 앞에 있을수록 먼저 넣는다.
typedef Recipe = ({
  String name,
  String wrap,
  List<Occasion> occasions,
  List<String> moods,
  List<String> flowers,
});

const recipes = <Recipe>[
  (
    name: '분홍 오후',
    wrap: 'organza',
    occasions: [Occasion.birthday, Occasion.anniversary, Occasion.daily],
    moods: ['사랑스', '귀여', '분홍', '핑크', '밝', '봄', '발랄'],
    flowers: ['gerbera', 'ranunculus', 'calla', 'curcuma', 'anemone', 'fern'],
  ),
  (
    name: '한밤의 고백',
    wrap: 'noir',
    occasions: [Occasion.proposal, Occasion.anniversary],
    moods: ['시크', '어두', '검', '블랙', '강렬', '고급', '섹시', '멋'],
    flowers: [
      'sunflower_noir',
      'anthurium',
      'calla',
      'rose',
      'cordyline',
      'sanguisorba',
    ],
  ),
  (
    name: '살구빛 인사',
    wrap: 'butter',
    occasions: [Occasion.thanks, Occasion.graduation, Occasion.opening],
    moods: ['따뜻', '주황', '노랑', '노란', '가을', '살구', '포근', '빈티지'],
    flowers: [
      'rose',
      'marigold',
      'dahlia',
      'tulip',
      'ranunculus',
      'eucalyptus',
    ],
  ),
  (
    name: '하얀 숨',
    wrap: 'frost',
    occasions: [Occasion.comfort, Occasion.graduation, Occasion.thanks],
    moods: ['차분', '깨끗', '흰', '하얀', '화이트', '단정', '은은', '조용'],
    flowers: [
      'lily',
      'anemone',
      'delphinium',
      'scabiosa',
      'eucalyptus',
      'fern',
    ],
  ),
  (
    name: '줄무늬 축제',
    wrap: 'stripe',
    occasions: [Occasion.birthday, Occasion.graduation, Occasion.opening],
    moods: ['화려', '신나', '톡톡', '컬러', '알록', '유니크', '재미'],
    flowers: [
      'gerbera',
      'marigold',
      'anthurium',
      'allium',
      'tulip',
      'lily',
      'fern',
    ],
  ),
  (
    name: '자두 저녁',
    wrap: 'plum',
    occasions: [Occasion.anniversary, Occasion.proposal, Occasion.thanks],
    moods: ['우아', '자주', '버건디', '와인', '빨강', '빨간', '성숙', '로맨틱'],
    flowers: ['rose', 'anthurium', 'dahlia', 'calla', 'cordyline', 'foxtail'],
  ),
  (
    name: '보랏빛 들판',
    wrap: 'frost',
    occasions: [Occasion.daily, Occasion.comfort, Occasion.birthday],
    moods: ['보라', '파랑', '파란', '시원', '들꽃', '자연', '청량', '내추럴'],
    flowers: [
      'delphinium',
      'scabiosa',
      'allium',
      'anemone',
      'eucalyptus',
      'fern',
    ],
  ),
];

typedef Suggestion = ({String name, Bouquet bouquet});

/// "4만 5천 원", "45,000원"에서 금액을 읽는다.
int? parseBudget(String text) {
  final t = text.replaceAll(RegExp(r'[\s,]'), '');
  if (RegExp(r'(\d+(?:\.\d+)?)만(?:(\d)천)?').firstMatch(t) case final m?) {
    return (double.parse(m[1]!) * 10000).round() +
        (m[2] == null ? 0 : int.parse(m[2]!) * 1000);
  }
  final m = RegExp(r'(\d{4,7})원?').firstMatch(t);
  return m == null ? null : int.parse(m[1]!);
}

const _keywords = {
  Occasion.birthday: ['생일', '생신'],
  Occasion.anniversary: ['기념일', '결혼', '주년', '100일'],
  Occasion.proposal: ['고백', '프러포즈', '프로포즈', '청혼'],
  Occasion.graduation: ['졸업', '입학', '합격'],
  Occasion.thanks: ['감사', '고마', '스승', '선생', '부모', '엄마', '아빠'],
  Occasion.opening: ['개업', '오픈', '승진'],
  Occasion.comfort: ['위로', '응원', '병문안', '힘내'],
};

/// 상황, 예산, 문장에 맞는 초안을 세 개까지 만든다.
///
/// 인터넷 없이 단어를 찾아 맞추는 방식이다. 문장에 적힌 상황과 예산이
/// 따로 고른 값보다 우선한다.
List<Suggestion> recommend({
  Occasion? occasion,
  int budget = 50000,
  String text = '',
  required int month,
}) {
  final limit = parseBudget(text) ?? budget;
  final wish = _keywords.entries
      .where((e) => e.value.any(text.contains))
      .map((e) => e.key)
      .firstOrNull;
  final target = wish ?? occasion;

  final wanted = <Flower>[];
  final unwanted = <Flower>{};
  for (final f in flowers) {
    final word = f.name.split(' ').last;
    final at = text.indexOf(word);
    if (at < 0) continue;
    final after = text.substring(at + word.length);
    RegExp(r'^[은는이가을를도]?\s*(빼|없|말고|싫|제외)').hasMatch(after)
        ? unwanted.add(f)
        : wanted.add(f);
  }

  int score(Recipe r) =>
      (r.occasions.contains(target) ? 3 : 0) +
      r.moods.where(text.contains).length * 4 +
      wanted.where((f) => r.flowers.contains(f.id)).length * 2;
  final ranked = [...recipes.indexed]
    ..sort((a, b) {
      final diff = score(b.$2) - score(a.$2);
      return diff != 0 ? diff : a.$1 - b.$1;
    });

  final result = <Suggestion>[];
  for (final (_, recipe) in ranked) {
    final pool = {
      ...wanted,
      for (final id in recipe.flowers) flowers.firstWhere((f) => f.id == id),
    }.where((f) => !unwanted.contains(f) && f.inSeason(month)).toList();
    final bouquet = _fill(recipe.wrap, pool, limit);
    if (bouquet != null) result.add((name: recipe.name, bouquet: bouquet));
    if (result.length == 3) break;
  }
  return result;
}

/// 예산 안에서 채운다. 세 송이도 못 넣으면 null이다.
Bouquet? _fill(String wrapId, List<Flower> pool, int limit) {
  if (pool.isEmpty) return null;
  // 너무 헐렁해 보이지 않게 송이 수에 맞는 가장 큰 크기를 고른다.
  for (final size in BouquetSize.values.reversed) {
    final bouquet = Bouquet()
      ..setWrap(byId(wrapStyles, (w) => w.id, wrapId))
      ..setSize(size);
    final fixed =
        bouquet.wrap.price + bouquet.ribbon.price + bouquet.size.laborPrice;
    var skipped = 0;
    for (var i = 0; skipped < pool.length && !bouquet.isFull; i++) {
      final f = pool[i % pool.length];
      // 소재는 꽃보다 많아지지 않게 종류마다 두 줄기까지만 넣는다.
      final enough = f.kind == FlowerKind.foliage && bouquet.countOf(f) >= 2;
      if (enough || fixed + bouquet.flowerPrice + f.price > limit) {
        skipped++;
        continue;
      }
      skipped = 0;
      bouquet.add(f);
    }
    final least = switch (size) {
      BouquetSize.small => 3,
      BouquetSize.medium => 7,
      BouquetSize.large => 14,
    };
    if (bouquet.stems.length >= least) {
      return bouquet
        ..setBudget(limit)
        ..forgetHistory();
    }
  }
  return null;
}
