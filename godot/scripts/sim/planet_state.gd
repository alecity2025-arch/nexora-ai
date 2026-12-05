class_name PlanetState
extends RefCounted

## Modelo climático e de evolução do planeta.
## Fórmulas documentadas em docs/DESIGN.md (Stefan-Boltzmann, forçamento
## radiativo logarítmico, escape de Jeans, crescimento logístico).

const G := 6.674e-11
const SIGMA := 5.670374419e-8
const L_SUN := 3.828e26
const M_EARTH := 5.972e24
const AU := 1.495978707e11
const K_B := 1.380649e-23
const U_AMU := 1.66053906660e-27

const STAGE_NAMES := ["Estéril", "Primordial", "Flora", "Fauna", "Civilização"]

var seed_value := 1337

# --- Parâmetros físicos do mundo
var radius_km := 6371.0
var mass_earth := 1.0
var distance_au := 1.0

# --- Composição atmosférica (ppm)
var n2_ppm := 780000.0
var co2_ppm := 9000.0
var ch4_ppm := 2.0
var o2_ppm := 120.0
var h2o_ppm := 2500.0

# --- Superfície
var water := 0.22
var ice := 0.0
var biomass := 0.0
var dust := 0.0
var albedo := 0.30

# --- Tempo geológico
var years := 0.0
var evolution := 0.0
var stage := 0
var events: Array[String] = []

# ---------------------------------------------------------------- física
func surface_gravity() -> float:
	return G * mass_earth * M_EARTH / pow(radius_km * 1000.0, 2.0)

func escape_velocity() -> float:
	return sqrt(2.0 * G * mass_earth * M_EARTH / (radius_km * 1000.0))

func solar_flux() -> float:
	var d: float = distance_au * AU
	return L_SUN / (4.0 * PI * d * d)

func pressure_bar() -> float:
	var total: float = n2_ppm + co2_ppm + o2_ppm + ch4_ppm + h2o_ppm
	return total / 1.0e6 * 1.013

func oxygen_pct() -> float:
	return o2_ppm / 1.0e4

func effective_albedo() -> float:
	return clampf(albedo + ice * 0.35 + dust * 0.18, 0.04, 0.90)

## T_eq = ((S (1 - a)) / (4 sigma))^1/4
func equilibrium_k() -> float:
	return pow(solar_flux() * (1.0 - effective_albedo()) / (4.0 * SIGMA), 0.25)

## Fração de atmosfera retida pela gravidade (escape de Jeans).
func retention() -> float:
	var v_thermal := sqrt(2.0 * K_B * equilibrium_k() / (29.0 * U_AMU))
	return clampf(smoothstep(3.0, 9.0, escape_velocity() / maxf(v_thermal, 1.0)), 0.0, 1.0)

## Forçamento radiativo: CO2/CH4 logarítmicos (dT = lambda ln(C/C0)) e
## vapor d'água saturante. Calibrado para ~30 K na Terra pré-industrial.
func greenhouse_k() -> float:
	var dt := 2.2 * log(maxf(co2_ppm, 1.0) / 280.0) / log(2.0)
	dt += 0.35 * log(maxf(ch4_ppm, 0.05) / 1.7) / log(2.0)
	dt += 30.0 * log(1.0 + maxf(h2o_ppm, 0.0) / 400.0) / log(1.0 + 2500.0 / 400.0)
	return maxf(dt, 0.0) * retention()

func temperature_k() -> float:
	return equilibrium_k() + greenhouse_k()

func temperature_c() -> float:
	return temperature_k() - 273.15

func sea_level() -> float:
	return clampf(-0.34 + water * 0.95, -0.34, 0.62)

func cloud_coverage() -> float:
	return clampf(0.10 + water * 1.05 + (h2o_ppm - 2500.0) / 40000.0, 0.03, 0.95)

## Habitabilidade 0..1: gaussiana de temperatura * água * pressão.
func habitability() -> float:
	var t := temperature_c()
	var tf := exp(-pow((t - 18.0) / 24.0, 2.0))
	var wf := smoothstep(0.03, 0.22, water) * (1.0 - smoothstep(0.90, 1.0, water))
	var pf := smoothstep(0.30, 0.65, pressure_bar()) * (1.0 - smoothstep(4.5, 12.0, pressure_bar()))
	return clampf(tf * wf * pf * retention(), 0.0, 1.0)

