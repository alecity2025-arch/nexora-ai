class_name HUD
extends Control

## Interface desenhada à mão (sem temas externos) para funcionar igual em
## Android e no navegador: joystick virtual, barra de ferramentas, leituras
## climáticas e cutscene de abertura. Todo o toque é roteado aqui.

signal tool_pressed(id: String)
signal speed_pressed(index: int)
signal pause_pressed
signal surface_pressed
signal orbit_drag(delta: Vector2)
signal zoom(factor: float)
signal tap_planet(screen_pos: Vector2)
signal joystick_move(vec: Vector2)
signal cutscene_finished

const SPEEDS := [1.0, 10.0, 100.0]

const CARDS := [
	{
		"title": "TERRAVIVA",
		"sub": "Simulador de planeta, clima e vida",
		"body": "Um mundo recém-nascido. Rocha, poeira e nenhuma vida.",
	},
	{
		"title": "VOCÊ É O JARDINEIRO",
		"sub": "Molde o clima com as ferramentas",
		"body": "Cometas trazem água. Vulcões aquecem. A estufa segura o calor.",
	},
	{
		"title": "DA CÉLULA À CIVILIZAÇÃO",
		"sub": "Quatro estágios de evolução",
		"body": "Semeie vida, deixe o oxigênio subir e observe a civilização acender.",
	},
]

var state: PlanetState
var selected_tool := "comet"
var speed_index := 1
var paused := false
var in_surface := false
var cutscene := true

var _rects := {}
var _pointers := {}
var _pinch_prev := -1.0
var _joy_center := Vector2.ZERO
var _joy_radius := 120.0
var _joy_vec := Vector2.ZERO
var _joy_active := false
var _press_id := ""
var _toasts: Array = []
var _cut_index := 0
var _cut_t := 0.0
var _cut_fade := 1.0
var _time := 0.0
var _pub_t := 0.0

var _sb_panel: StyleBoxFlat
var _sb_btn: StyleBoxFlat
var _sb_btn_sel: StyleBoxFlat
var _sb_bar: StyleBoxFlat
var _sb_chip: StyleBoxFlat

const C_TEXT := Color(0.86, 0.93, 0.96)
const C_DIM := Color(0.60, 0.70, 0.76)
const C_ACCENT := Color(0.42, 0.88, 0.94)
const C_WARN := Color(1.0, 0.66, 0.32)
const C_GOOD := Color(0.52, 0.90, 0.60)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sb_panel = _make_box(Color(0.025, 0.045, 0.065, 0.78), 14, Color(0.30, 0.66, 0.76, 0.30), 1)
	_sb_btn = _make_box(Color(0.045, 0.075, 0.105, 0.86), 12, Color(0.30, 0.62, 0.72, 0.30), 1)
	_sb_btn_sel = _make_box(Color(0.075, 0.165, 0.200, 0.94), 12, Color(0.45, 0.92, 0.98, 0.85), 2)
	_sb_bar = _make_box(Color(1, 1, 1, 0.10), 6, Color(0, 0, 0, 0), 0)
	_sb_chip = _make_box(Color(0.06, 0.10, 0.14, 0.80), 10, Color(0.30, 0.62, 0.72, 0.25), 1)

