import 'dart:js_interop';

import 'package:flutter/foundation.dart';

import '../models/gift.dart';

/// 빌드할 때 --dart-define으로 넣는다. 없으면 공유 창만 쓴다.
const _key = String.fromEnvironment('KAKAO_SHARE_KEY');

const Future<void> Function(String title, String link)? kakaoShare = _key == ''
    ? null
    : _send;

@JS('kakaoShare.load')
external JSPromise<JSAny?> _load(String key);

@JS('kakaoShare.send')
external JSPromise<JSAny?> _sendJs(
  String key,
  String title,
  String link,
  String image,
);

Future<void> _send(String title, String link) =>
    _sendJs(_key, title, link, '${webApp}icons/Icon-512.png').toDart;

/// 누르자마자 카카오톡이 열리도록 미리 받아 둔다.
Future<void> prepareKakaoShare() async {
  if (_key == '') return;
  try {
    await _load(_key).toDart;
  } on Object catch (e) {
    // 보낼 때 다시 받는다.
    debugPrint('카카오톡 공유 준비 실패: $e');
  }
}
