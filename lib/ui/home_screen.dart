import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio/sound_service.dart';
import '../game/rainbow_color.dart';
import '../save/progress_repository.dart';
import 'city/city_scene.dart';
import 'game_screen.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  /// Cor de cada elemento da cidade, de 0 (cinza) a 1 (colorido).
  final ValueNotifier<List<double>> _levels = ValueNotifier(List.filled(RainbowColor.values.length, 0));

  late final AnimationController _reveal = AnimationController(vsync: this);
  late final AnimationController _banner = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  RainbowColor? _revealing;
  String? _bannerText;
  Color _bannerColor = Colors.white;
  bool _revealRunning = false;
  bool _warnedLoad = false;

  @override
  void initState() {
    super.initState();
    _reveal.addListener(_syncLevels);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncLevels();
      _warnAboutLoad();
      _runPendingReveals();
    });
  }

  @override
  void dispose() {
    _reveal.dispose();
    _banner.dispose();
    _levels.dispose();
    super.dispose();
  }

  void _syncLevels() {
    final data = AppScope.read(context).data;
    _levels.value = [
      for (final c in RainbowColor.values)
        if (c == _revealing)
          Curves.easeInOutCubic.transform(_reveal.value)
        else if (data.revealed.contains(c))
          1.0
        else
          0.0,
    ];
  }

  void _warnAboutLoad() {
    if (_warnedLoad) return;
    _warnedLoad = true;
    final app = AppScope.read(context);
    final message = switch (app.loadSource) {
      LoadSource.backup => 'Seu progresso foi recuperado da cópia de segurança.',
      LoadSource.newerVersion =>
        'Este progresso foi salvo por uma versão mais nova do jogo. Nada será gravado aqui para não perdê-lo.',
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Mostra, uma de cada vez, as cores conquistadas que a cidade ainda não
  /// ganhou na tela.
  Future<void> _runPendingReveals() async {
    if (_revealRunning) return;
    _revealRunning = true;
    final app = AppScope.read(context);
    while (mounted && app.pendingReveals.isNotEmpty) {
      await _revealColor(app.pendingReveals.first);
    }
    _revealRunning = false;
    if (mounted && app.data.revealed.length == RainbowColor.values.length && _revealedAllThisVisit) {
      _revealedAllThisVisit = false;
      await _showBanner('A cidade está toda colorida de novo!', Colors.white, hold: const Duration(seconds: 3));
    }
  }

  bool _revealedAllThisVisit = false;

  Future<void> _revealColor(RainbowColor color) async {
    final app = AppScope.read(context);
    final reduce = app.settings.reduceMotion;
    setState(() => _revealing = color);
    app.sound.play(Sfx.reveal);
    app.sound.duckMusic(const Duration(milliseconds: 2400));
    app.haptic(HapticKind.medium);
    _reveal.duration = Duration(milliseconds: reduce ? 500 : 2600);
    unawaited(_showBanner('A cidade ganhou o ${color.lowerLabel}!', color.color));
    await _reveal.forward(from: 0);
    await app.markRevealed(color);
    if (!mounted) return;
    setState(() => _revealing = null);
    _reveal.value = 0;
    _syncLevels();
    if (app.data.revealed.length == RainbowColor.values.length) _revealedAllThisVisit = true;
  }

  Future<void> _showBanner(String text, Color color, {Duration hold = const Duration(milliseconds: 2200)}) async {
    if (!mounted) return;
    setState(() {
      _bannerText = text;
      _bannerColor = color;
    });
    await _banner.forward(from: 0);
    await Future<void>.delayed(hold);
    if (!mounted) return;
    await _banner.reverse();
    if (mounted) setState(() => _bannerText = null);
  }

  Future<void> _openLevel(RainbowColor color) async {
    final app = AppScope.read(context);
    app.sound.startMusic();
    if (!app.data.isUnlocked(color)) {
      app.sound.play(Sfx.wrong);
      app.haptic(HapticKind.light);
      final previous = RainbowColor.values[color.index - 1];
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Vença a fase ${previous.label} para liberar a fase ${color.label}.'),
          duration: const Duration(seconds: 2),
        ));
      return;
    }
    app.sound.play(Sfx.click);
    await Navigator.of(context).push(GameScreen.route(color, reduceMotion: app.settings.reduceMotion));
    if (!mounted) return;
    _syncLevels();
    await _runPendingReveals();
  }

  void _openSettings() {
    final app = AppScope.read(context);
    app.sound.startMusic();
    app.sound.play(Sfx.click);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => AppScope(state: app, child: const SettingsSheet()),
    ).then((_) {
      if (mounted) _syncLevels();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final data = app.data;
    final next = data.nextLevel;
    final colored = data.revealed.length;

    return Scaffold(
      body: Listener(
        // No navegador o áudio só pode começar depois de uma interação.
        onPointerDown: (_) => app.sound.startMusic(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CityScene(levels: _levels, animate: !app.settings.reduceMotion),
            if (_revealing != null && !app.settings.reduceMotion)
              ColorBurst(progress: _reveal, color: _revealing!),
            SafeArea(
              child: Column(
                children: [
                  _TopBar(colored: colored, onSettings: _openSettings),
                  if (app.lastSaveFailed)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: _Notice('Não foi possível salvar o progresso neste aparelho.'),
                    ),
                  Expanded(
                    child: Align(
                      alignment: const Alignment(0, -0.35),
                      child: _bannerText == null
                          ? const SizedBox.shrink()
                          : ScaleTransition(
                              scale: CurvedAnimation(parent: _banner, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn),
                              child: FadeTransition(
                                opacity: _banner,
                                child: _Banner(text: _bannerText!, color: _bannerColor),
                              ),
                            ),
                    ),
                  ),
                  _LevelPanel(
                    next: next,
                    onOpen: _openLevel,
                    busy: _revealing != null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.colored, required this.onSettings});

  final int colored;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2))];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _RainbowTitle(),
                const SizedBox(height: 4),
                Text(
                  colored == 0
                      ? 'A cidade perdeu as cores. Devolva uma por fase.'
                      : colored == RainbowColor.values.length
                          ? 'Todas as ${RainbowColor.values.length} cores voltaram para a cidade!'
                          : '$colored de ${RainbowColor.values.length} cores voltaram para a cidade',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, shadows: shadow),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Configurações',
            onPressed: onSettings,
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
    );
  }
}

