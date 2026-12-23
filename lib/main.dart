import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/design_store.dart';
import 'data/market_store.dart';
import 'models/gift.dart';
import 'screens/gift_screen.dart';
import 'screens/home_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      ('Pretendard', 'OFL'),
      ('WindSong', 'WindSong-OFL'),
    ]) {
      final text = await rootBundle.loadString('assets/fonts/$file.txt');
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
  final (store, market) = await (DesignStore.open(), MarketStore.open()).wait;
  runApp(FlowerMarketApp(store: store, market: market));
}

class FlowerMarketApp extends StatelessWidget {
  const FlowerMarketApp({super.key, required this.store, required this.market});

  final DesignStore store;
  final MarketStore market;

  Route<void> _home({Future<void>? openDraftAfter}) => MaterialPageRoute(
    settings: const RouteSettings(name: '/'),
    builder: (_) =>
        HomeShell(store: store, market: market, openDraftAfter: openDraftAfter),
  );

  /// 선물 링크(`/gift/…`)가 아니면 null이다.
  static Route<void>? _gift(String? name) {
    if (name == null || !name.startsWith(Gift.route)) return null;
    final gift = Gift.decode(name.substring(Gift.route.length));
    return MaterialPageRoute(
      settings: RouteSettings(name: name),
      builder: (_) => GiftScreen(gift: gift),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '꽃다발 만들기',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      onGenerateInitialRoutes: (name) {
        final gift = _gift(name);
        return [_home(openDraftAfter: gift?.popped), ?gift];
      },
      onGenerateRoute: (settings) => _gift(settings.name) ?? _home(),
    );
  }
}
