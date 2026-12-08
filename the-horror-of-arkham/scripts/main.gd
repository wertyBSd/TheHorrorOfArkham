extends Control

const DB := preload("res://scripts/data_board.gd")
const DC := preload("res://scripts/data_chars.gd")
const DE := preload("res://scripts/data_encounters.gd")
const DM := preload("res://scripts/data_mythos.gd")
const Rules := preload("res://scripts/rules.gd")
const BoardScene := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")

const PHASE_NAMES := [
	"I. Передышка",
	"II. Движение",
	"III. Контакты в Аркхэме",
	"IV. Контакты в Иных мирах",
	"V. Миф",
]

signal input_taken(action: String, data: Variant)
signal dialog_closed(index: int)

var state
var board
var header_label: Label
var status_label: RichTextLabel
var sidebar_actions: VBoxContainer
var sidebar_investigators: VBoxContainer
var log_view: RichTextLabel
var menu_layer: Control
var game_layer: Control
var modal_layer: Control

var current_phase: int = -1
var current_inv: Dictionary = {}
var _mode: String = "idle"
var _log_printed: int = 0
var _active: bool = false
var _autoplay: bool = false
var _hint_override: String = ""
var _help_shown: bool = false

# ---------------------------------------------------------------- меню

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0b0d10")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_menu()
	if "--autoplay" in OS.get_cmdline_args() or "--autoplay" in OS.get_cmdline_user_args():
		_autoplay = true
		_start_pressed(2, 0)
		_autoplay_loop()
	if "--shot-menu" in OS.get_cmdline_args():
		_capture_later("res://shots/menu.png", 0.6)
	if "--shot-game" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_game()
	if "--shot-dialog" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_dialog()
	if "--shot-move" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_move()
	if "--shot-help" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_later("res://shots/help.png", 1.2)
	if "--shot-art" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_art()

func _capture_art() -> void:
	await get_tree().create_timer(0.4).timeout
	_clear_modal()
	var body: String = "[b]Гуль[/b]\nБой -1 · Ужас -1\nУрон 1 · ужас 1 · стойкость 1\n\nЗдоровье: 5 · Рассудок: 5"
	_dialog("Бой: Гуль", body, ["Атаковать", "Уклоняться"], Art.monster("ghoul"), 520)
	await get_tree().create_timer(0.8).timeout
	_save_screenshot("res://shots/art_combat.png")

func _capture_move() -> void:
	var waited: float = 0.0
	while _mode != "move" and waited < 15.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
		if modal_layer != null:
			dialog_closed.emit(0)
	await get_tree().create_timer(0.3).timeout
	_save_screenshot("res://shots/move.png")

func _capture_dialog() -> void:
	await get_tree().create_timer(4.2).timeout
	_save_screenshot("res://shots/dialog.png")

