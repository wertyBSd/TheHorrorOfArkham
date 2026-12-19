class_name BoardView
extends Control

signal node_clicked(node_id: String)

const DB := preload("res://scripts/data_board.gd")
const ArtScript := preload("res://scripts/art.gd")

const DISTRICT_COLORS := [
	Color("#7fc8a9"), Color("#b39ddb"), Color("#89c2e8"),
	Color("#f0b46b"), Color("#e08a7a"), Color("#a5d6a7"),
	Color("#c9a227"), Color("#8fbf8f"), Color("#d7a9c4"),
]

const ROAD_DARK := Color("#14181c")
const ROAD_EDGE := Color("#2a3036")
const ROAD_LIGHT := Color("#454d55")
const INK := Color("#cfc8b8")
const INK_DIM := Color("#7f8791")
const WATER_DARK := Color("#101f28")
const WATER := Color("#1b3745")

var state
var reachable: Array = []
var active_node: String = ""
var active_inv_id: String = ""
var hover_node: String = ""
var advice_path: Array = []
var advice_target: String = ""
var show_hints: bool = true
var ambient: bool = true

var node_pos: Dictionary = {}
var node_radius: float = 24.0
var district_centers: Dictionary = {}
var region_rects: Dictionary = {}
var name_rects: Dictionary = {}
var district_color: Dictionary = {}
var font: Font
var loc_tex: Dictionary = {}
var _time: float = 0.0
var _redraw_accum: float = 0.0
var _vignette_tex: GradientTexture2D = null
var ripple_node: String = ""
var ripple_time: float = 0.0
var flash_id: String = ""
var flash_time: float = 0.0
var flash_ok: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	resized.connect(_layout)

func _process(delta: float) -> void:
	_time += delta
	if ripple_time > 0.0:
		ripple_time = maxf(0.0, ripple_time - delta)
	if flash_time > 0.0:
		flash_time = maxf(0.0, flash_time - delta)
	var animating: bool = ambient or not reachable.is_empty() \
		or active_node != "" or not advice_path.is_empty() \
		or flash_time > 0.0 or ripple_time > 0.0
	if animating:
		_redraw_accum += delta
		# ~30 кадров в секунду достаточно для плавной анимации поля
		if _redraw_accum >= 1.0 / 30.0:
			_redraw_accum = 0.0
			queue_redraw()

func flash_node(node_id: String, ok: bool) -> void:
	flash_id = node_id
	flash_ok = ok
	flash_time = 0.55
	queue_redraw()

func set_advice(path: Array, target: String) -> void:
	advice_path = path.duplicate()
	advice_target = target
	queue_redraw()

func set_hints(on: bool) -> void:
	show_hints = on
	queue_redraw()

func set_ambient(on: bool) -> void:
	ambient = on
	queue_redraw()

func set_active_inv(inv_id: String) -> void:
	active_inv_id = inv_id
	queue_redraw()

func setup(game_state) -> void:
	state = game_state
	if font == null:
		font = ThemeDB.fallback_font
	_preload_art()
	_layout()
	queue_redraw()

func _preload_art() -> void:
	# арт-картинки локаций (если лежат в assets/art/locations/)
	loc_tex.clear()
	for district in DB.DISTRICTS:
		for loc in district.locations:
			var tex: Texture2D = ArtScript.location(str(loc.id))
			if tex != null:
				loc_tex[str(loc.id)] = tex
	# подстраховка: если редактор не импортировал PNG, читаем файлы напрямую
	for nid in state.nodes.keys():
		if loc_tex.has(nid) or str(nid).begins_with("street_") or str(nid) == "sky":
			continue
		var path: String = "res://assets/art/locations/%s.png" % nid
		if FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				loc_tex[nid] = ImageTexture.create_from_image(img)

func set_reachable(ids: Array) -> void:
	reachable = ids.duplicate()
	queue_redraw()

func set_active_node(node_id: String) -> void:
	if node_id != active_node and node_id != "":
		ripple_node = node_id
		ripple_time = 0.9
	active_node = node_id
	queue_redraw()

func refresh() -> void:
	queue_redraw()

# ---------------------------------------------------------------- раскладка

