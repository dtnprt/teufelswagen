extends Node
## Autoload "Sfx": synthetische Soundeffekte ohne Audiodateien.
## Alle Klänge werden beim Start aus Sinus/Rechteck/Sägezahn und gefiltertem Rauschen erzeugt.
## Taste M schaltet den Ton stumm.

const RATE := 22050

const VOLUME := {
	"mg": -13.0, "shotgun": -8.0, "cannon": -5.0, "explosion": -3.0, "hit": -17.0, "ric": -20.0,
	"wall": -9.0, "crash": -6.0, "mine_drop": -10.0, "nitro": -9.0, "coin": -10.0, "pickup": -10.0,
	"repair": -10.0, "loot": -8.0, "legendary": -5.0, "beep": -9.0, "go": -7.0, "finish": -6.0, "equip": -9.0,
}
const MIN_GAP := {
	"mg": 0.035, "hit": 0.05, "ric": 0.06, "shotgun": 0.05, "wall": 0.12, "crash": 0.1, "explosion": 0.06, "coin": 0.04,
}

var sounds := {}
var engine_stream: AudioStreamWAV
var skid_stream: AudioStreamWAV
var muted := false

var _pool: Array = []
var _pool2d: Array = []
var _i := 0
var _i2d := 0
var _last := {}


## Erzeugt alle Klänge und legt Abspieler-Pools an (8 direkte, 28 räumliche) sowie die Stummtaste M.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in 28:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 1800.0
		p.attenuation = 1.4
		add_child(p)
		_pool2d.append(p)
	if not InputMap.has_action("mute"):
		InputMap.add_action("mute")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_M
		InputMap.action_add_event("mute", ev)


## Taste M schaltet den Master-Bus stumm bzw. wieder laut.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		muted = not muted
		AudioServer.set_bus_mute(0, muted)


## Spielt einen Effekt. Mit `pos` räumlich (Lautstärke/Panorama relativ zur Kamera), sonst direkt.
func play(sound: String, pos = null, vol: float = 0.0, pitch: float = 1.0) -> void:
	if not sounds.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -10.0)) < float(MIN_GAP.get(sound, 0.0)):
		return
	_last[sound] = now
	var p
	if pos == null:
		p = _pool[_i]
		_i = (_i + 1) % _pool.size()
	else:
		p = _pool2d[_i2d]
		_i2d = (_i2d + 1) % _pool2d.size()
		p.global_position = pos
	p.stream = sounds[sound]
	p.volume_db = float(VOLUME.get(sound, -8.0)) + vol
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


# ---------------------------------------------------------------- Synthese

## Synthetisiert alle Effekte. Parameter von _gen: Dauer, Start-/Endfrequenz, Ton- und Rauschanteil,
## Abklingrate, Tiefpass (0..1), Anstiegszeit, Wellenform.
func _build() -> void:
	sounds["mg"] = _wav(_gen(0.09, 180, 60, 0.5, 0.9, 45, 0.35, 0.001, "saw"))
	sounds["shotgun"] = _wav(_gen(0.32, 120, 40, 0.6, 1.0, 13, 0.22, 0.001, "sine"))
	sounds["cannon"] = _wav(_gen(0.6, 150, 32, 1.0, 0.7, 7, 0.12, 0.002, "sine"))
	sounds["explosion"] = _wav(_gen(1.3, 75, 24, 0.8, 1.0, 3.2, 0.06, 0.003, "sine"))
	sounds["hit"] = _wav(_gen(0.08, 1900, 1300, 0.4, 0.35, 50, 0.6, 0.001, "square"))
	sounds["ric"] = _wav(_gen(0.14, 2600, 1500, 0.6, 0.15, 30, 0.5, 0.001, "sine"))
	sounds["wall"] = _wav(_gen(0.22, 95, 45, 0.8, 0.6, 20, 0.15, 0.001, "sine"))
	sounds["crash"] = _mix(_gen(0.4, 200, 60, 0.5, 1.0, 11, 0.3, 0.001, "saw"), _gen(0.25, 1400, 900, 0.5, 0.0, 18, 1.0, 0.001, "square"), 0.35)
	sounds["mine_drop"] = _wav(_notes([660.0, 990.0], [0.06, 0.08], "square", 30.0))
	sounds["nitro"] = _wav(_gen(0.75, 300, 900, 0.15, 1.0, 3.0, 0.45, 0.12, "saw"))
	sounds["equip"] = _wav(_gen(0.16, 320, 160, 0.6, 0.5, 25, 0.3, 0.001, "square"))
	sounds["coin"] = _wav(_notes([988.0, 1319.0], [0.06, 0.16], "square", 18.0))
	sounds["pickup"] = _wav(_notes([523.0, 784.0], [0.07, 0.14], "square", 16.0))
	sounds["repair"] = _wav(_notes([392.0, 523.0, 659.0], [0.06, 0.06, 0.18], "triangle", 12.0))
	sounds["loot"] = _wav(_notes([659.0, 880.0, 1109.0], [0.07, 0.07, 0.25], "triangle", 10.0))
	sounds["legendary"] = _wav(_notes([523.0, 659.0, 784.0, 1047.0, 1319.0], [0.09, 0.09, 0.09, 0.09, 0.8], "square", 3.5))
	sounds["beep"] = _wav(_notes([440.0], [0.2], "square", 10.0))
	sounds["go"] = _wav(_notes([880.0], [0.55], "square", 4.0))
	sounds["finish"] = _wav(_notes([523.0, 659.0, 784.0, 659.0, 784.0, 1047.0], [0.12, 0.12, 0.12, 0.12, 0.12, 0.7], "square", 4.0))
	engine_stream = _engine()
	skid_stream = _skid()


