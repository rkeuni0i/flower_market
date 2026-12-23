import 'dart:convert';

import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Bouquet sample() {
    final b = Bouquet()
      ..add(flowers[0])
      ..add(flowers[1])
      ..add(flowers[0])
      ..setWrap(wrapStyles[2])
      ..setRibbon(ribbonStyles[4])
      ..setSize(BouquetSize.large);
    return b
      ..moveBy(b.stems.first.id, const Offset(0.05, 0.03))
      ..bringToFront(b.stems.last.id);
  }

  test('저장한 꽃다발을 앱을 다시 켜도 그대로 연다', () async {
    final original = sample();
    final design = Design.create('생일', original);
    expect(await (await DesignStore.open()).save(design), isTrue);

    final reopened = (await DesignStore.open()).designs.single;
    expect(reopened.name, '생일');
    final loaded = Bouquet()
      ..add(flowers[3])
      ..load(reopened.bouquet);
    expect(jsonEncode(loaded.toJson()), jsonEncode(original.toJson()));
    expect(reopened.matches(loaded), isTrue);
    expect(loaded.totalPrice, original.totalPrice);

    loaded.add(flowers[2]);
    expect(loaded.stems.map((s) => s.id).toSet(), hasLength(4));
    expect(reopened.matches(loaded), isFalse);
  });

  test('손상된 디자인은 건너뛰고 지우지 않는다', () async {
    final good = Design.create('정상', sample());
    SharedPreferences.setMockInitialValues({
      'design.1': '{깨짐',
      'design.2': '{"name":"x"}',
      'design.3': jsonEncode(good.toJson()),
      // 그림을 바꾸기 전 형식은 열 수 없다.
      'design.4': '{"name":"옛것","updatedAt":1,"bouquet":{"size":"small","wrap":"kraft","stems":[]}}',
      'draft': '[]',
    });
    final store = await DesignStore.open();
    expect(store.designs.map((d) => d.name), ['정상']);
    expect(store.draft, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('design.1'), '{깨짐');
  });

  test('없어진 꽃은 건너뛰고 나머지를 연다', () {
    final json =
        jsonDecode(jsonEncode(sample().toJson())) as Map<String, Object?>;
    ((json['stems']! as List).first as Map)['flower'] = 'gone';
    expect((Bouquet()..load(json)).stems, hasLength(2));
  });

  test('삭제하면 다시 켜도 없고, 기본 이름은 겹치지 않는다', () async {
    final store = await DesignStore.open();
    expect(store.suggestName(), '꽃다발 1');
    final design = Design.create('꽃다발 1', sample());
    await store.save(design);
    expect(store.suggestName(), '꽃다발 2');
    await store.delete(design.id);
    expect((await DesignStore.open()).designs, isEmpty);
  });

  test('주문서 줄은 종류별로 묶고 합계가 꽃값과 같다', () {
    final b = sample();
    expect(b.flowerLines.map((l) => (l.name, l.count)), [
      ('거베라', 2),
      ('칼라', 1),
    ]);
    expect(b.flowerLines.fold(0, (sum, l) => sum + l.price), b.flowerPrice);
  });
}
