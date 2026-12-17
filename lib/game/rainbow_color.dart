import 'package:flutter/painting.dart';

/// As sete cores do arco-íris, na ordem em que as fases são conquistadas.
///
/// Cada fase vencida devolve a sua cor ao arco-íris e à cidade da tela
/// inicial. `name` (o nome do enum) é a chave usada no arquivo de save:
/// nunca renomeie um valor sem escrever uma migração.
enum RainbowColor {
  red('Vermelho', 'vermelho', Color(0xFFE5484D)),
  orange('Laranja', 'laranja', Color(0xFFF2893B)),
  yellow('Amarelo', 'amarelo', Color(0xFFF5C933)),
  green('Verde', 'verde', Color(0xFF4CB963)),
  blue('Azul', 'azul', Color(0xFF3D8BE0)),
  indigo('Anil', 'anil', Color(0xFF4F55C9)),
  violet('Violeta', 'violeta', Color(0xFF9B59D0));

  const RainbowColor(this.label, this.lowerLabel, this.color);

  /// Nome mostrado nos botões ("Vermelho").
  final String label;

  /// Nome no meio de uma frase ("a cidade ganhou o vermelho").
  final String lowerLabel;

  /// Cor viva, usada no arco-íris, na cidade e nos botões.
  final Color color;

  /// Um tom claro da mesma cor, para fundos.
  Color get light => Color.lerp(color, const Color(0xFFFFFFFF), 0.78)!;

  /// Um tom escuro da mesma cor, para texto e contornos.
  Color get dark => Color.lerp(color, const Color(0xFF000000), 0.45)!;

  static RainbowColor? fromName(String name) {
    for (final c in values) {
      if (c.name == name) return c;
    }
    return null;
  }
}

/// A versão em tons de cinza de uma cor, preservando a luminosidade.
Color greyOf(Color c) {
  final l = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
  return Color.from(alpha: c.a, red: l, green: l, blue: l);
}

/// Mistura entre o cinza (t = 0) e a cor original (t = 1).
Color reveal(Color c, double t) {
  if (t <= 0) return greyOf(c);
  if (t >= 1) return c;
  return Color.lerp(greyOf(c), c, t)!;
}
