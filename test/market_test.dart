import 'dart:convert';
import 'dart:io';

import 'package:flower_market/data/market_samples.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/models/flower_info.dart';
import 'package:flower_market/models/gift.dart';
import 'package:flower_market/models/gift_page.dart';
import 'package:flower_market/models/market.dart';
import 'package:flower_market/models/recommend.dart';
import 'package:flower_market/models/samples.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Flower flower(String id) => flowers.firstWhere((f) => f.id == id);

Bouquet bouquetWith(List<String> ids) {
  final b = Bouquet();
  for (final id in ids) {
    b.add(flower(id));
  }
  return b;
}

void main() {
  // 수요일
  final now = DateTime(2026, 12, 23, 10);
  Future<MarketStore> open() => MarketStore.open(clock: () => now);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('모든 꽃에 색, 생김새, 제철 정보가 있다', () {
    expect(flowerInfo.keys.toSet(), {for (final f in flowers) f.id});
    expect(flower('tulip').inSeason(1), isTrue);
    expect(flower('tulip').inSeason(12), isTrue);
    expect(flower('tulip').inSeason(7), isFalse);
    expect(flower('ranunculus').inSeason(12), isTrue);
    expect(flower('ranunculus').inSeason(11), isFalse);
    expect(flower('dahlia').inSeason(6), isTrue);
    expect(flower('dahlia').inSeason(12), isFalse);
    for (final r in recipes) {
      r.flowers.forEach(flower);
      expect(wrapStyles.map((w) => w.id), contains(r.wrap));
    }
  });

  group('되돌리기와 예산', () {
    test('바꾼 순서대로 되돌린다', () {
      final b = Bouquet()..add(flower('rose'));
      final wrap = b.wrap;
      b
        ..setWrap(wrapStyles[2])
        ..clear()
        ..undo();
      expect(b.stems, hasLength(1));
      b.undo();
      expect(b.wrap, wrap);
      b.undo();
      expect(b.stems, isEmpty);
      expect(b.canUndo, isFalse);
    });

    test('같은 포장지를 다시 골라도 기록이 쌓이지 않는다', () {
      final b = Bouquet();
      b
        ..setWrap(b.wrap)
        ..setSize(b.size)
        ..setRibbon(b.ribbon);
      expect(b.canUndo, isFalse);
    });

    test('예산은 저장되고 남은 금액을 계산한다', () {
      final b = bouquetWith(['rose'])..setBudget(10000);
      expect(b.budgetLeft, 10000 - b.totalPrice);
      expect((Bouquet()..load(b.toJson())).budget, 10000);
    });
  });

  group('추천', () {
    test('문장에서 금액을 읽는다', () {
      expect(parseBudget('4만 원'), 40000);
      expect(parseBudget('4만 5천 원'), 45000);
      expect(parseBudget('3.5만원'), 35000);
      expect(parseBudget('45,000원'), 45000);
      expect(parseBudget('예쁘게'), isNull);
    });

    test('모든 달과 상황에서 예산 안의 제철 꽃으로 세 개를 만든다', () {
      for (var month = 1; month <= 12; month++) {
        for (final occasion in Occasion.values) {
          for (final budget in [30000, 50000, 100000]) {
            final list = recommend(
              occasion: occasion,
              budget: budget,
              month: month,
            );
            expect(list, hasLength(3), reason: '$month $occasion $budget');
            for (final s in list) {
              expect(s.bouquet.totalPrice, lessThanOrEqualTo(budget));
              expect(
                s.bouquet.stems.every((e) => e.flower.inSeason(month)),
                isTrue,
              );
              expect(s.bouquet.canUndo, isFalse);
            }
          }
        }
      }
    });

    test('빼 달라는 꽃은 빼고 넣어 달라는 꽃은 넣는다', () {
      final list = recommend(text: '차분한 느낌으로 4만 원, 백합은 빼고', month: 12);
      expect(list.first.name, '하얀 숨');
      for (final s in list) {
        expect(s.bouquet.countOf(flower('lily')), 0);
        expect(s.bouquet.totalPrice, lessThanOrEqualTo(40000));
      }
      final roses = recommend(text: '장미 넣어 주세요', month: 12);
      expect(roses.every((s) => s.bouquet.countOf(flower('rose')) > 0), isTrue);
    });

    test('예산이 너무 적으면 빈 목록이다', () {
      expect(recommend(budget: 5000, month: 5), isEmpty);
    });
  });

  group('선물 링크', () {
    test('꽃다발과 메시지가 그대로 돌아온다', () {
      final b = buildSample(samples.first);
      final gift = Gift(
        bouquet: b.toJson(),
        to: '엄마',
        from: '딸',
        message: '생신 축하해요 🌷\n"사랑해요"',
      );
      final code = gift.link.split(Gift.route).last;
      final back = Gift.decode(code)!;
      expect(
        (back.to, back.from, back.message),
        (gift.to, gift.from, gift.message),
      );
      final copy = bouquetOf(back.bouquet);
      expect(copy.wrap, b.wrap);
      expect(
        [for (final s in copy.stems) s.flower.id],
        [for (final s in b.stems) s.flower.id],
      );
      for (final (i, s) in copy.stems.indexed) {
        expect((s.position - b.stems[i].position).distance, lessThan(.002));
      }
    });

    test('20송이와 긴 메시지도 메신저로 보낼 만한 길이다', () {
      final b = Bouquet()..setSize(BouquetSize.large);
      flowers.forEach(b.add);
      final gift = Gift(
        bouquet: b.toJson(),
        to: '가' * 20,
        from: '가' * 20,
        message: '가' * 200,
      );
      // 카카오톡 글 메시지에 넣을 수 있는 길이는 1628자다.
      expect(gift.link.length, lessThan(1550));
    });

    test('보통 선물은 카카오톡 사진 메시지에 들어간다', () {
      for (final sample in samples) {
        final gift = Gift(
          bouquet: buildSample(sample).toJson(),
          to: '엄마',
          from: '민지',
          message: '생신 축하해요. 늘 고마워요!',
        );
        expect(gift.link.length, lessThanOrEqualTo(450), reason: sample.name);
      }
    });

    test('예전에 보낸 링크도 열린다', () {
      final code = base64Url
          .encode(
            utf8.encode(
              jsonEncode([
                1, 'medium', 'organza', 'chiffon', //
                'rose,3,500,400,1;lily,0,250,612,0', '엄마', '딸', '축하해요',
              ]),
            ),
          )
          .replaceAll('=', '');
      final gift = Gift.decode(code)!;
      expect((gift.to, gift.from, gift.message), ('엄마', '딸', '축하해요'));
      final stems = bouquetOf(gift.bouquet).stems;
      expect([for (final s in stems) s.flower.id], ['rose', 'lily']);
      expect(stems.first.flipped, isTrue);
      expect(stems.first.position, const Offset(.5, .4));
    });

    test('앱 없이 여는 화면이 지금의 꽃과 같은 값을 쓴다', () {
      expect(
        File('web/gift_data.js').readAsStringSync().replaceAll('\r\n', '\n'),
        giftPageData(),
        reason: 'flutter test tool/gift_data.dart를 돌려 주세요',
      );
    });

    test('잘리거나 엉뚱한 링크는 null이다', () {
      final code = Gift(bouquet: bouquetWith(['rose']).toJson()).encode();
      expect(Gift.decode(code.substring(0, code.length ~/ 2)), isNull);
      expect(Gift.decode(''), isNull);
      expect(Gift.decode('%%%'), isNull);
      expect(Gift.decode('W10'), isNull);
    });
  });

  group('커뮤니티', () {
    test('올린 글, 좋아요, 댓글이 다시 열어도 남는다', () async {
      final m = await open();
      await m.setNickname('가온');
      final design = bouquetWith(['rose', 'fern'])..setBudget(50000);
      expect(
        await m.publish(
          title: '첫 글',
          text: '',
          occasion: Occasion.thanks,
          bouquet: design,
        ),
        isTrue,
      );
      final id = m.posts.first.id;
      await m.toggleLike(id);
      await m.comment(id, '좋아요');
      final again = await open();
      final post = again.posts.first;
      expect((post.title, post.author, post.totalLikes), ('첫 글', '가온', 1));
      expect(post.comments.single.text, '좋아요');
      expect(post.bouquet.containsKey('budget'), isFalse);

      await again.setNickname('새이름');
      expect(again.post(id)!.author, '새이름');
      await again.deletePost(id);
      expect(again.post(id), isNull);
    });

    test('신고한 글과 차단한 사람의 글, 댓글이 사라진다', () async {
      final m = await open();
      final first = m.posts.first;
      await m.report(first.id, '광고');
      expect(m.posts.map((p) => p.id), isNot(contains(first.id)));
      await m.block('sample-두부', '두부');
      expect(m.posts.any((p) => p.authorId == 'sample-두부'), isFalse);
      expect(m.commentsOf(first).any((c) => c.author == '두부'), isFalse);
      final again = await open();
      expect(again.blocked, {'sample-두부': '두부'});
      await again.unblock('sample-두부');
      expect(again.posts.any((p) => p.authorId == 'sample-두부'), isTrue);
    });

    test('모두 지우면 내 흔적이 남지 않는다', () async {
      final m = await open();
      await m.setNickname('가온');
      await m.toggleLike(m.posts.first.id);
      await m.reset();
      final again = await open();
      expect(again.nickname, isEmpty);
      expect(again.posts.any((p) => p.liked), isFalse);
    });

    test('저장된 데이터가 깨졌으면 예시로 시작한다', () async {
      SharedPreferences.setMockInitialValues({'market.v2': '{"posts": 3}'});
      final m = await open();
      expect(m.posts, isNotEmpty);
      expect(m.shops, hasLength(12));
    });
  });

  group('꽃집과 주문', () {
    test('대체 규칙에 따라 만들 수 있는지 달라진다', () async {
      final shop = (await open()).shop('shop-1');
      final b = bouquetWith(['dahlia', 'rose']);
      expect(shop.fit(b, Substitution.never).missing, ['카페오레 달리아']);
      final fit = shop.fit(b, Substitution.sameTone);
      expect(fit.possible, isTrue);
      expect(fit.swaps[flower('dahlia')]!.info.tone, Tone.orange);
      expect(shop.fit(bouquetWith(['rose']), Substitution.never).exact, isTrue);
    });

    test('대체해도 원래 가격보다 비싸지지 않는다', () async {
      final m = await open();
      for (final shop in m.shops) {
        final b = Bouquet()..setSize(BouquetSize.large);
        flowers.forEach(b.add);
        for (final rule in Substitution.values) {
          expect(
            shop.quote(b, fit: shop.fit(b, rule)),
            lessThanOrEqualTo(shop.quote(b)),
          );
        }
      }
    });

    test('휴무일과 한도가 찬 날에는 받지 않는다', () async {
      final m = await open();
      final shop = m.shop('shop-1');
      expect(m.closedReason(shop, DateTime(2026, 12, 28)), '휴무');
      final day = DateTime(2026, 12, 30, 15);
      Future<String?> order() => m.placeOrder(
        shop: m.shop('shop-1'),
        bouquet: bouquetWith(['rose']),
        pickup: day,
        substitution: Substitution.never,
        customer: '가온',
      );
      for (var i = 0; i < shop.dailyLimit; i++) {
        expect(await order(), isNotNull);
      }
      expect(m.closedReason(shop, day), '마감');
      expect(await order(), isNull);
      await m.cancel(m.myOrders.first.id);
      expect(await order(), isNotNull);
    });

    test('주문이 접수부터 후기까지 이어지고 가격은 고정된다', () async {
      final m = await open();
      final postId = m.posts.first.id;
      final before = m.post(postId)!.orders;
      final id = (await m.placeOrder(
        shop: m.shop('shop-1'),
        bouquet: bouquetWith(['rose', 'dahlia']),
        pickup: DateTime(2026, 12, 30, 15),
        substitution: Substitution.sameTone,
        customer: '가온',
        postId: postId,
      ))!;
      expect(m.post(postId)!.orders, before + 1);
      final price = m.order(id)!.price;
      await m.setStems(m.shop('shop-1'), flower('rose'), 0);
      expect(m.order(id)!.price, price);
      expect(m.order(id)!.swaps.keys, ['dahlia']);

      await m.accept(id);
      expect(await m.cancel(id), isFalse);
      await m.finish(id, 'AAAA');
      await m.handOver(id);
      await m.review(id, (stars: 3, text: '좋아요'));
      final again = await open();
      final order = again.order(id)!;
      expect(
        (order.status, order.photo, order.review!.stars),
        (OrderStatus.done, 'AAAA', 3),
      );
      expect(again.starsOf(again.shop('shop-1')), 4);
    });

    test('들여올 꽃은 대체한 꽃으로 세고 끝난 주문은 뺀다', () async {
      final m = await open();
      expect(m.supplyPlan(m.shop('shop-2')), isEmpty);
      await m.setStems(m.shop('shop-2'), flower('tulip'), 3);
      await m.placeOrder(
        shop: m.shop('shop-2'),
        bouquet: bouquetWith(['tulip', 'tulip', 'rose', 'anthurium']),
        pickup: DateTime(2026, 12, 30, 15),
        substitution: Substitution.similar,
        customer: '가온',
      );
      final plan = m.supplyPlan(m.shop('shop-2'));
      expect(plan.first.flower.id, 'tulip');
      // 3송이 중 2송이가 나갔고, 또 쓰려면 여유까지 3송이가 필요하다.
      expect((plan.first.needed, plan.first.buy), (2, 2));
      expect(plan.map((p) => p.flower.id), isNot(contains('anthurium')));
    });

    test('주문하면 송이 수가 줄고, 취소하거나 거절하면 돌아온다', () async {
      final m = await open();
      int left() => m.shop('shop-1').leftOf(flower('rose'));
      final before = left();
      Future<String?> order(int n) => m.placeOrder(
        shop: m.shop('shop-1'),
        bouquet: bouquetWith(List.filled(n, 'rose')),
        pickup: DateTime(2026, 12, 30, 15),
        substitution: Substitution.never,
        customer: '가온',
      );
      final a = (await order(2))!;
      final b = (await order(1))!;
      expect(left(), before - 3);
      await m.cancel(a);
      expect(left(), before - 1);
      await m.reject(b, '쉬어요');
      expect(left(), before);
      expect(await m.reject(b, '두 번'), isFalse);
      expect(left(), before);

      await m.setStems(m.shop('shop-1'), flower('rose'), 2);
      expect(await order(3), isNull);
      expect(await order(2), isNotNull);
      expect(left(), 0);
    });

    test('포장지나 리본이 없으면 받지 않는다', () async {
      final m = await open();
      final b = bouquetWith(['rose']);
      final key = wrapKey(b.wrap);
      expect(m.shop('shop-1').fit(b, Substitution.similar).possible, isTrue);
      await m.setMaterial(m.shop('shop-1'), key, false);
      expect(m.shop('shop-1').materials[key], isFalse);
      expect(m.shop('shop-1').fit(b, Substitution.similar).missing, [
        '주름 오간자 포장지',
      ]);
      await m.setMaterial(m.shop('shop-1'), key, null);
      expect(m.shop('shop-1').materials.containsKey(key), isFalse);
    });

    test('대신할 꽃도 이 꽃다발에 쓸 몫을 빼고 센다', () async {
      final m = await open();
      var shop = m.shop('shop-1');
      shop = shop.copyWith(stems: {'rose': 0, 'ranunculus': 3, 'dahlia': 0});
      final b = bouquetWith(['rose', 'rose', 'ranunculus', 'ranunculus']);
      expect(shop.fit(b, Substitution.similar).possible, isFalse);
      shop = shop.copyWith(stems: {'rose': 0, 'ranunculus': 4});
      expect(shop.fit(b, Substitution.similar).possible, isTrue);
    });

    test('모든 예시 꽃집은 대표 꽃다발을 만들 수 있다', () async {
      for (final shop in (await open()).shops) {
        final b = bouquetOf(shop.signature);
        expect(
          shop.fit(b, Substitution.never).missing,
          isEmpty,
          reason: shop.name,
        );
      }
    });
  });

  test('기본 포장지는 주름 오간자다', () {
    expect(Bouquet().wrap.id, 'organza');
    expect(Bouquet().ribbon.id, 'chiffon');
  });

  test('꽃집이 정한 가격만 바뀌고, 할인은 그 가격에서 뺀다', () {
    final base = sampleShops(DateTime(2026, 12, 23)).first;
    final gerbera = flower('gerbera');
    expect(base.deals, contains('gerbera'));
    final shop = base.copyWith(prices: {'f:gerbera': 4000, 's:small': 0});
    expect(shop.listPriceOf(gerbera), 4000);
    expect(shop.priceOf(gerbera), 3200);
    expect(shop.laborPrice(BouquetSize.small), 0);
    expect(shop.wrapPrice(wrapStyles[0]), base.wrapPrice(wrapStyles[0]));
    expect(Shop.fromJson(shop.toJson()).prices, shop.prices);
    // 가격 기능이 생기기 전에 저장한 데이터도 열린다.
    expect(Shop.fromJson(shop.toJson()..remove('prices')).prices, isEmpty);
  });
}
