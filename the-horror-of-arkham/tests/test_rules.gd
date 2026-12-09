extends SceneTree

## Headless-проверка правил: godot --headless --path . --script tests/test_rules.gd

const Rules := preload("res://scripts/rules.gd")
const DC := preload("res://scripts/data_chars.gd")
const DB := preload("res://scripts/data_board.gd")
const DE := preload("res://scripts/data_encounters.gd")

var failures: int = 0

func check(cond: bool, name: String) -> void:
	if cond:
		print("PASS: " + name)
	else:
		failures += 1
		print("FAIL: " + name)

func _init() -> void:
	var s = Rules.new()
	s.setup(2, 424242)

	check(s.investigators.size() == 2, "в игре 2 сыщика")
	check(s.nodes.size() == 33, "33 узла поля (9 улиц + 23 локации + небо)")
	check(s.unstable_nodes().size() == 11, "11 нестабильных локаций")

	# выбор сыщиков игроком: порядок выбора = порядок хода
	var s_pick = Rules.new()
	s_pick.setup(3, 5, "cthulhu", ["mary", "joe", "amanda"])
	check(s_pick.investigators.size() == 3, "выбрано 3 сыщика")
	check(s_pick.investigators[0].id == "mary", "первым идёт выбранная Сестра Мэри")
	check(s_pick.investigators[1].id == "joe", "вторым идёт выбранный Джо Даймонд")
	check(s_pick.investigators[2].id == "amanda", "третьей идёт выбранная Аманда Шарп")

	# стартовое снаряжение не теряется, а даёт бонусы
	var joe: Dictionary = s_pick.investigators[1]
	check(joe.items.size() == 2, "у Джо есть револьвер и жетон")
	check(s_pick.has_item(joe, "pistol"), "у детектива действительно есть револьвер")
	check(s_pick.item_bonus(joe, "fight") == 1, "револьвер даёт +1 к Бою")
	check(s_pick.skill(joe, "fight") == s_pick.skill_base(joe, "fight") + 1,
		"итоговый Бой Джо включает револьвер")
	check(s_pick.item_bonus(joe, "will") == 1, "жетон даёт +1 к Воле")

	# расходники: аптечка лечит и исчезает
	var mary: Dictionary = s_pick.investigators[0]
	check(s_pick.has_item(mary, "medkit"), "у медсестры есть аптечка")
	mary.health_current = 2
	var medkit: Dictionary = {}
	for own in mary.items:
		if own.id == "medkit":
			medkit = own
	var use_msg: String = s_pick.use_item(mary, medkit)
	check(mary.health_current == 4, "аптечка восстанавливает 2 здоровья")
	check(not s_pick.has_item(mary, "medkit"), "использованная аптечка исчезает")
	check(use_msg != "", "использование предмета пишется в журнал")

	# покупка предмета в магазине
	var buyer: Dictionary = s_pick.investigators[2]
	buyer.money = 5
	var bought: bool = s_pick.buy_item(buyer, DC.item_by_id("knife"))
	check(bought and buyer.money == 3, "покупка списывает цену предмета")
	check(s_pick.has_item(buyer, "knife"), "купленный нож попадает в инвентарь")
	var knife: Dictionary = {}
	for own in buyer.items:
		if own.id == "knife":
			knife = own
	s_pick.sell_item(buyer, knife)
	check(not s_pick.has_item(buyer, "knife"), "проданный предмет уходит из инвентаря")
	check(buyer.money == 5, "продажа возвращает $2")

	var bought_again: bool = s_pick.buy_item(buyer, DC.item_by_id("knife"))
	check(bought_again, "можно купить предмет снова")
	for own in buyer.items:
		if own.id == "knife":
			knife = own
	s_pick.drop_item(buyer, knife)
	check(not s_pick.has_item(buyer, "knife"), "предмет можно выбросить")

	var clues: int = 0
	for nid in s.unstable_nodes():
		clues += s.nodes[nid].clues
	check(clues == 11, "на старте 11 улик")

	for inv in s.investigators:
		var ok: bool = true
		for pair in DC.PAIRS:
			var a: String = pair[0]
			var b: String = pair[1]
			if s.skill_base(inv, a) + s.skill_base(inv, b) != s.pair_sum(inv, a):
				ok = false
		check(ok, "суммы пар навыков у %s" % inv.name)

	check(s.nodes["street_northside"].connections.has("street_uptown"),
		"улицы Нортсайда и Аптауна смежны")
	check(s.nodes["street_northside"].connections.has("street_easttown"),
		"улицы Нортсайда и Исттауна смежны")
	check(not s.nodes["street_northside"].connections.has("street_downtown"),
		"диагональные районы не смежны")

	# --- проверки навыков
	var inv = s.investigators[0]
	var bad_roll: bool = false
	for i in 300:
		var r: Dictionary = s.perform_check(inv, "lore", -2, 1)
		if r.dice_count != max(1, s.skill(inv, "lore") - 2 + 1):
			bad_roll = true
		if r.dice.size() != r.dice_count:
			bad_roll = true
	check(not bad_roll, "броски: число кубиков и результатов совпадает")

	var r2: Dictionary = s.perform_check(inv, "lore", 0, 5)
	check(r2.dice_count == s.skill(inv, "lore") + 5, "улики добавляют кубики")

	# --- сдвиг навыков
	inv.focus_left = 2
	var before_sum: int = s.skill_base(inv, "speed") + s.skill_base(inv, "sneak")
	s.shift_skill(inv, "speed", "sneak")
	check(s.skill_base(inv, "speed") + s.skill_base(inv, "sneak") == before_sum,
		"сдвиг навыка сохраняет сумму пары")
	check(inv.focus_left == 1, "сдвиг тратит собранность")
	inv.focus_left = 0

	# --- открытие врат
	var target: String = ""
	for nid in s.unstable_nodes():
		if s.nodes[nid].gate == null and not s.nodes[nid].sealed:
			target = nid
			break
	s.nodes[target].monsters.clear()
	inv.node = target
	inv.other_world = ""
	inv.zone = 0
	inv.delayed = false
	var gate_res: Dictionary = s.open_gate(target)
	check(gate_res.ok, "врата открываются")
	check(s.nodes[target].gate != null, "жетон врат лежит в локации")
	check(s.doom == 1, "безысходность выросла на 1")
	check(inv.other_world != "", "сыщика затянуло в Иной мир")
	check(inv.delayed, "затянутый сыщик задержан")

	# --- запечатывание
	var target2: String = ""
	for nid in s.unstable_nodes():
		if s.nodes[nid].gate == null and not s.nodes[nid].sealed:
			target2 = nid
			break
	inv.node = target2
	inv.other_world = ""
	inv.zone = 0
	inv.delayed = false
	s.nodes[target2].gate = {"world": "dreamlands", "modifier": -1}
	s.nodes[target2].explored = true
	inv.clues = 5
	var seal_res: Dictionary = s.seal_gate(inv)
	check(seal_res.ok, "врата запечатаны")
	check(s.nodes[target2].sealed, "знак Древних стоит в локации")
	check(inv.clues == 0, "5 улик потрачено")
	check(s.seals_total == 1, "счётчик знаков")
	check(s.doom == 0, "безысходность уменьшилась")

	# --- победа по знакам
	s.seals_total = 6
	s.check_victory()
	check(s.game_finished and s.victory, "6 знаков Древних — победа")

	# --- победа закрытием последних врат
	var s2 = Rules.new()
	s2.setup(2, 777)
	for nid in s2.nodes:
		s2.nodes[nid].gate = null
	s2.investigators[0].gate_trophies = 1
	s2.investigators[1].gate_trophies = 1
	s2.seals_total = 0
	s2.game_finished = false
	s2.victory = false
	s2.check_victory()
	check(s2.game_finished and s2.victory, "все врата закрыты, трофеев хватает — победа")

	# --- лимит монстров и окраина
	var s3 = Rules.new()
	s3.setup(1, 99)
	var limit: int = s3.monster_limit()
	check(limit == 6, "лимит монстров = сыщики + 5")
	s3.nodes[s3.unstable_nodes()[0]].monsters.clear()
	for i in 20:
		s3.spawn_monster(s3.unstable_nodes()[0])
	check(s3.monsters_on_board() <= limit + s3.OUTSKIRTS_LIMIT,
		"монстры не превышают лимит и окраину")
	check(s3.terror >= 1, "переполнение окраины поднимает ужас")

	# --- движение монстров
	var s4 = Rules.new()
	s4.setup(1, 5150)
	var inv4 = s4.investigators[0]
	inv4.node = "street_northside"
	inv4.other_world = ""
	inv4.lost = false
	var mon: Dictionary = s4._draw_monster()
	mon.move = "normal"
	mon.symbol = "circle"
	s4.nodes["street_uptown"].monsters.clear()
	s4.nodes["street_uptown"].monsters.append(mon)
	s4.move_monsters(["circle"])
	check(s4.nodes["street_uptown"].monsters.is_empty(), "монстр ушёл со старой улицы")
	check(s4.nodes["street_northside"].monsters.size() == 1,
		"монстр дошёл до сыщика на соседней улице")

	# --- пробуждение Древнего
	var s5 = Rules.new()
	s5.setup(1, 2024, "cthulhu")
	s5.doom = int(s5.ancient.doom) - 1
	var t5: String = s5.unstable_nodes()[0]
	s5.investigators[0].node = "street_northside"
	var res5: Dictionary = s5.open_gate(t5)
	check(res5.awakened and s5.final_battle, "заполнение трека будит Древнего")
	check(s5.ancient_hp == int(s5.ancient.doom), "у Древнего полный запас сил")

	# --- финальная битва
	s5.investigators[0].skills["fight"] = 30
	var hp_before: int = s5.ancient_hp
	s5.final_battle_attack(s5.investigators[0])
	check(s5.ancient_hp < hp_before, "успешная атака снимает у Древнего урон")

	# --- данные контактов
	var enc_ok: bool = true
	for d in DB.DISTRICTS:
		if DE.for_district(d.id).is_empty():
			enc_ok = false
	for w in DB.WORLDS:
		if DE.for_world(w.id).is_empty():
			enc_ok = false
	check(enc_ok, "у всех районов и Иных миров есть контакты")

	print("----")
	if failures == 0:
		print("ВСЕ ПРОВЕРКИ ПРОЙДЕНЫ")
	else:
		print("ПРОВАЛОВ: %d" % failures)
	quit(1 if failures > 0 else 0)