func _capture_later(path: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	_save_screenshot(path)

func _capture_game() -> void:
	await get_tree().create_timer(3.0).timeout
	_clear_modal()
	refresh_ui()
	await get_tree().create_timer(0.3).timeout
	_save_screenshot("res://shots/game.png")

func _save_screenshot(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var img := get_viewport().get_texture().get_image()
	img.save_png(abs_path)
	print("SCREENSHOT: " + abs_path)
	get_tree().quit(0)

func _build_menu() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_layer)

	var menu_art: Texture2D = Art.menu_bg()
	if menu_art != null:
		var art_rect := TextureRect.new()
		art_rect.texture = menu_art
		art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(art_rect)
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.04, 0.05, 0.58)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(shade)

	var title := Label.new()
	title.text = "УЖАС АРКХЭМА"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#d7c46b"))
	title.position = Vector2(0, 110)
	title.size = Vector2(1440, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_layer.add_child(title)

	var sub := Label.new()
	sub.text = "цифровой прототип по книге правил · Аркхэм, 1926"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#9aa0a8"))
	sub.position = Vector2(0, 175)
	sub.size = Vector2(1440, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_layer.add_child(sub)

	var panel := PanelContainer.new()
	panel.position = Vector2(470, 220)
	panel.size = Vector2(500, 500)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14171c")
	sb.border_color = Color("#3a3f47")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	menu_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	var count_label := Label.new()
	count_label.text = "Число сыщиков"
	count_label.add_theme_font_size_override("font_size", 16)
	vb.add_child(count_label)
	var count_opt := OptionButton.new()
	count_opt.add_item("1 сыщик", 1)
	count_opt.add_item("2 сыщика", 2)
	count_opt.add_item("3 сыщика", 3)
	count_opt.add_item("4 сыщика", 4)
	count_opt.selected = 0
	vb.add_child(count_opt)

	var ancient_label := Label.new()
	ancient_label.text = "Древний"
	ancient_label.add_theme_font_size_override("font_size", 16)
	vb.add_child(ancient_label)
	var ancient_opt := OptionButton.new()
	ancient_opt.add_item("Случайный", 0)
	for i in DC.ANCIENTS.size():
		ancient_opt.add_item(DC.ANCIENTS[i].name, i + 1)
	ancient_opt.selected = 0
	vb.add_child(ancient_opt)

	var start := Button.new()
	start.text = "Начать партию"
	start.custom_minimum_size = Vector2(0, 46)
	start.add_theme_font_size_override("font_size", 18)
	start.pressed.connect(func(): _start_pressed(count_opt.get_selected_id(), ancient_opt.selected))
	_style_button(start)
	vb.add_child(start)

	var help := Button.new()
	help.text = "Как играть"
	help.custom_minimum_size = Vector2(0, 36)
	help.add_theme_font_size_override("font_size", 15)
	help.pressed.connect(func(): _show_help())
	_style_button(help)
	vb.add_child(help)

	var hint := Label.new()
	hint.text = "Правила: 5 фаз в раунде, проверки навыков на кубиках d6 (5-6 — успех),\nврата, монстры, улики, треки ужаса и безысходности.\n"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("#8b929c"))
	vb.add_child(hint)

	var hint2 := Label.new()
	hint2.text = "Играбельный прототип: часть данных (колоды контактов, Миф, состав\nрайонов) упрощена. См. README.md."
	hint2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint2.add_theme_font_size_override("font_size", 12)
	hint2.add_theme_color_override("font_color", Color("#666d76"))
	vb.add_child(hint2)

func _is_capture_mode() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("--shot-"):
			return true
	return false

func _show_help() -> void:
	var body: String = "[b]Цель[/b]\nЗакрыть врата и не дать Древнему проснуться. Победа — 6 знаков Древних или все врата закрыты при достаточном числе трофеев.\n\n[b]Что нажимать[/b]\n1. В окне «Передышка» нажмите [b]«Закончить передышку»[/b] (или сначала подвиньте навыки).\n2. В фазе движения кликайте [b]только по подсвеченным[/b] соседним локациям. Справа есть кнопка [b]«Закончить движение»[/b].\n3. Остальные фазы идут сами: читайте окно контакта и выбирайте вариант.\n\n[b]Важно[/b]\nПока открыто окно, карта заблокирована — сначала нажмите кнопку в окне. Если кликнуть по не подсвеченной локации, она мигнёт красным.\n\n[b]Проверки[/b]\nУспех — 5 или 6 на d6. Улику можно потратить на +1 кубик. В бою сначала проверка Воли, потом Боя."
	await _dialog("Как играть", body, ["Понятно"], null, 620)

func _start_pressed(player_count: int, ancient_index: int) -> void:
	if _active:
		return
	_active = true
	var ancient_id := ""
	if ancient_index > 0:
		ancient_id = DC.ANCIENTS[ancient_index - 1].id
	state = Rules.new()
	state.setup(player_count, 0, ancient_id)
	menu_layer.visible = false
	_build_game_ui()
	_start_game()

# ---------------------------------------------------------------- каркас игры

func _build_game_ui() -> void:
	game_layer = Control.new()
	game_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(game_layer)

	header_label = Label.new()
	header_label.position = Vector2(14, 12)
	header_label.size = Vector2(1410, 30)
	header_label.add_theme_font_size_override("font_size", 18)
	header_label.add_theme_color_override("font_color", Color("#d7c46b"))
	game_layer.add_child(header_label)

	board = BoardScene.new()
	board.position = Vector2(12, 52)
	board.size = Vector2(920, 682)
	game_layer.add_child(board)
	board.setup(state)
	board.node_clicked.connect(_on_board_clicked)

	var status_panel := Panel.new()
	status_panel.position = Vector2(12, 742)
	status_panel.size = Vector2(920, 146)
	status_panel.add_theme_stylebox_override("panel", _flat(Color("#101318"), Color("#31363d")))
	game_layer.add_child(status_panel)

	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.position = Vector2(14, 8)
	status_label.size = Vector2(892, 130)
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.scroll_active = false
	status_panel.add_child(status_label)

	var side_panel := Panel.new()
	side_panel.position = Vector2(944, 52)
	side_panel.size = Vector2(444, 836)
	side_panel.add_theme_stylebox_override("panel", _flat(Color("#101318"), Color("#31363d")))
	game_layer.add_child(side_panel)

	var side_margin := MarginContainer.new()
	side_margin.position = Vector2(12, 10)
	side_margin.size = Vector2(420, 816)
	side_margin.add_theme_constant_override("margin_left", 6)
	side_margin.add_theme_constant_override("margin_right", 6)
	side_margin.add_theme_constant_override("margin_top", 4)
	side_margin.add_theme_constant_override("margin_bottom", 4)
	side_panel.add_child(side_margin)

	var side_vb := VBoxContainer.new()
	side_vb.add_theme_constant_override("separation", 8)
	side_margin.add_child(side_vb)

	sidebar_actions = VBoxContainer.new()
	sidebar_actions.add_theme_constant_override("separation", 6)
	side_vb.add_child(sidebar_actions)

	var sep := HSeparator.new()
	side_vb.add_child(sep)

	sidebar_investigators = VBoxContainer.new()
	sidebar_investigators.add_theme_constant_override("separation", 6)
	side_vb.add_child(sidebar_investigators)

	var log_title := Label.new()
	log_title.text = "Журнал"
	log_title.add_theme_font_size_override("font_size", 13)
	log_title.add_theme_color_override("font_color", Color("#8b929c"))
	side_vb.add_child(log_title)

	log_view = RichTextLabel.new()
	log_view.bbcode_enabled = true
	log_view.scroll_following = true
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.custom_minimum_size = Vector2(0, 180)
	log_view.add_theme_font_size_override("font_size", 12)
	side_vb.add_child(log_view)

func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	return sb

func _style_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#232830")
	normal.border_color = Color("#6f6440")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#2c333c")
	hover.border_color = Color("#d7c46b")
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#3a3220")
	pressed.border_color = Color("#f0df9a")
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color("#ded7c6"))
	btn.add_theme_color_override("font_hover_color", Color("#fff3c4"))
	btn.add_theme_color_override("font_pressed_color", Color("#fff3c4"))

