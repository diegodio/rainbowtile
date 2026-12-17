# Rainbow Tile

Uma cidade perdeu as cores. Em cada fase, toque nas peças que têm exatamente a cor-alvo antes que o tempo acabe. Cada fase vencida devolve uma das sete cores ao arco-íris e à cidade da tela inicial.

O design do jogo está em [docs/GDD.md](docs/GDD.md).

## Rodar

Precisa do Flutter 3.50 ou mais novo.

```bash
flutter pub get
flutter run -d chrome
```

## Testes

```bash
flutter test
```

## Publicar na web

```bash
flutter build web --release
```

O resultado fica em `build/web`. O CanvasKit vai junto no build (veja `web/flutter_bootstrap.js`), então o site não depende do gstatic.

## Sons

Os efeitos e a música são sintetizados, sem arquivos de terceiros. Para gerá-los de novo depois de mudar algum som:

```bash
python3 tools/gen_audio.py
```

## Estrutura

- `lib/game/`: regras do jogo, cores e números de cada fase
- `lib/save/`: progresso salvo, com versão e cópia de segurança
- `lib/audio/`: efeitos e música
- `lib/ui/city/`: a cidade e o arco-íris desenhados com código
- `lib/ui/`: tela inicial, tela de jogo e configurações
