class_name OrbitCamera
extends Camera3D

## Câmera orbital com suavização. Usada na visão de planeta.

var target := Vector3.ZERO
var yaw := 0.55
var pitch := 0.22
var dist := 27.0
var min_dist := 13.5
var max_dist := 52.0

var _yaw := 0.55
var _pitch := 0.22
var _dist := 27.0
var _auto := 0.0

func setup(p_target: Vector3, p_dist: float) -> void:
	target = p_target
	dist = p_dist
	min_dist = PlanetBuilder.R * 1.35
	max_dist = PlanetBuilder.R * 5.2
	_yaw = yaw
	_pitch = pitch
	_dist = dist
	near = 0.1
	far = 4000.0
	fov = 42.0
	_apply(1.0)

func orbit(delta_px: Vector2) -> void:
	yaw -= delta_px.x * 0.006
	pitch = clampf(pitch + delta_px.y * 0.006, -1.25, 1.25)

func zoom(factor: float) -> void:
	dist = clampf(dist * factor, min_dist, max_dist)

func auto_spin(amount: float) -> void:
	_auto = amount

func _process(delta: float) -> void:
	yaw += _auto * delta
	_apply(delta)

func _apply(delta: float) -> void:
	var k := clampf(delta * 9.0, 0.0, 1.0)
	_yaw = lerp_angle(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	_dist = lerpf(_dist, dist, k)
	var dir := Vector3(
		cos(_pitch) * sin(_yaw),
		sin(_pitch),
		cos(_pitch) * cos(_yaw)
	)
	global_position = target + dir * _dist
	look_at(target, Vector3.UP)