func _on_board_clicked(node_id: String) -> void:
	if _mode == "move":
		board.flash_node(node_id, board.reachable.has(node_id))
		input_taken.emit("move", node_id)

func _wait_input() -> Array:
	var result = await input_taken
	return result

func _pause(seconds: float) -> void:
	if _autoplay:
		await get_tree().process_frame
		return
	await get_tree().create_timer(seconds).timeout

func _autoplay_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(0.01).timeout
		if modal_layer != null and is_instance_valid(modal_layer):
			dialog_closed.emit(0)
		elif _mode == "move":
			input_taken.emit("end_move", null)

# ---------------------------------------------------------------- диалоги

func _clear_modal() -> void:
	if modal_layer != null and is_instance_valid(modal_layer):
		modal_layer.queue_free()
	modal_layer = null

func _dialog(title: String, body: String, options: Array, art: Texture2D = null, min_height: float = 0.0) -> int:
	_clear_modal()
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(dim)

	var base: float = 340.0 if art != null else 210.0
	var height: float = maxf(clampf(base + options.size() * 48.0, 380.0, 700.0), min_height)
	var panel := PanelContainer.new()
	panel.position = Vector2(370, (900.0 - height) / 2.0)
	panel.size = Vector2(700, height)
	panel.add_theme_stylebox_override("panel", _flat(Color("#14171c"), Color("#8c7a3f")))
	modal_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 21)
	title_label.add_theme_color_override("font_color", Color("#e3d6a8"))
	vb.add_child(title_label)

	var body_label := RichTextLabel.new()
	body_label.bbcode_enabled = true
	body_label.text = body
	body_label.add_theme_font_size_override("font_size", 16)
	if art != null:
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 14)
		var pic := TextureRect.new()
		pic.texture = art
		pic.custom_minimum_size = Vector2(210, 220)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(pic)
		body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(body_label)
		vb.add_child(row)
	else:
		body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(body_label)

	for i in options.size():
		var btn := Button.new()
		btn.text = str(options[i])
		btn.custom_minimum_size = Vector2(0, 38)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_dialog_button.bind(i))
		_style_button(btn)
		vb.add_child(btn)

	var idx: int = await dialog_closed
	_clear_modal()
	if state != null:
		refresh_ui()
	return idx

func _on_dialog_button(index: int) -> void:
	dialog_closed.emit(index)

func _dice_line(dice: Array) -> String:
	var parts: Array = []
	for d in dice:
		if d >= 5:
			parts.append("[color=#7fd18a][b]%d[/b][/color]" % d)
		else:
			parts.append("[color=#8d939b]%d[/color]" % d)
	return "Кубики: " + " ".join(parts)

func _show_roll(title: String, res: Dictionary, body_prefix: String = "") -> void:
	var outcome: String = "[color=#7fd18a][b]УСПЕХ[/b][/color]" if res.success \
		else "[color=#e07a7a][b]ПРОВАЛ[/b][/color]"
	var body: String = body_prefix
	body += "\n\n%s\nУспехов: [b]%d[/b], нужно: %d — %s" % [
		_dice_line(res.dice), res.successes, res.difficulty, outcome]
	await _dialog(title, body, ["Далее"])

func _check(inv: Dictionary, skill_key: String, modifier: int, difficulty: int, title: String) -> Dictionary:
	var extra: int = 0
	while true:
		var dice_count: int = max(1, state.skill(inv, skill_key) + modifier + extra)
		var body: String = "[b]%s[/b]: %d (модификатор %+d)\nКубиков: [b]%d[/b], нужно успехов: %d\n\n[i]Успех на 5 или 6.[/i]" % [
			DC.SKILLS[skill_key], state.skill(inv, skill_key), modifier, dice_count, difficulty]
		if extra > 0:
			body += "\nПотрачено улик: %d" % extra
		var options: Array = ["Бросить кубики"]
		if inv.clues > 0:
			options.append("Потратить улику (+1 кубик), осталось %d" % inv.clues)
		var choice: int = await _dialog(title, body, options)
		if choice == 1 and inv.clues > 0:
			inv.clues -= 1
			extra += 1
			continue
		var res: Dictionary = state.perform_check(inv, skill_key, modifier, extra, difficulty)
		await _show_roll(title, res, "[b]%s[/b]: %d (модификатор %+d)" % [
			DC.SKILLS[skill_key], state.skill(inv, skill_key), modifier])
		return res
	return {}

# ---------------------------------------------------------------- журнал и панели

func _say(text: String) -> void:
	state.add_log(text)
	_sync_log()

func _sync_log() -> void:
	if log_view == null:
		return
	while _log_printed < state.log_lines.size():
		var line: String = str(state.log_lines[_log_printed])
		log_view.append_text("[color=#a8adb5]%s[/color]\n" % line)
		_log_printed += 1
	log_view.scroll_to_line(max(0, log_view.get_line_count() - 1))

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func refresh_ui() -> void:
	if state == null or header_label == null:
		return
	var fp: String = state.investigators[state.first_player].name
	var phase_text: String = PHASE_NAMES[current_phase] if current_phase >= 0 else "Подготовка"
	header_label.text = "Раунд %d · %s · Первый игрок: %s" % [state.round_num, phase_text, fp]
	status_label.text = _status_text()
	board.refresh()
	_clear(sidebar_actions)
	var help_btn := Button.new()
	help_btn.text = "? Как играть"
	help_btn.custom_minimum_size = Vector2(0, 30)
	help_btn.pressed.connect(func(): _show_help())
	_style_button(help_btn)
	sidebar_actions.add_child(help_btn)
	if _mode == "move":
		var b := Button.new()
		b.text = "Закончить движение"
		b.custom_minimum_size = Vector2(0, 36)
		b.pressed.connect(func(): input_taken.emit("end_move", null))
		_style_button(b)
		sidebar_actions.add_child(b)
	_clear(sidebar_investigators)
	for inv in state.investigators:
		sidebar_investigators.add_child(_investigator_panel(inv))
	_sync_log()