func _layout() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	node_pos.clear()
	district_centers.clear()
	region_rects.clear()
	name_rects.clear()
	district_color.clear()
	var cw: float = size.x / 3.0
	var ch: float = size.y / 3.0
	node_radius = clampf(min(cw, ch) * 0.105, 17.0, 26.0)
	for i in DB.DISTRICTS.size():
		var district: Dictionary = DB.DISTRICTS[i]
		var cell: Vector2i = DB.LAYOUT[district.id]
		var center := Vector2(cw * (cell.x + 0.5), ch * (cell.y + 0.5))
		district_centers[district.id] = center
		district_color[district.id] = DISTRICT_COLORS[i % DISTRICT_COLORS.size()]
		region_rects[district.id] = Rect2(
			center - Vector2(cw / 2.0, ch / 2.0), Vector2(cw, ch))
		node_pos["street_" + district.id] = center
		var locs: Array = district.locations
		var offsets: Array = _offsets(locs.size(), cw, ch)
		for j in locs.size():
			node_pos[locs[j].id] = center + offsets[j]
	queue_redraw()

func _offsets(count: int, cw: float, ch: float) -> Array:
	if count >= 3:
		return [Vector2(-cw * 0.30, -ch * 0.10), Vector2(cw * 0.30, -ch * 0.10),
			Vector2(0, ch * 0.22)]
	if count == 2:
		return [Vector2(-cw * 0.24, -ch * 0.02), Vector2(cw * 0.24, -ch * 0.02)]
	return [Vector2(0, -ch * 0.18)]

# ---------------------------------------------------------------- отрисовка

func _draw() -> void:
	if state == null:
		return
	name_rects.clear()
	_draw_background()
	_draw_title_watermark()
	_draw_river()
	_draw_active_district()
	_draw_roads()
	if ambient:
		_draw_fog()
	for district in DB.DISTRICTS:
		_draw_district_label(district)
	for district in DB.DISTRICTS:
		_draw_connectors(district)
	for nid in node_pos:
		if nid.begins_with("street_"):
			continue
		_draw_location(nid)
	for district in DB.DISTRICTS:
		_draw_street(district)
	_draw_advice()
	_draw_ripple()
	_draw_active_marker()
	_draw_compass()
	if ambient:
		_draw_motes()
	_draw_vignette()

func _draw_background() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0d1116")
	bg.border_color = Color("#242a31")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(8)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	# внутренняя рамка «старой карты»
	var inner := Rect2(Vector2(5, 5), size - Vector2(10, 10))
	draw_rect(inner, Color(0.55, 0.48, 0.28, 0.10), false, 1.0)
	# мягкий тёплый свет в центре поля
	draw_circle(size * Vector2(0.5, 0.42), minf(size.x, size.y) * 0.55,
		Color(0.55, 0.46, 0.24, 0.020), true, -1.0, true)
	# уголки
	var c := Color(0.62, 0.54, 0.32, 0.35)
	var l: float = 16.0
	var pts: Array = [
		[Vector2(10, 10 + l), Vector2(10, 10), Vector2(10 + l, 10)],
		[Vector2(size.x - 10 - l, 10), Vector2(size.x - 10, 10), Vector2(size.x - 10, 10 + l)],
		[Vector2(10, size.y - 10 - l), Vector2(10, size.y - 10), Vector2(10 + l, size.y - 10)],
		[Vector2(size.x - 10 - l, size.y - 10), Vector2(size.x - 10, size.y - 10),
			Vector2(size.x - 10, size.y - 10 - l)],
	]
	for seg in pts:
		draw_polyline(PackedVector2Array(seg), c, 1.0, true)

