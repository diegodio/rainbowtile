import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rainbowtileweb2/game/game_session.dart';
import 'package:rainbowtileweb2/game/levels.dart';
import 'package:rainbowtileweb2/game/rainbow_color.dart';

int firstTarget(GameSession s) => List.generate(GameSession.tileCount, (i) => i).firstWhere(s.isTarget);

int? firstWrong(GameSession s) {
  for (var i = 0; i < GameSession.tileCount; i++) {
    if (!s.isTarget(i)) return i;
  }
  return null;
}

/// Sorteia tabuleiros até aparecer uma peça errada (com 2 tons quase sempre há).
int wrongTile(GameSession s) => firstWrong(s) ?? (throw StateError('tabuleiro só com a cor alvo'));

void main() {
  final red = levelFor(RainbowColor.red);

  test('todo tabuleiro tem pelo menos uma peça da cor alvo', () {
    final s = GameSession(red, random: Random(1));
    for (var i = 0; i < 200; i++) {
      expect(s.tiles.any((t) => t == s.target), isTrue);
      s.tap(firstTarget(s));
      if (s.isOver) break;
    }
  });

  test('o relógio só corre depois do primeiro toque', () {
    final s = GameSession(red, random: Random(2));
    s.tick(5);
    expect(s.timeLeft, red.startTime);
    expect(s.phase, GamePhase.ready);
    s.tap(firstTarget(s));
    s.tick(1);
    expect(s.timeLeft, closeTo(min(red.maxTime, red.startTime + red.timeBonus) - 1, 1e-9));
  });

  test('acertar a meta vence a fase com uma estrela por vida', () {
    final s = GameSession(red, random: Random(3));
    for (var i = 0; i < red.goal; i++) {
      expect(s.tap(firstTarget(s)), TapOutcome.correct);
    }
    expect(s.phase, GamePhase.won);
    expect(s.stars, 3);
    expect(s.tap(0), TapOutcome.ignored);
  });

  test('três erros perdem a fase por vidas', () {
    final s = GameSession(red, random: Random(4));
    for (var i = 0; i < 3; i++) {
      expect(s.tap(wrongTile(s)), TapOutcome.wrong);
    }
    expect(s.phase, GamePhase.lost);
    expect(s.lossReason, LossReason.lives);
  });

  test('o tempo zerado perde a fase', () {
    final s = GameSession(red, random: Random(5));
    s.tap(firstTarget(s));
    s.tick(100);
    expect(s.phase, GamePhase.lost);
    expect(s.lossReason, LossReason.time);
    expect(s.timeLeft, 0);
  });

  test('a fase fica mais difícil: mais tons com mais pontos', () {
    for (final level in levels) {
      expect(level.shadesForScore(0), level.minShades);
      expect(level.shadesForScore(level.goal), level.maxShades);
      expect(level.paletteForScore(0).toSet().length, level.minShades);
    }
  });

  test('cada fase começa mais fácil do que a anterior terminou (descanso)', () {
    for (var i = 1; i < levels.length; i++) {
      expect(levels[i].minShades, lessThan(levels[i - 1].maxShades));
      expect(levels[i].goal, greaterThanOrEqualTo(levels[i - 1].goal));
    }
  });
}
