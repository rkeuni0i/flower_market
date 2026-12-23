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

  /// 메신저에서 잘리지 않도록 이름표 없이 짧게 적는다.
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
          '$flower,$order,${(x * 1000).round()},${(y * 1000).round()},'
              '${flipped ? 1 : 0}',
    ];
    final data = [
      1,
      bouquet['size'],
      bouquet['wrap'],
      bouquet['ribbon'],
      stems.join(';'),
      to,
      from,
      message,
    ];
    return base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');
  }

  /// 잘리거나 고쳐진 링크라면 null을 돌려준다.
  static Gift? decode(String code) {
    try {
      final data = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(code))),
      ) as List;
      if (data case [
        1,
        String size,
        String wrap,
        String ribbon,
        String stems,
        String to,
        String from,
        String message,
      ]) {
        final json = <String, Object?>{
          'version': 2,
          'size': size,
          'wrap': wrap,
          'ribbon': ribbon,
          'stems': [
            for (final (i, s) in stems.split(';').indexed)
              if (s.split(',') case [
                final flower,
                final order,
                final x,
                final y,
                final flipped,
              ])
                <String, Object?>{
                  'order': int.parse(order),
                  'flower': flower,
                  'slot': i,
                  'x': (int.parse(x) / 1000).clamp(0.0, 1.0),
                  'y': (int.parse(y) / 1000).clamp(0.0, sceneHeight),
                  'flipped': flipped == '1',
                  'moved': true,
                },
          ],
        };
        final check = Bouquet()..load(json);
        if (check.stems.isEmpty) return null;
        return Gift(bouquet: json, to: to, from: from, message: message);
      }
      return null;
    } on Object {
      return null;
    }
  }
}

/// 꽃다발에 든 꽃을 한 번씩만 돌려준다.
List<Flower> kindsIn(Bouquet bouquet) => [
  for (final f in flowers)
    if (bouquet.countOf(f) > 0) f,
];