func _status_text() -> String:
	var lines: Array = []
	lines.append("[b]%s[/b] · безысходность [b]%d/%d[/b] · знаки Древних [b]%d/6[/b]" % [
		state.ancient.name, state.doom, int(state.ancient.doom), state.seals_total])
	var gates: int = state.open_gate_nodes().size()
	var shops: String = "закрыты" if state.terror >= 6 else "открыты"
	lines.append("ужас [b]%d/10[/b] · открытых врат [b]%d[/b] (порог %d) · магазины %s · монстров %d/%d · в небе %d" % [
		state.terror, gates, state.investigators.size() + state.GATE_AWAKEN_BONUS, shops,
		state.monsters_on_board(), state.monster_limit(), state.nodes["sky"].monsters.size()])
	if not state.current_mythos.is_empty():
		lines.append("[color=#8d939b]Миф: [i]%s[/i] — %s[/color]" % [state.current_mythos.title, state.current_mythos.text])
	lines.append("[font_size=15][b][color=#e0c060]%s[/color][/b][/font_size]" % _hint_text())
	return "\n".join(lines)

func _hint_text() -> String:
	if modal_layer != null and is_instance_valid(modal_layer):
		return "Окно открыто: выберите один из вариантов в окне."
	if _hint_override != "":
		return _hint_override
	if state.final_battle:
		return "Древний пробудился. Осталось нанести ему %d урона." % state.ancient_hp
	if _mode == "move":
		return "Кликните по подсвеченной локации, чтобы идти. Осталось шагов: %d." % current_inv.get("moves_left", 0)
	match current_phase:
		0: return "В окне «Передышка» выберите сдвиг навыка или нажмите «Закончить передышку»."
		1: return "Фаза движения: кликайте по подсвеченным локациям, справа — «Закончить движение»."
		2: return "Контакты в Аркхэме: читайте окно и выбирайте вариант."
		3: return "Контакты в Иных мирах: читайте окно и выбирайте вариант."
		4: return "Фаза Мифа: новые врата, монстры, события."
	return ""

func _investigator_panel(inv: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	var border: Color = Color("#31363d")
	if current_inv.get("id", "") == inv.id:
		border = Color("#c9a227")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#171b21") if inv.alive else Color("#1a1414")
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)

	var portrait: Texture2D = Art.portrait(inv.id)
	if portrait != null:
		var pic := TextureRect.new()
		pic.texture = portrait
		pic.custom_minimum_size = Vector2(52, 64)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(pic)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(vb)

	var color: String = inv.get("color", "#ffffff")
	var head := Label.new()
	head.text = "%s — %s%s" % [inv.name, inv.title, "" if inv.alive else " · ПОГИБ"]
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(color))
	vb.add_child(head)

	var stats := Label.new()
	stats.text = "Здоровье %d/%d · Рассудок %d/%d · Улики %d · $%d" % [
		inv.health_current, inv.max_health, inv.sanity_current, inv.max_sanity, inv.clues, inv.money]
	stats.add_theme_font_size_override("font_size", 12)
	vb.add_child(stats)

	var sk := Label.new()
	sk.text = "Ск %d · Скр %d · Бой %d · Воля %d · Зн %d · Уд %d" % [
		state.skill(inv, "speed"), state.skill(inv, "sneak"), state.skill(inv, "fight"),
		state.skill(inv, "will"), state.skill(inv, "lore"), state.skill(inv, "luck")]
	sk.add_theme_font_size_override("font_size", 12)
	sk.add_theme_color_override("font_color", Color("#b9b3a2"))
	vb.add_child(sk)

	var where := ""
	if inv.other_world != "":
		var w: Dictionary = DB.world_by_id(inv.other_world)
		where = "В Ином мире: %s (%d-я зона)" % [w.get("name", "?"), inv.zone]
	elif inv.lost:
		where = "Потерян во времени и пространстве"
	elif inv.node != "":
		where = "В Аркхэме: %s" % state.nodes[inv.node].name
	if inv.delayed:
		where += " · задержан"
	if where != "":
		var loc := Label.new()
		loc.text = where
		loc.add_theme_font_size_override("font_size", 12)
		loc.add_theme_color_override("font_color", Color("#8d939b"))
		vb.add_child(loc)

	var items: Array = []
	for item in inv.items:
		items.append("%s (+%d %s)" % [item.name, item.bonus, DC.SKILLS[item.skill]])
	var items_label := Label.new()
	items_label.text = "Снаряжение: " + (", ".join(items) if items.size() > 0 else "нет")
	items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	items_label.add_theme_font_size_override("font_size", 11)
	items_label.add_theme_color_override("font_color", Color("#7f8790"))
	vb.add_child(items_label)

	var trophies := Label.new()
	trophies.text = "Трофеи: врата %d · монстры %d" % [inv.gate_trophies, inv.monster_trophies]
	trophies.add_theme_font_size_override("font_size", 11)
	trophies.add_theme_color_override("font_color", Color("#7f8790"))
	vb.add_child(trophies)
	return panel

