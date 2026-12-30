import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bouquet.dart';

/// 서버와 함께 쓰는 번호(UUID v4).
String newDesignId() {
  final random = Random.secure();
  final b = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final hex = [for (final v in b) v.toRadixString(16).padLeft(2, '0')].join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// 이름을 붙여 저장한 꽃다발.
@immutable
class Design {
  const Design({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.bouquet,
  });

  factory Design.create(String name, Bouquet bouquet) {
    final now = DateTime.now();
    return Design(
      id: newDesignId(),
      name: name,
      updatedAt: now,
      bouquet: bouquet.toJson(),
    );
  }

  factory Design.fromJson(String id, Map<String, Object?> json) {
    final bouquet = json['bouquet']! as Map<String, Object?>;
    // 열 수 없는 데이터라면 목록에 넣기 전에 여기서 걸러진다.
    Bouquet()
      ..load(bouquet)
      ..dispose();
    return Design(
      id: id,
      name: json['name']! as String,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(json['updatedAt']! as int),
      bouquet: bouquet,
    );
  }

  final String id;
  final String name;
  final DateTime updatedAt;

  /// [Bouquet.toJson]의 결과.
  final Map<String, Object?> bouquet;

  bool matches(Bouquet other) =>
      jsonEncode(bouquet) == jsonEncode(other.toJson());

  Design withId(String id) =>
      Design(id: id, name: name, updatedAt: updatedAt, bouquet: bouquet);

  /// 목록의 순서는 지키면서, 서버가 바뀐 것을 알 수 있게 시각을 조금만 옮긴다.
  Design renamed(String name) => Design(
    id: id,
    name: name,
    updatedAt: updatedAt.add(const Duration(milliseconds: 1)),
    bouquet: bouquet,
  );

  Design withBouquet(Bouquet bouquet) => Design(
    id: id,
    name: name,
    updatedAt: DateTime.now(),
    bouquet: bouquet.toJson(),
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'bouquet': bouquet,
  };
}

typedef Draft = ({
  String? designId,
  Map<String, Object?> bouquet,
  String? shopId,
});

/// 기기 안에 꽃다발을 저장한다. 디자인마다 따로 저장해서
/// 하나가 손상돼도 나머지는 열 수 있다.
class DesignStore extends ChangeNotifier {
  DesignStore._(this._prefs);

  static const _prefix = 'design.';
  static const _draftKey = 'draft';

  final SharedPreferences _prefs;
  final _designs = <String, Design>{};

  /// 앱을 떠날 때 만들고 있던 꽃다발.
  Draft? draft;

  static Future<DesignStore> open() async {
    final store = DesignStore._(await SharedPreferences.getInstance());
    for (final key in store._prefs.getKeys()) {
      if (!key.startsWith(_prefix)) continue;
      final id = key.substring(_prefix.length);
      final design = store._read(key, (json) => Design.fromJson(id, json));
      if (design != null) store._designs[id] = design;
    }
    store.draft = store._read(_draftKey, (json) {
      final bouquet = json['bouquet']! as Map<String, Object?>;
      Bouquet()
        ..load(bouquet)
        ..dispose();
      return (
        designId: json['designId'] as String?,
        bouquet: bouquet,
        shopId: json['shopId'] as String?,
      );
    });
    await store._renumber();
    return store;
  }

  /// 예전에 시각으로 붙인 번호를 서버에서도 쓸 수 있는 번호로 바꾼다.
  Future<void> _renumber() async {
    for (final old in _designs.values.toList()) {
      if (_uuid.hasMatch(old.id)) continue;
      final design = old.withId(newDesignId());
      if (!await save(design)) return;
      if (draft case (designId: final id, :final bouquet, :final shopId)
          when id == old.id) {
        await saveDraft(design.id, bouquetFrom(bouquet), shopId: shopId);
      }
      await delete(old.id);
    }
  }

  static Bouquet bouquetFrom(Map<String, Object?> json) =>
      Bouquet()..load(json);

  T? _read<T>(String key, T Function(Map<String, Object?>) parse) {
    try {
      final text = _prefs.getString(key);
      return text == null
          ? null
          : parse(jsonDecode(text) as Map<String, Object?>);
    } on Object catch (e) {
      // 형식이 다르면 TypeError도 나온다. 원본은 지우지 않고 건너뛴다.
      debugPrint('저장된 데이터를 읽지 못함($key): $e');
      return null;
    }
  }

  /// 최근에 고친 순서.
  List<Design> get designs =>
      _designs.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Design? byId(String? id) => _designs[id];

  /// 저장되어 있지만 손상되어 열 수 없는지.
  bool isBroken(String id) =>
      !_designs.containsKey(id) && _prefs.containsKey('$_prefix$id');

  String suggestName() {
    final names = {for (final d in _designs.values) d.name};
    var n = 1;
    while (names.contains('꽃다발 $n')) {
      n++;
    }
    return '꽃다발 $n';
  }

  /// 기기에 저장하지 못하면 false를 돌려준다.
  Future<bool> save(Design design) async {
    if (!await _write('$_prefix${design.id}', design.toJson())) return false;
    _designs[design.id] = design;
    notifyListeners();
    return true;
  }

  Future<bool> delete(String id) async {
    try {
      if (!await _prefs.remove('$_prefix$id')) return false;
    } on Object catch (e) {
      debugPrint('삭제 실패: $e');
      return false;
    }
    _designs.remove(id);
    notifyListeners();
    return true;
  }

  Future<bool> saveDraft(String? designId, Bouquet bouquet, {String? shopId}) {
    draft = (designId: designId, bouquet: bouquet.toJson(), shopId: shopId);
    return _write(_draftKey, {
      'designId': designId,
      'bouquet': draft!.bouquet,
      'shopId': ?shopId,
    });
  }

  Future<void> clearDraft() async {
    draft = null;
    try {
      await _prefs.remove(_draftKey);
    } on Object catch (e) {
      debugPrint('임시 저장 삭제 실패: $e');
    }
  }

  Future<bool> _write(String key, Map<String, Object?> json) async {
    try {
      return await _prefs.setString(key, jsonEncode(json));
    } on Object catch (e) {
      debugPrint('저장 실패($key): $e');
      return false;
    }
  }
}
