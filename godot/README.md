# TERRAVIVA — jogo mobile (Godot 4.7)

Sandbox de planeta, clima, vida e evolução. Você é o jardineiro de um mundo estéril:
traz água com cometas, aquece com gases de estufa, semeia vida e observa a evolução
de células até uma civilização — ou destrói tudo com meteoros.

Projeto original, inspirado nas mecânicas públicas de *Planetary Life* (Sotenbox).
Ver `docs/RESEARCH.md` para a pesquisa e `docs/DESIGN.md` para as fórmulas.

## Versão da engine

O pedido citava "Godot 4.7.8"; essa versão não existe. O projeto usa **Godot 4.7.2**
(última estável da série 4.7) e abre normalmente em qualquer 4.7.x.

## Como rodar

```bash
# abrir no editor
godot --path godot
# ou rodar direto
godot --path godot --resolution 1920x1080
```

O projeto usa o renderizador **Mobile** no Android e cai automaticamente para
**GL Compatibility** no export web (`renderer/rendering_method.web`).

## Controles (toque)

| Gesto | Ação |
| --- | --- |
| Joystick (canto inferior esquerdo) | orbitar a câmera / caminhar na superfície |
| Arrastar sobre o planeta | orbitar |
| Pinça (dois dedos) | zoom |
| Toque no planeta | aplica a ferramenta selecionada naquele ponto |
| Grade inferior direita | escolhe e aplica ferramentas |
| `SUPERFÍCIE` / `ÓRBITA` | alterna entre as duas escalas de câmera |
| `II` `1×` `10×` `100×` | pausa e velocidade do tempo geológico |

No desktop o mouse funciona igual (o mesmo mapa de ponteiros trata toque e mouse).

## Sistemas

- **Clima**: Stefan–Boltzmann, forçamento logarítmico de CO₂/CH₄/vapor, albedo com
  gelo e poeira, escape de Jeans por gravidade.
- **Vida**: crescimento logístico, fotossíntese (O₂), quatro estágios de evolução.
- **Ferramentas**: cometa, meteoro, vulcão, chuva, estufa, glaciação, sementes, células.
- **Cutscene**: abertura em três cartões com câmera orbital (pulável).
- **Áudio**: pad ambiente e impactos 100% sintetizados em código (sem arquivos).

## Export web (usado nesta prévia)

```bash
./export_web.sh          # gera build/web/
```

O resultado é servido em `http://localhost:3000` (nginx, montado em `build/web`).
O build já está commitado em `build/web/` para a prévia funcionar sem passo extra;
apague a pasta se preferir gerar por conta própria.

## Export Android

1. Instale **JDK 17** e o **Android SDK** (build-tools + platform 34) na máquina.
2. No Godot: *Editor → Editor Settings → Export → Android* e aponte SDK/JDK.
3. Gere um keystore e preencha em *Projeto → Exportar → Android*:
   ```bash
   keytool -genkey -v -keystore terraviva.keystore -alias terraviva \
           -keyalg RSA -keysize 2048 -validity 10000
   ```
4. Exportar:
   ```bash
   godot --headless --path godot --export-release "Android" build/android/terraviva.apk
   ```

O preset já está em `export_presets.cfg` (`com.terraviva.game`, arm64-v8a,
imersivo, orientação paisagem). O template de export 4.7.2 precisa estar instalado.

## Estrutura

```
godot/
  project.godot            configuração (1080p, toque, renderizadores)
  scenes/Main.tscn         cena raiz (toda a árvore é construída em código)
  scripts/main.gd          orquestrador: mundo, simulação, entrada, VFX
  scripts/sim/             modelo climático/evolutivo e ferramentas
  scripts/world/           planeta procedural, câmera orbital, modo superfície
  scripts/ui/hud.gd        HUD desenhada à mão + joystick + cutscene
  scripts/audio/           síntese de áudio
  shaders/                 superfície, nuvens, atmosfera, céu, terreno
  docs/                    pesquisa e modelo de simulação
  build/web/               export HTML5 jogável
```

## Escopo (o que é e o que não é)

- **É**: jogo 3D jogável, procedural, com simulação climática real, duas escalas de
  câmera, controles de toque, cutscene e export para Android/Web.
- **Não é**: um clone com os assets, cenas ou textos do jogo original — nada foi
  copiado. Também não é arte "fotorrealista AAA": todo o visual é procedural
  (malhas + shaders), no estilo estilizado-científico, e roda em celular.
- As cutscenes são cartões de texto com câmera animada; não há vídeo pré-renderizado.
