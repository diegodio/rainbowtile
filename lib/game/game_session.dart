import 'dart:math';

import 'package:flutter/painting.dart';

import 'levels.dart';

enum GamePhase { ready, playing, won, lost }

enum TapOutcome { correct, wrong, ignored }

enum LossReason { time, lives }

/// O estado de uma partida, sem nada de interface: a tela lê daqui e chama
/// [tap] e [tick]. Fica separado para ser testado sem desenhar nada.
class GameSession {
  GameSession(this.level, {Random? random}) : _rng = random ?? Random() {
    timeLeft = level.startTime;
    _newBoard();
  }

  static const int tileCount = 16;
  static const int maxLives = 3;

  final LevelConfig level;
  final Random _rng;

  GamePhase phase = GamePhase.ready;
  int score = 0;
  int lives = maxLives;

  /// Acertos seguidos sem erro; sobe o tom do som de acerto.
  int streak = 0;
  double timeLeft = 0;
  LossReason? lossReason;

  /// Os tons em jogo agora e o índice de cada peça dentro deles.
  List<Color> palette = const [];
  List<int> tiles = const [];
  int target = 0;

  /// Muda toda vez que o tabuleiro é sorteado de novo.
  int boardId = 0;

  Color get targetColor => palette[target];
  Color colorAt(int tile) => palette[tiles[tile]];
  bool isTarget(int tile) => tiles[tile] == target;

  /// 0 a 1: quanto falta para vencer.
  double get progress => (score / level.goal).clamp(0.0, 1.0);

  /// Estrelas da vitória: uma por vida que sobrou.
  int get stars => phase == GamePhase.won ? lives : 0;

  bool get isOver => phase == GamePhase.won || phase == GamePhase.lost;

  void start() {
    if (phase == GamePhase.ready) phase = GamePhase.playing;
  }

  /// Avança o relógio. O tempo só corre depois do primeiro toque.
  void tick(double seconds) {
    if (phase != GamePhase.playing || seconds <= 0) return;
    timeLeft -= seconds;
    if (timeLeft <= 0) {
      timeLeft = 0;
      _lose(LossReason.time);
    }
  }

  TapOutcome tap(int tile) {
    if (phase == GamePhase.ready) start();
    if (phase != GamePhase.playing) return TapOutcome.ignored;
    if (tile < 0 || tile >= tileCount) return TapOutcome.ignored;

    if (isTarget(tile)) {
      score++;
      streak++;
      timeLeft = min(level.maxTime, timeLeft + level.timeBonus);
      if (score >= level.goal) {
        phase = GamePhase.won;
      } else {
        _newBoard();
      }
      return TapOutcome.correct;
    }

    lives--;
    streak = 0;
    if (lives <= 0) {
      lives = 0;
      _lose(LossReason.lives);
    } else {
      _newBoard();
    }
    return TapOutcome.wrong;
  }

  void _lose(LossReason reason) {
    phase = GamePhase.lost;
    lossReason = reason;
  }

  void _newBoard() {
    palette = level.paletteForScore(score);
    target = _rng.nextInt(palette.length);
    final board = List<int>.generate(tileCount, (_) => _rng.nextInt(palette.length));
    // Sempre existe pelo menos uma peça certa.
    board[_rng.nextInt(tileCount)] = target;
    tiles = board;
    boardId++;
  }
}