# ---------------------------------------------------------------- игровой цикл

func _start_game() -> void:
	if not _help_shown and not _autoplay and \
			(not _is_capture_mode() or "--shot-help" in OS.get_cmdline_args()):
		_help_shown = true
		await _show_help()
	await _resolve_mythos(true)
	while not state.game_finished and not state.final_battle:
		await _run_round()
	if state.final_battle and not state.game_finished:
		await _final_battle_loop()
	await _game_over()

func _run_round() -> void:
	for phase in range(5):
		current_phase = phase
		refresh_ui()
		await _pause(0.15)
		match phase:
			0:
				await _phase_rest()
			1:
				await _phase_movement()
			2:
				await _phase_arkham_contacts()
			3:
				await _phase_other_world_contacts()
			4:
				await _resolve_mythos(false)
		if state.game_finished or state.final_battle:
			return
	state.first_player = (state.first_player + 1) % state.investigators.size()
	state.round_num += 1
	_say("--- Раунд %d ---" % state.round_num)

func _turn_order() -> Array:
	var res: Array = []
	var n: int = state.investigators.size()
	for i in n:
		var inv: Dictionary = state.investigators[(state.first_player + i) % n]
		if inv.alive:
			res.append(inv)
	return res

# ---------------------------------------------------------------- фаза I

func _phase_rest() -> void:
	for inv in _turn_order():
		if not inv.alive:
			continue
		current_inv = inv
		inv.focus_left = inv.focus
		refresh_ui()
		await _rest_dialog(inv)
	refresh_ui()
	await _pause(0.2)

func _rest_dialog(inv: Dictionary) -> void:
	while true:
		var body: String = "[b]%s[/b]\nСобранность: [b]%d[/b] (столько позиций можно сдвинуть суммарно)\n\n" % [
			inv.name, inv.focus_left]
		for pair in DC.PAIRS:
			body += "%s — %d   |   %s — %d\n" % [
				DC.SKILLS[pair[0]], state.skill_base(inv, pair[0]),
				DC.SKILLS[pair[1]], state.skill_base(inv, pair[1])]
		body += "\n[i]Сумма в каждой паре постоянна.[/i]"
		var options: Array = ["Закончить передышку"]
		var moves: Array = []
		for pair in DC.PAIRS:
			var a: String = pair[0]
			var b: String = pair[1]
			options.append("%s + / %s −" % [DC.SKILLS[b], DC.SKILLS[a]])
			moves.append({"from": a, "to": b})
			options.append("%s + / %s −" % [DC.SKILLS[a], DC.SKILLS[b]])
			moves.append({"from": b, "to": a})
		var choice: int = await _dialog("Передышка: %s" % inv.name, body, options)
		if choice == 0:
			break
		var mv: Dictionary = moves[choice - 1]
		if state.shift_skill(inv, mv.from, mv.to):
			_say("%s переставляет навыки." % inv.name)
		else:
			_say("Собранность закончилась: сдвиг недоступен.")
		refresh_ui()
	inv.focus_left = 0
	refresh_ui()

# ---------------------------------------------------------------- фаза II

func _phase_movement() -> void:
	for inv in _turn_order():
		if not inv.alive:
			continue
		current_inv = inv
		await _move_investigator(inv)
	refresh_ui()

func _reachable(node_id: String) -> Array:
	var res: Array = []
	for c in state.nodes[node_id].connections:
		if c != "sky":
			res.append(c)
	return res

func _move_investigator(inv: Dictionary) -> void:
	if not inv.alive:
		return
	if inv.delayed:
		inv.delayed = false
		_say("%s преодолевает задержку и пропускает движение." % inv.name)
		refresh_ui()
		await _pause(0.4)
		return
	if inv.other_world != "":
		await _other_world_move(inv)
		return
	if inv.lost:
		return
	inv.moves_left = state.skill(inv, "speed")
	_mode = "move"
	_hint_override = ""
	while inv.moves_left > 0 and inv.alive:
		var options: Array = _reachable(inv.node)
		board.set_reachable(options)
		board.set_active_node(inv.node)
		refresh_ui()
		var a: Array = await _wait_input()
		if a[0] == "end_move":
			break
		var dest: String = str(a[1])
		if not options.has(dest):
			_hint_override = "Сюда идти нельзя: подсвечены только соседние локации. Осталось шагов: %d." % inv.moves_left
			refresh_ui()
			continue
		_hint_override = ""
		if state.nodes[inv.node].monsters.size() > 0:
			var can_leave: bool = await _leave_monsters(inv)
			if not can_leave:
				break
		inv.moves_left -= 1
		var old_node: String = inv.node
		inv.node = dest
		if state.nodes[old_node].explored and state.nodes[old_node].gate != null:
			state.nodes[old_node].explored = false
			_say("%s покидает исследованные врата." % inv.name)
		_say("%s идёт в %s." % [inv.name, state.nodes[dest].name])
		refresh_ui()
		if state.nodes[dest].monsters.size() > 0:
			inv.moves_left = 0
	_mode = "idle"
	_hint_override = ""
	board.set_reachable([])
	board.set_active_node("")
	if not inv.alive:
		refresh_ui()
		return
	if state.nodes[inv.node].monsters.size() > 0:
		await _end_move_monsters(inv)
	if inv.alive:
		_pick_up_clues(inv)
	refresh_ui()
	await _pause(0.15)