func _draw_vignette() -> void:
	if _vignette_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		grad.colors = PackedColorArray([
			Color(0, 0, 0, 0.0),
			Color(0, 0, 0, 0.0),
			Color(0.01, 0.015, 0.02, 0.55),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 256
		tex.height = 256
		_vignette_tex = tex
	draw_texture_rect(_vignette_tex, Rect2(Vector2.ZERO, size), false)

func _draw_fog() -> void:
	# медленно плывущие полосы тумана над городом
	for i in 5:
		var period: float = 26.0 + i * 7.0
		var x: float = fmod(_time * (7.0 + i * 2.0) + i * 173.0, size.x + 360.0) - 180.0
		var y: float = size.y * (0.22 + 0.15 * i) + sin(_time * 0.35 + i * 1.7) * 16.0
		var rad: float = 90.0 + i * 22.0
		var alpha: float = 0.014 - i * 0.0015
		for j in 5:
			var ox: float = float(j - 2) * rad * 0.7
			var oy: float = sin(_time * 0.5 + i + j) * 9.0
			draw_circle(Vector2(x + ox, y + oy), rad, Color(0.55, 0.64, 0.72, maxf(alpha, 0.0)),
				true, -1.0, true)

func _draw_motes() -> void:
	# редкие пылинки/огоньки, чтобы поле «дышало»
	for i in 18:
		var base_x: float = fmod(float(i) * 137.5, size.x)
		var base_y: float = fmod(float(i) * 91.3, size.y)
		var x: float = base_x + sin(_time * 0.6 + i) * 14.0
		var y: float = base_y + cos(_time * 0.45 + i * 1.3) * 10.0
		var tw: float = 0.5 + 0.5 * sin(_time * 2.2 + i * 2.1)
		var a: float = 0.04 + 0.10 * tw
		draw_circle(Vector2(x, y), 1.4 + tw * 0.8, Color(0.85, 0.78, 0.5, a), true, -1.0, true)

func _draw_active_district() -> void:
	if active_node == "" or not state.nodes.has(active_node):
		return
	var district_id: String = str(state.nodes[active_node].district)
	if district_id == "" or not region_rects.has(district_id):
		return
	var reg: Rect2 = region_rects[district_id]
	var rect: Rect2 = reg.grow(-5.0)
	draw_rect(rect, Color(0.85, 0.78, 0.42, 0.035), true)
	draw_rect(rect, Color(0.85, 0.78, 0.42, 0.10), false, 1.0)
	var glow: float = 0.5 + 0.5 * sin(_time * 1.6)
	draw_circle(reg.get_center(), minf(reg.size.x, reg.size.y) * 0.42,
		Color(0.85, 0.78, 0.42, 0.020 + 0.012 * glow), true, -1.0, true)

func _flowing_line(a: Vector2, b: Vector2, color: Color, width: float,
		dash: float, gap: float, speed: float) -> void:
	var total: float = a.distance_to(b)
	if total <= 0.5:
		return
	var dir: Vector2 = (b - a) / total
	var period: float = dash + gap
	var phase: float = fmod(_time * speed, period)
	var t: float = -phase
	while t < total:
		var t0: float = maxf(0.0, t)
		var t1: float = minf(total, t + dash)
		if t1 > t0:
			draw_line(a + dir * t0, a + dir * t1, color, width, true)
		t += period

func _point_on_path(points: Array, dist: float) -> Vector2:
	var d: float = dist
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var seg: float = a.distance_to(b)
		if d <= seg:
			return a.lerp(b, d / maxf(seg, 0.001))
		d -= seg
	return points[points.size() - 1] if not points.is_empty() else Vector2.ZERO

func _draw_advice() -> void:
	if not show_hints or advice_path.is_empty():
		return
	if not node_pos.has(active_node):
		return
	var pts: Array = [node_pos[active_node]]
	for nid in advice_path:
		if node_pos.has(nid):
			pts.append(node_pos[nid])
	if pts.size() < 2:
		return
	var flow := Color(0.45, 0.90, 0.58, 0.70)
	for i in range(1, pts.size()):
		_flowing_line(pts[i - 1], pts[i], flow, 2.5, 9.0, 7.0, 34.0)
	# бегущий огонёк по маршруту
	var total: float = 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	if total > 4.0:
		var travel: float = fmod(_time * 95.0, total)
		var dot: Vector2 = _point_on_path(pts, travel)
		draw_circle(dot, 7.0, Color(0.55, 1.0, 0.68, 0.10), true, -1.0, true)
		draw_circle(dot, 3.2, Color(0.72, 1.0, 0.80, 0.90), true, -1.0, true)
		draw_circle(dot, 1.4, Color(1, 1, 1, 0.95), true, -1.0, true)
	if not advice_path.is_empty() and node_pos.has(advice_path[0]):
		var step_pos: Vector2 = node_pos[advice_path[0]]
		var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
		draw_circle(step_pos, node_radius + 15.0 + pulse * 3.0,
			Color(0.48, 0.92, 0.58, 0.05 + 0.05 * pulse), true, -1.0, true)
		draw_arc(step_pos, node_radius + 13.0 + pulse * 2.0, 0.0, TAU, 44,
			Color(0.48, 0.92, 0.58, 0.85), 2.5, true)
	var target: String = advice_target
	if target == "" and not advice_path.is_empty():
		target = str(advice_path[advice_path.size() - 1])
	if target != "" and node_pos.has(target) and target != active_node:
		var tpos: Vector2 = node_pos[target]
		var c: Vector2 = tpos + Vector2(0, -node_radius - 14.0)
		var col := Color("#7fd18a")
		var tw: float = 0.5 + 0.5 * sin(_time * 3.6)
		draw_circle(tpos, node_radius + 8.0 + tw * 3.0,
			Color(0.50, 0.85, 0.55, 0.05 + 0.05 * tw), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), col)
		var fs: int = 9
		var text: String = "ЦЕЛЬ"
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, -9.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_ripple() -> void:
	if ripple_time <= 0.0 or ripple_node == "" or not node_pos.has(ripple_node):
		return
	var k: float = 1.0 - ripple_time / 0.9
	var pos: Vector2 = node_pos[ripple_node]
	var r: float = 15.0 if ripple_node.begins_with("street_") else node_radius
	for i in 2:
		var rr: float = r + 8.0 + k * (30.0 + i * 16.0)
		var a: float = (1.0 - k) * (0.55 - i * 0.18)
		draw_arc(pos, rr, 0.0, TAU, 44, Color(0.85, 0.78, 0.42, maxf(a, 0.0)),
			2.0, true)

func _draw_active_marker() -> void:
	if active_node == "" or not node_pos.has(active_node):
		return
	var pos: Vector2 = node_pos[active_node]
	var r: float = 15.0 if active_node.begins_with("street_") else node_radius
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.2)
	var col := Color("#ffdf7e")
	if ambient:
		draw_circle(pos, r + 24.0 + pulse * 5.0,
			Color(1.0, 0.87, 0.49, 0.025 + 0.03 * pulse), true, -1.0, true)
	draw_arc(pos, r + 11.0 + pulse * 3.5, 0.0, TAU, 48,
		Color(col.r, col.g, col.b, 0.40 + 0.30 * pulse), 2.5, true)
	draw_arc(pos, r + 15.5, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.22), 1.0, true)
	var text: String = "ВЫ ЗДЕСЬ"
	var fs: int = 9
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0
	var above := Rect2(pos.x - w / 2.0, pos.y - r - 35.0, w, 14.0)
	var compass_zone := Rect2(Vector2(size.x - 58.0, 16.0), Vector2(48.0, 46.0))
	var side_mode: bool = above.position.y < 4.0 or above.end.x > size.x - 6.0 \
		or above.intersects(compass_zone)
	var rect := Rect2()
	var above_mode: bool = not side_mode
	if side_mode:
		var right := Rect2(pos.x + r + 10.0, pos.y - 7.0, w, 14.0)
		if right.end.x <= size.x - 6.0 and not right.intersects(compass_zone):
			rect = right
		else:
			rect = Rect2(pos.x - r - 10.0 - w, pos.y - 7.0, w, 14.0)
	else:
		rect = above
	draw_rect(rect, Color(0.06, 0.07, 0.09, 0.93), true)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.75), false, 1.0)
	draw_string(font, Vector2(rect.position.x + 6.0, rect.position.y + 11.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, w, fs, col)
	if above_mode:
		var y: float = rect.end.y
		draw_colored_polygon(PackedVector2Array([
			Vector2(pos.x - 4, y), Vector2(pos.x + 4, y), Vector2(pos.x, y + 6)]), col)

func _draw_title_watermark() -> void:
	var fs: int = 64
	var text: String = "АРКХЭМ"
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) / 2.0, size.y * 0.52),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.82, 0.77, 0.62, 0.045))

