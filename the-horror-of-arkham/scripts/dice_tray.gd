class_name DiceTray
extends Control

## Ряд кубиков d6 с анимацией броска: кубики «трясутся», перелистывают грани
## и по очереди замирают на выпавших значениях. Успехи (5–6) подсвечиваются.
## Костюм не требует картинок — грани и точки рисуются в _draw().

signal settled
signal tick

const DIE_SIZE: float = 62.0
const DIE_GAP: float = 12.0

var values: Array = []

var _faces: Array = []
var _rot: Array = []
var _settle_at: Array = []
var _elapsed: float = 0.0
var _rolling: bool = false
var _last_tick: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	set_process(false)
	custom_minimum_size = Vector2(0, 92)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func roll(final_values: Array, instant: bool = false) -> void:
	values = final_values.duplicate()
	_faces = []
	_rot = []
	_settle_at = []
	_elapsed = 0.0
	_last_tick = 0.0
	for i in values.size():
		_faces.append(_rng.randi_range(1, 6))
		_rot.append(_rng.randf_range(-0.28, 0.28))
		_settle_at.append(0.55 + float(i) * 0.13 + _rng.randf_range(0.0, 0.08))
	_rolling = not instant
	if instant:
		for i in values.size():
			_faces[i] = values[i]
			_rot[i] = 0.0
		queue_redraw()
		call_deferred("_emit_settled")
		return
	set_process(true)
	queue_redraw()

func _emit_settled() -> void:
	settled.emit()

func _process(delta: float) -> void:
	if not _rolling:
		set_process(false)
		return
	_elapsed += delta
	var all_done: bool = true
	for i in _faces.size():
		if _elapsed >= _settle_at[i]:
			_faces[i] = values[i]
			_rot[i] = 0.0
		else:
			all_done = false
			_faces[i] = _rng.randi_range(1, 6)
			_rot[i] = _rng.randf_range(-0.30, 0.30)
	if _elapsed - _last_tick >= 0.065:
		_last_tick = _elapsed
		tick.emit()
	queue_redraw()
	if all_done:
		_rolling = false
		set_process(false)
		tick.emit()
		queue_redraw()
		settled.emit()

func _draw() -> void:
	if _faces.is_empty():
		return
	var n: int = _faces.size()
	var d: float = DIE_SIZE
	var gap: float = DIE_GAP
	var total: float = float(n) * d + float(maxi(0, n - 1)) * gap
	var avail: float = maxf(size.x - 8.0, 40.0)
	if total > avail:
		var k: float = avail / total
		d *= k
		gap *= k
		total = float(n) * d + float(maxi(0, n - 1)) * gap
	var x: float = (size.x - total) / 2.0
	var cy: float = size.y / 2.0
	for i in n:
		var cx: float = x + float(i) * (d + gap) + d / 2.0
		_draw_die(Vector2(cx, cy), d, int(_faces[i]), float(_rot[i]))

func _draw_die(center: Vector2, d: float, face: int, rot: float) -> void:
	var half: float = d / 2.0
	var rect := Rect2(-half, -half, d, d)
	var settled: bool = not _rolling
	var success: bool = settled and face >= 5

	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.0, 0.0, 0.0, 0.42)
	shadow.set_corner_radius_all(int(d * 0.17))
	draw_set_transform(center + Vector2(2.5, 4.5), rot, Vector2.ONE)
	draw_style_box(shadow, rect)

	if success:
		draw_circle(Vector2.ZERO, d * 0.72, Color(0.50, 0.82, 0.56, 0.10))

	var box := StyleBoxFlat.new()
	box.bg_color = Color("#dfe8cf") if success else Color("#e6dfca")
	box.border_color = Color("#7fd18a") if success else Color("#2a3038")
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(d * 0.17))
	draw_set_transform(center, rot, Vector2.ONE)
	draw_style_box(box, rect)

	# мягкий блик сверху
	draw_line(Vector2(-half * 0.55, -half * 0.68), Vector2(half * 0.55, -half * 0.68),
		Color(1.0, 1.0, 1.0, 0.35), maxf(1.0, d * 0.035), true)

	var step: float = d * 0.215
	var pip: float = d * 0.078
	for p in _pip_layout(face):
		draw_circle(Vector2(float(p.x) * step, float(p.y) * step), pip,
			Color("#1b1f25"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _pip_layout(face: int) -> Array:
	match face:
		1:
			return [Vector2.ZERO]
		2:
			return [Vector2(-1, -1), Vector2(1, 1)]
		3:
			return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO,
				Vector2(-1, 1), Vector2(1, 1)]
		6:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0),
				Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
	return [Vector2.ZERO]