func _make_box(bg: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.anti_aliasing = true
	return sb

# ------------------------------------------------------------------ entrada
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_pointer_down(event.index, event.position) if event.pressed else _pointer_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_pointer_move(event.index, event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down(900, event.position)
			else:
				_pointer_up(900, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom.emit(0.90)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom.emit(1.11)
	elif event is InputEventMouseMotion:
		if _pointers.has(900):
			_pointer_move(900, event.position)

func _pointer_down(id: int, pos: Vector2) -> void:
	var role := "orbit"
	var hit := _hit_button(pos)
	if hit != "":
		role = "ui"
		_press_id = hit
	elif pos.distance_to(_joy_center) < _joy_radius * 1.55:
		role = "joystick"
		_joy_active = true
	_pointers[id] = {"pos": pos, "start": pos, "last": pos, "role": role, "moved": false}
	if role == "joystick":
		_update_joystick(pos)

func _pointer_move(id: int, pos: Vector2) -> void:
	if not _pointers.has(id):
		return
	var p: Dictionary = _pointers[id]
	var last: Vector2 = p.get("last", pos)
	p["pos"] = pos
	p["last"] = pos
	if pos.distance_to(p["start"]) > 8.0:
		p["moved"] = true
	_pointers[id] = p

	if p["role"] == "joystick":
		_update_joystick(pos)
	elif p["role"] == "orbit":
		if _pointers.size() >= 2:
			_update_pinch()
		else:
			orbit_drag.emit(pos - last)

func _update_pinch() -> void:
	var pts: Array[Vector2] = []
	for k in _pointers:
		if _pointers[k]["role"] == "orbit":
			pts.append(_pointers[k]["pos"])
	if pts.size() < 2:
		return
	var d := pts[0].distance_to(pts[1])
	if _pinch_prev > 0.0 and d > 1.0:
		zoom.emit(_pinch_prev / d)
	_pinch_prev = d

func _pointer_up(id: int, pos: Vector2) -> void:
	if not _pointers.has(id):
		return
	var p: Dictionary = _pointers[id]
	_pointers.erase(id)
	if _pointers.size() < 2:
		_pinch_prev = -1.0

	if p["role"] == "joystick":
		_joy_active = false
		_joy_vec = Vector2.ZERO
		joystick_move.emit(Vector2.ZERO)
	elif p["role"] == "ui":
		if _press_id != "" and _hit_button(pos) == _press_id:
			_activate(_press_id)
		_press_id = ""
	elif p["role"] == "orbit":
		if not p["moved"]:
			if cutscene:
				_cut_t = 0.0
				_cut_index += 1
				if _cut_index >= CARDS.size():
					_finish_cutscene()
			else:
				tap_planet.emit(pos)

func _update_joystick(pos: Vector2) -> void:
	var v := (pos - _joy_center) / _joy_radius
	if v.length() > 1.0:
		v = v.normalized()
	_joy_vec = v
	joystick_move.emit(v)

func _activate(id: String) -> void:
	if cutscene:
		if id == "skip":
			_finish_cutscene()
		return
	match id:
		"speed_pause":
			pause_pressed.emit()
		"speed_1":
			speed_pressed.emit(0)
		"speed_10":
			speed_pressed.emit(1)
		"speed_100":
			speed_pressed.emit(2)
		"surface":
			surface_pressed.emit()
		_:
			if id.begins_with("tool_"):
				tool_pressed.emit(id.substr(5))

func _hit_button(pos: Vector2) -> String:
	if cutscene:
		if _rects.has("skip") and (_rects["skip"] as Rect2).has_point(pos):
			return "skip"
		return ""
	for k in _rects:
		if (_rects[k] as Rect2).has_point(pos):
			return k
	return ""

func toast(text: String) -> void:
	_toasts.push_front({"text": text, "t": 3.2})
	if _toasts.size() > 4:
		_toasts.resize(4)

func advance_cutscene(delta: float) -> void:
	if not cutscene:
		return
	_cut_t += delta
	if _cut_t > 6.0:
		_cut_t = 0.0
		_cut_index += 1
		if _cut_index >= CARDS.size():
			_finish_cutscene()

func _finish_cutscene() -> void:
	if not cutscene:
		return
	cutscene = false
	_rects.erase("skip")
	cutscene_finished.emit()

# ------------------------------------------------------------------ layout
func _layout(w: float, h: float, u: float) -> void:
	var m := 26.0 * u
	var bw := 104.0 * u
	var gap := 10.0 * u
	var grid_w := bw * 4.0 + gap * 3.0
	var grid_h := bw * 2.0 + gap
	var gx := w - m - grid_w
	var gy := h - m - grid_h

	_rects.clear()
	var tools := PlanetTools.LIST
	for i in tools.size():
		var col := i % 4
		var row := i / 4
		_rects["tool_" + str(tools[i]["id"])] = Rect2(
			gx + col * (bw + gap), gy + row * (bw + gap), bw, bw
		)

	var sb := 68.0 * u
	var sbh := 54.0 * u
	var sx := w - m - sb
	var sy := m
	_rects["speed_pause"] = Rect2(sx, sy, sb, sbh)
	_rects["speed_1"] = Rect2(sx, sy + (sbh + gap), sb, sbh)
	_rects["speed_10"] = Rect2(sx, sy + (sbh + gap) * 2.0, sb, sbh)
	_rects["speed_100"] = Rect2(sx, sy + (sbh + gap) * 3.0, sb, sbh)

	var sw := 190.0 * u
	var sh := 62.0 * u
	_rects["surface"] = Rect2(w - m - sw, h * 0.5 - sh * 0.5, sw, sh)

	_joy_radius = 118.0 * u
	_joy_center = Vector2(m + _joy_radius + 18.0 * u, h - m - _joy_radius - 18.0 * u)

	if cutscene:
		var skw := 150.0 * u
		var skh := 56.0 * u
		_rects["skip"] = Rect2(w - m - skw, m, skw, skh)

# ------------------------------------------------------------------ desenho
func _draw() -> void:
	if state == null:
		return
	var w := size.x
	var h := size.y
	if w < 2.0 or h < 2.0:
		return
	var u := clampf(minf(w, h) / 1080.0, 0.62, 1.7)
	_layout(w, h, u)
	var f := ThemeDB.fallback_font

	_draw_stats(f, u)
	_draw_hint(f, w, h, u)
	_draw_speeds(f, u)
	_draw_surface_button(f, u)
	_draw_tools(f, u)
	_draw_joystick(u)
	_draw_toasts(f, w, h, u)
	if cutscene:
		_draw_cutscene(f, w, h, u)

func _draw_stats(f: Font, u: float) -> void:
	var m := 26.0 * u
	var rect := Rect2(m, m, 486.0 * u, 268.0 * u)
	draw_style_box(_sb_panel, rect)

	var pad := 18.0 * u
	var x := rect.position.x + pad
	var y := rect.position.y + 38.0 * u

	draw_string(f, Vector2(x, y), "TERRAVIVA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(28.0 * u), C_ACCENT)
	draw_string(f, Vector2(x, y + 24.0 * u), state.stage_name().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), C_TEXT)
	var weather := state.weather_name()
	var ww := f.get_string_size(weather, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14.0 * u)).x
	draw_string(f, Vector2(rect.end.x - pad - ww, y + 4.0 * u), weather, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14.0 * u), C_DIM)

	var rows := [
		{"label": "Temperatura", "value": "%.1f °C" % state.temperature_c(), "frac": clampf(inverse_lerp(-90.0, 180.0, state.temperature_c()), 0.0, 1.0), "color": _temp_color()},
		{"label": "Água", "value": "%d%%" % int(state.water * 100.0), "frac": state.water, "color": Color(0.35, 0.65, 1.0)},
		{"label": "Oxigênio", "value": "%.1f%%" % state.oxygen_pct(), "frac": clampf(state.oxygen_pct() / 30.0, 0.0, 1.0), "color": Color(0.45, 0.90, 0.70)},
		{"label": "Biomassa", "value": "%d%%" % int(state.biomass * 100.0), "frac": state.biomass, "color": Color(0.55, 0.88, 0.45)},
		{"label": "Habitabilidade", "value": "%d%%" % int(state.habitability() * 100.0), "frac": state.habitability(), "color": Color(0.95, 0.80, 0.40)},
	]

	var ry := rect.position.y + 92.0 * u
	var row_h := 32.0 * u
	for r in rows:
		draw_string(f, Vector2(x, ry), r["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), C_DIM)
		var vs := str(r["value"])
		var vw := f.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u)).x
		draw_string(f, Vector2(rect.end.x - pad - vw, ry), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), C_TEXT)
		var bar := Rect2(x, ry + 6.0 * u, rect.size.x - pad * 2.0, 6.0 * u)
		draw_style_box(_sb_bar, bar)
		var fill := Rect2(bar.position, Vector2(bar.size.x * clampf(r["frac"], 0.0, 1.0), bar.size.y))
		draw_rect(fill, r["color"], true)
		ry += row_h

