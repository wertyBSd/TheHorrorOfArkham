extends Control

const DB := preload("res://scripts/data_board.gd")
const DC := preload("res://scripts/data_chars.gd")
const DE := preload("res://scripts/data_encounters.gd")
const DM := preload("res://scripts/data_mythos.gd")
const Rules := preload("res://scripts/rules.gd")
const BoardScene := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")
const DiceTrayScene := preload("res://scripts/dice_tray.gd")
const GameAudioScene := preload("res://scripts/audio.gd")

const PHASE_NAMES := [
	"I. Передышка",
	"II. Движение",
	"III. Контакты в Аркхэме",
	"IV. Контакты в Иных мирах",
	"V. Миф",
]

const SETTINGS_PATH := "user://settings.cfg"

const SKILL_SHORT := {
	"speed": "Ск", "sneak": "Скр", "fight": "Бой",
	"will": "Воля", "lore": "Знание", "luck": "Удача",
}

signal input_taken(action: String, data: Variant)
signal dialog_closed(index: int)
signal picker_finished(confirmed: bool)

var state
var board
var header_label: Label
var status_label: RichTextLabel
var sidebar_actions: VBoxContainer
var sidebar_investigators: VBoxContainer
var current_card_holder: VBoxContainer
var log_view: RichTextLabel
var menu_layer: Control
var game_layer: Control
var modal_layer: Control
var phase_chips: Array = []

var current_phase: int = -1
var current_inv: Dictionary = {}
var _mode: String = "idle"
var _log_printed: int = 0
var _active: bool = false
var _autoplay: bool = false
var _hint_override: String = ""
var _help_shown: bool = false

# настройки, сохраняются в user://settings.cfg
var hints_enabled: bool = true
var ambient_enabled: bool = true
var sound_enabled: bool = true
var audio
var ancient_preview: TextureRect
var ancient_preview_placeholder: Label
var ancient_info_label: Label
var menu_hints_toggle: CheckButton
var menu_ambient_toggle: CheckButton
var menu_sound_toggle: CheckButton
var menu_ancient_opt: OptionButton
var sidebar_hints_btn: Button
var _prologue_shown: bool = false

# выбор сыщиков перед партией
var menu_count_opt: OptionButton
var picker_layer: Control
var picker_count: int = 1
var picker_selected: Array = []
var picker_status: Label
var picker_start_btn: Button
var picker_grid: GridContainer

# ---------------------------------------------------------------- меню

func _ready() -> void:
	_load_settings()
	audio = GameAudioScene.new()
	add_child(audio)
	audio.set_enabled(sound_enabled)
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
	if "--shot-prologue" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_prologue()
	if "--shot-picker" in OS.get_cmdline_args():
		_capture_picker()
	if "--shot-picked" in OS.get_cmdline_args():
		_start_pressed(2, 0, ["mary", "joe"])
		_capture_game()
	if "--shot-art" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_art()
	if "--shot-dice" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_dice(true)
	if "--shot-dice-roll" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_dice(false)
	if "--shot-rest" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_rest()
	if "--shot-inventory" in OS.get_cmdline_args():
		_start_pressed(2, 0)
		_capture_inventory()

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

func _capture_prologue() -> void:
	await get_tree().create_timer(0.6).timeout
	_clear_modal()
	_show_prologue()
	await get_tree().create_timer(0.9).timeout
	_save_screenshot("res://shots/prologue.png")

func _capture_picker() -> void:
	await get_tree().create_timer(0.4).timeout
	picker_count = 2
	picker_selected = []
	picker_random_fill()
	_build_picker_ui()
	await get_tree().create_timer(0.6).timeout
	_save_screenshot("res://shots/picker.png")

func _capture_later(path: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	_save_screenshot(path)

func _capture_game() -> void:
	await get_tree().create_timer(3.0).timeout
	_clear_modal()
	refresh_ui()
	await get_tree().create_timer(0.3).timeout
	_save_screenshot("res://shots/game.png")

func _capture_dice(settled: bool) -> void:
	await get_tree().create_timer(0.4).timeout
	_clear_modal()
	var res: Dictionary = {
		"dice": [3, 5, 6, 2, 4],
		"successes": 2,
		"difficulty": 2,
		"success": true,
	}
	_show_roll("Проверка Знания", res, "[b]Знание[/b]: 4 (модификатор +0)")
	await get_tree().create_timer(1.9 if settled else 0.34).timeout
	if settled:
		_save_screenshot("res://shots/dice.png")
	else:
		_save_screenshot("res://shots/dice_roll.png")

func _capture_rest() -> void:
	await get_tree().create_timer(2.6).timeout
	_clear_modal()
	if state != null and not state.investigators.is_empty():
		var inv: Dictionary = state.investigators[0]
		inv.focus_left = inv.focus
		_rest_dialog(inv)
	await get_tree().create_timer(1.0).timeout
	_save_screenshot("res://shots/rest.png")

func _capture_inventory() -> void:
	await get_tree().create_timer(2.6).timeout
	_clear_modal()
	if state != null and not state.investigators.is_empty():
		_show_inventory(state.investigators[0])
	await get_tree().create_timer(0.9).timeout
	_save_screenshot("res://shots/inventory.png")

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

	var base_bg := ColorRect.new()
	base_bg.color = Color("#06080b")
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(base_bg)

	var menu_art: Texture2D = Art.menu_bg()
	if menu_art != null:
		var art_rect := TextureRect.new()
		art_rect.texture = menu_art
		art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(art_rect)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.045, 0.50)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(shade)

	# градиент снизу, чтобы низ картинки не спорил с текстом
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray([
		Color(0.01, 0.015, 0.02, 0.0),
		Color(0.01, 0.015, 0.02, 0.55),
		Color(0.01, 0.015, 0.02, 0.96),
	])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0, 0)
	grad_tex.fill_to = Vector2(0, 1)
	var grad_rect := TextureRect.new()
	grad_rect.texture = grad_tex
	grad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad_rect.stretch_mode = TextureRect.STRETCH_SCALE
	grad_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(grad_rect)

	var frame := Panel.new()
	frame.position = Vector2(18, 18)
	frame.size = Vector2(1404, 864)
	frame.add_theme_stylebox_override("panel",
		_flat(Color(0, 0, 0, 0), Color(0.55, 0.48, 0.28, 0.32)))
	menu_layer.add_child(frame)

	var eyebrow := Label.new()
	eyebrow.text = "1 9 2 6   ·   А Р К Х Э М ,   М А С С А Ч У С Е Т С"
	eyebrow.position = Vector2(0, 52)
	eyebrow.size = Vector2(1440, 22)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Color("#9e9061"))
	menu_layer.add_child(eyebrow)

	var title := Label.new()
	title.text = "УЖАС АРКХЭМА"
	title.position = Vector2(0, 74)
	title.size = Vector2(1440, 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color("#e0cd7a"))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	menu_layer.add_child(title)

	var sub := Label.new()
	sub.text = "1926 год. В Аркхэме открываются врата. Собирайте улики, закрывайте проходы и не дайте Древнему проснуться."
	sub.position = Vector2(0, 139)
	sub.size = Vector2(1440, 24)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color("#a7adb5"))
	menu_layer.add_child(sub)

	var divider := HBoxContainer.new()
	divider.position = Vector2(570, 176)
	divider.size = Vector2(300, 16)
	divider.alignment = BoxContainer.ALIGNMENT_CENTER
	divider.add_theme_constant_override("separation", 10)
	menu_layer.add_child(divider)
	for _i in 2:
		var line := ColorRect.new()
		line.color = Color(0.62, 0.54, 0.30, 0.55)
		line.custom_minimum_size = Vector2(120, 1)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		divider.add_child(line)
	var diamond := Label.new()
	diamond.text = "◆"
	diamond.add_theme_font_size_override("font_size", 11)
	diamond.add_theme_color_override("font_color", Color("#d7c46b"))
	divider.add_child(diamond)

	var left_card := _menu_card(Vector2(235, 192), Vector2(465, 548))
	_build_party_card(left_card)
	var right_card := _menu_card(Vector2(740, 192), Vector2(465, 548))
	_build_settings_card(right_card)

	var footer := Label.new()
	footer.text = "Прототип по книге правил «Ужас Аркхэма» · часть колод и карта города упрощены · см. README.md"
	footer.position = Vector2(0, 748)
	footer.size = Vector2(1440, 20)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color("#6f7680"))
	menu_layer.add_child(footer)

	var footer2 := Label.new()
	footer2.text = "5 фаз в раунде   ·   проверки на d6 (5–6 — успех)   ·   врата, улики, монстры, ужас и безысходность"
	footer2.position = Vector2(0, 812)
	footer2.size = Vector2(1440, 20)
	footer2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer2.add_theme_font_size_override("font_size", 12)
	footer2.add_theme_color_override("font_color", Color("#565d66"))
	menu_layer.add_child(footer2)

func _menu_card(pos: Vector2, dim: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = dim
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.07, 0.086, 0.94)
	sb.border_color = Color(0.36, 0.33, 0.24, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.50)
	sb.shadow_size = 18
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	menu_layer.add_child(panel)
	return panel

func _menu_section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("#a99a66"))
	return label

