class_name PlanetNode
extends Node3D

## Camadas visuais do planeta: superfície (continentes + oceanos no mesmo
## mesh), nuvens e halo atmosférico.

const R := PlanetBuilder.R

var state: PlanetState
var builder: PlanetBuilder

var land: MeshInstance3D
var clouds: MeshInstance3D
var atmosphere: MeshInstance3D

var mat_land: ShaderMaterial
var mat_clouds: ShaderMaterial
var mat_atmo: ShaderMaterial

var sun_dir := Vector3(1, 0.35, 0.55).normalized()
var _sig := -999.0

func setup(p_state: PlanetState, p_builder: PlanetBuilder) -> void:
	state = p_state
	builder = p_builder

	land = MeshInstance3D.new()
	land.name = "Land"
	land.mesh = builder.build_mesh(state)
	mat_land = ShaderMaterial.new()
	mat_land.shader = load("res://shaders/planet_land.gdshader")
	land.material_override = mat_land
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)

	clouds = MeshInstance3D.new()
	clouds.name = "Clouds"
	var csphere := SphereMesh.new()
	csphere.radius = 1.0
	csphere.height = 2.0
	csphere.radial_segments = 96
	csphere.rings = 48
	clouds.mesh = csphere
	mat_clouds = ShaderMaterial.new()
	mat_clouds.shader = load("res://shaders/clouds.gdshader")
	clouds.material_override = mat_clouds
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(clouds)

	atmosphere = MeshInstance3D.new()
	atmosphere.name = "Atmosphere"
	var asphere := SphereMesh.new()
	asphere.radius = 1.0
	asphere.height = 2.0
	asphere.radial_segments = 96
	asphere.rings = 48
	atmosphere.mesh = asphere
	mat_atmo = ShaderMaterial.new()
	mat_atmo.shader = load("res://shaders/atmosphere.gdshader")
	atmosphere.material_override = mat_atmo
	atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(atmosphere)

	refresh()

## Recalcula cores (quando o clima muda) e parâmetros dos shaders.
func refresh() -> void:
	var sig := state.temperature_c() * 3.1 + state.biomass * 91.0 \
		+ state.ice * 57.0 + state.water * 33.0 + state.evolution * 0.7
	if absf(sig - _sig) > 0.01:
		_sig = sig
		land.mesh = builder.build_mesh(state)

	clouds.scale = Vector3.ONE * (R * 1.035)
	atmosphere.scale = Vector3.ONE * (R * 1.075)

	mat_land.set_shader_parameter("sea_level", state.sea_level())
	mat_land.set_shader_parameter("life", state.biomass)
	mat_land.set_shader_parameter("ice", state.ice)
	mat_land.set_shader_parameter("heat", state.lava_glow())
	mat_land.set_shader_parameter("city", state.city_lights())
	mat_land.set_shader_parameter("wetness", state.water)
	mat_land.set_shader_parameter("sun_dir", sun_dir)

	mat_clouds.set_shader_parameter("sun_dir", sun_dir)
	mat_clouds.set_shader_parameter("coverage", state.cloud_coverage())
	mat_clouds.set_shader_parameter("opacity", clampf(0.45 + state.water * 0.45, 0.35, 0.9))

	mat_atmo.set_shader_parameter("sun_dir", sun_dir)
	mat_atmo.set_shader_parameter("density", clampf(0.30 + state.pressure_bar() * 0.45, 0.15, 1.3))
	var atm_col := Color(0.30, 0.56, 1.0)
	if state.co2_ppm > 20000.0:
		atm_col = atm_col.lerp(Color(0.95, 0.72, 0.42), clampf((state.co2_ppm - 20000.0) / 60000.0, 0.0, 0.8))
	mat_atmo.set_shader_parameter("atm_color", atm_col)

func spin(delta: float) -> void:
	rotate_y(delta * 0.035)
	clouds.rotate_y(delta * 0.055)
