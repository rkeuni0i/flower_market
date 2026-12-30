import 'dart:async';

import 'package:flower_market/data/account.dart';
import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/data/server.dart';
import 'package:flower_market/main.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 사람마다 꽃다발을 따로 두는 가짜 서버.
class FakeServer implements Server {
  final _users = StreamController<String?>.broadcast();
  final all = <String, Map<String, Design?>>{};
  final names = <String, String>{};
  bool down = false;
  int writes = 0;

  @override
  String? userId;

  Map<String, Design?> get mine => all.putIfAbsent(userId!, () => {});

  void enter(String? user) {
    userId = user;
    _users.add(user);
  }

  void refuse() => _users.addError(Exception('access_denied'));

  Future<void> _call() async {
    await Future<void>.delayed(Duration.zero);
    if (down) throw Exception('offline');
  }

  @override
  Stream<String?> get users => _users.stream;
  @override
  Future<void> signIn() async {
    await _call();
    enter('a');
  }

  @override
  Future<void> signOut() async => enter(null);
  @override
  Future<void> leave() async {
    await _call();
    all.remove(userId);
    enter(null);
  }

  @override
  Future<String> nickname() async {
    await _call();
    return names[userId] ?? '';
  }

  @override
  Future<void> setNickname(String name) async {
    await _call();
    names[userId!] = name;
  }

  @override
  Future<List<RemoteDesign>> designs() async {
    await _call();
    return [for (final e in mine.entries) (id: e.key, design: e.value)];
  }

  @override
  Future<void> addDesign(Design d) async {
    await _call();
    if (mine.containsKey(d.id)) throw Exception('duplicate');
    mine[d.id] = d;
    writes++;
  }

  @override
  Future<void> updateDesign(Design d) async {
    await _call();
    mine[d.id] = d;
    writes++;
  }