func _build_party_card(card: PanelContainer) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	card.add_child(vb)

	vb.add_child(_menu_section_label("П А Р Т И Я"))

	var count_label := Label.new()
	count_label.text = "Число сыщиков"
	count_label.add_theme_font_size_override("font_size", 15)
	vb.add_child(count_label)

	var count_opt := OptionButton.new()
	count_opt.add_item("1 сыщик", 1)
	count_opt.add_item("2 сыщика", 2)
	count_opt.add_item("3 сыщика", 3)
	count_opt.add_item("4 сыщика", 4)
	count_opt.selected = 0
	count_opt.custom_minimum_size = Vector2(0, 34)
	count_opt.add_theme_font_size_override("font_size", 15)
	menu_count_opt = count_opt
	vb.add_child(count_opt)

	var ancient_label := Label.new()
	ancient_label.text = "Древний"
	ancient_label.add_theme_font_size_override("font_size", 15)
	vb.add_child(ancient_label)

	var ancient_opt := OptionButton.new()
	ancient_opt.add_item("Случайный", 0)
	for i in DC.ANCIENTS.size():
		ancient_opt.add_item(DC.ANCIENTS[i].name, i + 1)
	ancient_opt.selected = 0
	ancient_opt.custom_minimum_size = Vector2(0, 34)
	ancient_opt.add_theme_font_size_override("font_size", 15)
	ancient_opt.item_selected.connect(func(_i: int) -> void: _update_menu_ancient(ancient_opt))
	menu_ancient_opt = ancient_opt
	vb.add_child(ancient_opt)

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(0, 146)
	preview_panel.add_theme_stylebox_override("panel",
		_flat(Color("#0b0e12"), Color("#343b44")))
	vb.add_child(preview_panel)

	ancient_preview = TextureRect.new()
	ancient_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ancient_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview_panel.add_child(ancient_preview)

	ancient_preview_placeholder = Label.new()
	ancient_preview_placeholder.text = "?"
	ancient_preview_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ancient_preview_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ancient_preview_placeholder.add_theme_font_size_override("font_size", 44)
	ancient_preview_placeholder.add_theme_color_override("font_color", Color("#4c5360"))
	preview_panel.add_child(ancient_preview_placeholder)

	ancient_info_label = Label.new()
	ancient_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ancient_info_label.add_theme_font_size_override("font_size", 13)
	ancient_info_label.add_theme_color_override("font_color", Color("#b4bac2"))
	ancient_info_label.text = "Судьба выберет Древнего за вас. Каждый из пятерых меняет ход партии."
	vb.add_child(ancient_info_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var start := Button.new()
	start.text = "НАЧАТЬ РАССЛЕДОВАНИЕ"
	start.custom_minimum_size = Vector2(0, 50)
	start.add_theme_font_size_override("font_size", 18)
	start.pressed.connect(func(): _begin_game())
	_style_primary_button(start)
	vb.add_child(start)

	_update_menu_ancient(ancient_opt)

func _build_settings_card(card: PanelContainer) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	card.add_child(vb)

	vb.add_child(_menu_section_label("Н А С Т Р О Й К И"))

	menu_hints_toggle = CheckButton.new()
	menu_hints_toggle.text = "Подсказки и советы"
	menu_hints_toggle.button_pressed = hints_enabled
	menu_hints_toggle.add_theme_font_size_override("font_size", 16)
	menu_hints_toggle.add_theme_color_override("font_color", Color("#ded7c6"))
	menu_hints_toggle.add_theme_color_override("font_hover_color", Color("#fff3c4"))
	menu_hints_toggle.toggled.connect(_on_menu_hints_toggled)
	vb.add_child(menu_hints_toggle)

	var hint_note := Label.new()
	hint_note.text = "Показывает, куда лучше идти, зачем и что сейчас происходит. Выключите, если хотите исследовать Аркхэм без подсказок."
	hint_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_note.add_theme_font_size_override("font_size", 12)
	hint_note.add_theme_color_override("font_color", Color("#8b929c"))
	vb.add_child(hint_note)

	menu_ambient_toggle = CheckButton.new()
	menu_ambient_toggle.text = "Атмосферные эффекты"
	menu_ambient_toggle.button_pressed = ambient_enabled
	menu_ambient_toggle.add_theme_font_size_override("font_size", 16)
	menu_ambient_toggle.add_theme_color_override("font_color", Color("#ded7c6"))
	menu_ambient_toggle.add_theme_color_override("font_hover_color", Color("#fff3c4"))
	menu_ambient_toggle.toggled.connect(_on_menu_ambient_toggled)
	vb.add_child(menu_ambient_toggle)

	var anim_note := Label.new()
	anim_note.text = "Туман над рекой, мерцание врат и улик, бегущий маршрут. Выключите на слабом компьютере."
	anim_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	anim_note.add_theme_font_size_override("font_size", 12)
	anim_note.add_theme_color_override("font_color", Color("#8b929c"))
	vb.add_child(anim_note)

	menu_sound_toggle = CheckButton.new()
	menu_sound_toggle.text = "Звук и шёпот"
	menu_sound_toggle.button_pressed = sound_enabled
	menu_sound_toggle.add_theme_font_size_override("font_size", 16)
	menu_sound_toggle.add_theme_color_override("font_color", Color("#ded7c6"))
	menu_sound_toggle.add_theme_color_override("font_hover_color", Color("#fff3c4"))
	menu_sound_toggle.toggled.connect(_on_menu_sound_toggled)
	vb.add_child(menu_sound_toggle)

	var sound_note := Label.new()
	sound_note.text = "Струнный фон, шёпот за спиной и щелчки кубиков. Звук синтезируется на ходу — внешних файлов нет."
	sound_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sound_note.add_theme_font_size_override("font_size", 12)
	sound_note.add_theme_color_override("font_color", Color("#8b929c"))
	vb.add_child(sound_note)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var story := Button.new()
	story.text = "ПРЕДИСТОРИЯ"
	story.custom_minimum_size = Vector2(0, 42)
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_font_size_override("font_size", 14)
	story.pressed.connect(func(): _show_prologue())
	_style_button(story)
	btn_row.add_child(story)

	var help := Button.new()
	help.text = "?  КАК ИГРАТЬ"
	help.custom_minimum_size = Vector2(0, 42)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.add_theme_font_size_override("font_size", 14)
	help.pressed.connect(func(): _show_help())
	_style_button(help)
	btn_row.add_child(help)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var quick := Label.new()
	quick.text = "• Ходите по подсвеченным местам: в конце движения\n  подбираются улики.\n• Фиолетовое кольцо — врата. Вернитесь из Иного мира,\n  чтобы закрыть их.\n• 5 улик — запечатать врата и получить знак Древних.\n• Победа: все врата закрыты или собрано 6 знаков."
	quick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quick.add_theme_font_size_override("font_size", 12)
	quick.add_theme_color_override("font_color", Color("#9aa0a8"))
	vb.add_child(quick)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var note := Label.new()
	note.text = "Совет новичку: не бегите к каждому монстру. Сначала улики и врата."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color("#7b818a"))
	vb.add_child(note)

func _update_menu_ancient(opt: OptionButton) -> void:
	if ancient_info_label == null:
		return
	var idx: int = opt.get_selected_id()
	var tex: Texture2D = null
	if idx <= 0:
		ancient_info_label.text = "Судьба выберет Древнего за вас. Каждый из пятерых меняет ход партии."
	else:
		var a: Dictionary = DC.ANCIENTS[idx - 1]
		tex = Art.ancient(str(a.id))
		ancient_info_label.text = "%s\n%s\nБезысходность: %d · Бой: %+d" % [
			a.name, a.text, int(a.doom), int(a.combat_mod)]
	if ancient_preview != null:
		ancient_preview.texture = tex
	if ancient_preview_placeholder != null:
		ancient_preview_placeholder.visible = tex == null

# ---------------------------------------------------------------- настройки

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		hints_enabled = bool(cfg.get_value("ui", "hints", true))
		ambient_enabled = bool(cfg.get_value("ui", "ambient", true))
		sound_enabled = bool(cfg.get_value("ui", "sound", true))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "hints", hints_enabled)
	cfg.set_value("ui", "ambient", ambient_enabled)
	cfg.set_value("ui", "sound", sound_enabled)
	cfg.save(SETTINGS_PATH)

func _on_menu_hints_toggled(on: bool) -> void:
	hints_enabled = on
	_save_settings()
	if state != null and board != null:
		board.set_hints(hints_enabled)
		refresh_ui()

func _toggle_hints() -> void:
	hints_enabled = not hints_enabled
	_save_settings()
	refresh_ui()

func _on_menu_ambient_toggled(on: bool) -> void:
	ambient_enabled = on
	_save_settings()
	if state != null and board != null:
		board.set_ambient(ambient_enabled)
		board.refresh()

func _on_menu_sound_toggled(on: bool) -> void:
	sound_enabled = on
	_save_settings()
	if audio != null:
		audio.set_enabled(on)

func _toggle_sound() -> void:
	sound_enabled = not sound_enabled
	_save_settings()
	if audio != null:
		audio.set_enabled(sound_enabled)
	_build_sidebar_actions()

func _is_capture_mode() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("--shot-"):
			return true
	return false

func _show_prologue() -> void:
	var ancient_name: String = "Древний"
	var ancient_text: String = ""
	var art: Texture2D = null
	if state != null and not state.ancient.is_empty():
		ancient_name = str(state.ancient.name)
		ancient_text = str(state.ancient.text)
		art = Art.ancient(str(state.ancient.id))
	elif ancient_opt_ancient_id() != "":
		var a: Dictionary = DC.ancient_by_id(ancient_opt_ancient_id())
		if not a.is_empty():
			ancient_name = str(a.name)
			ancient_text = str(a.text)
			art = Art.ancient(str(a.id))
	var body: String = "[color=#c9b06b][b]Аркхэм, осень 1926 года.[/b][/color]\n"
	body += "Город на реке Мискатоник просыпается не тем утром. В подвалах, на кладбищах и в старых особняках открываются врата. За ними — Иные миры: там другое небо, другое время и существа, которым нет имени.\n\n"
	body += "Каждые открытые врата усиливают зов. Древний [b]%s[/b] ворочается во сне, и трек безысходности ползёт вперёд. Когда он заполнится, бог проснётся — и Аркхэма не станет.\n\n" % ancient_name
	body += "[b]Вы — сыщики.[/b] Ваша задача — собирать улики, закрывать врата и запечатывать их знаками Древних, пока город не сошёл с ума.\n\n"
	body += "[b]Зачем ходить?[/b] Аркхэм не спасётся сам. Улики лежат в библиотеках и на улицах, врата — в нестабильных местах, лечение — в больницах, снаряжение — в магазинах, союзники — в комнатах и трактирах. Каждый ход вы выбираете, куда идти, а место решает, что с вами случится в фазе контактов.\n\n"
	if ancient_text != "":
		body += "[i]%s[/i]\n\n" % ancient_text
	body += "[color=#8b929c]Совет: идите туда, где есть улики, врата, лечение или магазин. Зелёный маршрут подскажет лучший путь, если подсказки включены.[/color]"
	await _dialog("Предистория", body, ["В Аркхэм"], art, 640)

func ancient_opt_ancient_id() -> String:
	# пока партия не начата, берём выбранного в меню Древнего
	if menu_ancient_opt != null:
		var idx: int = menu_ancient_opt.get_selected_id()
		if idx > 0 and idx - 1 < DC.ANCIENTS.size():
			return str(DC.ANCIENTS[idx - 1].id)
	if DC.ANCIENTS.is_empty():
		return ""
	var a: Dictionary = DC.ANCIENTS[absi(int(Time.get_unix_time_from_system())) % DC.ANCIENTS.size()]
	return str(a.id)

