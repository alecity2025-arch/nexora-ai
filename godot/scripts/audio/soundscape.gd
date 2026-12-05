class_name Soundscape
extends Node

## Áudio 100% procedural (sem arquivos externos): pad ambiente gerado por
## síntese aditiva com loop perfeito e impactos sintetizados em tempo real.

var pad: AudioStreamPlayer
var sfx: AudioStreamPlayer

var _impact: AudioStreamWAV
var _soft: AudioStreamWAV

func _ready() -> void:
	pad = AudioStreamPlayer.new()
	pad.stream = _make_pad()
	pad.volume_db = -20.0
	add_child(pad)
	pad.play()

	sfx = AudioStreamPlayer.new()
	sfx.volume_db = -8.0
	add_child(sfx)

	_impact = _make_boom()
	_soft = _make_chime()

func play(kind: String) -> void:
	if sfx == null:
		return
	if kind == "fail":
		sfx.stream = _soft
		sfx.pitch_scale = 0.72
	elif kind == "seed" or kind == "cell":
		sfx.stream = _soft
		sfx.pitch_scale = 1.25
	else:
		sfx.stream = _impact
		sfx.pitch_scale = 1.0 if kind != "comet" else 1.3
	sfx.play()

# --------------------------------------------------------------- síntese
func _to_wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _make_pad() -> AudioStreamWAV:
	var rate := 22050
	var dur := 6.0
	var n := int(rate * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		v += sin(TAU * 55.0 * t) * 0.50
		v += sin(TAU * 82.5 * t + 0.6) * 0.30
		v += sin(TAU * 110.0 * t + 1.7) * 0.22
		v += sin(TAU * 165.0 * t + 2.4) * 0.10
		v += sin(TAU * 220.0 * t + 0.2) * 0.05
		var lfo := 0.62 + 0.38 * sin(TAU * (1.0 / 6.0) * t)
		var lfo2 := 0.55 + 0.45 * sin(TAU * (2.0 / 6.0) * t + 1.1)
		s[i] = v * (lfo * 0.65 + lfo2 * 0.35) * 0.10
	return _to_wav(s, rate, true)

func _make_boom() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var env := exp(-t * 4.2)
		var nz := randf_range(-1.0, 1.0)
		lp = lerpf(lp, nz, 0.06)
		var thump := sin(TAU * (68.0 - t * 26.0) * t)
		s[i] = (lp * 0.75 + thump * 0.55) * env * 0.42
	return _to_wav(s, rate, false)

func _make_chime() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.9)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		var env := exp(-t * 5.0)
		s[i] = (sin(TAU * 660.0 * t) * 0.5 + sin(TAU * 990.0 * t) * 0.25) * env * 0.28
	return _to_wav(s, rate, false)
