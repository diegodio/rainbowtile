import '../game/rainbow_color.dart';

/// Preferências do jogador, salvas junto com o progresso.
class GameSettings {
  const GameSettings({
    this.sfxVolume = 0.8,
    this.musicVolume = 0.5,
    this.reduceMotion = false,
    this.haptics = true,
  });

  /// Volumes de 0 a 1, como o slider mostra. O ganho aplicado é o quadrado.
  final double sfxVolume;
  final double musicVolume;

  /// Desliga tremor de tela, partículas e animações longas.
  final bool reduceMotion;
  final bool haptics;

  GameSettings copyWith({
    double? sfxVolume,
    double? musicVolume,
    bool? reduceMotion,
    bool? haptics,
  }) =>
      GameSettings(
        sfxVolume: sfxVolume ?? this.sfxVolume,
        musicVolume: musicVolume ?? this.musicVolume,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        haptics: haptics ?? this.haptics,
      );

  Map<String, Object> toJson() => {
        'sfxVolume': sfxVolume,
        'musicVolume': musicVolume,
        'reduceMotion': reduceMotion,
        'haptics': haptics,
      };

  factory GameSettings.fromJson(Object? json) {
    if (json is! Map) return const GameSettings();
    double vol(Object? v, double fallback) =>
        v is num ? v.toDouble().clamp(0.0, 1.0) : fallback;
    const d = GameSettings();
    return GameSettings(
      sfxVolume: vol(json['sfxVolume'], d.sfxVolume),
      musicVolume: vol(json['musicVolume'], d.musicVolume),
      reduceMotion: json['reduceMotion'] is bool ? json['reduceMotion'] as bool : d.reduceMotion,
      haptics: json['haptics'] is bool ? json['haptics'] as bool : d.haptics,
    );
  }
}

/// Tudo o que o jogo guarda: só dados simples, nada de widgets.
class SaveData {
  const SaveData({
    this.conquered = const {},
    this.revealed = const {},
    this.bestStars = const {},
    this.settings = const GameSettings(),
  });

  /// Versão do formato. Suba o número e escreva uma migração em
  /// progress_repository.dart sempre que o formato mudar.
  static const int currentVersion = 1;

  /// Fases vencidas pelo menos uma vez.
  final Set<RainbowColor> conquered;

  /// Cores cuja animação de "a cidade ganhou a cor" já foi mostrada.
  final Set<RainbowColor> revealed;

  /// Melhor número de estrelas (1 a 3) em cada fase.
  final Map<RainbowColor, int> bestStars;

  final GameSettings settings;

  bool isUnlocked(RainbowColor c) =>
      c.index == 0 || conquered.contains(RainbowColor.values[c.index - 1]);

  /// A próxima fase ainda não vencida, ou null se o arco-íris está completo.
  RainbowColor? get nextLevel {
    for (final c in RainbowColor.values) {
      if (!conquered.contains(c)) return c;
    }
    return null;
  }

  SaveData copyWith({
    Set<RainbowColor>? conquered,
    Set<RainbowColor>? revealed,
    Map<RainbowColor, int>? bestStars,
    GameSettings? settings,
  }) =>
      SaveData(
        conquered: conquered ?? this.conquered,
        revealed: revealed ?? this.revealed,
        bestStars: bestStars ?? this.bestStars,
        settings: settings ?? this.settings,
      );

  Map<String, Object> toJson() => {
        'version': currentVersion,
        'conquered': [for (final c in RainbowColor.values) if (conquered.contains(c)) c.name],
        'revealed': [for (final c in RainbowColor.values) if (revealed.contains(c)) c.name],
        'bestStars': {for (final e in bestStars.entries) e.key.name: e.value},
        'settings': settings.toJson(),
      };

  /// Lê um save já migrado para [currentVersion]. Valores desconhecidos ou
  /// fora da faixa são ignorados, nunca derrubam o jogo.
  factory SaveData.fromJson(Map<String, Object?> json) {
    Set<RainbowColor> colors(Object? list) => {
          if (list is List)
            for (final name in list)
              if (name is String && RainbowColor.fromName(name) != null) RainbowColor.fromName(name)!,
        };
    final stars = <RainbowColor, int>{};
    final rawStars = json['bestStars'];
    if (rawStars is Map) {
      rawStars.forEach((key, value) {
        final c = key is String ? RainbowColor.fromName(key) : null;
        if (c != null && value is num) stars[c] = value.toInt().clamp(1, 3);
      });
    }
    final conquered = colors(json['conquered']);
    return SaveData(
      conquered: conquered,
      // Só faz sentido ter revelado uma cor que foi conquistada.
      revealed: colors(json['revealed']).intersection(conquered),
      bestStars: stars..removeWhere((c, _) => !conquered.contains(c)),
      settings: GameSettings.fromJson(json['settings']),
    );
  }
}