func _pick_up_clues(inv: Dictionary) -> void:
	var n: Dictionary = state.nodes[inv.node]
	if n.clues > 0:
		inv.clues += n.clues
		_say("%s подбирает улики: %d." % [inv.name, n.clues])
		n.clues = 0

# ---------------------------------------------------------------- Иные миры

func _other_world_move(inv: Dictionary) -> void:
	var w: Dictionary = DB.world_by_id(inv.other_world)
	if inv.zone == 1:
		inv.zone = 2
		_say("%s переходит в %s." % [inv.name, w.zones[1]])
		refresh_ui()
		await _pause(0.3)
		return
	var gates: Array = []
	for nid in state.open_gate_nodes():
		if state.nodes[nid].gate.world == inv.other_world:
			gates.append(nid)
	if gates.is_empty():
		inv.lost = true
		inv.lost_world = inv.other_world
		inv.other_world = ""
		inv.zone = 0
		inv.node = ""
		_say("%s потерян во времени и пространстве: обратных врат нет." % inv.name)
		refresh_ui()
		return
	var target: String = gates[0]
	if gates.size() > 1:
		var names: Array = []
		for g in gates:
			names.append(state.nodes[g].name)
		var c: int = await _dialog("Возвращение в Аркхэм",
			"Выберите локацию с открытыми вратами в %s." % w.name, names)
		target = gates[c]
	inv.node = target
	inv.other_world = ""
	inv.zone = 0
	state.nodes[target].explored = true
	_say("%s возвращается в Аркхэм через %s и исследует врата." % [inv.name, state.nodes[target].name])
	refresh_ui()
	await _pause(0.3)

# ---------------------------------------------------------------- бой

func _monster_body(m: Dictionary) -> String:
	return "[b]%s[/b]\nБой %+d · Ужас %+d\nУрон %d · ужас %d · стойкость %d" % [
		m.name, m.combat, m.horror, m.damage, m.horror_damage, m.toughness]

func _combat(inv: Dictionary, m: Dictionary, node_id: String) -> String:
	if not inv.alive:
		return "dead"
	var horror: Dictionary = await _check(inv, "will", int(m.horror), 1, "Ужас: %s" % m.name)
	if not horror.success:
		state.damage(inv, "sanity", int(m.horror_damage))
		_say("%s теряет рассудок: -%d." % [inv.name, int(m.horror_damage)])
		refresh_ui()
		if not inv.alive:
			return "dead"
	while inv.alive:
		var body: String = _monster_body(m) + "\n\nЗдоровье: %d · Рассудок: %d" % [
			inv.health_current, inv.sanity_current]
		var choice: int = await _dialog("Бой: %s" % m.name, body, ["Атаковать", "Уклоняться"], Art.monster(m.id))
		if choice == 1:
			var ev: Dictionary = await _check(inv, "sneak", int(m.awareness), 1,
				"Уклонение от %s" % m.name)
			if ev.success:
				state.evade_monster_away(node_id, m)
				_say("%s уклоняется от %s." % [inv.name, m.name])
				refresh_ui()
				return "evaded"
			state.damage(inv, "health", int(m.damage))
			_say("%s не смог уйти: -%d здоровья." % [inv.name, int(m.damage)])
			refresh_ui()
			if not inv.alive:
				return "dead"
			continue
		var fight: Dictionary = await _check(inv, "fight", int(m.combat), int(m.toughness),
			"Бой с %s" % m.name)
		if fight.success:
			state.kill_monster(inv, node_id, m)
			_say("%s побеждает %s. Трофеи-монстры: %d." % [
				inv.name, m.name, inv.monster_trophies])
			refresh_ui()
			return "killed"
		state.damage(inv, "health", int(m.damage))
		_say("%s получает удар: -%d здоровья." % [inv.name, int(m.damage)])
		refresh_ui()
		if not inv.alive:
			return "dead"
	return "dead"

func _leave_monsters(inv: Dictionary) -> bool:
	var monsters: Array = state.nodes[inv.node].monsters
	if monsters.is_empty():
		return true
	var m: Dictionary = monsters[0]
	var choice: int = await _dialog("Монстр на пути",
		"В %s вас ждёт %s. Уйти, сразиться или остаться?" % [
			state.nodes[inv.node].name, m.name],
		["Уклоняться", "Сражаться", "Остаться"], Art.monster(m.id))
	if choice == 2:
		inv.moves_left = 0
		_say("%s решает не двигаться." % inv.name)
		return false
	if choice == 1:
		await _combat(inv, m, inv.node)
		_say("%s теряет остаток движения." % inv.name)
		inv.moves_left = 0
		return false
	var ev: Dictionary = await _check(inv, "sneak", int(m.awareness), 1, "Уход от %s" % m.name)
	if ev.success:
		_say("%s уходит от %s." % [inv.name, m.name])
		return true
	state.damage(inv, "health", int(m.damage))
	_say("%s не смог уйти: -%d здоровья." % [inv.name, int(m.damage)])
	refresh_ui()
	if inv.alive:
		await _combat(inv, m, inv.node)
	inv.moves_left = 0
	return false

