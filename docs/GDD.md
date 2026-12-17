# Rainbow Tile — Documento de design

**Versão:** 0.1 · **Atualizado:** 2026-12-17 · [Recursos](#feature-index) · [Decisões](#decisions) · [Histórico](#change-log)

## Resumo
Uma cidade perdeu as cores. Em cada fase o jogador vê uma cor-alvo e toca, o mais rápido possível, nas peças de um tabuleiro 4×4 que têm exatamente esse tom, enquanto os tons ficam cada vez mais parecidos. Vencer uma fase devolve a sua cor ao arco-íris e à cidade da tela inicial. O jogo termina quando as sete cores voltam.

| | |
|---|---|
| Gênero e câmera | puzzle de reflexo, 2D, tela fixa |
| Público | casual, todas as idades |
| Plataformas e entrada | navegador (principal), Android e iOS; toque ou mouse |
| Sessão | fase de 20 a 60 s; jogo completo em cerca de 15 min |
| Motor | Flutter 3.50 (Dart 3) |
| Escopo | projeto pessoal, versão web |

## Pilares
1. **A recompensa é ver a cidade ganhar cor.** Nada de moedas ou lojas: o progresso aparece no cenário. Toda vitória precisa de um momento visível na tela inicial.
2. **Distinguir tons, não decorar regras.** A dificuldade vem só de tons mais próximos, mais numerosos e de menos tempo; nenhuma regra nova aparece no meio do jogo.
3. **Um toque é uma decisão.** O toque conta no instante em que o dedo encosta e recebe resposta imediata (som, partícula, tremor), nunca uma espera.

## Ciclo principal
```
ver a cor-alvo → tocar a peça → +1 e mais tempo → tabuleiro novo, mais difícil → … → vitória → a cidade ganha a cor → próxima fase
```
- **Segundos:** [Combinar tons](features/tile-match/design.md)
- **Minutos:** [Fases por cor](features/color-levels/design.md)
- **Sessão e entre sessões:** [Cidade que ganha cor](features/city-reveal/design.md), [Progresso salvo](features/save-progress/design.md)

## Feature index

| Feature | Status | Escopo | Resumo | Docs |
|---|---|---|---|---|
| Combinar tons | implemented | MVP | Tabuleiro 4×4, cor-alvo, 3 vidas, relógio que ganha tempo a cada acerto | [design](features/tile-match/design.md) |
| Fases por cor | implemented | MVP | 7 fases em ordem, cada uma libera a seguinte; tons e meta sobem | [design](features/color-levels/design.md) |
| Cidade que ganha cor | implemented | MVP | Cidade e arco-íris desenhados com código, cinza até cada cor ser conquistada | [design](features/city-reveal/design.md) |
| Progresso salvo | implemented | MVP | Fases vencidas, estrelas e preferências em JSON versionado, com backup | [design](features/save-progress/design.md) |
| Tabela de recordes | idea | depois | Melhor tempo por fase | — |

## Direção
- **Arte:** formas geométricas simples desenhadas com código, sem imagens. Tudo o que pertence a uma cor fica em cinza (mesma luminosidade) até a fase daquela cor ser vencida.
- **Áudio:** efeitos e música sintetizados por `tools/gen_audio.py`. O acerto toca uma nota de uma escala pentatônica que sobe com a sequência de acertos; a música abaixa sob a vitória e a revelação. Volumes de música e efeitos separados, com o slider elevado ao quadrado.
- **Sensação de jogo:** três níveis de resposta. Acerto: som curto, +1 e 9 partículas. Erro: tremor do tabuleiro (trauma 0,55, decai 2,2/s), X na peça e coração que some. Vitória e revelação: som longo, estrelas e partículas sobre a cidade.
- **Acessibilidade:** opção "Reduzir movimento" desliga tremor, partículas e a animação da cidade; vibração pode ser desligada; botões de fase dizem o estado por ícone (cadeado, play, check), não só por cor; textos de pelo menos 15 px.

## Decisions

| ID | Data | Decisão | Alternativas consideradas | Por quê | Afeta |
|---|---|---|---|---|---|
| D-001 | 2026-12-17 | Fases liberadas em ordem, do vermelho ao violeta | todas abertas desde o início (como na v0.2.01) | a ordem do arco-íris dá um caminho claro e permite a dificuldade crescer de fase em fase | [color-levels](features/color-levels/design.md) |
| D-002 | 2026-12-17 | Sete cores (com anil) | seis cores, como na v0.2.01 | pedido do autor | [color-levels](features/color-levels/design.md), [city-reveal](features/city-reveal/design.md) |
| D-003 | 2026-12-17 | O tempo só começa no primeiro toque | contagem regressiva antes da fase | o jogador olha o tabuleiro com calma antes; não há tela extra entre o menu e o jogo | [tile-match](features/tile-match/design.md) |
| D-004 | 2026-12-17 | Arco-íris desenhado como uma faixa única em degradê | uma faixa sólida por cor | pedido do autor: desenho mais suave | [city-reveal](features/city-reveal/design.md) |

## Open questions
- **Suposições a confirmar:** os números de cada fase ([color-levels](features/color-levels/design.md)) ainda não foram testados com jogadores.
- **Riscos:** tons muito próximos na fase violeta podem ser indistinguíveis em telas ruins; medir taxa de vitória por fase num teste com jogadores.
- **Android e iOS:** as pastas `android/` e `ios/` são de 2020 e não foram atualizadas nem compiladas nesta versão.

## Change log
**0.1 (2026-12-17):** primeiro rascunho, escrito a partir do código já implementado; D-001 a D-004 registradas.
