# Pesquisa — *Planetary Life* (Sotenbox)

Levantamento feito antes de escrever qualquer linha do TERRAVIVA. Fontes públicas:
página da Steam (app 2471970), site do estúdio (`sotenbox.com/planetary-life`) e os
devlogs oficiais no YouTube (`@sotenbox`).

## Ficha

| Item | Dado |
| --- | --- |
| Nome | **Planetary Life** |
| Estúdio / publicadora | **Sotenbox** (desenvolvedor independente) |
| Plataforma | **Steam**, Windows (Early Access desde **15/08/2025**) |
| Recepção | "Muito Positiva" — 969 análises, 94% positivas (dados da página na data da pesquisa) |
| Gênero | God game / sandbox de simulação científica |
| Tagline oficial | "Manipulate climate, add plants and evolve creatures in this planet and life sandbox simulation game. From cells to civilizations, spread life throughout the whole planet. Or just enjoy watching your creation burn!" |
| Tags da loja | God Game, Sandbox, Simulation, Science, Strategy, Nature, Education, Procedural Generation, Life Sim, Relaxing, Management, Colony Sim, Cute, Resource Management, Family Friendly, Atmospheric |

## O que o jogo faz (a partir das fontes)

- **Simulação de planeta inteiro**: clima, atmosfera e biosfera evoluem juntos.
- **Progressão de vida**: célula → planta → criatura → civilização.
- **Ferramentas de "jardineiro"**: cometas, meteoros, ondas de maré, gases de estufa,
  plantas, criaturas — o jogador injeta matéria e energia e observa o resultado.
- **Geração procedural**: planetas, plantas, árvores e criaturas 3D são gerados por
  código (devlog #1: "Adding procedural 3D creatures, meteors, tidal waves";
  devlog #7: "Creating Procedural Planets Using SCIENCE").
- **Duas escalas de câmera**: visão orbital do planeta e visão de superfície, em que
  se caminha sobre o planeta procedural (devlog: "Walking a procedural planet").
- **Interface de leitura científica**: painéis de temperatura, atmosfera, água,
  biomassa (devlog #3: "The new UI of my planet").
- **Estágio de célula com regras próprias** (devlog #6: "The Cell Stage explained!").
- **Tom**: relaxante e "fofo" ao mesmo tempo que permite catástrofes (o próprio texto
  da loja convida a "assistir sua criação queimar").

## O que **não** foi possível confirmar

- **Engine**: não há declaração pública inequívoca da engine nas fontes consultadas.
  Os devlogs mostram geração procedural de malhas e shaders; nada além disso foi
  assumido no TERRAVIVA.
- **Código, fórmulas internas e arquivos de arte** não são públicos. Nada do jogo
  original foi copiado: o TERRAVIVA é uma implementação original inspirada nas
  *mecânicas descritas publicamente*.
- **Versão mobile**: não foi encontrada versão oficial para Android/iOS. O TERRAVIVA
  foi desenhado do zero para toque.

## O que o TERRAVIVA pega emprestado (e como)

| Elemento de *Planetary Life* | Implementação original no TERRAVIVA |
| --- | --- |
| Sandbox de clima e vida | `PlanetState` com modelo radiativo, água, gelo, O₂ e biomassa |
| Ferramentas de intervenção | 8 ferramentas (cometa, meteoro, vulcão, chuva, estufa, glaciação, sementes, células) |
| Escala orbital + escala de superfície | Câmera orbital e `SurfaceView` com terreno procedural caminhável |
| Planeta procedural | Icosaedro subdividido + FBM com domain warping + biomas por vértice |
| Criaturas/plantas procedurais | Árvores e criaturas em `MultiMesh` geradas em tempo de execução |
| Leitura científica na HUD | Painel de temperatura, água, O₂, biomassa e habitabilidade |
| "Assistir a criação queimar" | Meteoros extinguem biosfera; vulcões aquecem; era glacial resfria |

Nenhum asset, som, texto, shader ou arquivo de projeto do jogo original foi usado.
