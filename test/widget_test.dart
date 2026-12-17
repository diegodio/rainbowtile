import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rainbowtileweb2/game/rainbow_color.dart';
import 'package:rainbowtileweb2/ui/game_screen.dart';
import 'package:rainbowtileweb2/app_state.dart';
import 'package:rainbowtileweb2/audio/sound_service.dart';
import 'package:rainbowtileweb2/main.dart';
import 'package:rainbowtileweb2/save/progress_repository.dart';

void main() {
  testWidgets('A tela inicial abre com a primeira fase liberada', (tester) async {
    final repo = ProgressRepository(MemoryStore({
      ProgressRepository.primaryKey: '{"version":1,"settings":{"reduceMotion":true}}',
    }));
    final state = AppState(repository: repo, loaded: await repo.load(), sound: SilentSoundService());
    await tester.pumpWidget(RainbowTileApp(state: state));
    await tester.pump();
    expect(find.text('Jogar: fase Vermelho'), findsOneWidget);
    expect(find.bySemanticsLabel('Fase Laranja, bloqueada'), findsOneWidget);
  });

  testWidgets('Vencer a fase vermelha libera a laranja e salva', (tester) async {
    final store = MemoryStore({
      ProgressRepository.primaryKey: '{"version":1,"settings":{"reduceMotion":true}}',
    });
    final repo = ProgressRepository(store);
    final state = AppState(repository: repo, loaded: await repo.load(), sound: SilentSoundService());
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(home: GameScreen(color: RainbowColor.red, random: Random(9))),
    ));
    final gameState = tester.state(find.byType(GameScreen)) as dynamic;
    for (var i = 0; i < 10; i++) {
      final session = gameState.debugSession;
      final tile = List.generate(16, (k) => k).firstWhere(session.isTarget as bool Function(int));
      await tester.tap(find.bySemanticsLabel('Peça ${tile + 1}'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Fase Vermelho conquistada!'), findsOneWidget);
    expect(state.data.conquered, contains(RainbowColor.red));
    expect(state.data.isUnlocked(RainbowColor.orange), isTrue);
    expect(store.values[ProgressRepository.primaryKey], contains('"red"'));
  });
}
