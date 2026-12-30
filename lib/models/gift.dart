import 'dart:convert';

import 'bouquet.dart';
import 'catalog.dart';

/// 웹앱 주소. 선물 링크와 개인정보처리방침이 여기에 있다.
const webApp = 'https://rkeuni0i.github.io/flower_market/';
final privacyPage = Uri.parse('${webApp}privacy.html');

/// 받는 사람에게 보내는 꽃다발과 메시지. 서버 없이 링크 안에 모두 담는다.
class Gift {
  const Gift({
    required this.bouquet,
    this.to = '',
    this.from = '',
    this.message = '',
  });

  /// [Bouquet.toJson]의 결과.
  final Map<String, Object?> bouquet;
  final String to;
  final String from;
  final String message;

  static const _site = webApp;
  static const route = '/gift/';

  String get link => '$_site#$route${encode()}';

  /// 카카오톡 메시지의 크기 한도에 들도록 짧게 적는다.
  ///
  /// 꽃 이름은 한 번씩만 적고, 줄기 하나를 여섯 글자로 줄인다.
  /// 차례대로 꽃 번호, 꽂은 순서와 뒤집힘, x 두 글자, y 두 글자다.
  String encode() {
    final stems = [
      for (final raw in bouquet['stems']! as List)
        if (raw case {
          'order': final int order,
          'flower': final String flower,
          'x': final num x,
          'y': final num y,
          'flipped': final bool flipped,
        })
          (order, flower, x, y, flipped),
    ];
    final kinds = {for (final s in stems) s.$2}.toList();
    final orders = [for (final s in stems) s.$1]..sort();
    final packed = StringBuffer();
    for (final (order, flower, x, y, flipped) in stems) {
      final left = (x.clamp(0, 1) * 1000).round();
      final top = (y.clamp(0, sceneHeight) * 1000).round();
      for (final n in [
        kinds.indexOf(flower),
        orders.indexOf(order) * 2 + (flipped ? 1 : 0),
        left ~/ 64,
        left % 64,
        top ~/ 64,
        top % 64,
      ]) {
        packed.write(_digits[n]);
      }
    }
    final data = [
      2,
      bouquet['size'],
      bouquet['wrap'],
      bouquet['ribbon'],
      kinds.join(','),
      '$packed',
      to,
      from,
      message,
    ];
    return base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');
  }

  static const _digits =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

  /// 잘리거나 고쳐진 링크라면 null을 돌려준다.
  static Gift? decode(String code) {
    try {
      final data = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(code))),
      ) as List;
      return switch (data) {
        [
          2,
          final String size,
          final String wrap,
          final String ribbon,
          final String kinds,
          final String stems,
          final String to,
          final String from,
          final String message,
        ] =>
          _read(size, wrap, ribbon, _unpack(kinds, stems), to, from, message),
        // 예전에 보낸 링크.
        [
          1,
          final String size,
          final String wrap,
          final String ribbon,
          final String stems,
          final String to,
          final String from,
          final String message,
        ] =>
          _read(
            size,
            wrap,
            ribbon,
            [
              for (final s in stems.split(';'))
                if (s.split(',') case [
                  final flower,
                  final order,
                  final x,
                  final y,
                  final flipped,
                ])
                  (
                    int.parse(order),
                    flower,
                    int.parse(x),
                    int.parse(y),
                    flipped == '1',
                  ),
            ],
            to,
            from,
            message,
          ),
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  static List<_PackedStem> _unpack(String kinds, String packed) {
    if (packed.length % 6 != 0) throw const FormatException('줄기가 잘렸다');
    final names = kinds.split(',');
    final n = [for (final c in packed.split('')) _digits.indexOf(c)];
    if (n.contains(-1)) throw const FormatException('모르는 글자');
    return [
      for (var i = 0; i < n.length; i += 6)
        (
          n[i + 1] ~/ 2,
          names[n[i]],
          n[i + 2] * 64 + n[i + 3],
          n[i + 4] * 64 + n[i + 5],
          n[i + 1].isOdd,
        ),
    ];
  }

  static Gift? _read(
    String size,
    String wrap,
    String ribbon,
    List<_PackedStem> stems,
    String to,
    String from,
    String message,
  ) {
    final json = <String, Object?>{
      'version': 2,
      'size': size,
      'wrap': wrap,
      'ribbon': ribbon,
      'stems': [
        for (final (i, (order, flower, x, y, flipped)) in stems.indexed)
          <String, Object?>{
            'order': order,
            'flower': flower,
            'slot': i,
            'x': (x / 1000).clamp(0.0, 1.0),
            'y': (y / 1000).clamp(0.0, sceneHeight),
            'flipped': flipped,
            'moved': true,
          },
      ],
    };
    final check = Bouquet()..load(json);
    if (check.stems.isEmpty) return null;
    return Gift(bouquet: json, to: to, from: from, message: message);
  }
}

/// 꽂은 순서, 꽃, 천 배 한 x와 y, 뒤집힘.
typedef _PackedStem = (int order, String flower, int x, int y, bool flipped);

/// 꽃다발에 든 꽃을 한 번씩만 돌려준다.
List<Flower> kindsIn(Bouquet bouquet) => [
  for (final f in flowers)
    if (bouquet.countOf(f) > 0) f,
];
