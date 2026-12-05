class_name SurfaceView
extends Node3D

## Modo superfície: você desce ao planeta e caminha sobre o terreno
## procedural, com a mesma gravidade calculada em PlanetState.

const PATCH_SIZE := 520.0
const GRID := 140
const EYE := 1.75

var state: PlanetState
var builder: PlanetBuilder
var active := false

var terrain: MeshInstance3D
var trunks: MultiMeshInstance3D
var canopies: MultiMeshInstance3D
var creature_node: MultiMeshInstance3D
var cam: Camera3D

var origin_dir := Vector3(0.0, 0.0, 1.0)
var tangent_x := Vector3(1.0, 0.0, 0.0)
var tangent_z := Vector3(0.0, 0.0, 1.0)
var base_height := 0.0

var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := -0.05
var move_input := Vector2.ZERO

var _heights: PackedFloat32Array = PackedFloat32Array()
var _creatures: Array[Vector3] = []
var _creature_seed := 0.0
var mat_terrain: ShaderMaterial
var _last_biomass := -1.0

func setup(p_state: PlanetState, p_builder: PlanetBuilder) -> void:
	state = p_state
	builder = p_builder
	visible = false

	cam = Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.1
	cam.far = 3000.0
	add_child(cam)

	terrain = MeshInstance3D.new()
	add_child(terrain)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 3.2
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	trunks = _make_multimesh(trunk_mesh, 420)

	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.5
	canopy_mesh.height = 3.4
	canopy_mesh.radial_segments = 8
	canopy_mesh.rings = 5
	canopies = _make_multimesh(canopy_mesh, 420)

	var creature_mesh := CapsuleMesh.new()
	creature_mesh.radius = 0.35
	creature_mesh.height = 1.1
	creature_mesh.radial_segments = 6
	creature_mesh.rings = 3
	creature_node = _make_multimesh(creature_mesh, 60)

