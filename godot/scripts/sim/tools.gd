class_name PlanetTools
extends RefCounted

## Ferramentas do "jardineiro planetário". Cada uma altera o estado
## climático/evolutivo e devolve uma mensagem para o HUD.

const LIST := [
	{"id": "comet", "name": "Cometa", "hint": "Água + orgânicos", "color": Color(0.52, 0.80, 1.0)},
	{"id": "meteor", "name": "Meteoro", "hint": "Impacto + poeira", "color": Color(1.0, 0.56, 0.32)},
	{"id": "volcano", "name": "Vulcão", "hint": "CO₂ + calor", "color": Color(1.0, 0.40, 0.18)},
	{"id": "rain", "name": "Chuva", "hint": "Umidade + frescor", "color": Color(0.42, 0.74, 1.0)},
	{"id": "greenhouse", "name": "Estufa", "hint": "Aquece o mundo", "color": Color(1.0, 0.78, 0.34)},
	{"id": "ice", "name": "Glaciação", "hint": "Resfria + reflete", "color": Color(0.76, 0.93, 1.0)},
	{"id": "seed", "name": "Sementes", "hint": "Planta vegetação", "color": Color(0.56, 0.90, 0.46)},
	{"id": "cell", "name": "Células", "hint": "Primeira vida", "color": Color(0.66, 1.0, 0.76)},
]

static func info(id: String) -> Dictionary:
	for t in LIST:
		if t["id"] == id:
			return t
	return LIST[0]

## Aplica a ferramenta. Devolve {msg, vfx, ok}.
static func apply(id: String, s: PlanetState) -> Dictionary:
	match id:
		"comet":
			s.water = minf(s.water + 0.055, 1.0)
			s.h2o_ppm += 900.0
			s.ch4_ppm += 3.0
			s.dust = minf(s.dust + 0.06, 1.0)
			s.biomass *= 0.94
			s.note("Cometa: água entregue")
			return {"msg": "Cometa: +água, +orgânicos", "vfx": "comet", "ok": true}
		"meteor":
			s.dust = minf(s.dust + 0.42, 1.0)
			s.co2_ppm += 1200.0
			s.biomass *= 0.35
			s.water = maxf(0.0, s.water - 0.02)
			s.note("Impacto: poeira na estratosfera")
			return {"msg": "Impacto: extinção em massa", "vfx": "meteor", "ok": true}
		"volcano":
			s.co2_ppm += 2600.0
			s.ch4_ppm += 6.0
			s.dust = minf(s.dust + 0.10, 1.0)
			s.biomass *= 0.82
			s.note("Vulcanismo: CO₂ liberado")
			return {"msg": "Vulcão: +CO₂, +calor", "vfx": "volcano", "ok": true}
		"rain":
			s.h2o_ppm += 1600.0
			s.water = minf(s.water + 0.012, 1.0)
			s.albedo = minf(s.albedo + 0.004, 0.55)
			s.note("Chuva: umidade elevada")
			return {"msg": "Chuva: +umidade, -temperatura", "vfx": "rain", "ok": true}
		"greenhouse":
			s.co2_ppm += 2200.0
			s.ch4_ppm += 4.0
			s.note("Estufa: forçamento radiativo")
			return {"msg": "Estufa: +CO₂, aquece", "vfx": "greenhouse", "ok": true}
		"ice":
			s.albedo = minf(s.albedo + 0.035, 0.72)
			s.ice = minf(s.ice + 0.12, 1.0)
			s.note("Glaciação: albedo elevado")
			return {"msg": "Glaciação: -temperatura", "vfx": "ice", "ok": true}
		"seed":
			if s.habitability() < 0.15:
				return {"msg": "Hostil demais para plantas", "vfx": "fail", "ok": false}
			s.biomass = clampf(maxf(s.biomass, 0.05) + 0.05, 0.0, 1.0)
			s.evolution += 1.0
			s.note("Vegetação semeada")
			return {"msg": "Sementes: vegetação crescendo", "vfx": "seed", "ok": true}
		"cell":
			if s.habitability() < 0.22 or s.water < 0.04:
				return {"msg": "Sem água líquida suficiente", "vfx": "fail", "ok": false}
			s.biomass = clampf(maxf(s.biomass, 0.02) + 0.02, 0.0, 1.0)
			s.evolution += 1.5
			s.note("Primeiras células surgiram")
			return {"msg": "Células: a vida começou", "vfx": "cell", "ok": true}
	return {"msg": "Nada aconteceu", "vfx": "fail", "ok": false}
