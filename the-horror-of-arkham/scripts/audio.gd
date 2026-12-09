class_name GameAudio
extends Node

## Звук игры без внешних файлов: шёпот, струнный фон и щелчки кубиков
## синтезируются в AudioStreamWAV прямо в памяти. Поэтому проект остаётся
## самодостаточным: достаточно папки scripts/.
##
## Громкость и включение управляются из настроек (ui/sound).

const AMBIENT_RATE: int = 11025
const SFX_RATE: int = 22050
const SFX_VOICES: int = 12

var enabled: bool = true
var _cache: Dictionary = {}
var _sfx_players: Array = []
var _sfx_index: int = 0
var _whisper: AudioStreamPlayer
var _violin: AudioStreamPlayer
var _ambient_on: bool = false
var _busy: bool = false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 19261926
	_whisper = _new_player(-16.0)
	_violin = _new_player(-23.0)
	for i in SFX_VOICES:
		_sfx_players.append(_new_player(0.0))

func _new_player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p

# ---------------------------------------------------------------- управление

func set_enabled(on: bool) -> void:
	enabled = on
	if on:
		start_ambient()
	else:
		stop_ambient(0.4)

func start_ambient() -> void:
	if not enabled or _ambient_on:
		return
	if DisplayServer.get_name() == "headless":
		return
	_ambient_on = true
	# синтез не должен задерживать первый кадр меню
	call_deferred("_begin_ambient")

func _begin_ambient() -> void:
	if not enabled or not _ambient_on or _busy:
		return
	_busy = true
	# шёпот и струнные синтезируем в разные кадры, чтобы не было рывка
	var whisper_stream := _get_stream("whisper")
	if enabled and _ambient_on and whisper_stream != null:
		_whisper.stream = whisper_stream
		_whisper.volume_db = -60.0
		_whisper.play()
		create_tween().tween_property(_whisper, "volume_db", -16.0, 2.5)
	await get_tree().process_frame
	var violin_stream := _get_stream("violin")
	_busy = false
	if not _ambient_on or not enabled:
		return
	if violin_stream != null:
		_violin.stream = violin_stream
		_violin.volume_db = -60.0
		_violin.play()
		create_tween().tween_property(_violin, "volume_db", -23.0, 3.5)

func stop_ambient(fade: float = 1.0) -> void:
	_ambient_on = false
	for p in [_whisper, _violin]:
		if p == null or not p.playing:
			continue
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, fade)
		tw.tween_callback(p.stop)

# ---------------------------------------------------------------- эффекты

func ui_click() -> void:
	_play("click", _rng.randf_range(0.94, 1.08), -13.0)

func dice_tick() -> void:
	_play("tick", _rng.randf_range(0.86, 1.18), -6.0)

func dice_roll(count: int) -> void:
	# короткая дробь в начале броска
	for i in mini(count, 5):
		var delay := i * 0.035
		if delay <= 0.0:
			dice_tick()
		else:
			_later(delay, dice_tick)

func result(success: bool) -> void:
	_play("success" if success else "fail", 1.0, -4.0)

func gate_opened() -> void:
	_play("gate", 1.0, -6.0)

func stinger() -> void:
	_play("stinger", 1.0, -3.0)

func _play(id: String, pitch: float, db: float) -> void:
	if not enabled:
		return
	var stream := _get_stream(id)
	if stream == null or _sfx_players.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_index % _sfx_players.size()]
	_sfx_index += 1
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = db
	player.play()

func _later(delay: float, cb: Callable) -> void:
	if not is_inside_tree():
		return
	var timer := get_tree().create_timer(delay)
	timer.timeout.connect(cb)

# ---------------------------------------------------------------- синтез

func _get_stream(id: String) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var stream: AudioStreamWAV = null
	match id:
		"whisper":
			stream = _make_whisper()
		"violin":
			stream = _make_violin()
		"tick":
			stream = _make_tick()
		"click":
			stream = _make_click()
		"success":
			stream = _make_success()
		"fail":
			stream = _make_fail()
		"gate":
			stream = _make_gate()
		"stinger":
			stream = _make_stinger()
	_cache[id] = stream
	return stream

func _to_wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var n: int = samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = n
	return stream

func _make_whisper() -> AudioStreamWAV:
	var rate: int = AMBIENT_RATE
	var dur: float = 7.0
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.32
		lp2 += (lp - lp2) * 0.028
		var breath: float = lp - lp2
		var hiss: float = noise - lp
		# «слоги»: несколько несинхронных медленных огибающих
		var g1: float = 0.5 + 0.5 * sin(TAU * 0.37 * t + 0.7)
		var g2: float = 0.5 + 0.5 * sin(TAU * 0.19 * t + 2.1)
		var g3: float = 0.5 + 0.5 * sin(TAU * 0.11 * t + 4.0)
		var gate: float = pow(g1 * g2, 1.6)
		var env: float = 0.18 + 0.82 * gate * g3
		var fade: float = clampf(t / 0.5, 0.0, 1.0) * clampf((dur - t) / 0.5, 0.0, 1.0)
		out[i] = (breath * 0.62 + hiss * 0.20) * env * fade * 0.85
	return _to_wav(out, rate, true)