func _make_multimesh(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.metallic_specular = 0.15
	node.material_override = mat
	add_child(node)
	return node

# ---------------------------------------------------------------- entrada
func enter(dir: Vector3) -> void:
	origin_dir = dir.normalized()
	var up := Vector3.UP if absf(origin_dir.y) < 0.95 else Vector3.RIGHT
	tangent_x = origin_dir.cross(up).normalized()
	tangent_z = origin_dir.cross(tangent_x).normalized()
	base_height = builder.elevation(origin_dir)
	_build_patch()
	_scatter()
	pos = Vector3(0.0, _ground_at(0.0, 0.0) + EYE, 0.0)
	vel = Vector3.ZERO
	yaw = 0.0
	pitch = -0.05
	active = true
	visible = true
	cam.current = true

func leave() -> void:
	active = false
	visible = false

# ---------------------------------------------------------------- terreno
## Projeção local do terreno sobre a esfera: um deslocamento tangencial
## pequeno evita distorção e mantém o relevo coerente com o planeta.
const PATCH_ARC := 0.0022

func _dir_at(x: float, z: float) -> Vector3:
	return (origin_dir + (tangent_x * x + tangent_z * z) * PATCH_ARC).normalized()

func _height_at(x: float, z: float) -> float:
	var e := builder.elevation(_dir_at(x, z))
	return (e - base_height) * 55.0

func _build_patch() -> void:
	var step := PATCH_SIZE / float(GRID)
	var side := GRID + 1
	_heights.resize(side * side)
	for iz in side:
		for ix in side:
			var x := -PATCH_SIZE * 0.5 + ix * step
			var z := -PATCH_SIZE * 0.5 + iz * step
			_heights[iz * side + ix] = _height_at(x, z)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)

	for iz in side:
		for ix in side:
			var x := -PATCH_SIZE * 0.5 + ix * step
			var z := -PATCH_SIZE * 0.5 + iz * step
			var h := _heights[iz * side + ix]
			verts[iz * side + ix] = Vector3(x, h, z)

			var hl := _heights[iz * side + maxi(ix - 1, 0)]
			var hr := _heights[iz * side + mini(ix + 1, side - 1)]
			var hd := _heights[maxi(iz - 1, 0) * side + ix]
			var hu := _heights[mini(iz + 1, side - 1) * side + ix]
			var n := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			normals[iz * side + ix] = n
			colors[iz * side + ix] = _terrain_color(_dir_at(x, z), h, n)

	for iz in GRID:
		for ix in GRID:
			var a := iz * side + ix
			var b := a + 1
			var c := a + side
			var d := c + 1
			indices.append_array([a, c, b, b, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	mat_terrain = ShaderMaterial.new()
	mat_terrain.shader = load("res://shaders/terrain.gdshader")
	mat_terrain.set_shader_parameter("life", state.biomass)
	mat_terrain.set_shader_parameter("ice", state.ice)
	mat_terrain.set_shader_parameter("heat", state.lava_glow())
	mat_terrain.set_shader_parameter("sun_dir", Vector3(1, 0.35, 0.55).normalized())
	terrain.mesh = mesh
	terrain.material_override = mat_terrain

## Chamado pelo main periodicamente: atualiza shader e vegetação.
func refresh_visuals() -> void:
	if mat_terrain == null:
		return
	mat_terrain.set_shader_parameter("life", state.biomass)
	mat_terrain.set_shader_parameter("ice", state.ice)
	mat_terrain.set_shader_parameter("heat", state.lava_glow())
	if active and absf(state.biomass - _last_biomass) > 0.04:
		_last_biomass = state.biomass
		_scatter()

func _terrain_color(dir: Vector3, h: float, n: Vector3) -> Color:
	var m := builder.moisture(dir)
	var alt := clampf(h / 45.0, 0.0, 1.0)
	var base := Color(0.315, 0.285, 0.245).lerp(Color(0.470, 0.450, 0.425), alt)
	if m < 0.5:
		base = base.lerp(Color(0.560, 0.455, 0.320), smoothstep(0.5, 0.2, m) * 0.8)
	var veg := clampf(state.biomass * 2.2 - 0.30, 0.0, 1.0) * smoothstep(0.1, 0.4, m)
	base = base.lerp(Color(0.180, 0.300, 0.140).lerp(Color(0.110, 0.210, 0.100), m), veg)
	if state.temperature_c() < 2.0:
		base = base.lerp(Color(0.90, 0.93, 0.97), smoothstep(2.0, -18.0, state.temperature_c()) * 0.8)
	if state.temperature_c() > 60.0:
		base = base.lerp(Color(0.18, 0.13, 0.11), smoothstep(60.0, 150.0, state.temperature_c()) * 0.7)
	if n.y < 0.72:
		base = base.lerp(Color(0.27, 0.25, 0.23), 0.7)
	return base

func _ground_at(x: float, z: float) -> float:
	var step := PATCH_SIZE / float(GRID)
	var side := GRID + 1
	var fx := (x + PATCH_SIZE * 0.5) / step
	var fz := (z + PATCH_SIZE * 0.5) / step
	var ix := clampi(int(fx), 0, GRID - 1)
	var iz := clampi(int(fz), 0, GRID - 1)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var h00 := _heights[iz * side + ix]
	var h10 := _heights[iz * side + ix + 1]
	var h01 := _heights[(iz + 1) * side + ix]
	var h11 := _heights[(iz + 1) * side + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

# ---------------------------------------------------------------- cenário
func _scatter() -> void:
	var tree_count := int(clampf(state.biomass * 380.0, 0.0, 400.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(state.seed_value) + 991
	var placed := 0
	for _i in 900:
		if placed >= tree_count:
			break
		var x := rng.randf_range(-230.0, 230.0)
		var z := rng.randf_range(-230.0, 230.0)
		if Vector2(x, z).length() > 240.0:
			continue
		var h := _ground_at(x, z)
		var dir := _dir_at(x, z)
		if builder.elevation(dir) < state.sea_level() + 0.02:
			continue
		var scale := rng.randf_range(0.75, 1.5)
		var basis := Basis.IDENTITY.scaled(Vector3(scale, scale * rng.randf_range(0.85, 1.35), scale))
		var t := Transform3D(basis, Vector3(x, h + 1.4 * scale, z))
		trunks.multimesh.set_instance_transform(placed, t)
		trunks.multimesh.set_instance_color(placed, Color(0.30, 0.22, 0.16))
		var canopy := Transform3D(
			Basis.IDENTITY.scaled(Vector3(scale, scale * 1.15, scale)),
			Vector3(x, h + 3.6 * scale, z)
		)
		canopies.multimesh.set_instance_transform(placed, canopy)
		var green := Color(0.16, 0.34, 0.14).lerp(Color(0.24, 0.42, 0.18), rng.randf())
		canopies.multimesh.set_instance_color(placed, green)
		placed += 1
	trunks.multimesh.visible_instance_count = placed
	canopies.multimesh.visible_instance_count = placed

	_creatures.clear()
	var creature_count := 0
	if state.stage >= 3:
		creature_count = int(clampf(state.biomass * 50.0, 0.0, 55.0))
	for i in creature_count:
		_creatures.append(Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0)))
		creature_node.multimesh.set_instance_color(i, Color(0.72, 0.55, 0.40))
	creature_node.multimesh.visible_instance_count = creature_count
	_creature_seed = 0.0

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if not active:
		return
	var speed := 15.0
	var dir := Vector3(move_input.x, 0.0, move_input.y)
	var basis := Basis(Vector3.UP, yaw)
	var wish := (basis * Vector3(dir.x, 0.0, dir.z)) * speed
	pos.x += wish.x * delta
	pos.z += wish.z * delta

	var g := state.surface_gravity() * 0.55
	vel.y -= g * delta
	pos.y += vel.y * delta

	var ground := _ground_at(pos.x, pos.z) + EYE
	if pos.y <= ground:
		pos.y = ground
		vel.y = 0.0
	pos.x = clampf(pos.x, -220.0, 220.0)
	pos.z = clampf(pos.z, -220.0, 220.0)

	cam.position = pos
	cam.rotation = Vector3(pitch, yaw, 0.0)

	_creature_seed += delta
	var n := _creatures.size()
	for i in n:
		var p := _creatures[i]
		var wobble := sin(_creature_seed * 0.7 + i * 1.7)
		p.x += cos(_creature_seed * 0.35 + i) * delta * 2.2
		p.z += wobble * delta * 1.6
		_creatures[i] = p
		var y := _ground_at(p.x, p.z) + 0.55
		var b := Basis(Vector3.UP, _creature_seed * 0.6 + i)
		creature_node.multimesh.set_instance_transform(i, Transform3D(b, Vector3(p.x, y, p.z)))
