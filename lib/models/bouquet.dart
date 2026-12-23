import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'catalog.dart';

/// 꽃다발에 꽂힌 한 송이.
///
/// [position]은 꽃송이 중심이고, 그림 너비를 1로 본 좌표다.
@immutable
class Stem {
  const Stem({
    required this.id,
    required this.flower,
    required this.slot,
    required this.position,
    required this.flipped,
    this.moved = false,
  });

  final int id;
  final Flower flower;

  /// 자동 배치에서 차지하는 자리 번호. 꽃과 소재를 따로 센다.
  final int slot;
  final Offset position;
  final bool flipped;

  /// 사용자가 직접 옮긴 꽃은 자동 배치를 다시 해도 자리를 유지한다.
  final bool moved;

  Stem copyWith({int? slot, Offset? position, bool? flipped, bool? moved}) =>
      Stem(
        id: id,
        flower: flower,
        slot: slot ?? this.slot,
        position: position ?? this.position,
        flipped: flipped ?? this.flipped,
        moved: moved ?? this.moved,
      );
}

/// 그림의 세로 길이. 가로는 1이다.
const sceneHeight = 1.21;

/// 그림 안에서 포장지 사진이 놓이는 자리(원본 895×1120).
const wrapRect = Rect.fromLTWH(0.1, 0.189, 0.8, 0.8 * 1120 / 895);

/// 모든 줄기가 모이는 지점.
const tiePoint = Offset(0.5, 0.88);

const _reach = Rect.fromLTRB(0.05, 0.06, 0.95, 0.68);

/// (기울기, 줄기 길이). 앞쪽 가운데부터 바깥과 위로 채운다.
const _flowerSlots = <(double, double)>[
  (4, .42),
  (-21, .50),
  (25, .51),
  (-4, .61),
  (-37, .58),
  (14, .69),
  (39, .60),
  (-19, .68),
  (10, .53),
  (30, .65),
  (-30, .66),
  (-9, .78),
  (-29, .47),
  (31, .47),
  (3, .80),
  (-49, .55),
  (50, .55),
  (-11, .52),
  (22, .60),
  (-41, .63),
];
const _foliageSlots = <(double, double)>[
  (-27, .74),
  (34, .70),
  (9, .84),
  (-47, .60),
  (49, .58),
  (-10, .84),
  (22, .79),
  (-37, .69),
  (42, .66),
  (-2, .86),
];

/// 줄기 끝이 포장지 앞자락 뒤에 숨는 범위 안으로 위치를 맞춘다.
Offset _clampHead(Flower flower, Offset at) {
  final p = Offset(
    at.dx.clamp(_reach.left, _reach.right),
    at.dy.clamp(_reach.top, _reach.bottom),
  );
  final longest = StemPose.lengthOf(flower) + 0.16;
  final fromTie = p - tiePoint;
  return fromTie.distance <= longest
      ? p
      : tiePoint + fromTie * (longest / fromTie.distance);
}

Offset slotPosition(Flower flower, int slot) {
  final slots = flower.kind == FlowerKind.flower ? _flowerSlots : _foliageSlots;
  final (degrees, length) = slots[slot % slots.length];
  // 소재만 열 송이를 넘기면 겹치지 않게 조금 비튼다.
  final lap = slot ~/ slots.length;
  final angle = (degrees + lap * 6) * math.pi / 180;
  return _clampHead(
    flower,
    tiePoint +
        Offset(math.sin(angle), -math.cos(angle)) * (length - lap * 0.07),
  );
}

/// 사진 한 장을 줄기가 묶는 지점을 향하도록 놓는 방법.
class StemPose {
  StemPose(Stem stem)
    : size = _sizeOf(stem.flower),
      flipped = stem.flipped,
      position = stem.position {
    final art = stem.flower.art;
    final headX = flipped ? 1 - art.headX : art.headX;
    final baseX = flipped ? 1 - art.baseX : art.baseX;
    head = Offset(headX * size.width, art.headY * size.height);
    final natural = Offset(baseX * size.width, size.height) - head;
    angle = (tiePoint - position).direction - natural.direction;
    bloom = Size(art.headWidth * size.width, art.headHeight * size.height);
  }

  static Size _sizeOf(Flower flower) {
    final width = flower.bloom * 1.18 / flower.art.headWidth;
    return Size(width, width / flower.art.aspect);
  }

  /// 꽃송이 중심부터 줄기 끝까지의 길이.
  static double lengthOf(Flower flower) {
    final size = _sizeOf(flower);
    final art = flower.art;
    return Offset(
      (art.baseX - art.headX) * size.width,
      (1 - art.headY) * size.height,
    ).distance;
  }

  final Size size;
  final bool flipped;
  final Offset position;

  /// 사진 안에서 꽃송이 중심의 위치.
  late final Offset head;
  late final Size bloom;
  late final double angle;
}

typedef _Snapshot = ({
  BouquetSize size,
  WrapStyle wrap,
  RibbonStyle ribbon,
  List<Stem> stems,
});

