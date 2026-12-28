// 앱의 꽃과 재료 목록으로 서버용 SQL을 만든다: flutter test tool/catalog_sql.dart
import 'dart:io';

import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/models/flower_info.dart';
import 'package:flower_market/models/market.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => test('catalog.sql', () {
  String row(
    String key,
    String name,
    String kind, [
    String rest = 'null, null, null',
  ]) => "  ('$key', '$name', '$kind', $rest)";
  final rows = [
    for (final f in flowers)
      row(
        flowerKey(f),
        f.name,
        f.kind.name,
        "'${f.info.tone.name}', '${f.info.form.name}', null",
      ),
    for (final w in wrapStyles) row(wrapKey(w), w.name, 'wrap'),
    for (final r in ribbonStyles) row(ribbonKey(r), r.name, 'ribbon'),
    for (final s in BouquetSize.values)
      row(laborKey(s), s.label, 'labor', 'null, null, ${s.maxStems}'),
  ];
  File('supabase/migrations/20261228000003_catalog.sql').writeAsStringSync(
    '-- tool/catalog_sql.dart가 만든 파일. 손으로 고치지 않는다.\n'
    'insert into public.catalog (key, name, kind, tone, form, max_stems) values\n'
    '${rows.join(',\n')};\n',
  );
});
