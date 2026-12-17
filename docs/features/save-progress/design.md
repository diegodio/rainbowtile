# Progresso salvo

**Status:** implemented · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

O jogo lembra as fases vencidas, as estrelas, as cores já reveladas na cidade e as preferências, para que a cidade continue colorida entre uma visita e outra.

## Rules
1. O save é um JSON com `version`, `conquered`, `revealed`, `bestStars` e `settings`, guardado no shared_preferences (localStorage no navegador).
2. Grava ao vencer uma fase, ao terminar uma revelação e ao mudar uma preferência (no fim do arrasto do slider).
3. Antes de gravar, o save atual vai para uma chave de backup. Se o principal estiver corrompido, o backup é carregado e o jogador é avisado.
4. Um save de versão mais nova não é sobrescrito: o jogo roda com progresso vazio e avisa que nada será gravado.
5. Valores desconhecidos ou fora da faixa são ignorados; uma cor revelada sem estar conquistada é descartada.
6. "Apagar progresso" pede confirmação e mantém as preferências.

## Numbers
| Nome | Valor |
|---|---|
| Versão do formato | 1 |
| Chave principal | `rainbowtile.save` |
| Chave de backup | `rainbowtile.save.bak` |

## Edge cases
- Mudar o formato exige subir a versão e escrever uma migração em `migrations` (lib/save/progress_repository.dart); nunca apagar uma migração.
- Os nomes das cores no save são os nomes do enum: renomear um valor quebra saves antigos.

## History
- 2026-12-17: criado (a v0.2.01 não salvava nada).
