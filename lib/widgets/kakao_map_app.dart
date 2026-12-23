import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/gift.dart';
import 'map_link.dart';

/// 빌드할 때 --dart-define으로 넣는다. 없으면 다른 지도를 쓴다.
const _key = String.fromEnvironment('KAKAO_JS_KEY');
const kakaoMapReady = _key != '';

/// 휴대폰 앱에서는 웹앱과 같은 지도 코드를 웹뷰에서 돌린다.
class KakaoMap extends StatefulWidget {
  const KakaoMap({super.key, required this.link});

  final MapLink link;

  @override
  State<KakaoMap> createState() => _KakaoMapState();
}

class _KakaoMapState extends State<KakaoMap> {
  /// 웹뷰가 없는 기기에서는 null이고, 다른 지도로 바뀐다.
  final _web = WebViewPlatform.instance == null ? null : WebViewController();

  @override
  void initState() {
    super.initState();
    final web = _web;
    web == null
        ? WidgetsBinding.instance.addPostFrameCallback((_) => _fail())
        : _open(web);
  }

  @override
  void dispose() {
    widget.link.detach();
    super.dispose();
  }

  void _fail() {
    if (mounted) widget.link.receive('{"type":"error"}');
  }

  Future<void> _open(WebViewController web) async {
    try {
      final code = await rootBundle.loadString('web/kakao_map.js');
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.addJavaScriptChannel(
        'App',
        onMessageReceived: (m) {
          if (mounted) widget.link.receive(m.message);
        },
      );
      await web.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (!mounted) return;
            widget.link.attach(
              (json) => web.runJavaScript('view.send(${jsonEncode(json)})'),
            );
          },
          // 지도 안의 링크를 눌러도 지도가 다른 페이지로 바뀌지 않게 한다.
          onNavigationRequest: (r) => !r.isMainFrame || r.url == webApp
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      );
      // 카카오에 등록한 주소에서 연 것으로 해야 키가 통한다.
      await web.loadHtmlString('''
<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
<style>html,body,#map{margin:0;width:100%;height:100%;overflow:hidden}</style></head>
<body><div id="map"></div><script>$code</script>
<script>const view = flowerMap(document.getElementById('map'), ${jsonEncode(_key)}, (m) => App.postMessage(m));</script>
</body></html>''', baseUrl: webApp);
    } on Object catch (e) {
      debugPrint('카카오맵을 열지 못함: $e');
      _fail();
    }
  }

  @override
  Widget build(BuildContext context) => switch (_web) {
    null => const SizedBox.expand(),
    final web => WebViewWidget(
      controller: web,
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    ),
  };
}