func _show_help() -> void:
	var body: String = "[b]История[/b]\nАркхэм, 1926 год. В городе открываются врата в Иные миры, и Древний ворочается во сне. Вы — сыщики, последняя надежда города.\n\n[b]Цель[/b]\nОстановить Древнего, пока Аркхэм не потонул в ужасе. Победа — когда все врата закрыты и трофеев-врат хватает, или когда запечатано 6 врат (6 знаков Древних), или когда побеждён проснувшийся Древний.\n\n[b]Зачем ходить[/b]\nВ фазе движения вы тратите очки Скорости. Остановка в локации позволяет подобрать улики, а затем в фазе контактов именно место решает, что с вами произойдёт: проверка навыка, находка, врата или Иной мир. Поэтому ходить нужно к уликам, вратам, магазинам, лечебницам и другим полезным местам.\n\n[b]Где я[/b]\nВаше положение отмечено золотым кольцом и подписью [b]«ВЫ ЗДЕСЬ»[/b] на карте. Справа есть карточка с названием локации, районом и тем, что здесь есть.\n\n[b]Куда идти[/b]\nЗелёная линия и метка [b]«ЦЕЛЬ»[/b] показывают советника. Жёлтым подсвечены места, куда можно шагнуть прямо сейчас. Подсказки можно выключить в меню или кнопкой «Подсказки» справа.\n\n[b]Что нажимать[/b]\n1. Передышка: при желании сдвиньте навыки и нажмите [b]«Закончить передышку»[/b].\n2. Движение: кликайте только по подсвеченным соседним местам, затем [b]«Закончить движение»[/b].\n3. Контакты, Миф и финальная битва идут через окна: читайте текст и выбирайте вариант.\n\n[b]Проверки[/b]\nУспех — 5 или 6 на d6. Улику можно потратить на +1 кубик. В бою сначала проверка Воли (ужас), затем Боя. Уклонение — проверка Скрытности.\n\n[b]Инвентарь и предметы[/b]\nКнопка [b]«Инвентарь»[/b] показывает всё снаряжение сыщика. Пассивные предметы автоматически добавляют +1 к указанному навыку. Например, [b]Револьвер[/b] даёт +1 к Бою, [b]Полицейский жетон[/b] — +1 к Воле. Расходники ([b]Аптечка[/b], [b]Успокоительная настойка[/b], [b]Фляга виски[/b]) можно применить из инвентаря, во время передышки или в бою; после использования предмет исчезает. Предмет можно выбросить; в магазинах некоторые предметы можно продать за $2 или купить новые.\n\n[b]Почему монстр не прощает ошибку[/b]\nНе у всех сыщиков есть револьвер. Именно у [b]Джо Даймонда[/b] в начале есть Револьвер (+1 к Бою) и Полицейский жетон (+1 к Воле). +1 кубик не гарантирует победу: атака требует столько успехов, сколько стойкость монстра. Проваленная атака или уклонение обычно наносят урон здоровью, а неудача Воли — урон рассудку. Перед боем можно потратить улику на дополнительный кубик или применить расходник.\n\n[color=#8b929c]Предисторию можно перечитать кнопкой «Предистория», а туман и мерцание карты отключить кнопкой «Эффекты». Проверки показывают анимированные кубики, а шёпот, струны и щелчки отключаются кнопкой «Звук».[/color]"
	await _dialog("Как играть", body, ["Понятно"], null, 820)

func _begin_game() -> void:
	if _active:
		return
	var count: int = menu_count_opt.get_selected_id() if menu_count_opt != null else 1
	var ancient_index: int = menu_ancient_opt.get_selected_id() if menu_ancient_opt != null else 0
	var ids: Array = []
	if not _is_capture_mode() and not _autoplay:
		ids = await _pick_investigators(count)
		if ids.is_empty():
			return
	_start_pressed(count, ancient_index, ids)

# ---------------------------------------------------------------- выбор сыщиков

func _pick_investigators(count: int) -> Array:
	picker_count = clampi(count, 1, DC.INVESTIGATORS.size())
	picker_selected = []
	picker_random_fill()
	_build_picker_ui()
	var confirmed: bool = await picker_finished
	if picker_layer != null and is_instance_valid(picker_layer):
		picker_layer.queue_free()
	picker_layer = null
	if confirmed and picker_selected.size() == picker_count:
		return picker_selected.duplicate()
	return []

func picker_random_fill() -> void:
	var ids: Array = []
	for inv in DC.INVESTIGATORS:
		ids.append(str(inv.id))
	ids.shuffle()
	picker_selected = ids.slice(0, picker_count)

func _build_picker_ui() -> void:
	picker_layer = Control.new()
	picker_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	picker_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(picker_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	picker_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(200, 128)
	panel.size = Vector2(1040, 644)
	panel.add_theme_stylebox_override("panel", _flat(Color("#12161b"), Color("#8c7a3f")))
	picker_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "КТО ИДЁТ В АРКХЭМ?"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#e3d6a8"))
	vb.add_child(title)

	var subtitle := Label.new()
	var who: String = "одного сыщика" if picker_count == 1 \
		else "%d %s" % [picker_count, _plural_inv(picker_count)]
	subtitle.text = "Выберите %s. Нажмите на карточку, чтобы взять или вернуть сыщика. Порядок выбора — порядок хода." % who
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color("#9aa0a8"))
	vb.add_child(subtitle)

	picker_grid = GridContainer.new()
	picker_grid.columns = 3
	picker_grid.add_theme_constant_override("h_separation", 10)
	picker_grid.add_theme_constant_override("v_separation", 10)
	picker_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(picker_grid)
	_build_picker_cards()

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	vb.add_child(bottom)

	picker_status = Label.new()
	picker_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picker_status.add_theme_font_size_override("font_size", 13)
	picker_status.add_theme_color_override("font_color", Color("#cfc8b8"))
	bottom.add_child(picker_status)

	var random_btn := Button.new()
	random_btn.text = "Случайно"
	random_btn.custom_minimum_size = Vector2(130, 40)
	random_btn.pressed.connect(func():
		picker_random_fill()
		_build_picker_cards()
		_update_picker_status())
	_style_button(random_btn)
	bottom.add_child(random_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Отмена"
	cancel_btn.custom_minimum_size = Vector2(110, 40)
	cancel_btn.pressed.connect(func(): picker_finished.emit(false))
	_style_button(cancel_btn)
	bottom.add_child(cancel_btn)

	picker_start_btn = Button.new()
	picker_start_btn.text = "В ПУТЬ"
	picker_start_btn.custom_minimum_size = Vector2(160, 40)
	picker_start_btn.add_theme_font_size_override("font_size", 15)
	picker_start_btn.pressed.connect(func():
		if picker_selected.size() == picker_count:
			picker_finished.emit(true))
	_style_primary_button(picker_start_btn)
	bottom.add_child(picker_start_btn)

	_update_picker_status()

func _build_picker_cards() -> void:
	if picker_grid == null:
		return
	_clear(picker_grid)
	for inv in DC.INVESTIGATORS:
		picker_grid.add_child(_picker_card(inv))

func _picker_card(inv: Dictionary) -> PanelContainer:
	var card_id: String = str(inv.id)
	var selected: bool = picker_selected.has(card_id)
	var seat: int = picker_selected.find(card_id)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#241f14") if selected else Color("#161b22")
	sb.border_color = Color("#d7c46b") if selected else Color("#3a414b")
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)

	var portrait: Texture2D = Art.portrait(card_id)
	if portrait != null:
		var pic := TextureRect.new()
		pic.texture = portrait
		pic.custom_minimum_size = Vector2(92, 150)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pic)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(info)

	var head := Label.new()
	var prefix: String = "%d. " % (seat + 1) if seat >= 0 else ""
	head.text = prefix + str(inv.name)
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color("#ffe9a8") if selected else Color(str(inv.color)))
	info.add_child(head)

	var role := Label.new()
	role.text = str(inv.title)
	role.add_theme_font_size_override("font_size", 12)
	role.add_theme_color_override("font_color", Color("#9aa0a8"))
	info.add_child(role)

	var stats := Label.new()
	stats.text = "Здоровье %d · Рассудок %d · $%d" % [
		int(inv.health), int(inv.sanity), int(inv.money)]
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", Color("#c3b98f"))
	info.add_child(stats)

	var skills: Array = []
	for key in ["speed", "sneak", "fight", "will", "lore", "luck"]:
		skills.append("%s %d" % [SKILL_SHORT[key], int(inv.skills[key])])
	var skill_line := Label.new()
	skill_line.text = " · ".join(skills)
	skill_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_line.add_theme_font_size_override("font_size", 11)
	skill_line.add_theme_color_override("font_color", Color("#8b929c"))
	info.add_child(skill_line)

	var start_line := Label.new()
	start_line.text = "Старт: %s" % _db_location_name(str(inv.start))
	start_line.add_theme_font_size_override("font_size", 11)
	start_line.add_theme_color_override("font_color", Color("#8fbf8f"))
	info.add_child(start_line)

	var overlay := Button.new()
	overlay.flat = true
	overlay.focus_mode = Control.FOCUS_NONE
	overlay.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	overlay.pressed.connect(func():
		_picker_toggle(card_id)
		_build_picker_cards()
		_update_picker_status())
	card.add_child(overlay)
	return card

func _picker_toggle(card_id: String) -> void:
	if picker_selected.has(card_id):
		picker_selected.erase(card_id)
		return
	picker_selected.append(card_id)
	while picker_selected.size() > picker_count:
		picker_selected.pop_front()

func _update_picker_status() -> void:
	if picker_status == null:
		return
	var names: Array = []
	for id in picker_selected:
		var inv: Dictionary = DC.investigator_by_id(str(id))
		names.append(str(inv.get("name", id)))
	var text: String = "Выбрано: %d из %d" % [picker_selected.size(), picker_count]
	if not names.is_empty():
		text += "   ·   порядок хода: " + " → ".join(names)
	picker_status.text = text
	if picker_start_btn != null:
		picker_start_btn.disabled = picker_selected.size() != picker_count

func _plural_inv(n: int) -> String:
	if n % 10 == 1 and n % 100 != 11:
		return "сыщика"
	return "сыщиков"

func _db_location_name(loc_id: String) -> String:
	for d in DB.DISTRICTS:
		for loc in d.locations:
			if str(loc.id) == loc_id:
				return str(loc.name)
	return loc_id

func _start_pressed(player_count: int, ancient_index: int, investigator_ids: Array = []) -> void:
	if _active:
		return
	_active = true
	var ancient_id := ""
	if ancient_index > 0:
		ancient_id = DC.ANCIENTS[ancient_index - 1].id
	state = Rules.new()
	state.setup(player_count, 0, ancient_id, investigator_ids)
	current_inv = state.investigators[state.first_player] if not state.investigators.is_empty() else {}
	menu_layer.visible = false
	_build_game_ui()
	_start_game()

# ---------------------------------------------------------------- каркас игры