func _temp_color() -> Color:
	var t := state.temperature_c()
	if t < -10.0:
		return Color(0.55, 0.78, 1.0)
	if t < 35.0:
		return C_GOOD
	if t < 90.0:
		return C_WARN
	return Color(1.0, 0.42, 0.30)

func _draw_hint(f: Font, w: float, h: float, u: float) -> void:
	var text := state.stage_hint()
	var fs := int(15.0 * u)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var rect := Rect2(w * 0.5 - tw * 0.5 - 20.0 * u, h - 54.0 * u, tw + 40.0 * u, 38.0 * u)
	draw_style_box(_sb_chip, rect)
	draw_string(f, Vector2(rect.position.x + 20.0 * u, rect.position.y + 25.0 * u), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_TEXT)

func _draw_speeds(f: Font, u: float) -> void:
	var labels := ["II", "1×", "10×", "100×"]
	var ids := ["speed_pause", "speed_1", "speed_10", "speed_100"]
	for i in ids.size():
		var r: Rect2 = _rects[ids[i]]
		var active := (i == 0 and paused) or (i > 0 and not paused and speed_index == i - 1)
		draw_style_box(_sb_btn_sel if active else _sb_btn, r)
		var col := C_ACCENT if active else C_TEXT
		draw_string(f, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 7.0 * u), labels[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(18.0 * u), col)