  @override
  Future<void> deleteDesign(String id) async {
    await _call();
    mine.remove(id);
    writes++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;
  late DesignStore store;
  late MarketStore market;
  late Account account;

  Bouquet bouquet([int flower = 0]) => Bouquet()..add(flowers[flower]);
  Design design(String name) => Design.create(name, bouquet());
  Future<void> start() async {
    store = await DesignStore.open();
    market = await MarketStore.open();
    account = await Account.open(server, store, market);
  }

  Future<void> settle() async {
    await pumpEventQueue();
    await account.sync();
    await pumpEventQueue();
  }

  /// 같은 서버를 쓰는 다른 기기처럼 기기의 저장소를 비우고 시작한다.
  Future<void> otherDevice() async {
    account.dispose();
    SharedPreferences.setMockInitialValues({});
    await start();
    await settle();
  }

  List<String> names() => [for (final d in store.designs) d.name]..sort();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeServer();
    await start();
  });
  tearDown(() => account.dispose());

  test('로그인하기 전에는 서버에 아무것도 보내지 않는다', () async {
    await store.save(design('하나'));
    await settle();
    expect(server.all, isEmpty);
  });

  test('로그인하면 기기의 꽃다발을 올리고, 다른 기기에서 받는다', () async {
    await store.save(design('하나'));
    await account.signIn();
    await settle();
    expect(server.mine.values.single!.name, '하나');
    expect(account.state, SyncState.done);

    await store.save(design('둘'));
    await settle();
    await otherDevice();
    expect(names(), ['둘', '하나']);
    final writes = server.writes;
    await settle();
    expect(server.writes, writes, reason: '바뀐 것이 없으면 다시 쓰지 않는다');
  });

  test('이름 바꾸기, 고치기, 지우기가 서버에 전해진다', () async {
    await account.signIn();
    final d = design('처음');
    await store.save(d);
    await settle();
    await store.save(d.renamed('나중'));
    await settle();
    expect(server.mine[d.id]!.name, '나중');
    await store.delete(d.id);
    await settle();
    expect(server.mine, isEmpty);
    // 지우기를 되돌리면 다시 올라간다.
    await store.save(d);
    await settle();
    expect(server.mine, hasLength(1));
  });

  test('다른 기기에서 고치거나 지운 것을 따른다', () async {
    await account.signIn();
    final a = design('고칠 것'), b = design('지울 것');
    await store.save(a);
    await store.save(b);
    await settle();
    server.mine[a.id] = a.renamed('고친 것');
    server.mine.remove(b.id);
    await settle();
    expect(names(), ['고친 것']);
    expect(server.mine, hasLength(1));
  });

  test('다른 기기에서 지웠어도 그 뒤에 여기서 고쳤으면 남긴다', () async {
    await account.signIn();
    final d = design('하나');
    await store.save(d);
    await settle();
    server.down = true;
    await store.save(d.renamed('고친 것'));
    await settle();
    expect(account.state, SyncState.failed);
    server
      ..down = false
      ..mine.remove(d.id);
    await settle();
    expect(server.mine[d.id]!.name, '고친 것');
  });

  test('인터넷이 끊긴 동안 한 일을 이어지면 올린다', () async {
    await account.signIn();
    final d = design('지울 것');
    await store.save(d);
    await settle();
    server.down = true;
    await store.delete(d.id);
    await store.save(design('새것'));
    await settle();
    expect(account.state, SyncState.failed);
    expect(names(), ['새것']);
    server.down = false;
    await settle();
    expect(account.state, SyncState.done);
    expect(server.mine.values.map((e) => e!.name), ['새것']);
  });

  test('로그아웃하면 보관한 것은 치우고, 올리지 못한 것은 남긴다', () async {
    await account.signIn();
    final d = design('보관한 것');
    await store.save(d);
    await store.saveDraft(d.id, bouquet());
    await settle();
    server.down = true;
    await store.save(design('못 올린 것'));
    await settle();
    expect(await account.signOut(), isTrue);
    expect(names(), ['못 올린 것']);
    expect(store.draft, isNull);
    server.down = false;
    await account.signIn();
    await settle();
    expect(names(), ['못 올린 것', '보관한 것']);
  });

  test('로그아웃하지 않고 사람이 바뀌어도 꽃다발이 넘어가지 않는다', () async {
    server.enter('a');
    await store.save(design('가의 것'));
    await settle();
    server.enter('b');
    await settle();
    expect(names(), isEmpty);
    expect(server.all['b'] ?? {}, isEmpty);
    expect(server.all['a'], hasLength(1));
  });

  test('열 수 없는 꽃다발은 양쪽 모두 건드리지 않는다', () async {
    await account.signIn();
    final d = design('하나');
    await store.save(d);
    await settle();
    server.mine['later'] = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('design.${d.id}', '{깨짐');
    account.dispose();
    await start();
    await settle();
    expect(server.mine.keys, containsAll([d.id, 'later']));
    expect(names(), ['하나'], reason: '손상된 것은 서버의 것으로 되살린다');
  });

  test('예전 번호로 저장한 꽃다발과 만들던 것을 새 번호로 옮긴다', () async {
    final old = design('예전').withId('1766970000000000');
    await store.save(old);
    await store.saveDraft(old.id, bouquet(), shopId: 'shop-1');
    account.dispose();
    await start();
    final moved = store.designs.single;
    expect(moved.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(moved.name, '예전');
    expect(store.draft!.designId, moved.id);
    expect(store.draft!.shopId, 'shop-1');
  });

  test('닉네임은 서버의 것을 따르고, 탈퇴하면 기기의 꽃다발은 남는다', () async {
    server.names['a'] = '달리아';
    await account.signIn();
    await store.save(design('하나'));
    await settle();
    expect(market.nickname, '달리아');
    expect(await account.leave(), isTrue);
    expect(account.signedIn, isFalse);
    expect(server.all, isEmpty);
    expect(names(), ['하나']);
  });

  testWidgets('내 정보에서 로그인하고 로그아웃한다', (tester) async {
    await tester.pumpWidget(
      FlowerMarketApp(store: store, market: market, account: account),
    );
    await tester.tap(find.text('내 정보'));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃'), findsNothing);

    server.refuse();
    await tester.pumpAndSettle();
    expect(find.text('로그인하지 못했어요. 다시 시도해 주세요'), findsOneWidget);

    await tester.tap(find.text('카카오 로그인'));
    await tester.pumpAndSettle();
    // 로그인 알림은 테스트의 멈춘 시계 밖에서 처리된다.
    await tester.runAsync(settle);
    await tester.pumpAndSettle();
    expect(find.text('카카오로 로그인했어요'), findsOneWidget);
    expect(find.text('꽃다발을 서버에 보관했어요'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('로그아웃'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃').last);
    await tester.pumpAndSettle();
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(account.signedIn, isFalse);
  });
}
