class_name BoardView
extends Control

signal node_clicked(node_id: String)

const DB := preload("res://scripts/data_board.gd")

const DISTRICT_COLORS := [
	Color("#7fc8a9"), Color("#b39ddb"), Color("#89c2e8"),
	Color("#f0b46b"), Color("#e08a7a"), Color("#a5d6a7"),
	Color("#c9a227"), Color("#8fbf8f"), Color("#d7a9c4"),
]

var state
var buttons: Dictionary = {}
var panels: Dictionary = {}
var reachable: Array = []
var active_node: String = ""
var selected_inv: int = -1

func setup(game_state) -> void:
	state = game_state
	_build()
	resized.connect(_layout)
	_layout()
	refresh()

func _build() -> void:
	for district in DB.DISTRICTS:
		var panel := Panel.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		panels[district.id] = panel

		var sid: String = "street_" + district.id
		var street := _make_button(sid)
		var locs: Array = district.locations
		for loc in locs:
			_make_button(loc.id)

func _make_button(node_id: String) -> Button:
	var b := Button.new()
	b.text = node_id
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_on_pressed.bind(node_id))
	add_child(b)
	buttons[node_id] = b
	return b

func _on_pressed(node_id: String) -> void:
	node_clicked.emit(node_id)

func _layout() -> void:
	var gap: float = 6.0
	var cell_w: float = (size.x - gap * 4) / 3.0
	var cell_h: float = (size.y - gap * 4) / 3.0
	for district in DB.DISTRICTS:
		var cell: Vector2i = DB.LAYOUT[district.id]
		var origin := Vector2(gap + cell.x * (cell_w + gap), gap + cell.y * (cell_h + gap))
		var panel: Panel = panels[district.id]
		panel.position = origin
		panel.size = Vector2(cell_w, cell_h)
		panel.add_theme_stylebox_override("panel", _panel_style(district.id))
		var sid: String = "street_" + district.id
		var street: Button = buttons[sid]
		street.position = origin + Vector2(5, 5)
		street.size = Vector2(cell_w - 10, 27)
		var locs: Array = district.locations
		var top: float = 37.0
		var avail: float = cell_h - top - 6.0
		var loc_h: float = min(90.0, (avail - 3.0 * (locs.size() - 1)) / locs.size())
		for i in locs.size():
			var b: Button = buttons[locs[i].id]
			b.position = origin + Vector2(5, top + i * (loc_h + 3.0))
			b.size = Vector2(cell_w - 10, loc_h)

func _panel_style(district_id: String) -> StyleBoxFlat:
	var idx: int = 0
	for i in DB.DISTRICTS.size():
		if DB.DISTRICTS[i].id == district_id:
			idx = i
			break
	var col: Color = DISTRICT_COLORS[idx % DISTRICT_COLORS.size()]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.11, 0.92)
	sb.border_color = col.darkened(0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	return sb

func _button_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb

func set_reachable(ids: Array) -> void:
	reachable = ids.duplicate()
	refresh()

func set_active_node(node_id: String) -> void:
	active_node = node_id
	refresh()

func refresh() -> void:
	if state == null:
		return
	for node_id in buttons:
		if not state.nodes.has(node_id):
			continue
		var n: Dictionary = state.nodes[node_id]
		var b: Button = buttons[node_id]
		var info: Dictionary = _node_info(n)
		b.text = info.text
		b.tooltip_text = info.tooltip
		var is_street: bool = n.type == "street"
		b.add_theme_font_size_override("font_size", 12 if is_street else 11)
		var bg := Color(0.13, 0.15, 0.18) if is_street else Color(0.10, 0.11, 0.14)
		var border := Color(0.25, 0.28, 0.32)
		var width := 1
		if reachable.has(node_id):
			bg = Color(0.18, 0.24, 0.20)
			border = Color("#d7c46b")
			width = 2
		if active_node == node_id:
			border = Color("#e8d98a")
			width = 2
		if n.sealed:
			border = Color("#c9a227")
		elif n.gate != null:
			border = Color("#b06bd7")
		b.add_theme_stylebox_override("normal", _button_style(bg, border, width))
		b.add_theme_stylebox_override("hover", _button_style(bg.lightened(0.10), border.lightened(0.2), width))
		b.add_theme_stylebox_override("pressed", _button_style(bg.lightened(0.18), border, width))
		b.add_theme_color_override("font_color", Color("#d9cfa8") if is_street else Color("#c8c2b4"))

func _node_info(n: Dictionary) -> Dictionary:
	var parts: Array = []
	if n.clues > 0:
		parts.append("улик:%d" % n.clues)
	if n.sealed:
		parts.append("ЗНАК")
	elif n.gate != null:
		var w: Dictionary = DB.world_by_id(n.gate.world)
		parts.append("ВРАТА:" + str(w.get("name", "?")))
	if n.shop and state.terror >= 6:
		parts.append("закрыто")
	if n.monsters.size() > 0:
		var names: Array = []
		for m in n.monsters:
			names.append(m.name)
		parts.append("монстры:" + ", ".join(names))
	var codes: Array = []
	for inv in state.investigators:
		if not inv.alive:
			continue
		if inv.other_world == "" and inv.node == n.id:
			codes.append(inv.code + ("·" if inv.delayed else ""))
	if codes.size() > 0:
		parts.append("сыщики:" + ",".join(codes))
	var line2: String = " · ".join(parts) if parts.size() > 0 else "пусто"
	var tooltip: String = n.name
	if n.connections.size() > 0:
		var names: Array = []
		for c in n.connections:
			if c != "sky":
				names.append(state.nodes[c].name)
		tooltip += "\nСмежно: " + ", ".join(names)
	if n.gate != null:
		var w: Dictionary = DB.world_by_id(n.gate.world)
		tooltip += "\nВрата в %s, модификатор закрытия %+d" % [w.get("name", "?"), n.gate.modifier]
	if n.monsters.size() > 0:
		tooltip += "\nМонстры: "
		for m in n.monsters:
			tooltip += "%s (Бой %+d, Воля %+d, стойкость %d)  " % [m.name, m.combat, m.horror, m.toughness]
	if n.explored:
		tooltip += "\nВрата исследованы: можно закрыть или запечатать."
	return {"text": "%s\n%s" % [n.name, line2], "tooltip": tooltip}
