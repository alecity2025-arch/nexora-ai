extends Node3D

## TERRAVIVA — orquestrador: constrói o mundo, roda a simulação e liga
## entrada de toque, HUD, câmera e áudio.

var sun_dir := Vector3(1.0, 0.34, 0.55).normalized()
const VFX_COLORS := {
	"comet": Color(0.62, 0.86, 1.0),
	"meteor": Color(1.0, 0.55, 0.30),
	"volcano": Color(1.0, 0.38, 0.18),
	"rain": Color(0.42, 0.72, 1.0),
	"greenhouse": Color(1.0, 0.80, 0.35),
	"ice": Color(0.80, 0.94, 1.0),
	"seed": Color(0.55, 0.95, 0.50),
	"cell": Color(0.65, 1.0, 0.80),
	"fail": Color(1.0, 0.35, 0.35),
}

var state: PlanetState
var builder: PlanetBuilder
var planet: PlanetNode
var camera: OrbitCamera
var surface: SurfaceView
var hud: HUD
var audio: Soundscape
var world_env: WorldEnvironment
var sun: DirectionalLight3D

var speed := 10.0
var paused := false
var selected_tool := "comet"
var in_surface := false
var joy := Vector2.ZERO

var _refresh_t := 0.0
var _publish_t := 0.0
var _vfx: Array = []

func _ready() -> void:
	state = PlanetState.new()
	state.seed_value = randi() % 90000 + 1000
	builder = PlanetBuilder.new(state.seed_value)

	_setup_world()

	planet = PlanetNode.new()
	planet.name = "Planet"
	add_child(planet)
	planet.setup(state, builder)

	camera = OrbitCamera.new()
	camera.name = "OrbitCamera"
	add_child(camera)
	camera.setup(Vector3.ZERO, PlanetBuilder.R * 3.35)
	camera.current = true
	camera.auto_spin(0.075)

	surface = SurfaceView.new()
	surface.name = "Surface"
	add_child(surface)
	surface.setup(state, builder)

	_setup_hud()

	audio = Soundscape.new()
	audio.name = "Soundscape"
	add_child(audio)

