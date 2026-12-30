import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/account.dart';
import 'data/design_store.dart';
import 'data/market_store.dart';
import 'data/server.dart';
import 'models/gift.dart';
import 'screens/gift_screen.dart';
import 'screens/home_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [('Pretendard', 'OFL'), ('Syne', 'Syne-OFL')]) {
      final text = await rootBundle.loadString('assets/fonts/$file.txt');
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
  final (store, market) = await (DesignStore.open(), MarketStore.open()).wait;
  Account? account;
  try {
    account = await Account.open(await SupabaseServer.open(), store, market);
  } on Object catch (e) {
    // 서버를 준비하지 못해도 이 기기에 저장하며 쓸 수 있다.
    debugPrint('서버 준비 실패: $e');
  }
  runApp(FlowerMarketApp(store: store, market: market, account: account));
}

class FlowerMarketApp extends StatelessWidget {
  const FlowerMarketApp({
    super.key,
    required this.store,
    required this.market,
    this.account,
  });

  final DesignStore store;
  final MarketStore market;
  final Account? account;

  Route<void> _home({Future<void>? openDraftAfter}) => MaterialPageRoute(
    settings: const RouteSettings(name: '/'),
    builder: (_) => HomeShell(
      store: store,
      market: market,
      account: account,
      openDraftAfter: openDraftAfter,
    ),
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
      title: 'oddbud',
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
