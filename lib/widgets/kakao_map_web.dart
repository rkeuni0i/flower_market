import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'map_link.dart';

/// 빌드할 때 --dart-define으로 넣는다. 없으면 다른 지도를 쓴다.
const _key = String.fromEnvironment('KAKAO_JS_KEY');
const kakaoMapReady = _key != '';

extension type _JsMap._(JSObject _) implements JSObject {
  external void send(String json);
  external void dispose();
}

@JS('flowerMap')
external _JsMap _flowerMap(
  web.HTMLElement element,
  String key,
  JSFunction emit,
);

class KakaoMap extends StatefulWidget {
  const KakaoMap({super.key, required this.link});

  final MapLink link;

  @override
  State<KakaoMap> createState() => _KakaoMapState();
}

class _KakaoMapState extends State<KakaoMap> {
  _JsMap? _map;

  @override
  void dispose() {
    widget.link.detach();
    _map?.dispose();
    super.dispose();
  }

  void _created(Object element) {
    final box = element as web.HTMLElement;
    box.style
      ..width = '100%'
      ..height = '100%';
    final map = _flowerMap(
      box,
      _key,
      ((String json) {
        if (mounted) widget.link.receive(json);
      }).toJS,
    );
    _map = map;
    // JS 함수는 이름만 넘길 수 없어 한 번 감싼다.
    widget.link.attach((json) => map.send(json));
  }

  @override
  Widget build(BuildContext context) =>
      HtmlElementView.fromTagName(tagName: 'div', onElementCreated: _created);
}
