import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Os efeitos sonoros do jogo. Os arquivos são gerados por tools/gen_audio.py.
enum Sfx { correct, wrong, click, tick, win, lose, reveal }

/// Toca efeitos e música. Dois volumes (efeitos e música), cada um ligado a
/// um slider de 0 a 1 nas configurações.
abstract class SoundService {
  void setVolumes({required double sfx, required double music});

  /// [step] escolhe a nota do acerto (sobe com a sequência de acertos).
  void play(Sfx sfx, {int step = 0});

  /// Começa a música; no navegador só funciona depois de um toque.
  void startMusic();

  /// Abaixa a música por um tempo, para um efeito importante aparecer.
  void duckMusic(Duration duration);

  void dispose();
}

/// Sem som: usado nos testes.
class SilentSoundService implements SoundService {
  final List<Sfx> played = [];

  @override
  void setVolumes({required double sfx, required double music}) {}

  @override
  void play(Sfx sfx, {int step = 0}) => played.add(sfx);

  @override
  void startMusic() {}

  @override
  void duckMusic(Duration duration) {}

  @override
  void dispose() {}
}

class AudioPlayersSoundService implements SoundService {
  AudioPlayersSoundService() {
    for (var i = 0; i < _poolSize; i++) {
      _pool.add(AudioPlayer()..setReleaseMode(ReleaseMode.stop));
    }
  }

  static const int _poolSize = 6;
  static const int correctSteps = 6;

  /// Volume da música enquanto está abaixada (fração do volume normal).
  static const double _duckLevel = 0.35;

  final List<AudioPlayer> _pool = [];
  AudioPlayer? _music;
  int _next = 0;
  double _sfxGain = 0.64;
  double _musicGain = 0.25;
  bool _musicStarted = false;
  Timer? _duckTimer;

  /// Slider (0..1) para ganho: o quadrado espalha a mudança audível por todo
  /// o curso do slider, em vez de concentrá-la no começo.
  static double gainFor(double slider) {
    final v = slider.clamp(0.0, 1.0);
    return v * v;
  }

  @override
  void setVolumes({required double sfx, required double music}) {
    _sfxGain = gainFor(sfx);
    _musicGain = gainFor(music);
    _syncMusic();
  }

  String _file(Sfx sfx, int step) => switch (sfx) {
        Sfx.correct => 'sfx/correct_${step.clamp(0, correctSteps - 1)}.wav',
        Sfx.wrong => 'sfx/wrong.wav',
        Sfx.click => 'sfx/click.wav',
        Sfx.tick => 'sfx/tick.wav',
        Sfx.win => 'sfx/win.wav',
        Sfx.lose => 'sfx/lose.wav',
        Sfx.reveal => 'sfx/reveal.wav',
      };

  @override
  void play(Sfx sfx, {int step = 0}) {
    if (_sfxGain <= 0) return;
    final player = _pool[_next];
    _next = (_next + 1) % _pool.length;
    _safe(() async {
      await player.stop();
      await player.play(AssetSource(_file(sfx, step)), volume: _sfxGain);
    });
  }

  @override
  void startMusic() {
    if (_musicStarted) return;
    _musicStarted = true;
    _syncMusic();
  }

  /// Deixa a música tocando ou parada conforme o volume e o primeiro toque.
  void _syncMusic() {
    if (!_musicStarted) return;
    final music = _music;
    if (_musicGain <= 0) {
      if (music != null) _safe(() => music.pause());
      return;
    }
    if (music == null) {
      final player = _music = AudioPlayer();
      _safe(() async {
        await player.setReleaseMode(ReleaseMode.loop);
        await player.play(AssetSource('music/city_loop.wav'), volume: _musicGain);
      });
      return;
    }
    if (_duckTimer == null) _safe(() => music.setVolume(_musicGain));
    if (music.state != PlayerState.playing) _safe(() => music.resume());
  }

  @override
  void duckMusic(Duration duration) {
    final music = _music;
    if (music == null) return;
    _duckTimer?.cancel();
    _safe(() => music.setVolume(_musicGain * _duckLevel));
    _duckTimer = Timer(duration, () {
      _duckTimer = null;
      _safe(() => music.setVolume(_musicGain));
    });
  }

  @override
  void dispose() {
    _duckTimer?.cancel();
    for (final p in _pool) {
      _safe(() => p.dispose());
    }
    final music = _music;
    if (music != null) _safe(() => music.dispose());
  }

  /// Som nunca pode derrubar o jogo (navegador sem permissão de áudio,
  /// plataforma sem plugin, arquivo que não carregou).
  void _safe(FutureOr<void> Function() action) {
    void report(Object e) {
      if (kDebugMode) debugPrint('Som falhou: $e');
    }

    try {
      final result = action();
      if (result is Future<void>) result.catchError(report);
    } catch (e) {
      report(e);
    }
  }
}