func _draw_river() -> void:
	var pts := PackedVector2Array()
	var raw: Array = [
		Vector2(0.665, -0.02), Vector2(0.645, 0.10), Vector2(0.665, 0.22),
		Vector2(0.640, 0.34), Vector2(0.660, 0.46), Vector2(0.638, 0.58),
		Vector2(0.662, 0.70), Vector2(0.645, 0.82), Vector2(0.668, 0.94),
		Vector2(0.655, 1.02),
	]
	for p in raw:
		pts.append(Vector2(p.x * size.x, p.y * size.y))
	draw_polyline(pts, WATER_DARK, 44.0, true)
	draw_polyline(pts, WATER, 34.0, true)
	draw_polyline(pts, Color(0.39, 0.56, 0.62, 0.20), 1.5, true)
	# блики на воде — медленно плывут вдоль русла
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i]
		var shift: float = sin(_time * 0.9 + i * 1.3) * 6.0 if ambient else 0.0
		var alpha: float = (0.08 + 0.06 * (0.5 + 0.5 * sin(_time * 1.4 + i))) if ambient else 0.10
		draw_line(a + Vector2(5 + shift, 0), a + Vector2(15 + shift, 2),
			Color(0.55, 0.72, 0.78, alpha), 1.0, true)
	# подпись реки вдоль русла
	draw_set_transform(Vector2(size.x * 0.675, size.y * 0.43), PI / 2.0, Vector2.ONE)
	draw_string(font, Vector2(-70, 0), "р. Мискатоник", HORIZONTAL_ALIGNMENT_CENTER, 140, 9,
		Color(0.55, 0.70, 0.76, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _road_points(a: Vector2, b: Vector2, seed: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var mid: Vector2 = (a + b) / 2.0
	var dir: Vector2 = (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var bend: float = sin(float(seed) * 2.399) * 9.0
	var ctrl: Vector2 = mid + perp * bend
	for i in 13:
		var t: float = i / 12.0
		var p: Vector2 = a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		pts.append(p)
	return pts

func _draw_roads() -> void:
	for district in DB.DISTRICTS:
		var a_id: String = district.id
		var a_cell: Vector2i = DB.LAYOUT[a_id]
		for other in DB.DISTRICTS:
			var b_cell: Vector2i = DB.LAYOUT[other.id]
			var dx: int = b_cell.x - a_cell.x
			var dy: int = b_cell.y - a_cell.y
			if not ((dx == 1 and dy == 0) or (dx == 0 and dy == 1)):
				continue
			var a: Vector2 = district_centers[a_id]
			var b: Vector2 = district_centers[other.id]
			var seed: int = abs(a_id.hash() + other.id.hash())
			var pts: PackedVector2Array = _road_points(a, b, seed)
			draw_polyline(pts, ROAD_DARK, 12.0, true)
			draw_polyline(pts, ROAD_EDGE, 8.0, true)
			draw_polyline(pts, ROAD_LIGHT, 3.0, true)
			# прерывистая осевая
			for i in range(1, pts.size() - 1, 2):
				var p0: Vector2 = pts[i]
				var p1: Vector2 = pts[i + 1]
				if i % 4 == 1:
					draw_line(p0, p1, Color(0.83, 0.74, 0.43, 0.32), 1.0, true)

func _draw_district_label(district: Dictionary) -> void:
	var rect: Rect2 = region_rects[district.id]
	var col: Color = district_color[district.id].lightened(0.18)
	var fs: int = 12
	var w: float = rect.size.x - 20.0
	draw_string(font, Vector2(rect.position.x + 10.0, rect.position.y + 20.0),
		district.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, fs,
		Color(col.r, col.g, col.b, 0.80))
	draw_line(Vector2(rect.position.x + rect.size.x * 0.30, rect.position.y + 27.0),
		Vector2(rect.position.x + rect.size.x * 0.70, rect.position.y + 27.0),
		Color(col.r, col.g, col.b, 0.22), 1.0, true)

func _draw_connectors(district: Dictionary) -> void:
	var center: Vector2 = district_centers[district.id]
	var col: Color = district_color[district.id]
	for loc in district.locations:
		var p: Vector2 = node_pos[loc.id]
		var dir: Vector2 = (p - center).normalized()
		draw_line(center + dir * 20.0, p - dir * (node_radius + 5.0),
			Color(col.r, col.g, col.b, 0.20), 1.5, true)

func _draw_street(district: Dictionary) -> void:
	var sid: String = "street_" + district.id
	var n: Dictionary = state.nodes[sid]
	var center: Vector2 = district_centers[district.id]
	var col: Color = district_color[district.id]
	var hovered: bool = hover_node == sid
	var r: float = 15.0
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.4)
	if reachable.has(sid):
		draw_circle(center, r + 12.0 + pulse * 3.0,
			Color(0.85, 0.78, 0.42, 0.05 + 0.06 * pulse))
		draw_arc(center, r + 10.0 + pulse * 2.0, 0.0, TAU, 40,
			Color("#e8d98a"), 2.0 + 1.6 * pulse, true)
	if flash_time > 0.0 and flash_id == sid:
		var fc: Color = Color("#7fd18a") if flash_ok else Color("#e07a7a")
		var k: float = flash_time / 0.55
		draw_arc(center, r + 17.0 + (1.0 - k) * 8.0, 0.0, TAU, 36,
			Color(fc.r, fc.g, fc.b, k), 3.0, true)
	if hovered:
		draw_arc(center, r + 6.0, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 2.0, true)
	draw_circle(center, r + 2.0, Color(0.06, 0.07, 0.09, 0.95), true, -1.0, true)
	draw_arc(center, r, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.75), 2.0, true)
	# перекрёсток
	for k in 4:
		var ang: float = TAU * k / 4.0 + PI / 4.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(center + d * 4.0, center + d * (r - 3.0),
			Color(col.r, col.g, col.b, 0.55), 1.5, true)
	draw_circle(center, 2.5, Color(col.r, col.g, col.b, 0.9), true, -1.0, true)
	_draw_tokens(center + Vector2(0, -r - 9.0), n, 6.0)

func _draw_location(node_id: String) -> void:
	var n: Dictionary = state.nodes[node_id]
	var pos: Vector2 = node_pos[node_id]
	var r: float = node_radius
	var is_hover: bool = hover_node == node_id
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.4)
	if reachable.has(node_id):
		draw_circle(pos, r + 12.0 + pulse * 3.0,
			Color(0.85, 0.78, 0.42, 0.04 + 0.06 * pulse))
		draw_arc(pos, r + 10.0 + pulse * 2.0, 0.0, TAU, 48,
			Color("#e8d98a"), 2.0 + 1.6 * pulse, true)
	if flash_time > 0.0 and flash_id == node_id:
		var fc: Color = Color("#7fd18a") if flash_ok else Color("#e07a7a")
		var k: float = flash_time / 0.55
		draw_arc(pos, r + 17.0 + (1.0 - k) * 8.0, 0.0, TAU, 44,
			Color(fc.r, fc.g, fc.b, k), 3.0, true)
	if is_hover:
		draw_arc(pos, r + 5.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0, true)
	if n.gate != null:
		var gp: float = 0.5 + 0.5 * sin(_time * 2.6 + float(node_id.hash() % 100) * 0.1)
		if ambient:
			draw_circle(pos, r + 9.0 + gp * 5.0, Color(0.69, 0.42, 0.84, 0.035 + 0.045 * gp),
				true, -1.0, true)
		draw_arc(pos, r + 4.5 + gp * 1.5, 0.0, TAU, 44, Color(0.69, 0.42, 0.84, 0.85), 3.0, true)
		draw_circle(pos + Vector2(0, -r - 5.0), 5.0 + gp * 1.5, Color("#b06bd7"))
	elif n.sealed:
		var sp: float = 0.5 + 0.5 * sin(_time * 2.0 + float(node_id.hash() % 100) * 0.1)
		if ambient:
			draw_circle(pos, r + 8.0 + sp * 4.0, Color(0.84, 0.77, 0.42, 0.03 + 0.04 * sp),
				true, -1.0, true)
		draw_arc(pos, r + 4.5, 0.0, TAU, 44, Color("#d7c46b"), 3.0, true)
		_draw_star(pos + Vector2(0, -r - 5.0), 5.0, Color("#d7c46b"))
	if ambient and n.monsters.size() > 0:
		var mp: float = 0.5 + 0.5 * sin(_time * 3.1)
		draw_circle(pos, r + 7.0 + mp * 3.0, Color(0.72, 0.30, 0.28, 0.03 + 0.04 * mp),
			true, -1.0, true)
	var border: Color = Color("#8f7b43")
	match str(n.special):
		"heal":
			border = Color("#7fb36a")
		"sanity":
			border = Color("#6f9fd0")
		"clue":
			border = Color("#6fb6c9")
		"ally":
			border = Color("#c98fb0")
	if bool(n.shop):
		border = Color("#c9a227")
	if n.shop and state.terror >= 6:
		border = Color("#5d5d5d")
	draw_circle(pos, r + 2.0, Color(0.05, 0.06, 0.08, 0.95), true, -1.0, true)
	_draw_node_icon(node_id, pos, r, border)
	_draw_tokens(pos + Vector2(0, r - 8.0), n, 6.0)
	_draw_wrapped_name(node_id, pos, r)

func _draw_node_icon(node_id: String, pos: Vector2, r: float, border: Color) -> void:
	# «медальон» локации: арт внутри круга или читаемый значок типа
	draw_circle(pos, r - 1.0, Color("#141a20"), true, -1.0, true)
	var tex: Texture2D = loc_tex.get(node_id)
	if tex != null:
		# картинка вписана в круг целиком (aspect_keep), чтобы не обрезать здания
		var dst := Rect2(pos.x - r + 2.5, pos.y - r + 2.5, (r - 2.5) * 2.0, (r - 2.5) * 2.0)
		draw_texture_rect(tex, dst, false, Color(1, 1, 1, 0.96),
			Texture2D.TR_FILTER_LINEAR_WITH_MIPMAPS, true)
	else:
		# значок типа локации, чтобы узлы различались без картинок
		var glyph: String = "•"
		match str(state.nodes[node_id].special):
			"heal": glyph = "+"
			"sanity": glyph = "☾"
			"clue": glyph = "★"
			"ally": glyph = "@"
		if bool(state.nodes[node_id].shop):
			glyph = "$"
		var fs: int = int(r * 1.15)
		draw_string(font, Vector2(pos.x - r, pos.y + fs * 0.38), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(border.r, border.g, border.b, 0.95))
	draw_arc(pos, r + 1.0, 0.0, TAU, 40, border, 2.0, true)

func _draw_tokens(anchor: Vector2, n: Dictionary, radius: float) -> void:
	var items: Array = []
	for inv in state.investigators:
		if inv.alive and inv.other_world == "" and inv.node == n.id:
			items.append({"text": inv.code, "color": Color(inv.get("color", "#ffffff")),
				"kind": "inv", "delayed": inv.delayed, "id": inv.id})
	if n.clues > 0:
		items.append({"text": str(n.clues), "color": Color("#3f8fb3"), "kind": "clue"})
	if n.monsters.size() > 0:
		items.append({"text": str(n.monsters.size()), "color": Color("#a8443f"), "kind": "monster"})
	if items.is_empty():
		return
	var total: float = items.size() * (radius * 2.0 + 2.0)
	var x: float = anchor.x - total / 2.0 + radius
	for item in items:
		var cx := Vector2(x, anchor.y)
		if ambient and item.kind == "clue":
			var tw: float = 0.5 + 0.5 * sin(_time * 3.0 + x * 0.08)
			draw_circle(cx, radius + 3.0 + tw * 2.5,
				Color(0.31, 0.62, 0.78, 0.04 + 0.07 * tw), true, -1.0, true)
		elif ambient and item.kind == "monster":
			var mp: float = 0.5 + 0.5 * sin(_time * 3.6 + x * 0.08)
			draw_circle(cx, radius + 3.0 + mp * 2.5,
				Color(0.66, 0.26, 0.25, 0.04 + 0.07 * mp), true, -1.0, true)
		draw_circle(cx, radius + 1.5, Color("#0b0e12"), true, -1.0, true)
		draw_circle(cx, radius, item.color, true, -1.0, true)
		var fs: int = int(radius * 1.55)
		draw_string(font, Vector2(x - 10.0, anchor.y + fs * 0.36),
			item.text, HORIZONTAL_ALIGNMENT_CENTER, 20.0, fs, Color("#0b0e12"))
		if item.kind == "inv" and item.get("id", "") == active_inv_id:
			var ip: float = 0.5 + 0.5 * sin(_time * 4.0)
			draw_arc(cx, radius + 3.5 + ip * 1.5, 0.0, TAU, 18,
				Color(1.0, 0.95, 0.77, 0.65 + 0.35 * ip), 2.0, true)
		if item.kind == "inv" and item.delayed:
			draw_arc(cx, radius + 3.0, 0.0, TAU, 16,
				Color("#e8d98a"), 1.5, true)
		x += radius * 2.0 + 2.0

func _draw_star(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var ang: float = TAU * i / 8.0 - PI / 2.0
		var rr: float = radius if i % 2 == 0 else radius * 0.4
		points.append(center + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(points, color)

func _draw_wrapped_name(node_id: String, pos: Vector2, r: float) -> void:
	var n: Dictionary = state.nodes[node_id]
	var fs: int = 10
	var max_w: float = node_radius * 4.8
	var lines: Array = _wrap(n.name, max_w, fs)
	var line_h: float = fs + 2.0
	var top: float = pos.y + r + 5.0
	name_rects[node_id] = Rect2(pos.x - max_w / 2.0, top, max_w, lines.size() * line_h + 2.0)
	var y: float = top + fs
	for line in lines:
		draw_string(font, Vector2(pos.x - max_w / 2.0, y), line,
			HORIZONTAL_ALIGNMENT_CENTER, max_w, fs, INK)
		y += line_h

func _draw_compass() -> void:
	var c := Vector2(size.x - 34.0, 38.0)
	draw_circle(c, 21.0, Color(0.05, 0.06, 0.08, 0.75), true, -1.0, true)
	draw_arc(c, 21.0, 0.0, TAU, 32, Color(0.72, 0.66, 0.47, 0.40), 1.0, true)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -15), c + Vector2(4, 0), c + Vector2(0, 5), c + Vector2(-4, 0)]),
		Color(0.85, 0.78, 0.55, 0.85))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, 15), c + Vector2(4, 0), c + Vector2(0, -5), c + Vector2(-4, 0)]),
		Color(0.55, 0.52, 0.42, 0.45))
	draw_string(font, c + Vector2(-4, -24), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color(0.80, 0.74, 0.56, 0.8))

