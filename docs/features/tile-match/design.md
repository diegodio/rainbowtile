# Combinar tons

**Status:** implemented · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

O jogador vê uma cor-alvo e toca uma peça do tabuleiro com exatamente aquele tom. Cada acerto soma um ponto, devolve tempo e sorteia um tabuleiro novo; cada erro custa um coração. Serve ao pilar "um toque é uma decisão".

## Rules
1. O tabuleiro tem 16 peças (4×4). Cada peça recebe um tom sorteado da paleta da fase; a cor-alvo é um desses tons.
2. Sempre existe pelo menos uma peça com a cor-alvo.
3. O relógio só começa a correr no primeiro toque (D-003).
4. O toque conta quando o dedo encosta na peça, não quando solta.
5. Acerto: +1 ponto, +1 na sequência, tempo + bônus da fase (limitado ao máximo da fase), tabuleiro e cor-alvo novos.
6. Erro: −1 coração, sequência volta a 0, tabuleiro e cor-alvo novos.
7. Vitória quando os pontos chegam à meta da fase. Estrelas = corações restantes (1 a 3).
8. Derrota quando o relógio chega a 0 ou os corações acabam.
9. Pausar (botão ou app em segundo plano) congela o relógio.

## Numbers
| Nome | Valor | Unidade | O que observar nos testes |
|---|---|---|---|
| Peças | 16 | peças | — |
| Corações | 3 | vidas | quantos jogadores perdem por erro e não por tempo |
| Tremor no erro | 0,55 | trauma (0–1) | ninguém relata enjoo |
| Queda do tremor | 2,2 | trauma/s | — |
| Aviso de tempo | últimos 3 | s | tique por segundo e relógio vermelho |

Meta, tempo e bônus por fase: [Fases por cor](../color-levels/design.md).

## Edge cases
- Toque depois do fim da fase é ignorado.
- Um quadro muito longo (aba em segundo plano) avança no máximo 0,1 s.
- Sair da fase no meio não salva nada.

## History
- 2026-12-17: escrito a partir do código (reconstrução da v0.2.01, que sorteava 16 peças, tinha 3 corações e ganhava 1 s por acerto).
