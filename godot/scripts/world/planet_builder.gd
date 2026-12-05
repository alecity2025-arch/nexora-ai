class_name PlanetBuilder
extends RefCounted

## Gera a esfera do planeta (icosaedro subdividido), desloca os vértices
## pelo ruído e pinta os biomas por vértice. A geometria é calculada uma
## única vez; apenas as cores são recalculadas quando o clima muda.

const R := 10.0
const AMP := 0.30
const SUBDIV := 5

var seed_value := 1337
var noise_continent: FastNoiseLite
var noise_warp: FastNoiseLite
var noise_moist: FastNoiseLite
var noise_ridge: FastNoiseLite

var _verts: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _uv2: PackedVector2Array = PackedVector2Array()
var _faces: PackedInt32Array = PackedInt32Array()
var _dirs: PackedVector3Array = PackedVector3Array()
var _elev: PackedFloat32Array = PackedFloat32Array()
var _moist: PackedFloat32Array = PackedFloat32Array()
var _built := false

func _init(p_seed: int = 1337) -> void:
	seed_value = p_seed

	noise_continent = FastNoiseLite.new()
	noise_continent.seed = p_seed
	noise_continent.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_continent.frequency = 0.95
	noise_continent.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise_continent.fractal_octaves = 4
	noise_continent.fractal_lacunarity = 2.0
	noise_continent.fractal_gain = 0.5

	noise_warp = FastNoiseLite.new()
	noise_warp.seed = p_seed + 7
	noise_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_warp.frequency = 1.5

	noise_moist = FastNoiseLite.new()
	noise_moist.seed = p_seed + 31
	noise_moist.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_moist.frequency = 1.35
	noise_moist.fractal_octaves = 3

	noise_ridge = FastNoiseLite.new()
	noise_ridge.seed = p_seed + 53
	noise_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise_ridge.frequency = 1.6
	noise_ridge.fractal_octaves = 2

# ------------------------------------------------------------- amostragem
func elevation(dir: Vector3) -> float:
	var w := noise_warp.get_noise_3d(dir.x * 1.4, dir.y * 1.4, dir.z * 1.4) * 0.42
	var p := dir * 1.25 + Vector3(w, w * 0.7, w * 0.4)
	var h := noise_continent.get_noise_3d(p.x, p.y, p.z)
	var ridge := noise_ridge.get_noise_3d(dir.x * 2.0, dir.y * 2.0, dir.z * 2.0)
	h += ridge * 0.12 * maxf(h, 0.0)
	return clampf(h, -1.0, 1.0)

func moisture(dir: Vector3) -> float:
	return clampf(noise_moist.get_noise_3d(dir.x * 1.6, dir.y * 1.6, dir.z * 1.6) * 0.5 + 0.5, 0.0, 1.0)

func radius_at(dir: Vector3) -> float:
	return R + elevation(dir) * AMP

# ------------------------------------------------------------- geometria
func _ensure_geometry() -> void:
	if _built:
		return
	var ico := _icosphere(SUBDIV)
	_dirs = ico["verts"]
	_faces = ico["faces"]

	_verts.resize(_dirs.size())
	_normals.resize(_dirs.size())
	_uv2.resize(_dirs.size())
	_elev.resize(_dirs.size())
	_moist.resize(_dirs.size())

	for i in _dirs.size():
		var dir := _dirs[i]
		var e := elevation(dir)
		_elev[i] = e
		_moist[i] = moisture(dir)
		_verts[i] = dir * (R + e * AMP)
		_normals[i] = _normal_at(dir, e)
		_uv2[i] = Vector2(e, _moist[i])
	_built = true

func _normal_at(dir: Vector3, e: float) -> Vector3:
	var up := Vector3.UP if absf(dir.y) < 0.97 else Vector3.RIGHT
	var t1 := dir.cross(up).normalized()
	var t2 := dir.cross(t1)
	var eps := 0.006
	var e1 := elevation((dir + t1 * eps).normalized())
	var e2 := elevation((dir + t2 * eps).normalized())
	var s1 := (e1 - e) * AMP / (eps * R)
	var s2 := (e2 - e) * AMP / (eps * R)
	return (dir - t1 * s1 - t2 * s2).normalized()

