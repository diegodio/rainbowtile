import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'audio/sound_service.dart';
import 'game/rainbow_color.dart';
import 'save/progress_repository.dart';
import 'save/save_data.dart';

/// O progresso do jogador e os serviços compartilhados pelas telas.
/// As telas escutam este objeto (via [AppScope]) em vez de ler o save
/// diretamente.
class AppState extends ChangeNotifier {
  AppState({
    required ProgressRepository repository,
    required LoadResult loaded,
    required this.sound,
  })  : _repository = repository,
        _data = loaded.data,
        loadSource = loaded.source {
    _applySettings();
  }

  final ProgressRepository _repository;
  final SoundService sound;

  /// De onde o progresso veio; a tela inicial avisa quando veio do backup
  /// ou de uma versão mais nova do jogo.
  final LoadSource loadSource;

  SaveData _data;
  SaveData get data => _data;
  GameSettings get settings => _data.settings;

  /// A última gravação falhou (a tela inicial mostra um aviso).
  bool lastSaveFailed = false;

  /// Cores conquistadas cuja animação na cidade ainda não foi mostrada.
  List<RainbowColor> get pendingReveals => [
        for (final c in RainbowColor.values)
          if (_data.conquered.contains(c) && !_data.revealed.contains(c)) c,
      ];

  /// Registra uma vitória. Devolve true se é a primeira vez nessa fase.
  Future<bool> completeLevel(RainbowColor color, int stars) async {
    final first = !_data.conquered.contains(color);
    final best = _data.bestStars[color] ?? 0;
    _data = _data.copyWith(
      conquered: {..._data.conquered, color},
      bestStars: {..._data.bestStars, color: stars > best ? stars : best},
    );
    notifyListeners();
    await _persist();
    return first;
  }

  Future<void> markRevealed(RainbowColor color) async {
    if (_data.revealed.contains(color)) return;
    _data = _data.copyWith(revealed: {..._data.revealed, color});
    notifyListeners();
    await _persist();
  }

  /// Muda as preferências na hora; grava só quando [persist] é true (fim do
  /// arrasto do slider), para não gravar a cada quadro.
  Future<void> updateSettings(GameSettings settings, {bool persist = true}) async {
    _data = _data.copyWith(settings: settings);
    _applySettings();
    notifyListeners();
    if (persist) await _persist();
  }

  /// Apaga o progresso e mantém as preferências.
  Future<void> resetProgress() async {
    _data = SaveData(settings: _data.settings);
    notifyListeners();
    await _repository.clear();
    await _persist();
  }

  void haptic(HapticKind kind) {
    if (!settings.haptics) return;
    switch (kind) {
      case HapticKind.light:
        HapticFeedback.selectionClick();
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  void _applySettings() {
    sound.setVolumes(sfx: settings.sfxVolume, music: settings.musicVolume);
  }

  Future<void> _persist() async {
    final ok = await _repository.save(_data);
    if (ok == lastSaveFailed) {
      lastSaveFailed = !ok;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    sound.dispose();
    super.dispose();
  }
}

enum HapticKind { light, medium, heavy }

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  /// Lê o estado e redesenha quando ele muda.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Lê o estado sem se inscrever (para callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
