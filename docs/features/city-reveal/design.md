# Cidade que ganha cor

**Status:** implemented · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

A tela inicial é uma cidade inteira desenhada com código, com um arco-íris por cima. No começo tudo está cinza. Cada fase vencida devolve a sua cor: ao voltar para a tela inicial, os elementos daquela cor passam do cinza à cor com uma animação, partículas e um som. É a recompensa principal do jogo (pilar 1).

## Rules
1. Cada elemento da cidade pertence a uma cor e é desenhado em cinza (mesma luminosidade) até a cor ser revelada.
2. Uma cor é revelada na primeira volta à tela inicial depois de a fase ser vencida; a revelação é salva e não se repete.
3. Várias cores pendentes são reveladas uma por vez, em ordem.
4. Quando as sete estão reveladas, aparece "A cidade está toda colorida de novo!".
5. O arco-íris é uma faixa única com degradê radial entre as sete cores e bordas que se dissolvem (D-004); cada faixa vai do cinza à cor junto com a cidade.
6. As letras do título "RAINBOW TILE" também ganham as cores reveladas.

O que cada cor pinta:

| Cor | Elementos |
|---|---|
| Vermelho | prédios de tijolo, telhados, carro vermelho, flores vermelhas |
| Laranja | casas, troncos, luz dos postes, toldos, flores laranja |
| Amarelo | sol, janelas acesas, táxi, faixas da rua, prédios amarelos |
| Verde | árvores, grama, ônibus |
| Azul | céu, torres de vidro, carro azul, vidros dos carros |
| Anil | montanhas do fundo, prédios distantes, prédios anil, scooter |
| Violeta | montanhas da frente, prédios violeta, flores violeta |

## Numbers
| Nome | Valor | Unidade |
|---|---|---|
| Duração da revelação | 2,6 (0,5 com movimento reduzido) | s |
| Partículas da revelação | 70 | estrelinhas |
| Música abaixada durante a revelação | 35 % | do volume |

## Edge cases
- Com "Reduzir movimento": cidade parada, sem partículas, revelação curta.
- Apagar o progresso volta tudo para o cinza.
- Telas em pé (celular): o chão sobe e o arco-íris cresce para não ficar atrás dos prédios.

## History
- 2026-12-17: criada (a v0.2.01 tinha só seis arcos cinza que ganhavam cor).