func _draw_surface_button(f: Font, u: float) -> void:
	var r: Rect2 = _rects["surface"]
	draw_style_box(_sb_btn, r)
	var label := "ÓRBITA" if in_surface else "SUPERFÍCIE"
	draw_string(f, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 6.0 * u), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(16.0 * u), C_TEXT)

func _draw_tools(f: Font, u: float) -> void:
	for tool in PlanetTools.LIST:
		var id: String = tool["id"]
		var r: Rect2 = _rects["tool_" + id]
		var sel := id == selected_tool
		draw_style_box(_sb_btn_sel if sel else _sb_btn, r)
		var c: Color = tool["color"]
		var center := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.40)
		draw_circle(center, 20.0 * u, Color(c.r, c.g, c.b, 0.16 if not sel else 0.30))
		draw_arc(center, 20.0 * u, 0.0, TAU, 28, Color(c.r, c.g, c.b, 0.85), 2.0 * u, true)
		_draw_tool_glyph(id, center, 12.0 * u, c)
		draw_string(f, Vector2(r.position.x, r.position.y + r.size.y - 12.0 * u), tool["name"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(14.0 * u), C_TEXT)

func _draw_tool_glyph(id: String, c: Vector2, s: float, col: Color) -> void:
	match id:
		"comet":
			draw_circle(c + Vector2(3, -3), s * 0.45, col)
			for i in 3:
				draw_line(c + Vector2(-s * 0.2 - i * s * 0.22, s * 0.15 + i * s * 0.22), c + Vector2(-s * 0.9 - i * s * 0.22, s * 0.85 + i * s * 0.22), Color(col.r, col.g, col.b, 0.7), 2.0, true)
		"meteor":
			draw_circle(c, s * 0.55, col)
			draw_circle(c + Vector2(-s * 0.18, -s * 0.18), s * 0.16, Color(0, 0, 0, 0.35))
		"volcano":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.75, s * 0.6), c + Vector2(0, -s * 0.65), c + Vector2(s * 0.75, s * 0.6)]), col)
		"rain":
			for i in 3:
				var px := c.x - s * 0.5 + i * s * 0.5
				draw_line(Vector2(px, c.y - s * 0.45), Vector2(px - s * 0.12, c.y + s * 0.5), col, 2.0, true)
		"greenhouse":
			draw_arc(c + Vector2(0, s * 0.35), s * 0.75, PI, TAU, 18, col, 2.0, true)
			draw_line(c + Vector2(-s * 0.75, c.y + s * 0.35), c + Vector2(-s * 0.75, c.y + s * 0.6), col, 2.0, true)
			draw_line(c + Vector2(s * 0.75, c.y + s * 0.35), c + Vector2(s * 0.75, c.y + s * 0.6), col, 2.0, true)
		"ice":
			for i in 3:
				var a := PI * i / 3.0
				var d := Vector2(cos(a), sin(a)) * s * 0.75
				draw_line(c - d, c + d, col, 2.0, true)
		"seed":
			draw_arc(c + Vector2(0, s * 0.2), s * 0.55, PI * 0.15, PI * 1.15, 16, col, 2.0, true)
			draw_line(c + Vector2(0, s * 0.7), c + Vector2(0, -s * 0.4), col, 2.0, true)
		"cell":
			draw_circle(c, s * 0.6, Color(col.r, col.g, col.b, 0.35))
			draw_circle(c, s * 0.25, col)
		_:
			draw_circle(c, s * 0.5, col)