func _build_game_ui() -> void:
	game_layer = Control.new()
	game_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(game_layer)

	header_label = Label.new()
	header_label.position = Vector2(16, 7)
	header_label.size = Vector2(920, 28)
	header_label.add_theme_font_size_override("font_size", 19)
	header_label.add_theme_color_override("font_color", Color("#d7c46b"))
	game_layer.add_child(header_label)

	_build_phase_bar()

	board = BoardScene.new()
	board.position = Vector2(12, 72)
	board.size = Vector2(920, 648)
	game_layer.add_child(board)
	board.setup(state)
	board.set_hints(hints_enabled)
	board.set_ambient(ambient_enabled)
	board.node_clicked.connect(_on_board_clicked)

	var status_panel := Panel.new()
	status_panel.position = Vector2(12, 728)
	status_panel.size = Vector2(920, 160)
	status_panel.add_theme_stylebox_override("panel", _flat(Color("#101318"), Color("#31363d")))
	game_layer.add_child(status_panel)

	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.position = Vector2(14, 8)
	status_label.size = Vector2(892, 144)
	status_label.add_theme_font_size_override("normal_font_size", 13)
	status_label.scroll_active = false
	status_panel.add_child(status_label)

	var side_panel := Panel.new()
	side_panel.position = Vector2(944, 72)
	side_panel.size = Vector2(444, 816)
	side_panel.add_theme_stylebox_override("panel", _flat(Color("#101318"), Color("#31363d")))
	game_layer.add_child(side_panel)

	var side_margin := MarginContainer.new()
	side_margin.position = Vector2(12, 10)
	side_margin.size = Vector2(420, 796)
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

	current_card_holder = VBoxContainer.new()
	current_card_holder.add_theme_constant_override("separation", 6)
	side_vb.add_child(current_card_holder)

	var legend := RichTextLabel.new()
	legend.bbcode_enabled = true
	legend.fit_content = true
	legend.scroll_active = false
	legend.add_theme_font_size_override("normal_font_size", 11)
	legend.text = "[color=#7f8790]Обозначения:[/color]  [color=#4fa3c7]● улика[/color]   [color=#d05a52]● монстр[/color]   [color=#c07ce8]◯ врата[/color]   [color=#e0cd7a]★ печать[/color]   [color=#ffdf7e]◎ вы здесь[/color]\n[color=#7f8790]Кольца:[/color]  [color=#7fb36a]лечение[/color] · [color=#6f9fd0]покой[/color] · [color=#6fb6c9]архивы[/color] · [color=#c98fb0]союзник[/color] · [color=#c9a227]магазин[/color]"
	side_vb.add_child(legend)

	var sep1 := HSeparator.new()
	side_vb.add_child(sep1)

	var inv_title := Label.new()
	inv_title.text = "СЫЩИКИ"
	inv_title.add_theme_font_size_override("font_size", 12)
	inv_title.add_theme_color_override("font_color", Color("#a99a66"))
	side_vb.add_child(inv_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_vb.add_child(scroll)

	sidebar_investigators = VBoxContainer.new()
	sidebar_investigators.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_investigators.add_theme_constant_override("separation", 6)
	scroll.add_child(sidebar_investigators)

	var sep2 := HSeparator.new()
	side_vb.add_child(sep2)

	var log_title := Label.new()
	log_title.text = "ЖУРНАЛ"
	log_title.add_theme_font_size_override("font_size", 12)
	log_title.add_theme_color_override("font_color", Color("#a99a66"))
	side_vb.add_child(log_title)

	log_view = RichTextLabel.new()
	log_view.bbcode_enabled = true
	log_view.scroll_following = true
	log_view.custom_minimum_size = Vector2(0, 150)
	log_view.add_theme_font_size_override("normal_font_size", 12)
	side_vb.add_child(log_view)

func _build_phase_bar() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(14, 41)
	bar.size = Vector2(916, 24)
	bar.add_theme_constant_override("separation", 5)
	game_layer.add_child(bar)
	phase_chips.clear()
	for i in PHASE_NAMES.size():
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.text = PHASE_NAMES[i]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		chip.add_child(lbl)
		bar.add_child(chip)
		phase_chips.append({"panel": chip, "label": lbl})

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
	btn.pressed.connect(_play_ui_click)

func _play_ui_click() -> void:
	if audio != null:
		audio.ui_click()

func _style_primary_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#4a3f20")
	normal.border_color = Color("#d7c46b")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#5b4d26")
	hover.border_color = Color("#f0df9a")
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#6b5a2b")
	pressed.border_color = Color("#fff3c4")
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color("#f6eabb"))
	btn.add_theme_color_override("font_hover_color", Color("#fff8d8"))
	btn.add_theme_color_override("font_pressed_color", Color("#fff8d8"))
	btn.pressed.connect(_play_ui_click)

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
	var height: float = maxf(clampf(base + options.size() * 48.0, 380.0, 830.0), min_height)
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
	body_label.scroll_active = true
	body_label.add_theme_font_size_override("normal_font_size", 15)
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
	_clear_modal()
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(dim)

	var height: float = 438.0
	var panel := PanelContainer.new()
	panel.position = Vector2(370, (900.0 - height) / 2.0)
	panel.size = Vector2(700, height)
	panel.add_theme_stylebox_override("panel", _flat(Color("#14171c"), Color("#8c7a3f")))
	modal_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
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

	var prefix_label := RichTextLabel.new()
	prefix_label.bbcode_enabled = true
	prefix_label.text = body_prefix
	prefix_label.fit_content = false
	prefix_label.custom_minimum_size = Vector2(0, 56)
	prefix_label.add_theme_font_size_override("normal_font_size", 15)
	vb.add_child(prefix_label)

	var tray = DiceTrayScene.new()
	tray.custom_minimum_size = Vector2(0, 94)
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(tray)

	var outcome := RichTextLabel.new()
	outcome.bbcode_enabled = true
	outcome.fit_content = false
	outcome.custom_minimum_size = Vector2(0, 66)
	outcome.text = "[center][color=#8b929c]Кубики катятся…[/color][/center]"
	outcome.add_theme_font_size_override("normal_font_size", 16)
	vb.add_child(outcome)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var next_btn := Button.new()
	next_btn.text = "Далее"
	next_btn.custom_minimum_size = Vector2(0, 40)
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.disabled = true
	next_btn.pressed.connect(func(): dialog_closed.emit(0))
	_style_button(next_btn)
	vb.add_child(next_btn)

	var instant: bool = _autoplay
	if not instant:
		tray.tick.connect(func():
			if audio != null:
				audio.dice_tick())
		tray.roll(res.dice)
		if audio != null:
			audio.dice_roll(res.dice.size())
		await tray.settled
	else:
		tray.roll(res.dice, true)

	if audio != null:
		audio.result(bool(res.success))
	var ok: bool = bool(res.success)
	var color: String = "7fd18a" if ok else "e07a7a"
	var verdict: String = "УСПЕХ" if ok else "ПРОВАЛ"
	outcome.text = "[center][b][color=#%s]%s[/color][/b]\nУспехов: %d · нужно: %d[/center]" % [
		color, verdict, int(res.successes), int(res.difficulty)]
	next_btn.disabled = false

	await dialog_closed
	_clear_modal()
	if state != null:
		refresh_ui()

func _check(inv: Dictionary, skill_key: String, modifier: int, difficulty: int, title: String) -> Dictionary:
	var extra: int = 0
	while true:
		var dice_count: int = max(1, state.skill(inv, skill_key) + modifier + extra)
		var gear: int = state.item_bonus(inv, skill_key)
		var gear_text: String = " · снаряжение +%d" % gear if gear > 0 else ""
		var body: String = "[b]%s[/b]: %d%s (модификатор %+d)\nКубиков: [b]%d[/b], нужно успехов: %d\n\n[i]Успех на 5 или 6.[/i]" % [
			DC.SKILLS[skill_key], state.skill(inv, skill_key), gear_text,
			modifier, dice_count, difficulty]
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
		await _show_roll(title, res, "[b]%s[/b]: %d%s (модификатор %+d)" % [
			DC.SKILLS[skill_key], state.skill(inv, skill_key), gear_text, modifier])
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
		log_view.append_text(_log_line_bbcode(line) + "\n")
		_log_printed += 1
	log_view.scroll_to_line(max(0, log_view.get_line_count() - 1))

# выделение важных строк журнала цветом и жирным — игроку проще следить за сюжетом
func _log_line_bbcode(line: String) -> String:
	# разделители раундов: «--- Раунд N ---»
	if line.begins_with("---") and line.ends_with("---"):
		return "[b][color=#e0cd7a]%s[/color][/b]" % line
	# фазы хода и Карта Мифа — важные вехи, выделяем жирным
	var low: String = line.to_lower()
	if low.begins_with("фаза") or low.begins_with("карта мифа"):
		return "[b][color=#9fb6d6]%s[/color][/b]" % line
	# плохие события
	for bad in ["погиб", "безысходность", "ужас раст", "врата открыв",
			"открываются врата", "вы теряете", "получает ранени",
			"теряет рассудок", "не смог уйти", "получает удар",
			"затягивает", "пробуждается", "теряет остаток", "не хватает денег",
			"потерян во времени", "тварь", "не выдерживает"]:
		if bad in low:
			return "[color=#d05a52]%s[/color]" % line
	# хорошие события
	for good in ["подбирает улики", "находит улику", "восстанавливает",
			"покупает", "побеждает", "уклоняется", "избегает боя",
			"трофеев-врат", "трофеи-монстры", "возвращается", "нанял",
			"союзника", "запечатыва", "закрывает врата"]:
		if good in low:
			return "[color=#8fce9e]%s[/color]" % line
	return "[color=#a8adb5]%s[/color]" % line

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func refresh_ui() -> void:
	if state == null or header_label == null:
		return
	if current_inv.is_empty() and not state.investigators.is_empty():
		current_inv = state.investigators[state.first_player]
	var phase_text: String = PHASE_NAMES[current_phase] if current_phase >= 0 else "Подготовка"
	var turn_text: String = ""
	if not current_inv.is_empty():
		turn_text = "Ходит: %s" % current_inv.get("name", "?")
	else:
		turn_text = "Первый игрок: %s" % state.investigators[state.first_player].name
	header_label.text = "Раунд %d · %s    ·    %s" % [state.round_num, phase_text, turn_text]
	status_label.text = _status_text()
	_update_phase_bar()
	_update_board()
	_build_sidebar_actions()
	_refresh_current_card()
	_clear(sidebar_investigators)
	for inv in state.investigators:
		sidebar_investigators.add_child(_investigator_panel(inv))
	_sync_log()

func _update_phase_bar() -> void:
	for i in phase_chips.size():
		var chip: PanelContainer = phase_chips[i]["panel"]
		var lbl: Label = phase_chips[i]["label"]
		var is_active: bool = i == current_phase
		var is_done: bool = current_phase > i or state.final_battle
		var bg := Color("#3a3220") if is_active else (Color("#16211b") if is_done else Color("#14181d"))
		var border := Color("#d7c46b") if is_active else (Color("#3f614f") if is_done else Color("#2a3038"))
		var font_col := Color("#f5e7a8") if is_active else (Color("#9ec4aa") if is_done else Color("#7c848e"))
		chip.add_theme_stylebox_override("panel", _flat(bg, border))
		lbl.add_theme_color_override("font_color", font_col)
		lbl.text = ("✓ " if is_done and not is_active else "") + PHASE_NAMES[i]

