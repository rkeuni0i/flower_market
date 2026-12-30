import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'design_store.dart';

/// 서버에 있는 꽃다발 하나. 이 앱이 열 수 없는 형식이면 [design]이 null이다.
typedef RemoteDesign = ({String id, Design? design});

/// 앱이 서버에 부탁하는 일. 실패하면 예외를 던진다.
abstract interface class Server {
  /// 로그인한 사람. 로그인하지 않았으면 null이다.
  String? get userId;

  /// 로그인하거나 로그아웃할 때마다 알린다. 로그인에 실패하면 오류가 온다.
  Stream<String?> get users;

  Future<void> signIn();
  Future<void> signOut();

  /// 회원 정보와 서버에 있는 것을 모두 지운다.
  Future<void> leave();

  Future<String> nickname();
  Future<void> setNickname(String name);

  Future<List<RemoteDesign>> designs();
  Future<void> addDesign(Design design);
  Future<void> updateDesign(Design design);
  Future<void> deleteDesign(String id);
}

/// 데이터베이스의 규칙은 supabase/README.md에 있다.
class SupabaseServer implements Server {
  SupabaseServer._(this._client);

  static const _url = 'https://wiuzazxkectqhmuwmpdy.supabase.co';

  /// 앱에 넣어 공개하는 키. 할 수 있는 일은 데이터베이스의 권한 규칙이 막는다.
  static const _publicKey = 'sb_publishable_tddkU3jl08E6kowYaVqzOg_-Jxm9-15';

  final SupabaseClient _client;

  static Future<SupabaseServer> open() async {
    await Supabase.initialize(
      url: _url,
      publishableKey: _publicKey,
      debug: false,
    );
    return SupabaseServer._(Supabase.instance.client);
  }

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Stream<String?> get users =>
      _client.auth.onAuthStateChange.map((e) => e.session?.user.id).distinct();

  @override
  Future<void> signIn() => _client.auth.signInWithOAuth(
    // 기본 카카오 연결은 이메일까지 요구해서 회원번호만 받는 연결을 따로 만들었다.
    const OAuthProvider('custom:kakao'),
    scopes: 'openid',
    // 웹은 보던 주소로 돌아온다. 스토어 앱은 돌아올 주소를 따로 정해야 한다.
    redirectTo: kIsWeb
        ? Uri.base.replace(query: '', fragment: '').toString().split('?').first
        : null,
  );

  @override
  Future<void> signOut() => _client.auth.signOut(scope: SignOutScope.local);

  @override
  Future<void> leave() async {
    await _client.rpc<void>('leave');
    await signOut();
  }

  @override
  Future<String> nickname() async {
    final account = await _client.rpc<Map<String, dynamic>>('my_account');
    return account['nickname'] as String;
  }

  @override
  Future<void> setNickname(String name) =>
      _client.from('profiles').update({'nickname': name}).eq('id', userId!);

  @override
  Future<List<RemoteDesign>> designs() async {
    final rows = await _client
        .from('designs')
        .select('id, name, bouquet, updated_at');
    return [
      for (final row in rows) (id: row['id'] as String, design: _parse(row)),
    ];
  }

  static Design? _parse(Map<String, dynamic> row) {
    try {
      return Design.fromJson(row['id'] as String, {
        'name': row['name'],
        'updatedAt': DateTime.parse(row['updated_at'] as String)
            .millisecondsSinceEpoch,
        'bouquet': row['bouquet'],
      });
    } on Object catch (e) {
      debugPrint('서버의 꽃다발을 읽지 못함: $e');
      return null;
    }
  }

  static Map<String, Object?> _row(Design d) => {
    'name': d.name,
    'bouquet': d.bouquet,
    'updated_at': d.updatedAt.toUtc().toIso8601String(),
  };

  @override
  Future<void> addDesign(Design design) =>
      _client.from('designs').insert({'id': design.id, ..._row(design)});

  @override
  Future<void> updateDesign(Design design) =>
      _client.from('designs').update(_row(design)).eq('id', design.id);

  @override
  Future<void> deleteDesign(String id) =>
      _client.from('designs').delete().eq('id', id);
}
