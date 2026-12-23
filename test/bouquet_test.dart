import 'dart:io';
import 'dart:math' as math;

import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final gerbera = flowers.first;
  final calla = flowers[1];

  Bouquet filled(int count) {
    final b = Bouquet();
    for (var i = 0; i < count; i++) {
      b.add(gerbera);
    }
    return b;
  }

  test('꽃, 포장지, 리본, 제작비를 더해 가격을 계산한다', () {
    final b = Bouquet();
    expect(b.totalPrice, 0);
    b
      ..add(gerbera)
      ..add(calla);
    expect(
      b.totalPrice,
      gerbera.price +
          calla.price +
          b.wrap.price +
          b.ribbon.price +
          b.size.laborPrice,
    );
  });

  test('크기별 최대 송이 수를 넘길 수 없다', () {
    final b = filled(BouquetSize.medium.maxStems);
    expect(b.add(gerbera), isFalse);
    expect(b.stems, hasLength(12));
    expect(b.setSize(BouquetSize.small), isFalse);
    expect(b.size, BouquetSize.medium);
  });

  test('어떤 꽃을 채워도 그림 안에 있고 줄기가 묶는 자리에서 모인다', () {
    for (final flower in flowers) {
      final b = Bouquet()..setSize(BouquetSize.large);
      while (b.add(flower)) {}
      expect(b.stems.map((s) => s.position).toSet(), hasLength(20));
      for (final s in b.stems) {
        expect(s.position.dx, inInclusiveRange(0, 1));
        expect(s.position.dy, inInclusiveRange(0, tiePoint.dy));
        // 줄기를 연장한 선이 묶는 지점을 지난다.
        final pose = StemPose(s);
        final art = flower.art;
        final base =
            Offset(
              (s.flipped ? 1 - art.baseX : art.baseX) * pose.size.width,
              pose.size.height,
            ) -
            pose.head;
        final toTie = tiePoint - s.position;
        expect(
          math.sin(base.direction + pose.angle - toTie.direction),
          closeTo(0, 1e-6),
          reason: flower.name,
        );
        // 줄기가 짧아 포장지 위에서 끊겨 보이지 않는다.
        expect(toTie.distance - base.distance, lessThanOrEqualTo(0.1601));
      }
    }
  });

  test('끌어도 범위를 벗어나지 않고 정렬하면 제자리로 돌아온다', () {
    final b = filled(1);
    final before = b.stems.single;
    b.moveBy(before.id, const Offset(5, -5));
    final moved = b.stems.single.position;
    expect(moved.dx, inInclusiveRange(0, 1));
    expect(moved.dy, inInclusiveRange(0, tiePoint.dy));
    expect(moved, isNot(before.position));
    b.setSize(BouquetSize.large);
    expect(b.stems.single.position, moved);
    b.arrange();
    expect(b.stems.single.position, before.position);
  });

  test('꽃을 뺀 뒤 추가해도 자리가 겹치지 않는다', () {
    final b = filled(6);
    for (final s in b.stems.where((s) => s.slot < 3).toList()) {
      b.remove(s.id);
    }
    b.add(calla);
    expect(b.stems.map((s) => s.slot).toSet(), {0, 3, 4, 5});
  });

  test('소재는 꽃 뒤에 놓인다', () {
    final fern = flowers.firstWhere((f) => f.id == 'fern');
    final b = filled(2)..add(fern);
    expect(b.stems.first.flower, fern);
    b.arrange();
    expect(b.stems.first.flower, fern);
  });

  test('리본은 직접 고르기 전까지 포장지를 따라 바뀐다', () {
    final b = Bouquet()..setWrap(wrapStyles[1]);
    expect(b.ribbon.id, wrapStyles[1].ribbonId);
    b
      ..setRibbon(ribbonStyles[3])
      ..setWrap(wrapStyles[2]);
    expect(b.ribbon, ribbonStyles[3]);
  });

  test('목록의 모든 재료에 이미지와 위치 정보가 있다', () {
    final assets = [
      for (final f in flowers) (f.asset, f.art.aspect),
      for (final w in wrapStyles) (w.backAsset, w.art.waistWidth),
      for (final w in wrapStyles) (w.frontAsset, w.art.waistY),
      for (final r in ribbonStyles) (r.asset, r.art.aspect),
    ];
    for (final (asset, value) in assets) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
      expect(value, greaterThan(0));
    }
    for (final w in wrapStyles) {
      expect(ribbonStyles.map((r) => r.id), contains(w.ribbonId));
    }
  });

  test('모두 뺀 꽃을 되돌릴 수 있다', () {
    final b = filled(3);
    final previous = b.clear();
    expect(b.stems, isEmpty);
    b.restore(previous);
    expect(b.stems, hasLength(3));
  });

  test('금액에 쉼표를 넣는다', () {
    expect(formatWon(0), '0원');
    expect(formatWon(4000), '4,000원');
    expect(formatWon(1234567), '1,234,567원');
  });
}
