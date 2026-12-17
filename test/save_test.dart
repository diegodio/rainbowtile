import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rainbowtileweb2/game/rainbow_color.dart';
import 'package:rainbowtileweb2/save/progress_repository.dart';
import 'package:rainbowtileweb2/save/save_data.dart';

void main() {
  test('grava e lê o progresso de volta', () async {
    final store = MemoryStore();
    final repo = ProgressRepository(store);
    final data = SaveData(
      conquered: {RainbowColor.red, RainbowColor.orange},
      revealed: {RainbowColor.red},
      bestStars: {RainbowColor.red: 3, RainbowColor.orange: 1},
      settings: const GameSettings(musicVolume: 0.2, reduceMotion: true),
    );
    expect(await repo.save(data), isTrue);
    final loaded = await ProgressRepository(store).load();
    expect(loaded.source, LoadSource.primary);
    expect(loaded.data.conquered, data.conquered);
    expect(loaded.data.revealed, data.revealed);
    expect(loaded.data.bestStars, data.bestStars);
    expect(loaded.data.settings.musicVolume, 0.2);
    expect(loaded.data.settings.reduceMotion, isTrue);
    expect(loaded.data.isUnlocked(RainbowColor.yellow), isTrue);
    expect(loaded.data.isUnlocked(RainbowColor.green), isFalse);
  });

  test('save corrompido cai para a cópia de segurança', () async {
    final store = MemoryStore();
    final repo = ProgressRepository(store);
    await repo.save(const SaveData(conquered: {RainbowColor.red}));
    await repo.save(const SaveData(conquered: {RainbowColor.red, RainbowColor.orange}));
    store.values[ProgressRepository.primaryKey] = '{"version": 1, "conq';
    final loaded = await ProgressRepository(store).load();
    expect(loaded.source, LoadSource.backup);
    expect(loaded.data.conquered, {RainbowColor.red});
  });

  test('save de versão mais nova não é sobrescrito', () async {
    final newer = jsonEncode({'version': SaveData.currentVersion + 1, 'conquered': ['red']});
    final store = MemoryStore({ProgressRepository.primaryKey: newer});
    final repo = ProgressRepository(store);
    final loaded = await repo.load();
    expect(loaded.readOnly, isTrue);
    expect(await repo.save(const SaveData()), isFalse);
    expect(store.values[ProgressRepository.primaryKey], newer);
  });

  test('valores estranhos são ignorados', () {
    final data = SaveData.fromJson({
      'version': 1,
      'conquered': ['red', 'pink', 3],
      'revealed': ['red', 'blue'],
      'bestStars': {'red': 9, 'blue': 2},
      'settings': {'sfxVolume': 4, 'haptics': 'sim'},
    });
    expect(data.conquered, {RainbowColor.red});
    expect(data.revealed, {RainbowColor.red});
    expect(data.bestStars, {RainbowColor.red: 3});
    expect(data.settings.sfxVolume, 1.0);
    expect(data.settings.haptics, isTrue);
  });
}
