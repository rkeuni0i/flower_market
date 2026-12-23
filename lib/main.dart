import 'package:material_ui/material_ui.dart';

import 'data/design_store.dart';
import 'screens/workbench_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(FlowerMarketApp(store: await DesignStore.open()));
}

class FlowerMarketApp extends StatelessWidget {
  const FlowerMarketApp({super.key, required this.store});

  final DesignStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '꽃다발 만들기',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: WorkbenchScreen(store: store),
    );
  }
}
