import 'package:flutter/material.dart';

import 'app_state.dart';
import 'audio/sound_service.dart';
import 'save/progress_repository.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = ProgressRepository(await SharedPrefsStore.create());
  final loaded = await repository.load();
  final state = AppState(
    repository: repository,
    loaded: loaded,
    sound: AudioPlayersSoundService(),
  );
  runApp(RainbowTileApp(state: state));
}

class RainbowTileApp extends StatelessWidget {
  const RainbowTileApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Rainbow Tile',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF8E5CD9),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