func _build_sidebar_actions() -> void:
	_clear(sidebar_actions)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	sidebar_actions.add_child(row)

	var story_btn := Button.new()
	story_btn.text = "Предистория"
	story_btn.custom_minimum_size = Vector2(0, 30)
	story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_btn.pressed.connect(func(): _show_prologue())
	_style_button(story_btn)
	row.add_child(story_btn)

	var help_btn := Button.new()
	help_btn.text = "? Правила"
	help_btn.custom_minimum_size = Vector2(0, 30)
	help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_btn.pressed.connect(func(): _show_help())
	_style_button(help_btn)
	row.add_child(help_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	sidebar_actions.add_child(row2)

	sidebar_hints_btn = Button.new()
	sidebar_hints_btn.text = "Подсказки: вкл" if hints_enabled else "Подсказки: выкл"
	sidebar_hints_btn.custom_minimum_size = Vector2(0, 30)
	sidebar_hints_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_hints_btn.pressed.connect(func(): _toggle_hints())
	_style_button(sidebar_hints_btn)
	if not hints_enabled:
		sidebar_hints_btn.add_theme_color_override("font_color", Color("#8b929c"))
	row2.add_child(sidebar_hints_btn)

	var fx_btn := Button.new()
	fx_btn.text = "Эффекты: вкл" if ambient_enabled else "Эффекты: выкл"
	fx_btn.custom_minimum_size = Vector2(0, 30)
	fx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fx_btn.pressed.connect(func():
		ambient_enabled = not ambient_enabled
		_save_settings()
		if board != null:
			board.set_ambient(ambient_enabled)
			board.refresh()
		_build_sidebar_actions())
	_style_button(fx_btn)
	if not ambient_enabled:
		fx_btn.add_theme_color_override("font_color", Color("#8b929c"))
	row2.add_child(fx_btn)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 6)
	sidebar_actions.add_child(row3)

	var inv_btn := Button.new()
	inv_btn.text = "Инвентарь"
	inv_btn.custom_minimum_size = Vector2(0, 30)
	inv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_btn.pressed.connect(func(): _open_inventory())
	_style_button(inv_btn)
	row3.add_child(inv_btn)

	var sound_btn := Button.new()
	sound_btn.text = "Звук: вкл" if sound_enabled else "Звук: выкл"
	sound_btn.custom_minimum_size = Vector2(0, 30)
	sound_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_btn.pressed.connect(func(): _toggle_sound())
	_style_button(sound_btn)
	if not sound_enabled:
		sound_btn.add_theme_color_override("font_color", Color("#8b929c"))
	row3.add_child(sound_btn)

	if _mode == "move":
		var b := Button.new()
		b.text = "ЗАКОНЧИТЬ ДВИЖЕНИЕ"
		b.custom_minimum_size = Vector2(0, 34)
		b.pressed.connect(func(): input_taken.emit("end_move", null))
		_style_button(b)
		sidebar_actions.add_child(b)

func _update_board() -> void:
	if board == null:
		return
	board.set_hints(hints_enabled)
	board.set_ambient(ambient_enabled)
	var node_id := ""
	if not current_inv.is_empty():
		node_id = str(current_inv.get("node", ""))
	board.set_active_node(node_id)
	board.set_active_inv(str(current_inv.get("id", "")))
	var advice: Dictionary = {}
	if _mode == "move" and hints_enabled and not current_inv.is_empty():
		advice = _movement_advice(current_inv)
	board.set_advice(advice.get("path", []), str(advice.get("target", "")))
	board.refresh()

func _status_text() -> String:
	var lines: Array = []
	var gates: int = state.open_gate_nodes().size()
	var shops: String = "закрыты" if state.terror >= 6 else "открыты"
	lines.append("[color=#8b929c]ЦЕЛЬ[/color]  %s" % _goal_text())
	lines.append("[color=#8b929c]%s[/color]  безысходность %s [b]%d/%d[/b]   ·   знаки %s [b]%d/6[/b]" % [
		state.ancient.name, _progress(state.doom, int(state.ancient.doom), "#d05a52"),
		state.doom, int(state.ancient.doom),
		_progress(state.seals_total, 6, "#e0cd7a"), state.seals_total])
	lines.append("[color=#8b929c]ГОРОД[/color]  ужас %s [b]%d/10[/b]   ·   магазины %s   ·   монстры [b]%d/%d[/b]   ·   врат [b]%d[/b] (порог %d)" % [
		_progress(state.terror, 10, "#d08952"), state.terror, shops,
		state.monsters_on_board(), state.monster_limit(), gates,
		state.investigators.size() + state.GATE_AWAKEN_BONUS])
	if not current_inv.is_empty():
		lines.append("[font_size=15][b]Вы здесь:[/b] %s[/font_size]" % _where_text(current_inv))
		var purpose: String = _location_purpose(str(current_inv.get("node", "")))
		if purpose != "":
			lines.append("[color=#8b929c]ЗАЧЕМ[/color]  %s" % purpose)
	var hint: String = _hint_text()
	if hint != "":
		lines.append("[font_size=14][b][color=#e0c060]Подсказка:[/color][/b] %s[/font_size]" % hint)
	return "\n".join(lines)

func _location_purpose(nid: String) -> String:
	if nid == "" or not state.nodes.has(nid):
		return ""
	var n: Dictionary = state.nodes[nid]
	var parts: Array = []
	if n.get("gate", null) != null:
		if n.explored:
			parts.append("закрыть врата проверкой Знания или запечатать за 5 улик")
		else:
			parts.append("врата затянут в Иной мир — исследуйте и вернитесь")
	if int(n.get("clues", 0)) > 0:
		parts.append("подобрать улики (%d)" % int(n.clues))
	match str(n.get("special", "")):
		"heal":
			parts.append("восстановить здоровье")
		"sanity":
			parts.append("восстановить рассудок")
		"clue":
			parts.append("получить улику в архивах")
		"ally":
			parts.append("нанять союзника за $2")
	if bool(n.get("shop", false)):
		parts.append("купить или продать снаряжение" + (" (закрыт ужасом)" if state.terror >= 6 else ""))
	if parts.is_empty():
		if n.type == "street":
			return "перекрёсток: отсюда можно уйти в соседние районы"
		return "тихое место: контакт даст проверку навыка и, возможно, находку"
	return "; ".join(parts)

func _goal_text() -> String:
	if state.final_battle:
		return "победить %s — осталось нанести %d урона" % [state.ancient.name, state.ancient_hp]
	var gates: int = state.open_gate_nodes().size()
	var trophies: int = 0
	for inv in state.investigators:
		trophies += inv.gate_trophies
	var need: int = state.investigators.size()
	if gates == 0 and trophies >= need:
		return "все врата закрыты — Аркхэм спасён!"
	if gates == 0:
		return "врат нет, но трофеев-врат %d из %d — продолжайте расследование" % [trophies, need]
	if state.seals_total >= 6:
		return "шесть знаков Древних собраны — вот-вот победа"
	return "закрыть врата (%d открыто, трофеи %d/%d) или запечатать 6 врат (%d/6)" % [
		gates, trophies, need, state.seals_total]

func _progress(value: int, max_value: int, color: String) -> String:
	if max_value <= 0:
		max_value = 1
	var width: int = 10
	var filled: int = clampi(int(round(float(value) / float(max_value) * width)), 0, width)
	return "[color=%s]%s[/color][color=#2a3038]%s[/color]" % [
		color, "■".repeat(filled), "□".repeat(width - filled)]

func _where_text(inv: Dictionary) -> String:
	if inv.is_empty():
		return "—"
	var extra: String = ""
	if inv.get("delayed", false):
		extra += " · [color=#e0c060]задержан[/color]"
	if not inv.get("alive", true):
		extra += " · [color=#e07a7a]погиб[/color]"
	if str(inv.get("other_world", "")) != "":
		var w: Dictionary = DB.world_by_id(str(inv.other_world))
		var zones: Array = w.get("zones", [])
		var z: int = clampi(int(inv.get("zone", 1)), 1, 2)
		var zone_name: String = str(zones[z - 1]) if zones.size() >= z else ""
		return "[b]Иной мир: %s[/b] · %d-я зона «%s»%s" % [
			w.get("name", "?"), z, zone_name, extra]
	if inv.get("lost", false):
		return "[b]Потерян во времени и пространстве[/b]%s" % extra
	var nid: String = str(inv.get("node", ""))
	if nid == "":
		return "вне поля%s" % extra
	return "[b]%s[/b] [color=#8b929c]· %s[/color]%s" % [
		_node_label(nid), _district_name(str(state.nodes[nid].district)), extra]

func _hint_text() -> String:
	if not hints_enabled:
		return ""
	if modal_layer != null and is_instance_valid(modal_layer):
		return "Окно открыто: выберите один из вариантов в окне."
	if _hint_override != "":
		return _hint_override
	if state.final_battle:
		return "Древний пробудился. Атакуйте его — каждый успех Боя снимает 1 урон. Осталось: %d." % state.ancient_hp
	if not current_inv.is_empty():
		return _phase_advice(current_inv)
	match current_phase:
		0: return "Передышка: сдвиньте навыки или нажмите «Закончить передышку»."
		1: return "Фаза движения: кликайте по подсвеченным соседним местам."
		2: return "Контакты в Аркхэме: читайте окно и выбирайте вариант."
		3: return "Контакты в Иных мирах: читайте окно и выбирайте вариант."
		4: return "Фаза Мифа: новые врата, монстры и события."
	return ""

func _phase_advice(inv: Dictionary) -> String:
	if inv.is_empty():
		return ""
	if state.final_battle:
		return "Каждый успех проверки Боя снимает у Древнего 1 урон. Не забывайте про ответную проверку Воли."
	if inv.get("lost", false):
		return "Вы потеряны во времени и пространстве. Вернуться можно, если в Аркхэме откроются врата в тот же Иной мир."
	if str(inv.get("other_world", "")) != "":
		var w: Dictionary = DB.world_by_id(str(inv.other_world))
		if int(inv.get("zone", 1)) == 1:
			return "Вы в первой зоне «%s». В фазе движения перейдите во вторую зону, затем возвращайтесь в Аркхэм." % w.get("name", "?")
		return "Вы во второй зоне «%s». В фазе движения возвращайтесь в Аркхэм через открытые врата в этот мир." % w.get("name", "?")
	if _mode == "move":
		return _movement_hint_text(inv)
	if inv.get("delayed", false):
		return "Вы задержаны: в этот ход движение пропускается — жетон просто возвращается в нормальное положение."
	match current_phase:
		0:
			return "Сдвиньте навыки под задачу: Знание помогает закрывать врата, Бой и Воля — выживать в схватках."
		1:
			return _movement_hint_text(inv)
		2:
			var nid: String = str(inv.get("node", ""))
			if nid != "" and state.nodes.has(nid):
				var n: Dictionary = state.nodes[nid]
				if n.gate != null:
					if n.explored:
						return "В фазе контактов вы сможете закрыть врата проверкой Знания или запечатать их за 5 улик."
					return "В фазе контактов эти врата затянут вас в Иной мир. Исследуйте его и вернитесь, чтобы закрыть врата."
				if int(n.clues) > 0:
					return "В конце движения вы подберёте улики, а контакт в локации даст проверку навыка и награду."
				return "Контакт в локации — это проверка навыка. Иногда она даёт улики, деньги, предмет или приводит к монстру."
		3:
			return "Иные миры проверяют навыки. Из второй зоны возвращайтесь в Аркхэм через врата в тот же мир."
		4:
			return "Фаза Мифа: откроются новые врата и выйдут монстры. Следите за безысходностью — она будит Древнего."
	return ""

func _movement_hint_text(inv: Dictionary) -> String:
	var advice: Dictionary = _movement_advice(inv)
	if advice.is_empty():
		return "Кликайте по подсвеченным соседним местам. В конце движения можно подобрать улики. Осталось шагов: %d." % int(inv.get("moves_left", 0))
	var target_id: String = str(advice.target)
	var path: Array = advice.path
	var dist: int = path.size()
	var msg: String = "Идите в «%s»" % _node_label(target_id)
	if str(advice.reason) != "":
		msg += " — " + str(advice.reason)
	msg += ". Это %d %s." % [dist, _plural_steps(dist)]
	if not path.is_empty():
		msg += " Следующий шаг: «%s»." % _node_label(str(path[0]))
	var left: int = int(inv.get("moves_left", 0))
	if left > 0 and dist > left:
		msg += " За этот ход дойдёте не до конца: шагов осталось %d." % left
	elif left > 0:
		msg += " Осталось шагов: %d." % left
	return msg

