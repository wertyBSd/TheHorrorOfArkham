class_name BoardView
extends Control

signal node_clicked(node_id: String)

const DB := preload("res://scripts/data_board.gd")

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
var hover_node: String = ""

var node_pos: Dictionary = {}
var node_radius: float = 24.0
var district_centers: Dictionary = {}
var region_rects: Dictionary = {}
var name_rects: Dictionary = {}
var district_color: Dictionary = {}
var font: Font
var _time: float = 0.0
var flash_id: String = ""
var flash_time: float = 0.0
var flash_ok: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	resized.connect(_layout)

func _process(delta: float) -> void:
	if not reachable.is_empty():
		_time += delta
		queue_redraw()
	if flash_time > 0.0:
		flash_time = maxf(0.0, flash_time - delta)
		queue_redraw()

func flash_node(node_id: String, ok: bool) -> void:
	flash_id = node_id
	flash_ok = ok
	flash_time = 0.55
	queue_redraw()

func setup(game_state) -> void:
	state = game_state
	if font == null:
		font = ThemeDB.fallback_font
	_layout()
	queue_redraw()

func set_reachable(ids: Array) -> void:
	reachable = ids.duplicate()
	queue_redraw()

func set_active_node(node_id: String) -> void:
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
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0d1116")
	bg.border_color = Color("#242a31")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(8)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))

	_draw_title_watermark()
	_draw_river()
	_draw_roads()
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
	_draw_compass()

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
	# блики на воде
	for i in range(2, pts.size() - 2, 2):
		var a: Vector2 = pts[i]
		draw_line(a + Vector2(6, 0), a + Vector2(15, 2), Color(0.55, 0.72, 0.78, 0.10), 1.0, true)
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
	if active_node == sid:
		draw_arc(center, r + 14.0, 0.0, TAU, 40, Color("#fff3c4"), 2.0, true)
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
	if active_node == node_id:
		draw_arc(pos, r + 14.0, 0.0, TAU, 48, Color("#fff3c4"), 2.0, true)
	if flash_time > 0.0 and flash_id == node_id:
		var fc: Color = Color("#7fd18a") if flash_ok else Color("#e07a7a")
		var k: float = flash_time / 0.55
		draw_arc(pos, r + 17.0 + (1.0 - k) * 8.0, 0.0, TAU, 44,
			Color(fc.r, fc.g, fc.b, k), 3.0, true)
	if is_hover:
		draw_arc(pos, r + 5.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0, true)
	if n.gate != null:
		draw_arc(pos, r + 4.5, 0.0, TAU, 44, Color("#b06bd7"), 3.0, true)
		draw_circle(pos + Vector2(0, -r - 5.0), 5.0, Color("#b06bd7"))
	elif n.sealed:
		draw_arc(pos, r + 4.5, 0.0, TAU, 44, Color("#d7c46b"), 3.0, true)
		_draw_star(pos + Vector2(0, -r - 5.0), 5.0, Color("#d7c46b"))
	var border: Color = Color("#8f7b43")
	if n.shop and state.terror >= 6:
		border = Color("#5d5d5d")
	draw_circle(pos, r + 2.0, Color(0.05, 0.06, 0.08, 0.95), true, -1.0, true)
	draw_arc(pos, r + 1.0, 0.0, TAU, 40, border, 2.0, true)
	draw_circle(pos, r - 1.0, Color("#141a20"), true, -1.0, true)
	_draw_tokens(pos + Vector2(0, r - 8.0), n, 6.0)
	_draw_wrapped_name(node_id, pos, r)

func _draw_tokens(anchor: Vector2, n: Dictionary, radius: float) -> void:
	var items: Array = []
	for inv in state.investigators:
		if inv.alive and inv.other_world == "" and inv.node == n.id:
			items.append({"text": inv.code, "color": Color(inv.get("color", "#ffffff")),
				"kind": "inv", "delayed": inv.delayed})
	if n.clues > 0:
		items.append({"text": str(n.clues), "color": Color("#3f8fb3"), "kind": "clue"})
	if n.monsters.size() > 0:
		items.append({"text": str(n.monsters.size()), "color": Color("#a8443f"), "kind": "monster"})
	if items.is_empty():
		return
	var total: float = items.size() * (radius * 2.0 + 2.0)
	var x: float = anchor.x - total / 2.0 + radius
	for item in items:
		draw_circle(Vector2(x, anchor.y), radius + 1.5, Color("#0b0e12"), true, -1.0, true)
		draw_circle(Vector2(x, anchor.y), radius, item.color, true, -1.0, true)
		var fs: int = int(radius * 1.55)
		draw_string(font, Vector2(x - 10.0, anchor.y + fs * 0.36),
			item.text, HORIZONTAL_ALIGNMENT_CENTER, 20.0, fs, Color("#0b0e12"))
		if item.kind == "inv" and item.delayed:
			draw_arc(Vector2(x, anchor.y), radius + 3.0, 0.0, TAU, 16,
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
