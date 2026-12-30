import 'dart:convert';

import 'bouquet.dart';
import 'catalog.dart';
import 'flower_info.dart';

/// 앱을 받지 않고 선물 링크를 여는 web/gift.js가 쓰는 값.
String giftPageData() {
  final data = {
    'sizes': {
      for (final s in BouquetSize.values) s.name: [s.scale, s.maxStems],
    },
    'flowers': {
      for (final f in flowers)
        f.id: {
          'name': f.name,
          'meaning': ?f.info.meaning,
          'width': f.bloom * 1.18 / f.art.headWidth,
          'aspect': f.art.aspect,
          'headX': f.art.headX,
          'headY': f.art.headY,
          'baseX': f.art.baseX,
        },
    },
    'wraps': {
      for (final w in wrapStyles)
        w.id: {
          'scene':
              '#${(w.scene.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
          'waist': [w.art.waistX, w.art.waistY, w.art.waistWidth],
        },
    },
    'ribbons': {
      for (final r in ribbonStyles)
        r.id: [r.art.aspect, r.art.knotX, r.art.knotY, r.art.waistScale],
    },
    'height': sceneHeight,
    'wrapRect': [wrapRect.left, wrapRect.top, wrapRect.width, wrapRect.height],
    'tie': [tiePoint.dx, tiePoint.dy],
    'careTips': careTips,
    'lilyWarning': lilyWarning,
  };
  return '// lib/models/gift_page.dart로 만든다. 직접 고치지 말고 flutter test tool/gift_data.dart를 돌린다.\n'
      'window.giftData = ${const JsonEncoder.withIndent(' ').convert(data)};\n';
}