typedef BouquetLine = ({String name, int count, int price});

class Bouquet extends ChangeNotifier {
  BouquetSize _size = BouquetSize.medium;
  WrapStyle _wrap = wrapStyles.first;
  RibbonStyle _ribbon = _ribbonOf(wrapStyles.first);

  /// 그리는 순서. 뒤에 있을수록 앞에 보인다.
  List<Stem> _stems = const [];
  int _nextId = 0;
  int? _selectedId;
  int? _budget;

  /// 되돌리기용 이전 상태. 최근 것이 뒤에 있다.
  final _history = <_Snapshot>[];
  static const _maxHistory = 50;

  static RibbonStyle _ribbonOf(WrapStyle wrap) =>
      byId(ribbonStyles, (r) => r.id, wrap.ribbonId);

  BouquetSize get size => _size;
  WrapStyle get wrap => _wrap;
  RibbonStyle get ribbon => _ribbon;
  List<Stem> get stems => List.unmodifiable(_stems);
  int? get selectedId => _selectedId;
  bool get isFull => _stems.length >= _size.maxStems;

  bool get canUndo => _history.isNotEmpty;

  /// 고객이 정한 예산(원). 정하지 않았으면 null이다.
  int? get budget => _budget;

  /// 예산에서 남은 금액. 넘었으면 음수다.
  int? get budgetLeft => _budget == null ? null : _budget! - totalPrice;

  void setBudget(int? won) {
    _budget = won;
    notifyListeners();
  }

  void _remember() {
    _history.add((size: _size, wrap: _wrap, ribbon: _ribbon, stems: _stems));
    if (_history.length > _maxHistory) _history.removeAt(0);
  }

  void forgetHistory() => _history.clear();

  void undo() {
    if (_history.isEmpty) return;
    final last = _history.removeLast();
    _size = last.size;
    _wrap = last.wrap;
    _ribbon = last.ribbon;
    _stems = last.stems;
    _selectedId = null;
    notifyListeners();
  }

  int countOf(Flower flower) =>
      _stems.where((s) => s.flower.id == flower.id).length;

  int get flowerPrice => _stems.fold(0, (sum, s) => sum + s.flower.price);

  /// 꽃이 없으면 포장비와 제작비도 매기지 않는다.
  int get totalPrice => _stems.isEmpty
      ? 0
      : flowerPrice + _wrap.price + _ribbon.price + _size.laborPrice;

  /// 꽃 종류별 송이 수와 금액. 먼저 꽂은 꽃부터 나온다.
  List<BouquetLine> get flowerLines {
    final byAge = [..._stems]..sort((a, b) => a.id.compareTo(b.id));
    final counts = <Flower, int>{};
    for (final s in byAge) {
      counts[s.flower] = (counts[s.flower] ?? 0) + 1;
    }
    return [
      for (final MapEntry(key: f, value: n) in counts.entries)
        (name: f.name, count: n, price: n * f.price),
    ];
  }

  /// 자리가 없으면 false를 돌려준다.
  bool add(Flower flower) {
    if (isFull) return false;
    _remember();
    final used = {
      for (final s in _stems)
        if (s.flower.kind == flower.kind) s.slot,
    };
    var slot = 0;
    while (used.contains(slot)) {
      slot++;
    }
    final stem = _place(
      Stem(
        id: _nextId++,
        flower: flower,
        slot: slot,
        position: Offset.zero,
        flipped: false,
      ),
      slot,
    );
    final index = _stems.indexWhere((s) => !s.moved && _isBehind(stem, s));
    _stems = [..._stems]..insert(index < 0 ? _stems.length : index, stem);
    _selectedId = null;
    notifyListeners();
    return true;
  }

  static Stem _place(Stem stem, int slot) {
    final position = slotPosition(stem.flower, slot);
    final lean = stem.flower.lean;
    // 기운 꽃은 바깥을 바라보게 한다.
    final left = position.dx < tiePoint.dx;
    return stem.copyWith(
      slot: slot,
      position: position,
      flipped: lean == 0 ? slot.isOdd : left == (lean > 0),
      moved: false,
    );
  }

  /// 소재는 꽃 뒤에, 위쪽 꽃은 아래쪽 꽃 뒤에 둔다.
  static bool _isBehind(Stem a, Stem b) => a.flower.kind != b.flower.kind
      ? a.flower.kind == FlowerKind.foliage
      : a.position.dy < b.position.dy;

  /// 해당 꽃 중 가장 최근에 추가한 송이를 뺀다.
  void removeLatest(Flower flower) {
    Stem? latest;
    for (final s in _stems) {
      if (s.flower.id == flower.id && (latest == null || s.id > latest.id)) {
        latest = s;
      }
    }
    if (latest != null) remove(latest.id);
  }

  void remove(int id) {
    _remember();
    _stems = _stems.where((s) => s.id != id).toList();
    if (_selectedId == id) _selectedId = null;
    notifyListeners();
  }