## Oszillator: liefert für die Phase `ph` (in Perioden) einen Wert von -1 bis 1.
func _osc(wave: String, ph: float) -> float:
	var f := ph - floorf(ph)
	match wave:
		"square":
			return 1.0 if f < 0.5 else -1.0
		"saw":
			return 2.0 * f - 1.0
		"triangle":
			return 4.0 * absf(f - 0.5) - 1.0
	return sin(TAU * f)


## Ton mit exponentiellem Frequenzverlauf f0→f1 plus tiefpassgefiltertem Rauschen,
## Hüllkurve: kurzer Anstieg, dann exponentielles Abklingen.
func _gen(dur: float, f0: float, f1: float, tone: float, noise: float, decay: float, lp: float, attack: float, wave: String) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var nf := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := f0 * pow(f1 / f0, t / dur)
		ph += f / RATE
		nf += lp * (randf_range(-1.0, 1.0) - nf)
		var env := minf(1.0, t / attack) * exp(-t * decay)
		var fade := minf(1.0, (dur - t) * 200.0)
		out[i] = (_osc(wave, ph) * tone + nf * noise * 2.0) * env * fade
	return _normalize(out)


## Kleine Melodie aus Einzeltönen (Retro-Bleeps).
func _notes(freqs: Array, durs: Array, wave: String, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		var n := int(float(durs[k]) * RATE)
		var ph := 0.0
		for i in n:
			var t := float(i) / RATE
			ph += float(freqs[k]) / RATE
			var env := minf(1.0, t * 400.0) * exp(-t * decay) * minf(1.0, (float(durs[k]) - t) * 300.0)
			out.append(_osc(wave, ph) * env * 0.6 + sin(TAU * ph * 0.5) * env * 0.3)
	return _normalize(out)


## Mischt `b` mit Gewicht `gb` in `a` und gibt das Ergebnis als Stream zurück.
func _mix(a: PackedFloat32Array, b: PackedFloat32Array, gb: float) -> AudioStreamWAV:
	var out := a.duplicate()
	for i in mini(a.size(), b.size()):
		out[i] += b[i] * gb
	return _wav(_normalize(out))


## Motor-Schleife: 70 Hz Grundton (315 Samples pro Periode → nahtlose Schleife), Zündungs-Pulsieren.
func _engine() -> AudioStreamWAV:
	var n := 315 * 14
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for pass_i in 2:
		for i in n:
			var t := float(i) / RATE
			var x := _osc("saw", t * 70.0) * 0.6 + sin(TAU * 140.0 * t) * 0.3 + _osc("square", t * 210.0) * 0.1
			x *= 0.7 + 0.3 * sin(TAU * 35.0 * t)
			x += randf_range(-0.2, 0.2)
			lp += 0.3 * (x - lp)
			out[i] = lp
	return _wav(_normalize(out), true)


## Reifenquietschen-Schleife: 1 kHz mit Flattern plus Rauschen.
func _skid() -> AudioStreamWAV:
	var n := RATE / 2
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := randf_range(-1.0, 1.0)
		lp += 0.2 * (r - lp)
		var x := sin(TAU * 1000.0 * t) * (0.6 + 0.4 * sin(TAU * 6.0 * t)) * 0.5 + (r - lp) * 0.5
		out[i] = x
	return _wav(_normalize(out), true)


## Skaliert die Samples auf eine Spitze von 0,9.
func _normalize(s: PackedFloat32Array) -> PackedFloat32Array:
	var peak := 0.0001
	for v in s:
		peak = maxf(peak, absf(v))
	var g := 0.9 / peak
	for i in s.size():
		s[i] *= g
	return s


## Wandelt Float-Samples in einen 16-Bit-Mono-AudioStreamWAV um, optional als Endlosschleife.
func _wav(s: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w