func _draw_joystick(u: float) -> void:
	var base_col := Color(0.35, 0.75, 0.85, 0.18 if not _joy_active else 0.30)
	draw_circle(_joy_center, _joy_radius, base_col)
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 48, Color(0.45, 0.88, 0.95, 0.55), 2.0 * u, true)
	var knob := _joy_center + _joy_vec * _joy_radius * 0.75
	draw_circle(knob, _joy_radius * 0.34, Color(0.55, 0.92, 1.0, 0.55))
	draw_arc(knob, _joy_radius * 0.34, 0.0, TAU, 32, Color(0.70, 0.96, 1.0, 0.85), 2.0 * u, true)

func _draw_toasts(f: Font, w: float, h: float, u: float) -> void:
	var y := h * 0.5 - 40.0 * u
	for i in _toasts.size():
		var t: Dictionary = _toasts[i]
		var alpha := clampf(t["t"] / 0.6, 0.0, 1.0)
		var fs := int(16.0 * u)
		var tw := f.get_string_size(t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var rect := Rect2(w * 0.5 - tw * 0.5 - 18.0 * u, y, tw + 36.0 * u, 34.0 * u)
		draw_style_box(_sb_chip, rect)
		draw_string(f, Vector2(rect.position.x + 18.0 * u, rect.position.y + 23.0 * u), t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(C_TEXT.r, C_TEXT.g, C_TEXT.b, alpha))
		y -= 40.0 * u

func _draw_cutscene(f: Font, w: float, h: float, u: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.005, 0.010, 0.020, 0.55), true)
	var card: Dictionary = CARDS[mini(_cut_index, CARDS.size() - 1)]
	var cx := w * 0.5
	var cy := h * 0.62

	var title := str(card["title"])
	var ts := int(64.0 * u)
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	draw_string(f, Vector2(cx - tw * 0.5, cy), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, C_ACCENT)

	var sub := str(card["sub"])
	var ss := int(24.0 * u)
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
	draw_string(f, Vector2(cx - sw * 0.5, cy + 42.0 * u), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, C_TEXT)

	var body := str(card["body"])
	var bs := int(18.0 * u)
	var bw2 := f.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x
	draw_string(f, Vector2(cx - bw2 * 0.5, cy + 84.0 * u), body, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, C_DIM)

	for i in CARDS.size():
		var dot := Vector2(cx - (CARDS.size() - 1) * 10.0 * u + i * 20.0 * u, cy + 118.0 * u)
		draw_circle(dot, 4.0 * u, C_ACCENT if i == _cut_index else Color(1, 1, 1, 0.25))

	var skip: Rect2 = _rects["skip"]
	draw_style_box(_sb_btn, skip)
	draw_string(f, Vector2(skip.position.x, skip.position.y + skip.size.y * 0.5 + 6.0 * u), "PULAR", HORIZONTAL_ALIGNMENT_CENTER, skip.size.x, int(16.0 * u), C_TEXT)

# ------------------------------------------------------------------ bridge
func _publish_rects() -> void:
	if not OS.has_feature("web"):
		return
	var out := {}
	for k in _rects:
		var r: Rect2 = _rects[k]
		out[k] = [r.position.x, r.position.y, r.size.x, r.size.y]
	var payload := {"w": size.x, "h": size.y, "r": out}
	JavaScriptBridge.eval("window.__PL_RECTS=%s;" % JSON.stringify(payload), true)

# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	_time += delta
	_pub_t += delta
	if _pub_t > 0.5:
		_pub_t = 0.0
		_publish_rects()
	for i in _toasts.size():
		_toasts[i]["t"] -= delta
	while _toasts.size() > 0 and _toasts[_toasts.size() - 1]["t"] <= 0.0:
		_toasts.pop_back()
	advance_cutscene(delta)
	queue_redraw()