func _end_move_monsters(inv: Dictionary) -> void:
	var m: Dictionary = state.nodes[inv.node].monsters[0]
	var choice: int = await _dialog("Монстры рядом",
		"Движение окончено в одной локации с %s. Отступить или сразиться?" % m.name,
		["Уклоняться", "Сражаться"], Art.monster(m.id))
	if choice == 0:
		var ev: Dictionary = await _check(inv, "sneak", int(m.awareness), 1, "Уклонение")
		if ev.success:
			state.evade_monster_away(inv.node, m)
			_say("%s избегает боя." % inv.name)
			refresh_ui()
			return
		state.damage(inv, "health", int(m.damage))
		_say("%s не смог уйти: -%d здоровья." % [inv.name, int(m.damage)])
		refresh_ui()
		if not inv.alive:
			return
	await _combat(inv, m, inv.node)

func _confront_monster(inv: Dictionary, m: Dictionary) -> void:
	var choice: int = await _dialog("Монстр!", _monster_body(m), ["Сражаться", "Уклоняться"], Art.monster(m.id))
	if choice == 1:
		var ev: Dictionary = await _check(inv, "sneak", int(m.awareness), 1, "Уклонение")
		if ev.success:
			state.evade_monster_away(inv.node, m)
			_say("%s уклоняется." % inv.name)
			refresh_ui()
			return
		state.damage(inv, "health", int(m.damage))
		refresh_ui()
		if not inv.alive:
			return
	await _combat(inv, m, inv.node)

# ---------------------------------------------------------------- фазы III и IV

func _phase_arkham_contacts() -> void:
	for inv in _turn_order():
		if not inv.alive:
			continue
		if inv.other_world != "" or inv.lost or inv.node == "":
			continue
		if state.nodes[inv.node].type != "location":
			continue
		current_inv = inv
		await _arkham_encounter(inv)
		refresh_ui()
		if state.game_finished:
			return
	refresh_ui()

func _phase_other_world_contacts() -> void:
	for inv in _turn_order():
		if not inv.alive:
			continue
		if inv.other_world == "":
			continue
		current_inv = inv
		await _other_world_encounter(inv)
		refresh_ui()
		if state.game_finished:
			return
	refresh_ui()

func _arkham_encounter(inv: Dictionary) -> void:
	var n: Dictionary = state.nodes[inv.node]
	if n.gate != null:
		if not n.explored:
			var gate: Dictionary = n.gate
			var world: Dictionary = DB.world_by_id(gate.world)
			inv.node = ""
			inv.other_world = gate.world
			inv.zone = 1
			inv.delayed = true
			_say("%s затягивает %s в %s." % [n.name, inv.name, world.get("name", "?")])
			refresh_ui()
			await _pause(0.4)
			return
		var world2: Dictionary = DB.world_by_id(n.gate.world)
		var actions: Array = ["close"]
		var options: Array = ["Закрыть врата (Знание %+d)" % int(n.gate.modifier)]
		if inv.clues >= 5:
			options.append("Запечатать врата (5 улик)")
			actions.append("seal")
		options.append("Не трогать")
		actions.append("leave")
		var body: String = "Врата в %s. Вы вернулись сюда из Иного мира и можете попытаться " \
			% world2.get("name", "?") + "закрыть их или запечатать навсегда.\n\nУлик у вас: %d." % inv.clues
		var choice: int = await _dialog("Врата: %s" % n.name, body, options, Art.world(str(n.gate.world)))
		var act: String = actions[choice]
		if act == "close":
			var res: Dictionary = await _check(inv, "lore", int(n.gate.modifier), 1, "Закрытие врат")
			if res.success:
				state.close_gate(inv)
				_say("Врата закрыты. Трофеев-врат: %d." % inv.gate_trophies)
			else:
				_say("%s не смог закрыть врата." % inv.name)
		elif act == "seal":
			state.seal_gate(inv)
		refresh_ui()
		await _pause(0.3)
		return
	var enc: Dictionary = state.draw_encounter(n.district)
	var text: String = state.encounter_text(enc, inv.node)
	var options: Array = ["Продолжить"]
	var acts: Array = []
	if n.special == "heal":
		options.append("Лечение (+2 здоровья)")
		acts.append("heal")
	if n.special == "sanity":
		options.append("Покой (+2 рассудка)")
		acts.append("sanity")
	if n.special == "clue":
		options.append("Рыться в архивах (+1 улика)")
		acts.append("clue")
	if n.special == "ally":
		options.append("Нанять союзника ($2)")
		acts.append("buy")
	if state.is_shop_open(inv.node) and inv.money >= 2:
		options.append("Купить снаряжение ($2)")
		acts.append("buy")
	var choice: int = await _dialog(enc.title, text, options, Art.location(inv.node))
	if choice > 0:
		_apply_special(inv, acts[choice - 1])
		refresh_ui()
		return
	if enc.has("skill") and str(enc.skill) != "":
		var res: Dictionary = await _check(inv, str(enc.skill), int(enc.get("mod", 0)), 1, enc.title)
		var eff: Dictionary = enc.get("success", {}) if res.success else enc.get("fail", {})
		var msgs: Array = state.apply_effect(inv, eff)
		for m in msgs:
			_say(m)
		refresh_ui()
		if inv.alive and eff.has("monster") and state.nodes[inv.node].monsters.size() > 0:
			var monsters: Array = state.nodes[inv.node].monsters
			await _confront_monster(inv, monsters[monsters.size() - 1])
	else:
		var eff2: Dictionary = enc.get("effect", {})
		for m in state.apply_effect(inv, eff2):
			_say(m)
	refresh_ui()
	await _pause(0.2)