func _movement_advice(inv: Dictionary) -> Dictionary:
	if inv.is_empty() or not inv.get("alive", false):
		return {}
	if str(inv.get("other_world", "")) != "" or inv.get("lost", false):
		return {}
	var from_id: String = str(inv.get("node", ""))
	if from_id == "" or not state.nodes.has(from_id):
		return {}
	var best: Dictionary = {}
	var best_score: int = -9999
	for nid in state.nodes:
		if nid == from_id or nid == "sky":
			continue
		var path: Array = _bfs_path(from_id, str(nid))
		if path.is_empty():
			continue
		var dest: Dictionary = _destination_score(str(nid), inv)
		var score: int = int(dest.get("score", 0)) - path.size() * 2
		for step_id in path:
			if step_id != nid and state.nodes[step_id].monsters.size() > 0:
				score -= 8
		if score > best_score:
			best_score = score
			best = {"target": str(nid), "path": path, "score": score, "reason": str(dest.get("reason", ""))}
	if best.is_empty() or best_score <= 0:
		return {}
	return best

func _destination_score(nid: String, inv: Dictionary) -> Dictionary:
	var n: Dictionary = state.nodes[nid]
	var score: int = 0
	var reasons: Array = []
	if n.gate != null:
		if n.explored:
			score += 150
			reasons.append("здесь можно закрыть врата")
		else:
			score += 65
			reasons.append("открытые врата: исследуйте Иной мир и вернитесь")
	if int(n.clues) > 0:
		score += 30 + int(n.clues) * 5
		reasons.append("улики (%d)" % int(n.clues))
	if n.type == "location":
		var missing_health: int = int(inv.max_health) - int(inv.health_current)
		var missing_sanity: int = int(inv.max_sanity) - int(inv.sanity_current)
		if n.special == "heal" and missing_health > 0:
			score += 25 + missing_health * 7
			reasons.append("можно подлечиться")
		elif n.special == "sanity" and missing_sanity > 0:
			score += 25 + missing_sanity * 7
			reasons.append("можно восстановить рассудок")
		elif n.special == "clue":
			score += 18
			reasons.append("архивы дают улику")
		elif n.special == "ally" and inv.money >= 2:
			score += 16
			reasons.append("можно нанять союзника")
		if n.shop and state.is_shop_open(nid) and inv.money >= 2:
			var need: bool = inv.items.is_empty() or inv.health_current * 2 <= inv.max_health or inv.sanity_current * 2 <= inv.max_sanity
			score += 24 if need else 8
			reasons.append("магазин: снаряжение за $2")
	if n.sealed:
		score -= 25
	if n.monsters.size() > 0:
		score -= 20
		if reasons.is_empty():
			reasons.append("осторожно: в локации монстры")
	return {"score": score, "reason": "" if reasons.is_empty() else str(reasons[0])}

func _bfs_path(from_id: String, to_id: String) -> Array:
	if from_id == "" or to_id == "" or from_id == to_id:
		return []
	if not state.nodes.has(from_id) or not state.nodes.has(to_id):
		return []
	var queue: Array = [from_id]
	var prev: Dictionary = {from_id: ""}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		if cur == to_id:
			break
		for nb in state.nodes[cur].connections:
			if nb == "sky" or prev.has(nb):
				continue
			prev[nb] = cur
			queue.append(nb)
	if not prev.has(to_id):
		return []
	var path: Array = []
	var c: String = to_id
	while c != from_id and c != "":
		path.push_front(c)
		c = prev[c]
	return path

func _node_label(nid: String) -> String:
	if not state.nodes.has(nid):
		return "?"
	var name: String = str(state.nodes[nid].name)
	if name.ends_with(" (улица)"):
		return "улица " + name.trim_suffix(" (улица)")
	return name

func _district_name(district_id: String) -> String:
	for d in DB.DISTRICTS:
		if d.id == district_id:
			return str(d.name)
	return ""

func _node_tags_text(nid: String) -> String:
	if nid == "" or not state.nodes.has(nid):
		return ""
	var n: Dictionary = state.nodes[nid]
	var parts: Array = []
	if int(n.get("clues", 0)) > 0:
		parts.append("улики: %d" % int(n.clues))
	if n.get("gate", null) != null:
		var w: Dictionary = DB.world_by_id(str(n.gate.world))
		parts.append("врата в %s%s" % [w.get("name", "?"), " (исследованы)" if n.explored else ""])
	if n.sealed:
		parts.append("запечатано ★")
	if n.monsters.size() > 0:
		parts.append("монстры: %d" % n.monsters.size())
	if bool(n.shop):
		parts.append("магазин" + (" (закрыт)" if state.terror >= 6 else ""))
	match str(n.special):
		"heal":
			parts.append("лечение")
		"sanity":
			parts.append("покой")
		"clue":
			parts.append("архивы")
		"ally":
			parts.append("союзник")
	if parts.is_empty():
		parts.append("тихое место")
	return " · ".join(parts)

func _plural_steps(n: int) -> String:
	if n % 10 == 1 and n % 100 != 11:
		return "шаг"
	if n % 10 >= 2 and n % 10 <= 4 and (n % 100 < 10 or n % 100 >= 20):
		return "шага"
	return "шагов"

func _refresh_current_card() -> void:
	if current_card_holder == null:
		return
	_clear(current_card_holder)
	if current_inv.is_empty():
		return
	current_card_holder.add_child(_current_card(current_inv))

func _current_card(inv: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#161b22") if inv.get("alive", true) else Color("#1d1414")
	sb.border_color = Color("#c9a227") if inv.get("alive", true) else Color("#7a3c3c")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var portrait: Texture2D = Art.portrait(str(inv.get("id", "")))
	if portrait != null:
		var pic := TextureRect.new()
		pic.texture = portrait
		pic.custom_minimum_size = Vector2(54, 70)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(pic)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 1)
	row.add_child(vb)

	var loc_nid: String = str(inv.get("node", ""))
	if loc_nid != "" and str(inv.get("other_world", "")) == "":
		var loc_art: Texture2D = Art.location(loc_nid)
		if loc_art != null:
			var loc_pic := TextureRect.new()
			loc_pic.texture = loc_art
			loc_pic.custom_minimum_size = Vector2(74, 70)
			loc_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			loc_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			row.add_child(loc_pic)

	var tag := Label.new()
	tag.text = "ВЫ ЗДЕСЬ" if inv.get("alive", true) else "СЫЩИК ПОГИБ"
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", Color("#d7c46b") if inv.get("alive", true) else Color("#e07a7a"))
	vb.add_child(tag)

	var head := Label.new()
	head.text = "%s — %s" % [inv.get("name", "?"), inv.get("title", "")]
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(str(inv.get("color", "#ffffff"))))
	vb.add_child(head)

	var place := Label.new()
	place.text = _where_plain(inv)
	place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place.add_theme_font_size_override("font_size", 12)
	place.add_theme_color_override("font_color", Color("#b6bcc4"))
	vb.add_child(place)

	var nid: String = str(inv.get("node", ""))
	var tags := Label.new()
	if nid != "":
		tags.text = _node_tags_text(nid)
	else:
		tags.text = "Иной мир" if str(inv.get("other_world", "")) != "" else "вне Аркхэма"
	tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tags.add_theme_font_size_override("font_size", 11)
	tags.add_theme_color_override("font_color", Color("#8b929c"))
	vb.add_child(tags)

	var purpose: String = _location_purpose(nid)
	if purpose != "":
		var purpose_label := Label.new()
		purpose_label.text = "Зачем: " + purpose
		purpose_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		purpose_label.add_theme_font_size_override("font_size", 11)
		purpose_label.add_theme_color_override("font_color", Color("#a9b58f"))
		vb.add_child(purpose_label)

	if hints_enabled:
		var advice_text: String = _phase_advice(inv)
		if advice_text != "":
			var advice := Label.new()
			advice.text = "Совет: " + advice_text
			advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			advice.add_theme_font_size_override("font_size", 11)
			advice.add_theme_color_override("font_color", Color("#d9cfa8"))
			vb.add_child(advice)
	return panel

func _where_plain(inv: Dictionary) -> String:
	if str(inv.get("other_world", "")) != "":
		var w: Dictionary = DB.world_by_id(str(inv.other_world))
		return "Иной мир: %s · %d-я зона" % [w.get("name", "?"), int(inv.get("zone", 1))]
	if inv.get("lost", false):
		return "Потерян во времени и пространстве"
	var nid: String = str(inv.get("node", ""))
	if nid == "":
		return "вне поля"
	var suffix: String = " · задержан" if inv.get("delayed", false) else ""
	return "%s · %s%s" % [_node_label(nid), _district_name(str(state.nodes[nid].district)), suffix]

func _investigator_panel(inv: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	var is_current: bool = current_inv.get("id", "") == inv.id
	var border: Color = Color("#c9a227") if is_current else Color("#31363d")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1d222a") if is_current else (Color("#171b21") if inv.alive else Color("#1a1414"))
	sb.border_color = border
	sb.set_border_width_all(2 if is_current else 1)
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
	head.text = ("▶ " if is_current else "") + "%s — %s%s" % [inv.name, inv.title, "" if inv.alive else " · ПОГИБ"]
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(color))
	vb.add_child(head)

	var stats := RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.scroll_active = false
	stats.custom_minimum_size = Vector2(0, 18)
	stats.add_theme_font_size_override("normal_font_size", 12)
	stats.append_text(_stats_bbcode(inv))
	vb.add_child(stats)

	# объяснение фокуса при первом просмотре карточки сыщика
	if not state.log_lines.any(func(l): return str(l).contains("Фокус — это")):
		state.add_log("Фокус — это очки тренировки: тратятся в фазу Передышки на повышение навыков (см. панель отдыха).")
		_sync_log()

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
		items.append("%s (%s)" % [item.name, _item_effect_short(item)])
	var items_label := Label.new()
	items_label.text = "Снаряжение: " + (", ".join(items) if items.size() > 0 else "нет")
	items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	items_label.add_theme_font_size_override("font_size", 11)
	items_label.add_theme_color_override("font_color", Color("#a99a6b") if items.size() > 0 else Color("#7f8790"))
	items_label.tooltip_text = _items_tooltip(inv)
	vb.add_child(items_label)

	var trophies := Label.new()
	trophies.text = "Трофеи: врата %d · монстры %d" % [inv.gate_trophies, inv.monster_trophies]
	trophies.add_theme_font_size_override("font_size", 11)
	trophies.add_theme_color_override("font_color", Color("#7f8790"))
	vb.add_child(trophies)
	return panel

