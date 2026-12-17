import 'dart:math';

import 'package:flutter/painting.dart';

import 'rainbow_color.dart';

/// Regras e números de uma fase. Os valores e o motivo de cada um estão em
/// docs/features/color-levels/design.md: mude os dois juntos.
class LevelConfig {
  const LevelConfig({
    required this.color,
    required this.goal,
    required this.startTime,
    required this.timeBonus,
    required this.maxTime,
    required this.minShades,
    required this.maxShades,
    required this.pointsPerShade,
    required this.lightMin,
    required this.lightMax,
  });

  final RainbowColor color;

  /// Acertos necessários para vencer a fase.
  final int goal;

  /// Segundos no relógio quando a fase começa.
  final double startTime;

  /// Segundos devolvidos a cada acerto.
  final double timeBonus;

  /// O relógio nunca passa deste valor.
  final double maxTime;

  /// Tons diferentes no tabuleiro no começo e no fim da fase.
  final int minShades;
  final int maxShades;

  /// A cada quantos acertos entra mais um tom.
  final int pointsPerShade;

  /// Faixa de luminosidade (HSL) dos tons. Quanto mais tons na mesma faixa,
  /// mais parecidos eles ficam: é isso que deixa a fase mais difícil.
  final double lightMin;
  final double lightMax;

  int get index => color.index;

  int shadesForScore(int score) =>
      min(maxShades, minShades + score ~/ pointsPerShade);

  /// Os tons do tabuleiro para a pontuação atual, do mais escuro ao mais claro.
  List<Color> paletteForScore(int score) => paletteOf(shadesForScore(score));

  List<Color> paletteOf(int count) {
    final base = HSLColor.fromColor(color.color);
    return List.generate(count, (i) {
      final t = count == 1 ? 0.5 : i / (count - 1);
      final lightness = lightMin + (lightMax - lightMin) * t;
      return base.withLightness(lightness).toColor();
    });
  }
}

/// As sete fases, na ordem em que são liberadas. Cada fase começa mais fácil
/// do que a anterior terminou (descanso), e termina mais difícil (pico).
const List<LevelConfig> levels = [
  LevelConfig(
    color: RainbowColor.red,
    goal: 10,
    startTime: 12,
    timeBonus: 1.5,
    maxTime: 15,
    minShades: 2,
    maxShades: 4,
    pointsPerShade: 3,
    lightMin: 0.30,
    lightMax: 0.82,
  ),
  LevelConfig(
    color: RainbowColor.orange,
    goal: 12,
    startTime: 12,
    timeBonus: 1.4,
    maxTime: 15,
    minShades: 2,
    maxShades: 5,
    pointsPerShade: 3,
    lightMin: 0.30,
    lightMax: 0.82,
  ),
  LevelConfig(
    color: RainbowColor.yellow,
    goal: 13,
    startTime: 11,
    timeBonus: 1.3,
    maxTime: 14,
    minShades: 3,
    maxShades: 5,
    pointsPerShade: 3,
    lightMin: 0.34,
    lightMax: 0.84,
  ),
  LevelConfig(
    color: RainbowColor.green,
    goal: 14,
    startTime: 11,
    timeBonus: 1.2,
    maxTime: 14,
    minShades: 3,
    maxShades: 6,
    pointsPerShade: 3,
    lightMin: 0.26,
    lightMax: 0.80,
  ),
  LevelConfig(
    color: RainbowColor.blue,
    goal: 15,
    startTime: 10,
    timeBonus: 1.1,
    maxTime: 13,
    minShades: 3,
    maxShades: 6,
    pointsPerShade: 3,
    lightMin: 0.26,
    lightMax: 0.80,
  ),
  LevelConfig(
    color: RainbowColor.indigo,
    goal: 17,
    startTime: 10,
    timeBonus: 1.05,
    maxTime: 12.5,
    minShades: 4,
    maxShades: 6,
    pointsPerShade: 3,
    lightMin: 0.30,
    lightMax: 0.84,
  ),
  LevelConfig(
    color: RainbowColor.violet,
    goal: 18,
    startTime: 10,
    timeBonus: 1.0,
    maxTime: 12,
    minShades: 4,
    maxShades: 7,
    pointsPerShade: 3,
    lightMin: 0.26,
    lightMax: 0.82,
  ),
];

LevelConfig levelFor(RainbowColor color) => levels[color.index];
