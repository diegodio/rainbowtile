import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import '../audio/sound_service.dart';
import '../game/game_session.dart';
import '../game/levels.dart';
import '../game/rainbow_color.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.color, this.random});

  final RainbowColor color;

  /// Só para testes: deixa o sorteio do tabuleiro previsível.
  final Random? random;

  static Route<void> route(RainbowColor color, {bool reduceMotion = false}) => PageRouteBuilder<void>(
        transitionDuration: Duration(milliseconds: reduceMotion ? 0 : 380),
        reverseTransitionDuration: Duration(milliseconds: reduceMotion ? 0 : 280),
        pageBuilder: (_, __, ___) => GameScreen(color: color),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(curved), child: child),
          );
        },
      );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  late GameSession _session;
  late final Ticker _ticker;
  Duration _lastFrame = Duration.zero;
  bool _paused = false;
  bool _savedResult = false;
  int _stars = 0;

  // ---- efeitos (game-feel) ----
  /// Tremor do tabuleiro: soma ao errar, cai sozinho, o deslocamento é
  /// trauma² vezes ondas senoidais (nunca ruído aleatório por quadro).
  double _trauma = 0;
  double _clock = 0;
  final List<_Particle> _particles = [];
  final List<_FloatingText> _floaters = [];
  int? _wrongTile;
  double _wrongUntil = 0;
  int _lastWholeSecond = 99;

  /// Tremor máximo, em pixels, e quanto o trauma cai por segundo.
  static const double _maxShake = 14;
  static const double _traumaDecay = 2.2;

  late final AnimationController _heartPop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  late final AnimationController _endPanel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  /// Só para testes.
  @visibleForTesting
  GameSession get debugSession => _session;

  LevelConfig get _level => levelFor(widget.color);
  AppState get _app => AppScope.read(context);
  bool get _reduceMotion => _app.settings.reduceMotion;

  @override
  void initState() {
    super.initState();
    _session = GameSession(_level, random: widget.random);
    _ticker = createTicker(_onFrame)..start();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _heartPop.dispose();
    _endPanel.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _session.phase == GamePhase.playing) {
      setState(() => _paused = true);
    }
  }

  void _onFrame(Duration elapsed) {
    final dt = ((elapsed - _lastFrame).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastFrame = elapsed;
    _clock += dt;
    final wasPlaying = _session.phase == GamePhase.playing;
    if (!_paused) _session.tick(dt);

    // aviso de tempo acabando: um tique por segundo nos últimos 3 segundos
    final whole = _session.timeLeft.ceil();
    if (_session.phase == GamePhase.playing && !_paused && whole <= 3 && whole < _lastWholeSecond) {
      _app.sound.play(Sfx.tick);
    }
    _lastWholeSecond = whole;

    _trauma = max(0, _trauma - _traumaDecay * dt);
    _particles.removeWhere((p) => _clock - p.born > p.life);
    _floaters.removeWhere((f) => _clock - f.born > 0.8);

    if (wasPlaying && _session.phase == GamePhase.lost) _onEnd();
    if (mounted) setState(() {});
  }

  void _onTap(int tile, Offset center) {
    if (_paused || _session.isOver) return;
    final app = _app;
    app.sound.startMusic();
    final outcome = _session.tap(tile);
    switch (outcome) {
      case TapOutcome.correct:
        app.sound.play(Sfx.correct, step: min(_session.streak - 1, 5));
        app.haptic(HapticKind.light);
        _floaters.add(_FloatingText('+1', center, _clock, _level.color.dark));
        if (!_reduceMotion) _burst(center, _session.phase == GamePhase.won ? 26 : 9);
        if (_session.phase == GamePhase.won) _onEnd();
      case TapOutcome.wrong:
        app.sound.play(Sfx.wrong);
        app.haptic(HapticKind.medium);
        _trauma = min(1, _trauma + 0.55);
        _wrongTile = tile;
        _wrongUntil = _clock + 0.35;
        _heartPop.forward(from: 0);
        if (_session.phase == GamePhase.lost) _onEnd();
      case TapOutcome.ignored:
        break;
    }
    setState(() {});
  }

  void _burst(Offset center, int count) {
    final rng = Random();
    final base = _session.phase == GamePhase.won ? _level.color.color : _level.color.color;
    for (var i = 0; i < count; i++) {
      final a = rng.nextDouble() * 2 * pi;
      final speed = 80 + rng.nextDouble() * 160;
      _particles.add(_Particle(
        pos: center,
        vel: Offset(cos(a), sin(a)) * speed,
        color: i.isEven ? base : Color.lerp(base, Colors.white, 0.55)!,
        born: _clock,
        life: 0.45 + rng.nextDouble() * 0.3,
        size: 3 + rng.nextDouble() * 4,
      ));
    }
  }

  Future<void> _onEnd() async {
    final app = _app;
    if (_session.phase == GamePhase.won) {
      _stars = _session.stars;
      app.sound.play(Sfx.win);
      app.sound.duckMusic(const Duration(milliseconds: 1500));
      app.haptic(HapticKind.heavy);
      if (!_savedResult) {
        _savedResult = true;
        await app.completeLevel(widget.color, _stars);
      }
    } else {
      app.sound.play(Sfx.lose);
      app.sound.duckMusic(const Duration(milliseconds: 1300));
      app.haptic(HapticKind.medium);
    }
    if (mounted) {
      _endPanel.duration = Duration(milliseconds: _reduceMotion ? 1 : 520);
      _endPanel.forward(from: 0);
    }
  }

  void _restart() {
    _app.sound.play(Sfx.click);
    setState(() {
      _session = GameSession(_level, random: widget.random);
      _savedResult = false;
      _stars = 0;
      _particles.clear();
      _floaters.clear();
      _trauma = 0;
      _paused = false;
      _lastWholeSecond = 99;
      _endPanel.value = 0;
    });
  }

  void _leave() {
    _app.sound.play(Sfx.click);
    Navigator.of(context).pop();
  }

  Offset get _shakeOffset {
    if (_reduceMotion || _trauma <= 0) return Offset.zero;
    final s = _trauma * _trauma * _maxShake;
    return Offset(
      s * (0.6 * sin(_clock * 47) + 0.4 * sin(_clock * 83 + 1.3)),
      s * 0.5 * (0.6 * sin(_clock * 59 + 2.1) + 0.4 * sin(_clock * 97)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.light, Colors.white],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _Hud(
                    session: _session,
                    color: color,
                    heartPop: _heartPop,
                    onBack: _leave,
                    onPause: _session.phase == GamePhase.playing ? () => setState(() => _paused = true) : null,
                    clock: _clock,
                    reduceMotion: _reduceMotion,
                  ),
                  const SizedBox(height: 8),
                  _TargetCard(session: _session, color: color),
                  const SizedBox(height: 12),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      final side = min(min(box.maxWidth - 32, box.maxHeight - 16), 520.0);
                      return Center(
                        child: Transform.translate(
                          offset: _shakeOffset,
                          child: SizedBox(
                            width: side,
                            height: side,
                            child: _Board(
                              session: _session,
                              size: side,
                              onTap: _onTap,
                              wrongTile: _clock < _wrongUntil ? _wrongTile : null,
                              reduceMotion: _reduceMotion,
                              particles: _particles,
                              floaters: _floaters,
                              clock: _clock,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              if (_paused && !_session.isOver)
                _Overlay(
                  child: _Panel(
                    title: 'Pausado',
                    color: color,
                    message: 'O relógio está parado.',
                    primaryLabel: 'Continuar',
                    onPrimary: () => setState(() => _paused = false),
                    secondaryLabel: 'Sair da fase',
                    onSecondary: _leave,
                  ),
                ),
              if (_session.isOver)
                _Overlay(
                  child: ScaleTransition(
                    scale: CurvedAnimation(parent: _endPanel, curve: Curves.easeOutBack),
                    child: FadeTransition(opacity: _endPanel, child: _endPanelFor(color)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _endPanelFor(RainbowColor color) {
    if (_session.phase == GamePhase.won) {
      return _Panel(
        title: 'Fase ${color.label} conquistada!',
        color: color,
        stars: _stars,
        starsAnimation: _endPanel,
        message: 'Volte para ver a cidade ganhar o ${color.lowerLabel}.',
        primaryLabel: 'Ver a cidade',
        onPrimary: _leave,
        secondaryLabel: 'Jogar de novo',
        onSecondary: _restart,
      );
    }
    final reason = _session.lossReason == LossReason.time ? 'O tempo acabou!' : 'Acabaram as vidas!';
    final missing = _level.goal - _session.score;
    return _Panel(
      title: reason,
      color: color,
      message: 'Você fez ${_session.score} de ${_level.goal}. Faltaram $missing.',
      primaryLabel: 'Tentar de novo',
      onPrimary: _restart,
      secondaryLabel: 'Voltar para a cidade',
      onSecondary: _leave,
    );
  }
}

// ---- HUD ------------------------------------------------------------------

class _Hud extends StatelessWidget {
  const _Hud({
    required this.session,
    required this.color,
    required this.heartPop,
    required this.onBack,
    required this.onPause,
    required this.clock,
    required this.reduceMotion,
  });

  final GameSession session;
  final RainbowColor color;
  final Animation<double> heartPop;
  final VoidCallback onBack;
  final VoidCallback? onPause;
  final double clock;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final low = session.phase == GamePhase.playing && session.timeLeft <= 3;
    final pulse = low && !reduceMotion ? 1 + 0.08 * sin(clock * 10).abs() : 1.0;
    final time = session.timeLeft.toStringAsFixed(1).replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Voltar para a cidade',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  'Fase ${color.label}',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color.dark),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _Hearts(lives: session.lives, pop: heartPop),
              const SizedBox(width: 8),
              Transform.scale(
                scale: pulse,
                child: Semantics(
                  label: 'Tempo restante: $time segundos',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: low ? const Color(0xFFD32F2F) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: low ? const Color(0xFFD32F2F) : color.color, width: 2),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.timer_outlined, size: 18, color: low ? Colors.white : color.dark),
                      const SizedBox(width: 4),
                      Text(
                        '$time s',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: low ? Colors.white : const Color(0xFF2A2A2A),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Pausar',
                onPressed: onPause,
                icon: const Icon(Icons.pause_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: session.progress),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 12,
                        color: color.color,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${session.score} / ${session.level.goal}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Hearts extends StatelessWidget {
  const _Hearts({required this.lives, required this.pop});

  final int lives;
  final Animation<double> pop;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$lives de ${GameSession.maxLives} vidas',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: pop,
        builder: (context, _) {
          return Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < GameSession.maxLives; i++)
              () {
                final alive = i < lives;
                // o coração que acabou de ser perdido encolhe e some
                final justLost = i == lives && pop.isAnimating;
                final scale = justLost ? 1.0 + 0.6 * sin(pop.value * pi) : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Icon(
                    alive ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: alive || justLost ? const Color(0xFFE5484D) : const Color(0xFFB0B0B0),
                    size: 24,
                  ),
                );
              }(),
          ]);
        },
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.session, required this.color});

  final GameSession session;
  final RainbowColor color;

  @override
  Widget build(BuildContext context) {
    final ready = session.phase == GamePhase.ready;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Semantics(
          label: 'Cor alvo',
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              child: child,
            ),
            child: Container(
              key: ValueKey(session.boardId),
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: session.targetColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Toque nesta cor', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(
                ready ? 'O tempo começa no seu primeiro toque.' : 'Errou? Perde um coração.',
                style: const TextStyle(fontSize: 15, color: Color(0xFF555555)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---- tabuleiro --------------------------------------------------------------

class _Board extends StatelessWidget {
  const _Board({
    required this.session,
    required this.size,
    required this.onTap,
    required this.wrongTile,
    required this.reduceMotion,
    required this.particles,
    required this.floaters,
    required this.clock,
  });

  final GameSession session;
  final double size;
  final void Function(int tile, Offset center) onTap;
  final int? wrongTile;
  final bool reduceMotion;
  final List<_Particle> particles;
  final List<_FloatingText> floaters;
  final double clock;

  static const int columns = 4;

  @override
  Widget build(BuildContext context) {
    final gap = size * 0.025;
    final tile = (size - gap * (columns - 1)) / columns;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < GameSession.tileCount; i++)
          Positioned(
            left: (i % columns) * (tile + gap),
            top: (i ~/ columns) * (tile + gap),
            width: tile,
            height: tile,
            child: _Tile(
              key: ValueKey('tile-$i'),
              index: i,
              color: session.colorAt(i),
              boardId: session.boardId,
              wrong: wrongTile == i,
              reduceMotion: reduceMotion,
              onTap: () {
                final center = Offset((i % columns) * (tile + gap) + tile / 2, (i ~/ columns) * (tile + gap) + tile / 2);
                onTap(i, center);
              },
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _EffectsPainter(particles, floaters, clock)),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile({
    super.key,
    required this.index,
    required this.color,
    required this.boardId,
    required this.wrong,
    required this.reduceMotion,
    required this.onTap,
  });

  final int index;
  final Color color;
  final int boardId;
  final bool wrong;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with SingleTickerProviderStateMixin {
  /// 0 = apertado, 1 = em repouso. Volta com sobra (easeOutBack).
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    if (old.boardId != widget.boardId && !widget.reduceMotion) {
      _pop.value = 0.6;
      _pop.forward();
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Peça ${widget.index + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Registrar no toque (e não ao soltar) deixa o jogo mais responsivo.
        onTapDown: (_) {
          if (!widget.reduceMotion) _pop.value = 0.3;
          widget.onTap();
        },
        child: AnimatedBuilder(
          animation: _pop,
          builder: (context, child) {
            final v = _pop.value;
            final scale = 0.88 + 0.12 * Curves.easeOutBack.transform(v);
            return Transform.scale(scale: scale, child: child);
          },
          child: AnimatedContainer(
            duration: Duration(milliseconds: widget.reduceMotion ? 0 : 90),
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: widget.wrong ? const Color(0xFF222222) : Colors.white.withValues(alpha: 0.9),
                width: widget.wrong ? 4 : 3,
              ),
              boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 3))],
            ),
            child: widget.wrong
                ? const Center(child: Icon(Icons.close_rounded, color: Color(0xFF222222), size: 40))
                : null,
          ),
        ),
      ),
    );
  }
}

class _Particle {
  _Particle({
    required this.pos,
    required this.vel,
    required this.color,
    required this.born,
    required this.life,
    required this.size,
  });

  final Offset pos, vel;
  final Color color;
  final double born, life, size;
}

class _FloatingText {
  _FloatingText(this.text, this.pos, this.born, this.color);

  final String text;
  final Offset pos;
  final double born;
  final Color color;
}

class _EffectsPainter extends CustomPainter {
  _EffectsPainter(this.particles, this.floaters, this.clock);

  final List<_Particle> particles;
  final List<_FloatingText> floaters;
  final double clock;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      final age = clock - p.born;
      final k = (age / p.life).clamp(0.0, 1.0);
      // desacelera (ease-out) e cai um pouco
      final travel = p.vel * (age * (1 - k * 0.5)) + Offset(0, 120 * age * age);
      paint.color = p.color.withValues(alpha: 1 - k);
      canvas.drawCircle(p.pos + travel, p.size * (1 - k * 0.5), paint);
    }
    for (final f in floaters) {
      final age = clock - f.born;
      final k = (age / 0.8).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: f.text,
          style: TextStyle(
            fontSize: 26 + 6 * Curves.easeOutBack.transform(min(1, k * 3)),
            fontWeight: FontWeight.w900,
            color: f.color.withValues(alpha: 1 - k),
            shadows: [Shadow(color: Colors.white.withValues(alpha: 1 - k), blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, f.pos - Offset(tp.width / 2, tp.height / 2 + 50 * Curves.easeOutCubic.transform(k)));
    }
  }

  @override
  bool shouldRepaint(_EffectsPainter old) => true;
}

// ---- painéis de pausa e fim -----------------------------------------------

class _Overlay extends StatelessWidget {
  const _Overlay({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: ColoredBox(
          color: const Color(0x66000000),
          child: Center(child: Padding(padding: const EdgeInsets.all(24), child: child)),
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.color,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    this.stars,
    this.starsAnimation,
  });

  final String title;
  final RainbowColor color;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;
  final int? stars;
  final Animation<double>? starsAnimation;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Material(
        color: Colors.white,
        elevation: 12,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: color.dark),
              ),
              if (stars != null) ...[
                const SizedBox(height: 12),
                _Stars(stars: stars!, animation: starsAnimation),
              ],
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  autofocus: true,
                  style: FilledButton.styleFrom(
                    backgroundColor: color.color,
                    foregroundColor: color == RainbowColor.yellow ? const Color(0xFF3A3000) : Colors.white,
                    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  onPressed: onPrimary,
                  child: Text(primaryLabel),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel, style: const TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.stars, this.animation});

  final int stars;
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    final a = animation ?? const AlwaysStoppedAnimation(1.0);
    return Semantics(
      label: '$stars de 3 estrelas',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: a,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              () {
                // cada estrela entra um pouco depois da anterior
                final local = ((a.value - 0.25 * i) / 0.5).clamp(0.0, 1.0);
                final scale = i < stars ? Curves.easeOutBack.transform(local) : 1.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Transform.scale(
                    scale: scale,
                    child: Icon(
                      i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 44,
                      color: i < stars ? const Color(0xFFF2B400) : const Color(0xFFC4C4C4),
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
    );
  }
}