# строка характеристик с цветными полосками здоровья/рассудка и фокусом
func _stats_bbcode(inv: Dictionary) -> String:
	var hp: int = int(inv.health_current)
	var hpm: int = int(inv.max_health)
	var sn: int = int(inv.sanity_current)
	var snm: int = int(inv.max_sanity)
	var focus_left: int = int(inv.get("focus_left", inv.get("focus", 0)))
	return "HP %s %d/%d · SAN %s %d/%d · Улики [b]%d[/b] · $[b]%d[/b] · Фокус [b]%d[/b]" % [
		_progress(hp, hpm, "#6fbf73"), hp, hpm,
		_progress(sn, snm, "#8fa8e8"), sn, snm,
		int(inv.clues), int(inv.money), focus_left]

func _item_type_name(item: Dictionary) -> String:
	match str(item.get("type", "tool")):
		"weapon":
			return "оружие"
		"consumable":
			return "расходник"
	return "инструмент"

func _item_effect_short(item: Dictionary) -> String:
	var use: String = str(item.get("use", ""))
	if use != "":
		var value: int = int(item.get("value", 1))
		match use:
			"heal":
				return "+%d здоровья" % value
			"sanity":
				return "+%d рассудка" % value
			"restore":
				return "+%d здоровья · +%d рассудка" % [value, value]
		return "используется"
	var key: String = str(item.get("skill", ""))
	if key != "":
		return "+%d %s" % [int(item.get("bonus", 0)), SKILL_SHORT.get(key, key)]
	return "предмет"

func _item_effect_long(item: Dictionary) -> String:
	var desc: String = str(item.get("desc", ""))
	if desc != "":
		return desc
	var key: String = str(item.get("skill", ""))
	if key != "":
		return "Пассивно: +%d к %s." % [int(item.get("bonus", 0)), DC.SKILLS.get(key, key)]
	return "Без особого эффекта."

func _items_tooltip(inv: Dictionary) -> String:
	if inv.items.is_empty():
		return "Инвентарь пуст."
	var lines: Array = []
	for item in inv.items:
		lines.append("%s — %s" % [item.get("name", "?"), _item_effect_long(item)])
	return "\n".join(lines)

# ---------------------------------------------------------------- игровой цикл

func _start_game() -> void:
	if not _is_capture_mode() and not _autoplay and not _prologue_shown:
		_prologue_shown = true
		await _show_prologue()
	if not _help_shown and "--shot-help" in OS.get_cmdline_args():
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
	_clear_modal()
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(200, 80)
	panel.size = Vector2(1040, 740)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#11151a")
	psb.border_color = Color("#8c7a3f")
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(14)
	psb.shadow_color = Color(0, 0, 0, 0.60)
	psb.shadow_size = 20
	panel.add_theme_stylebox_override("panel", psb)
	modal_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root.add_child(header)

	var portrait: Texture2D = Art.portrait(inv.id)
	if portrait != null:
		var pic := TextureRect.new()
		pic.texture = portrait
		pic.custom_minimum_size = Vector2(116, 152)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		header.add_child(pic)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 3)
	header.add_child(hv)

	var eyebrow := Label.new()
	eyebrow.text = "Ф А З А   I   ·   П Е Р Е Д Ы Ш К А"
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", Color("#c9a227"))
	hv.add_child(eyebrow)

	var name_label := Label.new()
	name_label.text = str(inv.name)
	name_label.add_theme_font_size_override("font_size", 30)
	name_label.add_theme_color_override("font_color", Color("#e6d9a8"))
	hv.add_child(name_label)

	var title_label := Label.new()
	title_label.text = str(inv.title)
	title_label.add_theme_font_size_override("font_size", 15)
	title_label.add_theme_color_override("font_color", Color("#9aa0a8"))
	hv.add_child(title_label)

	var stats := Label.new()
	stats.text = "Здоровье %d/%d   ·   Рассудок %d/%d   ·   Улики %d   ·   $%d" % [
		inv.health_current, inv.max_health, inv.sanity_current, inv.max_sanity,
		inv.clues, inv.money]
	stats.add_theme_font_size_override("font_size", 14)
	stats.add_theme_color_override("font_color", Color("#cfc8b8"))
	hv.add_child(stats)

	var where := Label.new()
	if str(inv.get("other_world", "")) != "":
		var w: Dictionary = DB.world_by_id(str(inv.other_world))
		where.text = "В Ином мире: %s" % w.get("name", "?")
	else:
		var nid: String = str(inv.get("node", ""))
		if nid != "" and state.nodes.has(nid):
			where.text = "В Аркхэме: %s" % state.nodes[nid].name
		else:
			where.text = "Вне поля"
	where.add_theme_font_size_override("font_size", 13)
	where.add_theme_color_override("font_color", Color("#8d939b"))
	hv.add_child(where)

	root.add_child(HSeparator.new())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	root.add_child(body)
	_populate_rest_body(body, inv)

	root.add_child(HSeparator.new())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var tip := Label.new()
	tip.text = "Сдвиньте навыки под задачу. Сумма в каждой паре не меняется, тратится только собранность."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color("#7f8790"))
	footer.add_child(tip)

	var end_btn := Button.new()
	end_btn.text = "ЗАКОНЧИТЬ ПЕРЕДЫШКУ"
	end_btn.custom_minimum_size = Vector2(300, 50)
	end_btn.add_theme_font_size_override("font_size", 17)
	end_btn.focus_mode = Control.FOCUS_NONE
	end_btn.pressed.connect(func(): dialog_closed.emit(0))
	_style_primary_button(end_btn)
	footer.add_child(end_btn)

	await dialog_closed
	_clear_modal()
	inv.focus_left = 0
	refresh_ui()

func _populate_rest_body(body: VBoxContainer, inv: Dictionary) -> void:
	_clear(body)

	var focus_panel := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color("#1a1710")
	fsb.border_color = Color("#5b4d26")
	fsb.set_border_width_all(1)
	fsb.set_corner_radius_all(8)
	fsb.content_margin_left = 14
	fsb.content_margin_right = 14
	fsb.content_margin_top = 7
	fsb.content_margin_bottom = 7
	focus_panel.add_theme_stylebox_override("panel", fsb)
	body.add_child(focus_panel)

	var fh := HBoxContainer.new()
	fh.add_theme_constant_override("separation", 16)
	focus_panel.add_child(fh)

	var fcap := Label.new()
	fcap.text = "СОБРАННОСТЬ"
	fcap.add_theme_font_size_override("font_size", 13)
	fcap.add_theme_color_override("font_color", Color("#9e9061"))
	fcap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh.add_child(fcap)

	var total_focus: int = int(inv.focus)
	var left_focus: int = clampi(int(inv.focus_left), 0, total_focus)
	var pips := Label.new()
	pips.text = "◆".repeat(left_focus) + "◇".repeat(maxi(0, total_focus - left_focus))
	pips.add_theme_font_size_override("font_size", 20)
	pips.add_theme_color_override("font_color", Color("#ffdf7e"))
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh.add_child(pips)

	var fnum := Label.new()
	fnum.text = "осталось %d из %d" % [left_focus, total_focus]
	fnum.add_theme_font_size_override("font_size", 13)
	fnum.add_theme_color_override("font_color", Color("#c3b98f"))
	fnum.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh.add_child(fnum)

	for pair in DC.PAIRS:
		body.add_child(_rest_skill_row(body, inv, str(pair[0]), str(pair[1])))

	body.add_child(_rest_items_section(body, inv))

func _rest_skill_row(body: VBoxContainer, inv: Dictionary, a: String, b: String) -> PanelContainer:
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#161b22")
	sb.border_color = Color("#2f353d")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	row.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)

	var left_on: bool = inv.focus_left > 0 and state.skill_base(inv, b) > 0
	hb.add_child(_rest_shift_button(body, inv, b, a, "◀", left_on,
		"Перевести очко в «%s»" % DC.SKILLS[a]))
	hb.add_child(_rest_skill_cell(inv, a, Color("#a5d6a7")))

	var track := RichTextLabel.new()
	track.bbcode_enabled = true
	track.fit_content = true
	track.custom_minimum_size = Vector2(200, 60)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var total: int = state.skill_pair_max(inv, a, b)
	var left_value: int = state.skill_base(inv, a)
	var right_value: int = maxi(0, total - left_value)
	track.text = "[center][color=#a5d6a7]%s[/color][color=#3c434b]│[/color][color=#89c2e8]%s[/color]\n[color=#6f7680][font_size=10]%s  ←→  %s[/font_size][/color][/center]" % [
		"■".repeat(left_value), "■".repeat(right_value),
		DC.SKILLS[a], DC.SKILLS[b]]
	hb.add_child(track)

	hb.add_child(_rest_skill_cell(inv, b, Color("#89c2e8")))
	var right_on: bool = inv.focus_left > 0 and state.skill_base(inv, a) > 0
	hb.add_child(_rest_shift_button(body, inv, a, b, "▶", right_on,
		"Перевести очко в «%s»" % DC.SKILLS[b]))
	return row

func _rest_skill_cell(inv: Dictionary, key: String, color: Color) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(240, 62)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#10151a")
	sb.border_color = color.darkened(0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	cell.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	cell.add_child(v)

	var nm := Label.new()
	nm.text = str(DC.SKILLS[key]).to_upper()
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", color.darkened(0.15))
	v.add_child(nm)

	var vr := HBoxContainer.new()
	vr.add_theme_constant_override("separation", 8)
	v.add_child(vr)

	var val := Label.new()
	val.text = str(state.skill_base(inv, key))
	val.add_theme_font_size_override("font_size", 30)
	val.add_theme_color_override("font_color", Color("#f1ead6"))
	vr.add_child(val)

	var gear: int = state.item_bonus(inv, key)
	if gear > 0:
		var g := Label.new()
		g.text = "+%d от снаряжения" % gear
		g.add_theme_font_size_override("font_size", 12)
		g.add_theme_color_override("font_color", Color("#c9a227"))
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vr.add_child(g)
	return cell

func _rest_shift_button(body: VBoxContainer, inv: Dictionary, from_key: String,
		to_key: String, arrow: String, enabled: bool, tip: String) -> Button:
	var btn := Button.new()
	btn.text = arrow
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(46, 52)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = not enabled
	btn.add_theme_font_size_override("font_size", 18)
	_style_button(btn)
	btn.pressed.connect(func():
		if state.shift_skill(inv, from_key, to_key):
			_say("%s переставляет навыки: %s → %s." % [
				inv.name, DC.SKILLS[from_key], DC.SKILLS[to_key]])
			_populate_rest_body(body, inv)
			refresh_ui())
	return btn

func _rest_items_section(body: VBoxContainer, inv: Dictionary) -> PanelContainer:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#131820")
	sb.border_color = Color("#2c323a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	box.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)

	var head := Label.new()
	head.text = "СНАРЯЖЕНИЕ"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", Color("#9e9061"))
	v.add_child(head)

	if inv.items.is_empty():
		var empty := Label.new()
		empty.text = "Пусто. Загляните в магазин — там продают снаряжение."
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color("#7f8790"))
		v.add_child(empty)
		return box

	var names: Array = []
	for item in inv.items:
		names.append("%s (%s)" % [item.get("name", "?"), _item_effect_short(item)])
	var line := Label.new()
	line.text = ", ".join(names)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 12)
	line.add_theme_color_override("font_color", Color("#b9b3a2"))
	v.add_child(line)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 4)
	v.add_child(flow)
	for item in inv.items:
		if str(item.get("use", "")) == "":
			continue
		var it: Dictionary = item
		var btn := Button.new()
		btn.text = "Использовать: %s" % it.get("name", "?")
		btn.tooltip_text = _item_effect_long(it)
		btn.custom_minimum_size = Vector2(0, 30)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		_style_button(btn)
		btn.pressed.connect(func():
			var msg: String = state.use_item(inv, it)
			if msg != "":
				_say(msg)
			_populate_rest_body(body, inv)
			refresh_ui())
		flow.add_child(btn)
	if flow.get_child_count() == 0:
		var note := Label.new()
		note.text = "Пассивные бонусы уже учтены в навыках. Расходников нет."
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", Color("#6f7680"))
		v.add_child(note)
	return box