func build_mesh(state: PlanetState) -> ArrayMesh:
	_ensure_geometry()
	var colors := PackedColorArray()
	colors.resize(_dirs.size())
	for i in _dirs.size():
		colors[i] = color_at(i, state)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = _faces

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# ------------------------------------------------------------- biomas
func color_at(i: int, state: PlanetState) -> Color:
	var dir := _dirs[i]
	var e := _elev[i]
	var m := _moist[i]
	var sea := state.sea_level()
	var lat := absf(dir.y)
	var temp := state.temperature_c()
	var life: float = state.biomass
	var ice: float = state.ice

	# leito oceânico
	if e < sea:
		var depth := clampf((sea - e) / 0.50, 0.0, 1.0)
		var water_col := Color(0.060, 0.260, 0.395).lerp(Color(0.012, 0.062, 0.155), depth)
		return Color(water_col.r, water_col.g, water_col.b, 0.0)

	var alt := clampf((e - sea) / maxf(1.0 - sea, 0.05), 0.0, 1.0)

	# rocha / areia / solo
	var rock_low := Color(0.235, 0.205, 0.175)
	var rock_high := Color(0.430, 0.410, 0.380)
	var sand := Color(0.660, 0.570, 0.400)
	var desert := Color(0.520, 0.410, 0.270)
	var grass := Color(0.245, 0.360, 0.150)
	var forest := Color(0.105, 0.220, 0.090)

	var base := rock_low.lerp(rock_high, smoothstep(0.25, 0.95, alt))
	if m < 0.52:
		base = base.lerp(desert, smoothstep(0.52, 0.18, m) * 0.85)
	if alt < 0.10:
		base = base.lerp(sand, smoothstep(0.10, 0.0, alt) * 0.8)

	# vegetação: cresce do equador para os polos conforme a biomassa
	var climate_band := clampf(1.0 - pow(lat, 1.6) * 1.15, 0.0, 1.0)
	var veg := clampf(life * 2.1 - 0.35, 0.0, 1.0)
	veg *= climate_band * smoothstep(0.02, 0.10, alt) * (1.0 - smoothstep(0.55, 0.85, alt))
	veg *= smoothstep(0.15, 0.45, m + life * 0.35)
	var veg_col := grass.lerp(forest, smoothstep(0.35, 0.85, m))
	base = base.lerp(veg_col, veg)

	# mundo muito quente: crosta queimada
	if temp > 55.0:
		var scorch := smoothstep(55.0, 140.0, temp)
		base = base.lerp(Color(0.165, 0.115, 0.095), scorch * 0.8)

	# mundo muito frio / altitude alta: neve
	var snow_line := smoothstep(0.0, -30.0, temp) * 0.9 + smoothstep(0.62, 0.92, alt) * 0.7
	snow_line = clampf(snow_line + (m - 0.5) * 0.1, 0.0, 1.0)
	base = base.lerp(Color(0.905, 0.940, 0.985), snow_line)

	# calotas polares
	var cap := smoothstep(0.58, 0.95, lat + (m - 0.5) * 0.10) * clampf(ice * 1.4, 0.0, 1.0)
	base = base.lerp(Color(0.915, 0.950, 0.995), cap)

	# máscara de emissão (lava)
	var emi := state.lava_glow() * clampf(1.0 - alt * 1.4, 0.0, 1.0)
	return Color(base.r, base.g, base.b, emi)

# ------------------------------------------------------------- icosaedro
var _ico_verts: PackedVector3Array = PackedVector3Array()
var _ico_cache: Dictionary = {}

func _icosphere(subdiv: int) -> Dictionary:
	var t := (1.0 + sqrt(5.0)) * 0.5
	_ico_verts = PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in _ico_verts.size():
		_ico_verts[i] = _ico_verts[i].normalized()
	_ico_cache.clear()

	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])

	for _level in subdiv:
		var next := PackedInt32Array()
		next.resize(faces.size() * 4)
		var w := 0
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _midpoint(a, b)
			var bc := _midpoint(b, c)
			var ca := _midpoint(c, a)
			next[w] = a; next[w + 1] = ab; next[w + 2] = ca
			next[w + 3] = b; next[w + 4] = bc; next[w + 5] = ab
			next[w + 6] = c; next[w + 7] = ca; next[w + 8] = bc
			next[w + 9] = ab; next[w + 10] = bc; next[w + 11] = ca
			w += 12
		faces = next
	return {"verts": _ico_verts, "faces": faces}

func _midpoint(a: int, b: int) -> int:
	var key := "%d_%d" % [mini(a, b), maxi(a, b)]
	if _ico_cache.has(key):
		return _ico_cache[key]
	_ico_verts.push_back((_ico_verts[a] + _ico_verts[b]).normalized())
	var idx := _ico_verts.size() - 1
	_ico_cache[key] = idx
	return idx