/// "RAINBOW TILE" com as letras na cor de cada fase conquistada.
class _RainbowTitle extends StatelessWidget {
  const _RainbowTitle();

  @override
  Widget build(BuildContext context) {
    final revealed = AppScope.of(context).data.revealed;
    const letters = 'RAINBOW TILE';
    var colorIndex = 0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(children: [
          for (final ch in letters.split(''))
            if (ch == ' ')
              const TextSpan(text: ' ')
            else
              () {
                final c = RainbowColor.values[colorIndex++ % RainbowColor.values.length];
                final on = revealed.contains(c);
                return TextSpan(
                  text: ch,
                  style: TextStyle(
                    color: on ? c.color : const Color(0xFFE8E8E8),
                    shadows: [
                      Shadow(color: on ? c.dark : const Color(0xFF555555), offset: const Offset(2, 2)),
                      const Shadow(color: Color(0x66000000), blurRadius: 10),
                    ],
                  ),
                );
              }(),
        ]),
        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 2, height: 1.1),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 4),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF2A2A2A)),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFFFFF3CD), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFF8A6D00)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF5C4800)))),
        ]),
      );
}

class _LevelPanel extends StatelessWidget {
  const _LevelPanel({required this.next, required this.onOpen, required this.busy});

  final RainbowColor? next;
  final ValueChanged<RainbowColor> onOpen;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // Os sete botões cabem sempre numa linha só.
    final inner = min(MediaQuery.sizeOf(context).width - 24, 560.0) - 24;
    final n = RainbowColor.values.length;
    final buttonSize = ((inner - (n - 1) * 4) / n - 8).clamp(32.0, 64.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 8,
                children: [
                  for (final c in RainbowColor.values)
                    LevelButton(color: c, size: buttonSize, onTap: busy ? null : () => onOpen(c)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  autofocus: true,
                  style: FilledButton.styleFrom(
                    backgroundColor: next?.color ?? const Color(0xFF6750A4),
                    foregroundColor: next == RainbowColor.yellow ? const Color(0xFF3A3000) : Colors.white,
                    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: busy ? null : () => onOpen(next ?? RainbowColor.values[Random().nextInt(RainbowColor.values.length)]),
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  label: Text(next == null ? 'Jogar uma fase qualquer' : 'Jogar: fase ${next!.label}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Um botão redondo por fase: cinza com cadeado se bloqueada, com contorno
/// se liberada, cheio com estrelas se conquistada.
class LevelButton extends StatefulWidget {
  const LevelButton({super.key, required this.color, required this.size, required this.onTap});

  final RainbowColor color;
  final double size;
  final VoidCallback? onTap;

  @override
  State<LevelButton> createState() => _LevelButtonState();
}

class _LevelButtonState extends State<LevelButton> with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = AppScope.of(context).data;
    final c = widget.color;
    final unlocked = data.isUnlocked(c);
    final conquered = data.conquered.contains(c);
    final stars = data.bestStars[c] ?? 0;
    final state = conquered
        ? 'conquistada, $stars de 3 estrelas'
        : unlocked
            ? 'liberada'
            : 'bloqueada';

    return Semantics(
      button: true,
      label: 'Fase ${c.label}, $state',
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: widget.onTap == null ? null : (_) => _press.forward(from: 0),
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, child) {
            // aperta e volta com um pouco de sobra (easeOutBack)
            final v = _press.value;
            final scale = v < 0.3 ? 1 - 0.12 * (v / 0.3) : 0.88 + 0.12 * Curves.easeOutBack.transform((v - 0.3) / 0.7);
            return Transform.scale(scale: scale, child: child);
          },
          child: SizedBox(
            width: widget.size + 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: conquered ? c.color : (unlocked ? c.light : const Color(0xFFDADADA)),
                    border: Border.all(
                      color: unlocked ? c.color : const Color(0xFFB0B0B0),
                      width: conquered ? 0 : 4,
                    ),
                    boxShadow: conquered
                        ? [BoxShadow(color: c.color.withValues(alpha: 0.5), blurRadius: 10, offset: const Offset(0, 3))]
                        : null,
                  ),
                  child: Icon(
                    conquered ? Icons.check_rounded : (unlocked ? Icons.play_arrow_rounded : Icons.lock_rounded),
                    color: conquered ? Colors.white : (unlocked ? c.dark : const Color(0xFF8A8A8A)),
                    size: widget.size * 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(
                    c.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: unlocked ? const Color(0xFF333333) : const Color(0xFF8A8A8A),
                    ),
                  ),
                ),
                SizedBox(
                  height: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (conquered)
                        for (var i = 0; i < 3; i++)
                          Icon(
                            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 13,
                            color: i < stars ? const Color(0xFFF2B400) : const Color(0xFFB8B8B8),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
