import 'package:material_ui/material_ui.dart';

import 'map_link.dart';

/// 웹이 아닌 곳에서는 아직 카카오맵을 쓰지 않는다.
const kakaoMapReady = false;

class KakaoMap extends StatelessWidget {
  const KakaoMap({super.key, required this.link});

  final MapLink link;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