func city_lights() -> float:
	return smoothstep(140.0, 240.0, evolution)

func lava_glow() -> float:
	return smoothstep(70.0, 200.0, temperature_c())

func stage_name() -> String:
	return STAGE_NAMES[clampi(stage, 0, STAGE_NAMES.size() - 1)]

func weather_name() -> String:
	var t := temperature_c()
	if ice > 0.55:
		return "Era glacial"
	if t > 120.0:
		return "Forno vulcânico"
	if t > 45.0:
		return "Calor extremo"
	if t < -10.0:
		return "Congelamento"
	if water > 0.75:
		return "Oceano global"
	if cloud_coverage() > 0.65:
		return "Céu carregado"
	if biomass > 0.55:
		return "Biosfera densa"
	return "Céu limpo"

func stage_hint() -> String:
	match stage:
		0:
			return "Traga água com cometas e aqueça com gases de estufa."
		1:
			return "As primeiras células precisam de água líquida e calor ameno."
		2:
			return "A vegetação libera oxigênio. Proteja-a de impactos."
		3:
			return "A fauna exige oxigênio acima de 10%."
		_:
			return "Sua civilização precisa de um clima estável."
	return ""

# ---------------------------------------------------------------- simulação
func update(dt: float) -> void:
	if dt <= 0.0:
		return
	years += dt
	dust = maxf(0.0, dust - 0.006 * dt)

	var t := temperature_c()

	# gelo segue a temperatura com inércia térmica
	var target_ice := clampf(inverse_lerp(15.0, -30.0, t), 0.0, 1.0) * 0.85
	ice = lerpf(ice, target_ice, clampf(0.10 * dt, 0.0, 1.0))

	# água evapora no calor extremo
	if t > 105.0:
		var evap: float = minf(water, 0.0006 * dt * (t - 100.0))
		water -= evap
		h2o_ppm += evap * 6000.0

	# crescimento logístico da biomassa: dN/dt = r N (1 - N/K)
	var k := habitability() * (1.0 - ice * 0.9)
	if biomass > 0.001:
		var growth: float = 0.55 * biomass * (1.0 - biomass / maxf(k, 0.02))
		if k < 0.05:
			growth = -0.25 * biomass
		biomass = clampf(biomass + growth * dt, 0.0, 1.0)

	# fotossíntese e respiração
	var produced: float = biomass * 240.0 * dt
	var consumed: float = o2_ppm * 0.0009 * dt + biomass * 35.0 * dt
	o2_ppm = clampf(o2_ppm + produced - consumed, 0.0, 350000.0)

	# pontos de evolução acumulados quando há biosfera
	if biomass > 0.02:
		evolution += habitability() * (0.25 + biomass) * dt * 0.55

	_update_stage()

func _update_stage() -> void:
	var s := 0
	if biomass > 0.015:
		s = 1
	if evolution >= 12.0 and biomass > 0.08:
		s = 2
	if evolution >= 45.0 and biomass > 0.25:
		s = 3
	if evolution >= 140.0 and biomass > 0.45:
		s = 4
	if s != stage:
		stage = s
		events.push_front("Estágio: %s" % stage_name())
		if events.size() > 6:
			events.resize(6)

func note(text: String) -> void:
	events.push_front(text)
	if events.size() > 6:
		events.resize(6)

func snapshot() -> Dictionary:
	return {
		"stage": stage,
		"stage_name": stage_name(),
		"weather": weather_name(),
		"temperature": snappedf(temperature_c(), 0.1),
		"water": snappedf(water, 0.001),
		"o2": snappedf(oxygen_pct(), 0.01),
		"biomass": snappedf(biomass, 0.001),
		"habitability": snappedf(habitability(), 0.001),
		"pressure": snappedf(pressure_bar(), 0.01),
		"gravity": snappedf(surface_gravity(), 0.01),
		"ice": snappedf(ice, 0.001),
		"evolution": snappedf(evolution, 0.1),
		"years": snappedf(years, 0.1),
	}