func _wrap(text: String, max_w: float, fs: int) -> Array:
	var words: Array = text.split(" ", false)
	var lines: Array = []
	var current: String = ""
	for word in words:
		var trial: String = word if current == "" else current + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
			current = trial
		else:
			if current != "":
				lines.append(current)
			current = word
	if current != "":
		lines.append(current)
	return lines

# ---------------------------------------------------------------- ввод

func _node_at(point: Vector2) -> String:
	for nid in node_pos:
		if nid.begins_with("street_"):
			continue
		if point.distance_to(node_pos[nid]) <= node_radius + 7.0:
			return nid
	for nid in name_rects:
		if name_rects[nid].has_point(point):
			return nid
	for d in DB.DISTRICTS:
		var sid: String = "street_" + d.id
		if point.distance_to(district_centers[d.id]) <= 23.0:
			return sid
	for d in DB.DISTRICTS:
		var sid2: String = "street_" + d.id
		if region_rects[d.id].has_point(point):
			return sid2
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var nid: String = _node_at(event.position)
		if nid != hover_node:
			hover_node = nid
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if nid != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var nid2: String = _node_at(event.position)
		if nid2 != "":
			node_clicked.emit(nid2)
			accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover_node = ""
		queue_redraw()

func _get_tooltip(at_position: Vector2) -> String:
	if state == null:
		return ""
	var nid: String = _node_at(at_position)
	if nid == "":
		return ""
	var n: Dictionary = state.nodes[nid]
	var parts: Array = [n.name]
	if n.type == "location":
		parts.append("Район: " + n.district)
	else:
		var names: Array = []
		for c in n.connections:
			if c != "sky":
				names.append(state.nodes[c].name)
		parts.append("Смежно: " + ", ".join(names))
	if n.gate != null:
		var w: Dictionary = DB.world_by_id(n.gate.world)
		parts.append("Врата в %s (закрытие %+d)" % [w.get("name", "?"), n.gate.modifier])
	if n.sealed:
		parts.append("Запечатано знаком Древних")
	if n.explored:
		parts.append("Врата исследованы: можно закрыть или запечатать")
	if n.clues > 0:
		parts.append("Улик: %d" % n.clues)
	if n.monsters.size() > 0:
		var mnames: Array = []
		for m in n.monsters:
			mnames.append("%s (Бой %+d, Воля %+d, стойкость %d)" % [
				m.name, m.combat, m.horror, m.toughness])
		parts.append("Монстры: " + "; ".join(mnames))
	if n.shop and state.terror >= 6:
		parts.append("Магазин закрыт из-за ужаса")
	var here: Array = []
	for inv in state.investigators:
		if inv.alive and inv.other_world == "" and inv.node == nid:
			here.append(inv.name + (" (задержан)" if inv.delayed else ""))
	if here.size() > 0:
		parts.append("Сыщики: " + ", ".join(here))
	return "\n".join(parts)
