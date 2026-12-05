# TERRAVIVA — modelo de simulação

Documento técnico do que roda em `scripts/sim/planet_state.gd`. Todas as fórmulas
abaixo estão implementadas e são recalculadas a cada subpasso da simulação.

## 1. Corpo planetário

```
g      = G · M / R²                      (gravidade superficial)
v_esc  = √(2 · G · M / R)                (velocidade de escape)
S      = L☉ / (4π d²)                    (fluxo solar)
```

Com `M = massa_terrestre · M⊕`, `R = raio_km · 1000`. O valor de `g` alimenta
diretamente a gravidade do modo superfície (`SurfaceView`), então um planeta mais
massivo faz o personagem cair mais rápido.

## 2. Balanço radiativo

```
T_eq = ((S · (1 - a)) / (4σ))^¼          Stefan–Boltzmann
a    = a₀ + 0.35·gelo + 0.18·poeira      albedo efetivo
```

O albedo cresce com gelo e com poeira de impacto — por isso um inverno de impacto
esfria o planeta e pode se realimentar (mais gelo → mais reflexão → mais frio).

## 3. Efeito estufa

Forçamento logarítmico para CO₂ e CH₄, mais um termo saturante de vapor d'água
calibrado para ~30 K na Terra pré-industrial:

```
ΔT = 2.2·log₂(CO₂/280)
   + 0.35·log₂(CH₄/1.7)
   + 30·ln(1 + H₂O/400) / ln(1 + 2500/400)
T  = T_eq + ΔT·retenção
```

`retenção` é a fração de atmosfera que a gravidade segura (ver §4). Planetas com
gravidade baixa perdem atmosfera e o efeito estufa desaparece.

## 4. Escape de Jeans

```
v_th = √(2·k·T / (29 u))                 velocidade térmica média
retenção = smoothstep(3, 9, v_esc / v_th)
```

## 5. Água e gelo

- Nível do mar: `sea = -0.34 + 0.95·água` (limitado a `[-0.34, 0.62]`).
- Gelo persegue `inverse_lerp(15 °C, -30 °C, T)` com inércia térmica
  (`lerp(ice, alvo, 0.10·dt)`).
- Acima de 105 °C a água evapora e vira vapor (`H₂O` em ppm), aumentando a estufa.

## 6. Biosfera

Crescimento logístico com capacidade de suporte dada pela habitabilidade:

```
dN/dt = r · N · (1 - N/K),  r = 0.55
K     = habitabilidade · (1 - 0.9·gelo)
```

Habitabilidade é o produto de três fatores:

```
f_temp  = exp(-((T - 18)/24)²)                    gaussiana térmica
f_água  = smoothstep(0.03, 0.22, água) · (1 - smoothstep(0.90, 1.0, água))
f_press = smoothstep(0.30, 0.65, bar) · (1 - smoothstep(4.5, 12, bar))
hab     = f_temp · f_água · f_press · retenção
```

## 7. Oxigênio e evolução

```
dO₂ = (biomassa · 240 - O₂ · 0.0009 - biomassa · 35) · dt
evolução += habitabilidade · (0.25 + biomassa) · 0.55 · dt     (se biomassa > 2%)
```

Estágios (limiares de evolução **e** biomassa):

| Estágio | Condição |
| --- | --- |
| 0 · Estéril | biomassa ≤ 1,5% |
| 1 · Primordial | biomassa > 1,5% |
| 2 · Flora | evolução ≥ 12 e biomassa > 8% |
| 3 · Fauna | evolução ≥ 45 e biomassa > 25% |
| 4 · Civilização | evolução ≥ 140 e biomassa > 45% |

Luzes noturnas de civilização aparecem em `smoothstep(140, 240, evolução)`.

## 8. Estabilidade numérica

A 100× a simulação avança até 100 Ma por segundo. O `main.gd` fatia o passo em
subpassos de no máximo **0,35 Ma**, o que mantém a integração de Euler estável
(sem oscilação da biomassa) e o clima coerente.

## 9. Ferramentas

| Ferramenta | Efeito |
| --- | --- |
| Cometa | +5,5% água, +900 ppm H₂O, +3 ppm CH₄, poeira leve |
| Meteoro | +42% poeira (resfria), +1200 ppm CO₂, biomassa ×0,35 |
| Vulcão | +2600 ppm CO₂, +6 ppm CH₄, biomassa ×0,82 |
| Chuva | +1600 ppm H₂O, +1,2% água, albedo +0,004 |
| Estufa | +2200 ppm CO₂, +4 ppm CH₄ |
| Glaciação | albedo +0,035, gelo +12% |
| Sementes | exige habitabilidade ≥ 15%; biomassa → ≥10% |
| Células | exige habitabilidade ≥ 22% e água ≥ 4%; inicia a biosfera |

## 10. Planeta procedural

- Icosaedro subdividido 5× → **10 242 vértices / 20 480 triângulos**.
- Elevação: FBM (4 oitavas) + domain warping + rugosidade ridged.
- Normais analíticas por diferença central (sem depender de `generate_normals`).
- Bioma por vértice: leito oceânico, areia, deserto, rocha, vegetação, neve e calota.
- A cor é recalculada quando a assinatura do clima muda (temperatura, água, gelo,
  biomassa, evolução), no máximo a cada 0,4 s.

## 11. Modo superfície

- Patch de 520 × 520 unidades, grade 140 × 140, amostrando **o mesmo campo de ruído**
  do planeta (`PATCH_ARC = 0.0022` de deslocamento tangencial por unidade).
- Gravidade real do planeta (`state.surface_gravity()`), câmera na altura dos olhos.
- Árvores e criaturas em `MultiMesh`, quantidade derivada da biomassa e do estágio.