  void select(int? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  /// 끌기를 시작할 때 부른다.
  void bringToFront(int id) {
    _remember();
    final stem = _stems.firstWhere((s) => s.id == id);
    _stems = [..._stems.where((s) => s.id != id), stem];
    _selectedId = id;
    notifyListeners();
  }

  void moveBy(int id, Offset delta) {
    _stems = [
      for (final s in _stems)
        if (s.id == id)
          s.copyWith(
            position: _clampHead(s.flower, s.position + delta),
            moved: true,
          )
        else
          s,
    ];
    notifyListeners();
  }

  /// 리본을 따로 고르지 않았다면 포장지와 어울리는 리본으로 함께 바꾼다.
  void setWrap(WrapStyle wrap) {
    if (wrap.id == _wrap.id) return;
    _remember();
    if (_ribbon.id == _wrap.ribbonId) _ribbon = _ribbonOf(wrap);
    _wrap = wrap;
    notifyListeners();
  }

  void setRibbon(RibbonStyle ribbon) {
    if (ribbon.id == _ribbon.id) return;
    _remember();
    _ribbon = ribbon;
    notifyListeners();
  }

  /// 이미 꽂은 꽃이 새 크기에 다 들어가지 않으면 바꾸지 않는다.
  bool setSize(BouquetSize size) {
    if (_stems.length > size.maxStems) return false;
    if (size == _size) return true;
    _remember();
    _size = size;
    notifyListeners();
    return true;
  }

  /// 직접 옮긴 꽃까지 모두 자동 배치로 되돌린다.
  void arrange() {
    _remember();
    final next = {FlowerKind.flower: 0, FlowerKind.foliage: 0};
    final placed = <Stem>[];
    for (final s in [..._stems]..sort((a, b) => a.id.compareTo(b.id))) {
      final slot = next[s.flower.kind]!;
      next[s.flower.kind] = slot + 1;
      placed.add(_place(s, slot));
    }
    _stems = placed
      ..sort(
        (a, b) => _isBehind(a, b)
            ? -1
            : _isBehind(b, a)
            ? 1
            : a.id.compareTo(b.id),
      );
    _selectedId = null;
    notifyListeners();
  }

  /// 비운 뒤 되돌릴 수 있도록 이전 꽃 목록을 돌려준다.
  List<Stem> clear() {
    _remember();
    final previous = _stems;
    _stems = const [];
    _selectedId = null;
    notifyListeners();
    return previous;
  }

  void restore(List<Stem> stems) {
    if (_stems.isNotEmpty || stems.length > _size.maxStems) return;
    _remember();
    _stems = stems;
    notifyListeners();
  }

  static const _version = 2;

  /// 저장용 데이터. 같은 디자인이면 항상 같은 값이 나온다.
  Map<String, Object?> toJson() {
    final ids = [for (final s in _stems) s.id]..sort();
    return {
      'version': _version,
      'size': _size.name,
      'wrap': _wrap.id,
      'ribbon': _ribbon.id,
      'budget': ?_budget,
      'stems': [
        for (final s in _stems)
          {
            'order': ids.indexOf(s.id),
            'flower': s.flower.id,
            'slot': s.slot,
            'x': s.position.dx,
            'y': s.position.dy,
            'flipped': s.flipped,
            'moved': s.moved,
          },
      ],
    };
  }

  /// 저장한 디자인으로 바꾼다. 더 이상 팔지 않는 꽃은 건너뛴다.
  void load(Map<String, Object?> json) {
    if (json['version'] != _version) {
      throw FormatException('지원하지 않는 디자인 형식: ${json['version']}');
    }
    final size = BouquetSize.values.byName(json['size']! as String);
    final stems = <Stem>[];
    var nextId = _nextId;
    for (final raw in json['stems']! as List) {
      final data = raw as Map<String, Object?>;
      final flower = flowers.where((f) => f.id == data['flower']).firstOrNull;
      if (flower == null || stems.length >= size.maxStems) continue;
      // 열려 있던 꽃과 번호가 겹치지 않아야 새 꽃으로 그려진다.
      final id = _nextId + (data['order']! as int);
      nextId = math.max(nextId, id + 1);
      stems.add(
        Stem(
          id: id,
          flower: flower,
          slot: data['slot']! as int,
          position: Offset(
            (data['x']! as num).toDouble(),
            (data['y']! as num).toDouble(),
          ),
          flipped: data['flipped']! as bool,
          moved: data['moved']! as bool,
        ),
      );
    }
    _size = size;
    _wrap = byId(wrapStyles, (w) => w.id, json['wrap']);
    _ribbon = byId(ribbonStyles, (r) => r.id, json['ribbon']);
    _budget = json['budget'] as int?;
    _history.clear();
    _stems = stems;
    _nextId = nextId;
    _selectedId = null;
    notifyListeners();
  }
}

/// 38000 → 38,000원
String formatWon(int won) {
  final digits = won.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  return '$digits원';
}
