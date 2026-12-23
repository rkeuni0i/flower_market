import 'dart:convert';

/// 카카오맵과 주고받는 통로. 지도가 붙기 전에 보낸 말은 모아 두었다가 전한다.
class MapLink {
  MapLink(this.onEvent);

  final void Function(String type, Map<String, Object?> data) onEvent;
  void Function(String json)? _out;
  final _waiting = <String>[];

  void send(String type, [Map<String, Object?> data = const {}]) {
    final json = jsonEncode({'type': type, ...data});
    final out = _out;
    out == null ? _waiting.add(json) : out(json);
  }

  void attach(void Function(String json) out) {
    _out = out;
    _waiting
      ..forEach(out)
      ..clear();
  }

  void detach() => _out = null;

  void receive(String json) {
    final data = jsonDecode(json) as Map<String, Object?>;
    onEvent(data['type']! as String, data);
  }
}