func _make_violin() -> AudioStreamWAV:
	var rate: int = AMBIENT_RATE
	var dur: float = 8.0
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150

	# мягкая «смычковая» волна: сумма гармоник, один раз на таблицу
	var wlen: int = 2048
	var table := PackedFloat32Array()
	table.resize(wlen + 1)
	for k in wlen:
		var ph: float = TAU * float(k) / float(wlen)
		var v: float = 0.0
		for h in range(1, 7):
			v += sin(ph * float(h)) / float(h)
		table[k] = v * 0.34
	table[wlen] = table[0]

	var notes: Array = [146.83, 220.0, 277.18, 329.63]  # D3 A3 C#4 E4 — тревожный аккорд
	var amps: Array = [0.95, 0.62, 0.44, 0.30]
	var phases := PackedFloat32Array()
	phases.resize(notes.size())
	for k in notes.size():
		phases[k] = rng.randf_range(0.0, float(wlen))

	var bow_lp: float = 0.0
	var slow: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var vibrato: float = 1.0 + 0.0035 * sin(TAU * 5.2 * t + 0.4)
		var sum: float = 0.0
		for k in notes.size():
			var inc: float = float(notes[k]) * vibrato * float(wlen) / float(rate)
			phases[k] = fmod(phases[k] + inc, float(wlen))
			var idx: int = int(phases[k])
			var frac: float = phases[k] - float(idx)
			var val: float = lerpf(table[idx], table[idx + 1], frac)
			sum += val * float(amps[k])
		var noise: float = rng.randf_range(-1.0, 1.0)
		bow_lp += (noise - bow_lp) * 0.06
		slow += (0.0 - slow) * 0.00003
		var swell: float = 0.72 + 0.28 * sin(TAU * 0.07 * t + 1.0)
		var fade: float = clampf(t / 1.2, 0.0, 1.0) * clampf((dur - t) / 1.2, 0.0, 1.0)
		out[i] = (sum * swell + bow_lp * 0.10) * fade * 0.55
	return _to_wav(out, rate, true)

func _make_tick() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 0.09
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3311
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.45
		var click: float = (noise - lp) * exp(-t * 90.0) * 0.55
		var body: float = sin(TAU * 205.0 * t) * exp(-t * 42.0) * 0.45
		var wood: float = sin(TAU * 520.0 * t) * exp(-t * 65.0) * 0.22
		out[i] = click + body + wood
	return _to_wav(out, rate, false)

func _make_click() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 0.05
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	for i in n:
		var t: float = float(i) / rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		out[i] = noise * exp(-t * 150.0) * 0.30 \
			+ sin(TAU * 920.0 * t) * exp(-t * 120.0) * 0.16
	return _to_wav(out, rate, false)

func _make_success() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 1.0
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes: Array = [523.25, 659.25, 783.99, 1046.5]
	for i in n:
		var t: float = float(i) / rate
		var v: float = 0.0
		for k in notes.size():
			var local: float = t - float(k) * 0.085
			if local < 0.0:
				continue
			var env: float = exp(-local * 3.4)
			v += (sin(TAU * float(notes[k]) * local)
				+ sin(TAU * float(notes[k]) * 2.0 * local) * 0.18) * env * 0.20
		out[i] = v
	return _to_wav(out, rate, false)

func _make_fail() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 1.0
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1312
	var phase: float = 0.0
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var freq: float = 62.0 + 120.0 * exp(-t * 2.4)
		phase += TAU * freq / rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.08
		out[i] = sin(phase) * exp(-t * 1.7) * 0.52 + lp * exp(-t * 2.2) * 0.35
	return _to_wav(out, rate, false)

func _make_gate() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 1.6
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var rise: float = clampf(t / 1.1, 0.0, 1.0)
		var freq_a: float = 60.0 + 240.0 * rise * rise
		var freq_b: float = 91.0 + 330.0 * rise
		phase_a += TAU * freq_a / rate
		phase_b += TAU * freq_b / rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.05
		var env: float = sin(PI * clampf(t / dur, 0.0, 1.0))
		out[i] = (sin(phase_a) * 0.30 + sin(phase_b) * 0.18 + lp * 0.5) * env
	return _to_wav(out, rate, false)

func _make_stinger() -> AudioStreamWAV:
	var rate: int = SFX_RATE
	var dur: float = 2.0
	var n: int = int(rate * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4404
	var phases := PackedFloat32Array()
	var freqs: Array = [73.42, 110.0, 146.83, 220.0]
	phases.resize(freqs.size())
	for i in n:
		var t: float = float(i) / rate
		var v: float = 0.0
		for k in freqs.size():
			var f: float = float(freqs[k]) * (1.0 + 0.002 * sin(TAU * 4.0 * t + k))
			phases[k] += TAU * f / rate
			v += sin(phases[k]) * 0.16 * exp(-t * 1.1 + 0.4)
		var hit: float = sin(TAU * 47.0 * t) * exp(-t * 3.0) * 0.5
		var noise: float = rng.randf_range(-1.0, 1.0) * exp(-t * 5.0) * 0.12
		out[i] = (v + hit + noise) * sin(PI * clampf(t / dur, 0.0, 1.0))
	return _to_wav(out, rate, false)