# ------------------------------------------------------------------ mundo
func _setup_world() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.20, 0.26, 0.40)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.02
	e.adjustment_contrast = 1.05
	e.adjustment_saturation = 1.08
	e.fog_enabled = false
	e.fog_light_color = Color(0.42, 0.52, 0.68)
	e.fog_sky_affect = 0.0

	world_env = WorldEnvironment.new()
	world_env.environment = e
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.97, 0.93)
	sun.shadow_enabled = false
	sun.light_angular_distance = 0.4
	add_child(sun)
	sun.transform = Transform3D(Basis.looking_at(-sun_dir, Vector3.UP), Vector3.ZERO)

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = HUD.new()
	hud.state = state
	layer.add_child(hud)
	hud.tool_pressed.connect(_on_tool_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.pause_pressed.connect(_on_pause)
	hud.surface_pressed.connect(_toggle_surface)
	hud.orbit_drag.connect(func(d: Vector2) -> void: camera.orbit(d))
	hud.zoom.connect(func(f: float) -> void: camera.zoom(f))
	hud.tap_planet.connect(_on_tap_planet)
	hud.joystick_move.connect(_on_joystick)
	hud.cutscene_finished.connect(_on_cutscene_finished)

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	var running := not paused and not hud.cutscene
	var sim_dt: float = clampf(delta * speed, 0.0, 60.0) if running else 0.0
	# subpassos: mantém a integração estável mesmo a 100x
	var remaining := sim_dt
	while remaining > 0.0001:
		var step := minf(remaining, 0.35)
		state.update(step)
		remaining -= step

	planet.spin(delta)

	_refresh_t += delta
	if _refresh_t > 0.40:
		_refresh_t = 0.0
		planet.refresh()
		surface.refresh_visuals()

	if not in_surface:
		camera.orbit(joy * delta * 260.0)

	_update_vfx(delta)

	_publish_t += delta
	if _publish_t > 0.35:
		_publish_t = 0.0
		_publish()

# ------------------------------------------------------------------ ações
func _on_tool_pressed(id: String) -> void:
	_apply_tool(id, null)

func _apply_tool(id: String, world_point) -> void:
	selected_tool = id
	hud.selected_tool = id
	var res := PlanetTools.apply(id, state)
	hud.toast(res["msg"])
	if audio != null:
		audio.play(res["vfx"])
	var p: Vector3 = world_point if world_point != null else _random_visible_point()
	_spawn_vfx(res["vfx"], p)
	planet.refresh()

func _on_speed_pressed(index: int) -> void:
	speed = HUD.SPEEDS[clampi(index, 0, HUD.SPEEDS.size() - 1)]
	hud.speed_index = index
	paused = false
	hud.paused = false

func _on_pause() -> void:
	paused = not paused
	hud.paused = paused

func _on_joystick(v: Vector2) -> void:
	joy = v
	if in_surface:
		surface.move_input = Vector2(v.x, v.y)

func _on_tap_planet(pos: Vector2) -> void:
	if in_surface:
		return
	var from := camera.project_ray_origin(pos)
	var dir := camera.project_ray_normal(pos)
	var hit = _ray_sphere(from, dir, PlanetBuilder.R * 1.03)
	if hit != null:
		_apply_tool(selected_tool, hit)

func _on_cutscene_finished() -> void:
	camera.auto_spin(0.0)
	hud.toast("Seu planeta está nas suas mãos")

func _toggle_surface() -> void:
	in_surface = not in_surface
	hud.in_surface = in_surface
	if in_surface:
		surface.enter(_find_land())
		planet.visible = false
		camera.current = false
		world_env.environment.fog_enabled = true
		world_env.environment.fog_density = 0.0035
		world_env.environment.fog_aerial_perspective = 0.45
	else:
		surface.leave()
		planet.visible = true
		camera.current = true
		world_env.environment.fog_enabled = false

func _find_land() -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = state.seed_value + 7
	var best := Vector3.UP
	var best_h := -2.0
	for _i in 240:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.1:
			continue
		d = d.normalized()
		var h := builder.elevation(d)
		if h > best_h and h > state.sea_level() + 0.05:
			best_h = h
			best = d
	return best

# ------------------------------------------------------------------ vfx
func _spawn_vfx(kind: String, world_point: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 12
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var col: Color = VFX_COLORS.get(kind, Color(1, 1, 1))
	mat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(mi)
	mi.global_position = world_point
	mi.scale = Vector3.ONE * 0.2
	_vfx.append({"node": mi, "mat": mat, "t": 0.0, "base": col})

func _update_vfx(delta: float) -> void:
	var i := _vfx.size() - 1
	while i >= 0:
		var v: Dictionary = _vfx[i]
		v["t"] += delta
		var t: float = v["t"]
		if t > 1.1:
			(v["node"] as Node).queue_free()
			_vfx.remove_at(i)
		else:
			var node: MeshInstance3D = v["node"]
			var s := 0.25 + t * 2.6
			node.scale = Vector3.ONE * s
			var mat: StandardMaterial3D = v["mat"]
			var a := clampf(1.0 - t / 1.1, 0.0, 1.0)
			var c: Color = v["base"]
			mat.albedo_color = Color(c.r, c.g, c.b, a * 0.9)
		i -= 1

func _random_visible_point() -> Vector3:
	var to_cam := (camera.global_position - planet.global_position).normalized()
	var d := (to_cam + Vector3(randf_range(-0.55, 0.55), randf_range(-0.45, 0.45), randf_range(-0.55, 0.55))).normalized()
	return planet.to_global(d * PlanetBuilder.R * 1.01)

func _ray_sphere(origin: Vector3, dir: Vector3, radius: float):
	var oc := origin
	var b := oc.dot(dir)
	var c := oc.dot(oc) - radius * radius
	var disc := b * b - c
	if disc < 0.0:
		return null
	var t := -b - sqrt(disc)
	if t < 0.0:
		return null
	return origin + dir * t

# ------------------------------------------------------------------ bridge
func _publish() -> void:
	if not OS.has_feature("web"):
		return
	var snap := state.snapshot()
	snap["tool"] = selected_tool
	snap["speed"] = speed
	snap["paused"] = paused
	snap["surface"] = in_surface
	snap["cutscene"] = hud.cutscene
	snap["fps"] = Engine.get_frames_per_second()
	JavaScriptBridge.eval("window.__PL_STATE=%s;" % JSON.stringify(snap), true)
