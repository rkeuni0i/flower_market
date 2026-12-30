import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_store.dart';
import 'market_store.dart';
import 'server.dart';

enum SyncState { working, done, failed }

/// 로그인을 다루고, 로그인한 동안 꽃다발을 서버와 맞춘다.
///
/// 화면은 늘 기기에 저장된 것을 보여 주므로 인터넷이 끊겨도 그대로 쓸 수 있다.
class Account extends ChangeNotifier {
  Account._(this._server, this._store, this._market, this._prefs);

  static const _key = 'sync';

  final Server _server;
  final DesignStore _store;
  final MarketStore _market;
  final SharedPreferences _prefs;

  late final StreamSubscription<String?> _users;
  late final AppLifecycleListener _lifecycle;

  /// 서버와 마지막으로 맞춘 꽃다발의 번호와 고친 시각. 한쪽에만 있는 꽃다발이
  /// 새로 만든 것인지, 다른 쪽에서 지운 것인지를 이것으로 가린다.
  var _seen = <String, int>{};

  SyncState _state = SyncState.done;
  SyncState get state => _state;

  /// 로그인하지 못했을 때 한 번 알린다.
  bool _failed = false;
  bool takeFailure() {
    final failed = _failed;
    _failed = false;
    return failed;
  }

  bool get signedIn => _server.userId != null;

  static Future<Account> open(
    Server server,
    DesignStore store,
    MarketStore market,
  ) async {
    final account = Account._(
      server,
      store,
      market,
      await SharedPreferences.getInstance(),
    );
    store.addListener(account._onStore);
    account._users = server.users.listen(
      (_) => account._onUser(),
      onError: (Object e) {
        debugPrint('로그인 실패: $e');
        account._failed = true;
        account.notifyListeners();
      },
    );
    account._lifecycle = AppLifecycleListener(onResume: account.sync);
    return account;
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    unawaited(_users.cancel());
    _lifecycle.dispose();
    super.dispose();
  }

  Future<bool> _try(Future<void> Function() job) async {
    try {
      await job();
      return true;
    } on Object catch (e) {
      debugPrint('서버 요청 실패: $e');
      return false;
    }
  }

  Future<bool> signIn() => _try(_server.signIn);

  /// 서버에 보관된 꽃다발은 이 기기에서 치우고, 아직 올리지 못한 것은 남긴다.
  Future<bool> signOut() async {
    await sync();
    final kept = {..._seen};
    if (!await _try(_server.signOut)) return false;
    await _clearSynced(kept);
    return true;
  }

  Future<bool> leave() async {
    if (!await _try(_server.leave)) return false;
    // 서버의 것은 사라졌으니 이 기기의 꽃다발은 남긴다.
    await _forget();
    return true;
  }

  Future<bool> setNickname(String name) =>
      _try(() => _server.setNickname(name));

  void _onUser() {
    notifyListeners();
    if (!signedIn) return;
    unawaited(
      _try(() async {
        final name = await _server.nickname();
        if (name.isNotEmpty && name != _market.nickname) {
          await _market.setNickname(name);
        }
      }),
    );
    unawaited(sync());
  }

  void _onStore() {
    if (!_applying) unawaited(sync());
  }

  bool _applying = false;
  bool _again = false;
  Future<void>? _running;

  /// 양쪽을 맞춘다. 맞추는 동안 또 바뀌면 끝난 뒤 한 번 더 한다.
  Future<void> sync() {
    if (!signedIn) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    _set(SyncState.working);
    var ok = true;
    do {
      _again = false;
      ok = await _try(_merge);
    } while (_again && ok && signedIn);
    _set(ok ? SyncState.done : SyncState.failed);
  }

  void _set(SyncState state) {
    if (_state == state) return;
    _state = state;
    notifyListeners();
  }

  static int _ms(Design d) => d.updatedAt.millisecondsSinceEpoch;

  Future<void> _merge() async {
    final user = _server.userId!;
    await _loadSeen(user);
    final remote = {for (final r in await _server.designs()) r.id: r.design};
    if (_server.userId != user) return;
    try {
      for (final id in {...remote.keys, for (final d in _store.designs) d.id}) {
        // 기다리는 사이 다른 사람으로 바뀌었으면 멈춘다.
        if (_server.userId != user) return;
        await _mergeOne(id, remote.containsKey(id), remote[id]);
      }
      _seen.removeWhere(
        (id, _) => !remote.containsKey(id) && _store.byId(id) == null,
      );
    } finally {
      await _saveSeen(user);
    }
  }

  Future<void> _mergeOne(String id, bool onServer, Design? theirs) async {
    if (onServer && theirs == null) return;
    final mine = _store.byId(id);
    final seen = _seen[id];
    if (theirs == null) {
      if (mine == null) return;
      if (seen != null && _ms(mine) <= seen) {
        // 다른 기기에서 지웠다.
        await _apply(() => _store.delete(id));
        _seen.remove(id);
      } else {
        await _server.addDesign(mine);
        _seen[id] = _ms(mine);
      }
    } else if (mine == null) {
      if (seen != null && _ms(theirs) <= seen && !_store.isBroken(id)) {
        // 이 기기에서 지웠다.
        await _server.deleteDesign(id);
        _seen.remove(id);
      } else {
        await _apply(() => _store.save(theirs));
        _seen[id] = _ms(theirs);
      }
    } else if (_ms(mine) > _ms(theirs)) {
      await _server.updateDesign(mine);
      _seen[id] = _ms(mine);
    } else {
      if (_ms(mine) < _ms(theirs)) await _apply(() => _store.save(theirs));
      _seen[id] = _ms(theirs);
    }
  }

  /// 서버에서 온 변화를 기기에 적는다. 이것 때문에 다시 맞추지는 않는다.
  Future<void> _apply(Future<bool> Function() job) async {
    _applying = true;
    try {
      if (!await job()) throw StateError('기기에 저장하지 못함');
    } finally {
      _applying = false;
    }
  }

  Future<void> _loadSeen(String user) async {
    _seen = {};
    final text = _prefs.getString(_key);
    if (text == null) return;
    final j = jsonDecode(text) as Map<String, Object?>;
    final seen = (j['seen']! as Map<String, Object?>).cast<String, int>();
    if (j['user'] == user) {
      _seen = seen;
    } else {
      // 로그아웃하지 않고 사람이 바뀌었다. 앞사람의 꽃다발을 넘겨주지 않는다.
      await _clearSynced(seen);
    }
  }

  Future<void> _saveSeen(String user) =>
      _prefs.setString(_key, jsonEncode({'user': user, 'seen': _seen}));

  Future<void> _clearSynced(Map<String, int> seen) async {
    for (final MapEntry(key: id, value: at) in seen.entries) {
      final design = _store.byId(id);
      if (design == null || _ms(design) > at) continue;
      if (_store.draft?.designId == id) await _store.clearDraft();
      await _apply(() => _store.delete(id));
    }
    await _forget();
  }

  Future<void> _forget() async {
    _seen = {};
    await _prefs.remove(_key);
  }
}