# ---------------------------------------------------------------- инвентарь

func _open_inventory() -> void:
	if state == null or current_inv.is_empty():
		return
	await _show_inventory(current_inv)
	refresh_ui()

func _show_inventory(inv: Dictionary) -> void:
	_clear_modal()
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(230, 96)
	panel.size = Vector2(980, 700)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#11151a")
	psb.border_color = Color("#8c7a3f")
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(14)
	psb.shadow_color = Color(0, 0, 0, 0.6)
	psb.shadow_size = 20
	panel.add_theme_stylebox_override("panel", psb)
	modal_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var title := Label.new()
	title.text = "ИНВЕНТАРЬ · %s" % str(inv.name)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#e6d9a8"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var money_label := Label.new()
	money_label.add_theme_font_size_override("font_size", 16)
	money_label.add_theme_color_override("font_color", Color("#c9a227"))
	money_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(money_label)

	var count_label := Label.new()
	count_label.add_theme_font_size_override("font_size", 13)
	count_label.add_theme_color_override("font_color", Color("#8d939b"))
	root.add_child(count_label)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	root.add_child(HSeparator.new())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var tip := Label.new()
	var shop_here: bool = _shop_available(inv)
	tip.text = "Расходники можно применить здесь или в бою. " \
		+ ("В этой лавке предметы можно продать за $2." if shop_here
			else "Продать снаряжение можно в магазине.")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color("#7f8790"))
	footer.add_child(tip)

	var close := Button.new()
	close.text = "ЗАКРЫТЬ"
	close.custom_minimum_size = Vector2(200, 46)
	close.add_theme_font_size_override("font_size", 16)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): dialog_closed.emit(0))
	_style_primary_button(close)
	footer.add_child(close)

	_populate_inventory(grid, inv, money_label, count_label)
	await dialog_closed
	_clear_modal()
	if state != null:
		refresh_ui()

func _shop_available(inv: Dictionary) -> bool:
	var nid: String = str(inv.get("node", ""))
	if nid == "" or state == null or not state.nodes.has(nid):
		return false
	return state.is_shop_open(nid)

func _populate_inventory(grid: GridContainer, inv: Dictionary, money_label: Label,
		count_label: Label) -> void:
	_clear(grid)
	money_label.text = "$%d" % int(inv.money)
	var count: int = inv.items.size()
	count_label.text = "Предметов: %d · пассивные бонусы уже входят в навыки" % count
	if inv.items.is_empty():
		var empty := Label.new()
		empty.text = "Инвентарь пуст. Снаряжение продаётся в магазинах Аркхэма."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 14)
		empty.add_theme_color_override("font_color", Color("#8d939b"))
		grid.add_child(empty)
		return
	for item in inv.items:
		grid.add_child(_inventory_card(inv, item, grid, money_label, count_label))

func _inventory_card(inv: Dictionary, item: Dictionary, grid: GridContainer,
		money_label: Label, count_label: Label) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 150)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	var tone: Color = Color("#6f6440")
	match str(item.get("type", "tool")):
		"weapon":
			tone = Color("#b06a5a")
		"consumable":
			tone = Color("#6f9fd0")
	sb.bg_color = Color("#161b22")
	sb.border_color = tone
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	card.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)

	var name_label := Label.new()
	name_label.text = str(item.get("name", "?"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", Color("#e6d9a8"))
	head.add_child(name_label)

	var tag := Label.new()
	tag.text = _item_type_name(item)
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", tone.lightened(0.2))
	head.add_child(tag)

	var effect := Label.new()
	effect.text = _item_effect_long(item)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect.add_theme_font_size_override("font_size", 12)
	effect.add_theme_color_override("font_color", Color("#b9b3a2"))
	v.add_child(effect)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	v.add_child(actions)

	if str(item.get("use", "")) != "":
		var use_btn := Button.new()
		use_btn.text = "Использовать"
		use_btn.custom_minimum_size = Vector2(0, 30)
		use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		use_btn.focus_mode = Control.FOCUS_NONE
		use_btn.add_theme_font_size_override("font_size", 12)
		var it: Dictionary = item
		use_btn.pressed.connect(func():
			var msg: String = state.use_item(inv, it)
			if msg != "":
				_say(msg)
			_populate_inventory(grid, inv, money_label, count_label)
			refresh_ui())
		_style_button(use_btn)
		actions.add_child(use_btn)

	if _shop_available(inv):
		var sell_btn := Button.new()
		sell_btn.text = "Продать $2"
		sell_btn.custom_minimum_size = Vector2(0, 30)
		sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell_btn.focus_mode = Control.FOCUS_NONE
		sell_btn.add_theme_font_size_override("font_size", 12)
		var sit: Dictionary = item
		sell_btn.pressed.connect(func():
			var msg: String = state.sell_item(inv, sit)
			if msg != "":
				_say(msg)
			_populate_inventory(grid, inv, money_label, count_label)
			refresh_ui())
		_style_button(sell_btn)
		actions.add_child(sell_btn)

	var drop_btn := Button.new()
	drop_btn.text = "Выбросить"
	drop_btn.custom_minimum_size = Vector2(0, 30)
	drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop_btn.focus_mode = Control.FOCUS_NONE
	drop_btn.add_theme_font_size_override("font_size", 12)
	var dit: Dictionary = item
	drop_btn.pressed.connect(func():
		var msg: String = state.drop_item(inv, dit)
		if msg != "":
			_say(msg)
		_populate_inventory(grid, inv, money_label, count_label)
		refresh_ui())
	_style_button(drop_btn)
	actions.add_child(drop_btn)
	return card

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

func _combat_line(inv: Dictionary) -> String:
	var fight_bonus: int = state.item_bonus(inv, "fight")
	var will_bonus: int = state.item_bonus(inv, "will")
	var fight_text: String = "Ваш Бой: [b]%d[/b]" % state.skill(inv, "fight")
	if fight_bonus > 0:
		fight_text += " [color=#c9a227](+%d снаряжение)[/color]" % fight_bonus
	var will_text: String = "Воля: [b]%d[/b]" % state.skill(inv, "will")
	if will_bonus > 0:
		will_text += " [color=#c9a227](+%d)[/color]" % will_bonus
	return "%s · %s\nЗдоровье: %d · Рассудок: %d" % [
		fight_text, will_text, inv.health_current, inv.sanity_current]

func _use_item_in_combat(inv: Dictionary) -> bool:
	var items: Array = state.usable_items(inv)
	if items.is_empty():
		return false
	var options: Array = ["Отмена"]
	for item in items:
		options.append("%s — %s" % [item.get("name", "?"), _item_effect_long(item)])
	var choice: int = await _dialog("Использовать предмет",
		"Расходники можно применить прямо в бою. Это не тратит действие атаки.",
		options)
	if choice <= 0:
		return false
	var msg: String = state.use_item(inv, items[choice - 1])
	if msg != "":
		_say(msg)
	refresh_ui()
	return true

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
		var body: String = _monster_body(m) + "\n\n" + _combat_line(inv)
		var options: Array = ["Атаковать (Бой %d)" % state.skill(inv, "fight"), "Уклоняться"]
		if not state.usable_items(inv).is_empty():
			options.append("Использовать предмет")
		var choice: int = await _dialog("Бой: %s" % m.name, body, options, Art.monster(m.id))
		if choice == 2:
			await _use_item_in_combat(inv)
			continue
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
		"В %s вас ждёт %s. Уйти, сразиться или остаться?\n\n%s" % [
			state.nodes[inv.node].name, m.name, _combat_line(inv)],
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
		"Движение окончено в одной локации с %s. Отступить или сразиться?\n\n%s" % [
			m.name, _combat_line(inv)],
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
	var choice: int = await _dialog("Монстр!",
		_monster_body(m) + "\n\n" + _combat_line(inv),
		["Сражаться", "Уклоняться"], Art.monster(m.id))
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
		acts.append("ally")
	if state.is_shop_open(inv.node) and inv.money >= 2:
		options.append("Осмотреть товары")
		acts.append("shop")
	var choice: int = await _dialog(enc.title, text, options, Art.location(inv.node))
	if choice > 0:
		var act: String = acts[choice - 1]
		if act == "shop":
			await _shop_dialog(inv)
		else:
			_apply_special(inv, act)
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
		"ally":
			inv.money = max(0, inv.money - 2)
			inv.clues += 1
			state.heal(inv, "sanity", 1)
			_say("%s находит союзника: +1 улика и +1 рассудок." % inv.name)

func _shop_offers(inv: Dictionary) -> Array:
	var pool: Array = []
	for item in DC.ITEMS:
		if not state.has_item(inv, str(item.get("id", ""))):
			pool.append(item)
	pool.shuffle()
	return pool.slice(0, mini(3, pool.size()))

func _shop_dialog(inv: Dictionary) -> void:
	var offers: Array = _shop_offers(inv)
	if offers.is_empty():
		await _dialog("Лавка древностей",
			"Хозяин разводит руками: «Больше нечего предложить, сыщик».",
			["Уйти"])
		return
	var body: String = "В лавке пахнет пылью, ладаном и старым деревом. На прилавке — три вещи.\n\n"
	for i in offers.size():
		var item: Dictionary = offers[i]
		body += "%d. [b]%s[/b] — $%d\n   %s\n" % [
			i + 1, item.get("name", "?"), state.item_price(item),
			_item_effect_long(item)]
	body += "\n[i]У вас $%d. Купить можно одну вещь за визит.[/i]" % inv.money
	var options: Array = ["Уйти"]
	for item in offers:
		options.append("Купить: %s ($%d)" % [item.get("name", "?"), state.item_price(item)])
	var choice: int = await _dialog("Лавка древностей", body, options)
	if choice <= 0:
		return
	var picked: Dictionary = offers[choice - 1]
	if not state.buy_item(inv, picked):
		_say("%s: не хватает денег на %s." % [inv.name, picked.get("name", "предмет")])
	_sync_log()
	refresh_ui()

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
	if step.get("kind", "") == "gate" and audio != null:
		audio.gate_opened()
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
	if audio != null:
		audio.stinger()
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



