# Fases por cor

**Status:** implemented · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

Sete fases, uma por cor do arco-íris, do vermelho ao violeta. Cada uma libera a seguinte (D-001). Dentro da fase, a cada 3 acertos entra mais um tom na paleta, então os tons ficam mais próximos: a tensão sobe em dente de serra. Cada fase começa com menos tons do que a anterior terminou (descanso) e termina com mais (pico). Serve ao pilar "distinguir tons, não decorar regras".

## Rules
1. A primeira fase (vermelho) começa liberada; as outras exigem a anterior vencida.
2. Fases vencidas podem ser jogadas de novo; a melhor nota em estrelas fica salva.
3. Tons em jogo = `min(máximo, mínimo + pontos ÷ 3)`.
4. Os tons têm o mesmo matiz e saturação da cor da fase e luminosidade (HSL) espalhada por igual entre o mínimo e o máximo da fase.

## Numbers
Todos marcados [ASSUMPTION]: ainda não testados com jogadores.

| Fase | Meta (acertos) | Tempo inicial (s) | Bônus por acerto (s) | Tempo máximo (s) | Tons | Luminosidade |
|---|---|---|---|---|---|---|
| Vermelho | 10 | 12 | 1,5 | 15 | 2 → 4 | 0,30–0,82 |
| Laranja | 12 | 12 | 1,4 | 15 | 2 → 5 | 0,30–0,82 |
| Amarelo | 13 | 11 | 1,3 | 14 | 3 → 5 | 0,34–0,84 |
| Verde | 14 | 11 | 1,2 | 14 | 3 → 6 | 0,26–0,80 |
| Azul | 15 | 10 | 1,1 | 13 | 3 → 6 | 0,26–0,80 |
| Anil | 17 | 10 | 1,05 | 12,5 | 4 → 6 | 0,30–0,84 |
| Violeta | 18 | 10 | 1,0 | 12 | 4 → 7 | 0,26–0,82 |

Observar nos testes: taxa de vitória por fase (alvo: acima de 60 % até o azul, acima de 35 % no violeta) e em quantos pontos as derrotas acontecem.

## Edge cases
- Um save antigo com uma fase vencida sem a anterior: a fase seguinte à vencida fica liberada mesmo assim.

## History
- 2026-12-17: sete fases com anil (D-002); ordem obrigatória (D-001).
