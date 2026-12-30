// 가벼운 선물 화면이 쓸 값을 만든다: flutter test tool/gift_data.dart
import 'dart:io';

import 'package:flower_market/models/gift_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => test(
  'web/gift_data.js를 만든다',
  () => File('web/gift_data.js').writeAsStringSync(giftPageData()),
);