func _apply_special(inv: Dictionary, act: String) -> void:
	match act:
		"heal":
			state.heal(inv, "health", 2)
			_say("%s восстанавливает 2 здоровья." % inv.name)
		"sanity":
			state.heal(inv, "sanity", 2)
			_say("%s восстанавливает 2 рассудка." % inv.name)
		"clue":
			inv.clues += 1
			_say("%s находит улику." % inv.name)
		"buy":
			inv.money = max(0, inv.money - 2)
			var item: Dictionary = state.gain_random_item(inv)
			if not item.is_empty():
				_say("%s покупает: %s (+%d %s)." % [
					inv.name, item.name, item.bonus, DC.SKILLS[item.skill]])

func _other_world_encounter(inv: Dictionary) -> void:
	var enc: Dictionary = state.draw_world_encounter(inv.other_world)
	var text: String = enc.text
	await _dialog(enc.title, text, ["Продолжить"], Art.world(inv.other_world))
	var res: Dictionary = await _check(inv, str(enc.skill), int(enc.get("mod", 0)), 1, enc.title)
	var eff: Dictionary = (enc.get("success", {}) if res.success else enc.get("fail", {})).duplicate(true)
	if inv.other_world != "":
		if eff.has("monster"):
			eff.erase("monster")
			state.damage(inv, "health", 1)
			_say("Из темноты тянется тварь: -1 здоровье.")
		eff.erase("gate")
	for m in state.apply_effect(inv, eff):
		_say(m)
	refresh_ui()
	await _pause(0.2)

# ---------------------------------------------------------------- фаза V

func _resolve_mythos(is_setup: bool) -> void:
	var card: Dictionary = state.draw_mythos()
	if card.is_empty():
		return
	if not is_setup:
		current_phase = 4
	_say("Карта Мифа: «%s» — %s" % [card.title, card.text])
	refresh_ui()
	await _pause(0.6)
	var step: Dictionary = state.mythos_gate_step(card)
	_say(str(step.get("text", "")))
	for m in step.get("monsters", []):
		_say(str(m))
	refresh_ui()
	await _pause(0.6)
	if state.game_finished or state.final_battle:
		state.mythos_discard.append(card)
		return
	for m in state.mythos_clue_step(card):
		_say(str(m))
	refresh_ui()
	await _pause(0.4)
	for m in state.move_monsters(card.get("move", [])):
		_say(str(m))
	refresh_ui()
	await _pause(0.4)
	for m in state.mythos_effect_step(card):
		_say(str(m))
	state.mythos_discard.append(card)
	refresh_ui()
	await _pause(0.4)

# ---------------------------------------------------------------- финал

func _final_battle_loop() -> void:
	current_phase = -1
	_mode = "idle"
	_say("ФИНАЛЬНАЯ БИТВА. %s пробудился." % state.ancient.name)
	refresh_ui()
	await _dialog("Древний пробудился",
		"[b]%s[/b]\n\n%s\n\nОсталось нанести урона: %d.\nКаждый успех проверки Боя снимает 1." % [
			state.ancient.name, state.ancient.text, state.ancient_hp],
		["К бою"], Art.ancient(state.ancient.id))
	while not state.game_finished:
		for inv in _turn_order():
			if not inv.alive:
				continue
			current_inv = inv
			refresh_ui()
			var body: String = "[b]%s[/b]\nБой %d (модификатор Древнего %+d)\nОсталось урона: %d" % [
				inv.name, state.skill(inv, "fight"), int(state.ancient.combat_mod), state.ancient_hp]
			await _dialog("Битва с %s" % state.ancient.name, body, ["Атаковать"], Art.ancient(state.ancient.id))
			var res: Dictionary = state.final_battle_attack(inv)
			await _show_roll("Атака: %s" % inv.name, res, body)
			if state.game_finished:
				return
			if not inv.alive:
				refresh_ui()
				continue
			var ret: Dictionary = state.final_battle_retaliate(inv)
			await _show_roll("Ответ Древнего", ret, "Воля против взгляда %s." % state.ancient.name)
			refresh_ui()
			if state.game_finished:
				return
			await _pause(0.2)
		refresh_ui()

func _game_over() -> void:
	current_phase = -1
	_mode = "idle"
	refresh_ui()
	var sc: Dictionary = state.score()
	if _autoplay:
		print("AUTOPLAY END: victory=%s round=%d gates_closed=%d monsters=%d seals=%d alive=%d doom=%d terror=%d" % [
			state.victory, state.round_num, state.gates_closed_total,
			state.monsters_killed_total, state.seals_total,
			state.alive_investigators().size(), state.doom, state.terror])
		for line in state.log_lines.slice(max(0, state.log_lines.size() - 40)):
			print("LOG: " + str(line))
		get_tree().quit(0)
		return
	var title: String = "ПОБЕДА" if state.victory else "ПОРАЖЕНИЕ"
	var body: String = "%s\n\n%s\n\n" % [state.ancient.name, state.end_text]
	if state.victory:
		body += "Победный счёт: [b]%d[/b]\n(база %d, трофеи-врата %d, трофеи-монстры %d, выжившие %d, знаки -%d)" % [
			sc.total, sc.base, sc.gates, sc.monsters, sc.alive, state.seals_total]
	body += "\n\nРаундов: %d · закрыто врат: %d · убито монстров: %d" % [
		state.round_num, state.gates_closed_total, state.monsters_killed_total]
	var choice: int = await _dialog(title, body, ["Новая партия", "Выйти"])
	if choice == 0:
		get_tree().reload_current_scene()
	else:
		get_tree().quit()



