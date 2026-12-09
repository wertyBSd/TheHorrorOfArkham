class_name GameState
extends RefCounted

const DB := preload("res://scripts/data_board.gd")
const DC := preload("res://scripts/data_chars.gd")
const DE := preload("res://scripts/data_encounters.gd")
const DM := preload("res://scripts/data_mythos.gd")

const MONSTER_LIMIT_BONUS := 5
const OUTSKIRTS_LIMIT := 8
const GATE_AWAKEN_BONUS := 3

var nodes: Dictionary = {}
var investigators: Array = []
var ancient: Dictionary = {}
var doom: int = 0
var terror: int = 0
var round_num: int = 1
var first_player: int = 0

var gate_deck: Array = []
var gate_discard: Array = []
var monster_pool: Array = []
var monster_discard: Array = []
var outskirts: Array = []
var mythos_deck: Array = []
var mythos_discard: Array = []
var current_mythos: Dictionary = {}

var game_finished: bool = false
var victory: bool = false
var end_text: String = ""
var final_battle: bool = false
var ancient_hp: int = 0

var monsters_killed_total: int = 0
var gates_closed_total: int = 0
var seals_total: int = 0
var rng := RandomNumberGenerator.new()
var log_lines: Array = []

# ---------------------------------------------------------------- подготовка

func setup(player_count: int, seed_value: int = 0, ancient_id: String = "",
		investigator_ids: Array = []) -> void:
	rng.seed = seed_value if seed_value != 0 else int(Time.get_unix_time_from_system())
	_build_nodes()
	_build_decks()
	_choose_ancient(ancient_id)
	_create_investigators(player_count, investigator_ids)
	_place_initial_clues()
	doom = 0
	terror = 0
	final_battle = false
	ancient_hp = 0
	game_finished = false
	victory = false
	add_log("Партия началась. Древний: %s." % ancient.name)

func _build_nodes() -> void:
	nodes.clear()
	var districts: Array = DB.DISTRICTS
	for d in districts:
		var sid: String = "street_" + d.id
		nodes[sid] = {
			"id": sid, "name": d.name + " (улица)", "district": d.id, "type": "street",
			"unstable": false, "connections": [], "clues": 0, "gate": null,
			"monsters": [], "explored": false, "sealed": false, "shop": false, "special": "",
		}
		for loc in d.locations:
			var lid: String = loc.id
			nodes[lid] = {
				"id": lid, "name": loc.name, "district": d.id, "type": "location",
				"unstable": loc.get("unstable", false), "connections": [sid],
				"clues": 0, "gate": null, "monsters": [], "explored": false,
				"sealed": false, "shop": loc.get("shop", false),
				"special": loc.get("special", ""),
			}
			nodes[sid].connections.append(lid)
	# дороги: улицы смежных районов на сетке 3x3
	var by_cell: Dictionary = {}
	for d in districts:
		by_cell[DB.LAYOUT[d.id]] = d.id
	for d in districts:
		var cell: Vector2i = DB.LAYOUT[d.id]
		var cur: String = "street_" + d.id
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other_cell: Vector2i = cell + step
			if not by_cell.has(other_cell):
				continue
			var nxt: String = "street_" + str(by_cell[other_cell])
			nodes[cur].connections.append(nxt)
			nodes[nxt].connections.append(cur)
	# небо: уличная зона, смежная с любой улицей (для летающих монстров)
	var streets: Array = []
	for d in districts:
		streets.append("street_" + d.id)
	nodes["sky"] = {
		"id": "sky", "name": "Небо", "district": "", "type": "sky",
		"unstable": false, "connections": streets, "clues": 0, "gate": null,
		"monsters": [], "explored": false, "sealed": false, "shop": false, "special": "",
	}
	for s in streets:
		nodes[s].connections.append("sky")

func _build_decks() -> void:
	monster_pool = []
	for m in DC.MONSTERS:
		var inst: Dictionary = m.duplicate(true)
		inst["uid"] = _uid()
		inst["temp"] = false
		monster_pool.append(inst)
	_shuffle(monster_pool)
	gate_deck = []
	for g in DB.GATES:
		gate_deck.append(g.duplicate(true))
	_shuffle(gate_deck)
	gate_discard = []
	outskirts = []
	monster_discard = []
	mythos_deck = []
	for c in DM.CARDS:
		mythos_deck.append(c.duplicate(true))
	_shuffle(mythos_deck)
	mythos_discard = []

func _choose_ancient(ancient_id: String) -> void:
	if ancient_id != "":
		ancient = DC.ancient_by_id(ancient_id)
	if ancient.is_empty():
		ancient = DC.ANCIENTS[rng.randi_range(0, DC.ANCIENTS.size() - 1)].duplicate(true)

func _create_investigators(player_count: int, investigator_ids: Array = []) -> void:
	var chosen: bool = not investigator_ids.is_empty()
	var pool: Array = []
	if chosen:
		# выбранные игроком сыщики идут в заданном порядке (он же порядок хода)
		for inv_id in investigator_ids:
			var picked: Dictionary = DC.investigator_by_id(str(inv_id))
			if not picked.is_empty():
				pool.append(picked.duplicate(true))
		if pool.size() < player_count:
			var taken: Array = []
			for inv in pool:
				taken.append(inv.id)
			for inv in DC.INVESTIGATORS:
				if pool.size() >= player_count:
					break
				if not taken.has(inv.id):
					pool.append(inv.duplicate(true))
	else:
		for inv in DC.INVESTIGATORS:
			pool.append(inv.duplicate(true))
		_shuffle(pool)
	investigators = []
	for i in player_count:
		if pool.is_empty():
			break
		var inv: Dictionary = pool.pop_front() if chosen else pool.pop_back()
		inv["seat"] = i
		inv["max_health"] = inv.health
		inv["max_sanity"] = inv.sanity
		inv["health_current"] = inv.health
		inv["sanity_current"] = inv.sanity
		inv["clues"] = 0
		var starting_items: Array = inv.get("items", []).duplicate()
		inv["items"] = []
		for item_id in starting_items:
			var item: Dictionary = DC.item_by_id(str(item_id))
			if not item.is_empty():
				inv.items.append(item.duplicate(true))
		inv["node"] = inv.start
		inv["other_world"] = ""
		inv["zone"] = 0
		inv["delayed"] = false
		inv["lost"] = false
		inv["lost_world"] = ""
		inv["alive"] = true
		inv["focus_left"] = inv.focus
		inv["moves_left"] = 0
		inv["gate_trophies"] = 0
		inv["monster_trophies"] = 0
		investigators.append(inv)

func _place_initial_clues() -> void:
	for nid in unstable_nodes():
		nodes[nid].clues = 1

# ---------------------------------------------------------------- утилиты

func _uid() -> String:
	return "%d_%d" % [Time.get_ticks_usec(), rng.randi()]

func _shuffle(arr: Array) -> Array:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
	return arr

func add_log(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > 200:
		log_lines.pop_front()

func unstable_nodes() -> Array:
	var res: Array = []
	for nid in nodes:
		if nodes[nid].unstable:
			res.append(nid)
	return res

func open_gate_nodes() -> Array:
	var res: Array = []
	for nid in nodes:
		if nodes[nid].gate != null:
			res.append(nid)
	return res

func sealed_nodes() -> Array:
	var res: Array = []
	for nid in nodes:
		if nodes[nid].sealed:
			res.append(nid)
	return res

func locations_in_district(district_id: String) -> Array:
	var res: Array = []
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		if n.type == "location" and n.district == district_id:
			res.append(nid)
	return res

func is_shop_open(node_id: String) -> bool:
	return nodes[node_id].shop and terror < 6

func gate_world(gate: Dictionary) -> Dictionary:
	return DB.world_by_id(gate.world)

func skill_base(inv: Dictionary, key: String) -> int:
	return int(inv.skills.get(key, 0))

func skill(inv: Dictionary, key: String) -> int:
	var value: int = int(inv.skills.get(key, 0))
	for item in inv.items:
		if item.get("skill", "") == key:
			value += int(item.get("bonus", 0))
	return max(0, value)

func item_bonus(inv: Dictionary, key: String) -> int:
	return skill(inv, key) - skill_base(inv, key)

func has_item(inv: Dictionary, item_id: String) -> bool:
	for item in inv.items:
		if str(item.get("id", "")) == item_id:
			return true
	return false

func usable_items(inv: Dictionary) -> Array:
	var res: Array = []
	for item in inv.items:
		if str(item.get("use", "")) != "":
			res.append(item)
	return res

func item_price(item: Dictionary) -> int:
	return max(1, int(item.get("price", 2)))

func buy_item(inv: Dictionary, item: Dictionary) -> bool:
	var price: int = item_price(item)
	if inv.money < price:
		return false
	inv.money -= price
	inv.items.append(item.duplicate(true))
	add_log("%s покупает: %s ($%d)." % [inv.name, item.get("name", "?"), price])
	return true

func sell_item(inv: Dictionary, item: Dictionary) -> String:
	var price: int = 2
	_remove_item(inv, item)
	inv.money += price
	var text: String = "%s продаёт %s за $%d." % [inv.name, item.get("name", "?"), price]
	add_log(text)
	return text

func drop_item(inv: Dictionary, item: Dictionary) -> String:
	_remove_item(inv, item)
	var text: String = "%s выбрасывает %s." % [inv.name, item.get("name", "?")]
	add_log(text)
	return text

func use_item(inv: Dictionary, item: Dictionary) -> String:
	var use: String = str(item.get("use", ""))
	if use == "":
		return ""
	var name: String = str(item.get("name", "предмет"))
	var value: int = int(item.get("value", 1))
	var text: String = ""
	match use:
		"heal":
			var before_h: int = int(inv.health_current)
			heal(inv, "health", value)
			text = "%s использует %s: +%d здоровья." % [
				inv.name, name, int(inv.health_current) - before_h]
		"sanity":
			var before_s: int = int(inv.sanity_current)
			heal(inv, "sanity", value)
			text = "%s использует %s: +%d рассудка." % [
				inv.name, name, int(inv.sanity_current) - before_s]
		"restore":
			var bh: int = int(inv.health_current)
			var bs: int = int(inv.sanity_current)
			heal(inv, "health", value)
			heal(inv, "sanity", value)
			text = "%s использует %s: +%d здоровья, +%d рассудка." % [
				inv.name, name, int(inv.health_current) - bh,
				int(inv.sanity_current) - bs]
		_:
			return ""
	_remove_item(inv, item)
	add_log(text)
	return text

func _remove_item(inv: Dictionary, item: Dictionary) -> void:
	var item_id: String = str(item.get("id", ""))
	for i in inv.items.size():
		if str(inv.items[i].get("id", "")) == item_id:
			inv.items.remove_at(i)
			return

func pair_sum(inv: Dictionary, key: String) -> int:
	return int(inv.pairs.get(key, 6))

func skill_pair_max(inv: Dictionary, a: String, b: String) -> int:
	return skill_base(inv, a) + skill_base(inv, b)

func shift_skill(inv: Dictionary, from_key: String, to_key: String) -> bool:
	if inv.focus_left <= 0:
		return false
	var limit: int = skill_pair_max(inv, from_key, to_key)
	if skill_base(inv, from_key) <= 0:
		return false
	if skill_base(inv, to_key) >= limit:
		return false
	inv.skills[from_key] = skill_base(inv, from_key) - 1
	inv.skills[to_key] = skill_base(inv, to_key) + 1
	inv.focus_left -= 1
	return true

# ---------------------------------------------------------------- броски

func roll_dice(count: int) -> Array:
	var dice: Array = []
	for i in count:
		dice.append(rng.randi_range(1, 6))
	return dice

func count_successes(dice: Array) -> int:
	var n: int = 0
	for d in dice:
		if d >= 5:
			n += 1
	return n

func perform_check(inv: Dictionary, skill_key: String, modifier: int = 0,
		extra_dice: int = 0, difficulty: int = 1) -> Dictionary:
	var base: int = skill(inv, skill_key)
	var dice_count: int = max(1, base + modifier + extra_dice)
	var dice: Array = roll_dice(dice_count)
	var successes: int = count_successes(dice)
	return {
		"skill_key": skill_key,
		"skill": base,
		"modifier": modifier,
		"extra": extra_dice,
		"dice_count": dice_count,
		"dice": dice,
		"successes": successes,
		"difficulty": difficulty,
		"success": successes >= difficulty,
	}

# ---------------------------------------------------------------- монстры

func monsters_on_board() -> int:
	var count: int = outskirts.size()
	for nid in nodes:
		count += nodes[nid].monsters.size()
	return count

func monster_limit() -> int:
	return investigators.size() + MONSTER_LIMIT_BONUS

func _draw_monster() -> Dictionary:
	if monster_pool.is_empty():
		if monster_discard.is_empty():
			for m in DC.MONSTERS:
				var inst: Dictionary = m.duplicate(true)
				inst["uid"] = _uid()
				inst["temp"] = false
				monster_pool.append(inst)
		else:
			monster_pool = monster_discard.duplicate(true)
			monster_discard = []
		_shuffle(monster_pool)
	var m: Dictionary = monster_pool.pop_back()
	m["uid"] = _uid()
	return m

func spawn_monster(node_id: String, temp: bool = false) -> Dictionary:
	if nodes[node_id].sealed:
		return {"ok": false, "sealed": true, "name": ""}
	var m: Dictionary = _draw_monster()
	m["temp"] = temp
	m["node"] = node_id
	if monsters_on_board() >= monster_limit():
		m["node"] = "outskirts"
		outskirts.append(m)
		var overflow: bool = outskirts.size() > OUTSKIRTS_LIMIT
		if overflow:
			# окраина переполнена: ужас растёт, монстры возвращаются в пул
			for x in outskirts:
				monster_discard.append(x)
			outskirts.clear()
			terror = min(10, terror + 1)
		return {"ok": true, "outskirts": true, "name": m.name, "overflow": overflow}
	nodes[node_id].monsters.append(m)
	return {"ok": true, "outskirts": false, "name": m.name, "node": nodes[node_id].name}

func _remove_monster(node_id: String, monster: Dictionary) -> void:
	if node_id == "outskirts":
		outskirts.erase(monster)
		return
	var arr: Array = nodes[node_id].monsters
	for i in arr.size():
		if arr[i].get("uid", "") == monster.get("uid", ""):
			arr.remove_at(i)
			return

func kill_monster(inv: Dictionary, node_id: String, monster: Dictionary) -> void:
	_remove_monster(node_id, monster)
	monster_discard.append(monster)
	inv.monster_trophies += int(monster.toughness)
	monsters_killed_total += 1

func evade_monster_away(node_id: String, monster: Dictionary) -> void:
	# монстры, вышедшие из контакта, после уклонения уходят в пул
	if monster.get("temp", false):
		_remove_monster(node_id, monster)
		monster_discard.append(monster)

func monster_surge(cause_node: String) -> Array:
	var gates: Array = open_gate_nodes()
	var msgs: Array = []
	if gates.is_empty():
		return msgs
	var start_index: int = gates.find(cause_node)
	if start_index < 0:
		start_index = 0
	var count: int = max(investigators.size(), gates.size())
	for i in count:
		var nid: String = gates[(start_index + i) % gates.size()]
		var res: Dictionary = spawn_monster(nid)
		if res.ok:
			if res.outskirts:
				msgs.append("%s ушёл на окраину." % res.name)
			else:
				msgs.append("%s вышел из врат в %s." % [res.name, res.node])
	return msgs

func _has_investigator(node_id: String) -> bool:
	for inv in investigators:
		if inv.alive and inv.other_world == "" and inv.node == node_id and not inv.lost:
			return true
	return false

func _bfs_path(from_id: String, to_id: String) -> Array:
	if from_id == to_id:
		return []
	var queue: Array = [from_id]
	var prev: Dictionary = {from_id: ""}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		if cur == to_id:
			break
		for nb in nodes[cur].connections:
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

func _nearest_investigator_node(from_id: String) -> String:
	var best: String = ""
	var best_path: int = 999
	for inv in investigators:
		if not inv.alive or inv.other_world != "" or inv.lost or inv.node == "":
			continue
		if inv.node == from_id:
			return from_id
		var path: Array = _bfs_path(from_id, inv.node)
		if path.is_empty():
			continue
		if path.size() < best_path:
			best_path = path.size()
			best = inv.node
	return best

func move_monsters(symbols: Array) -> Array:
	var msgs: Array = []
	var snapshot: Array = []
	for nid in nodes:
		for m in nodes[nid].monsters:
			snapshot.append([nid, m])
	for entry in snapshot:
		var nid: String = entry[0]
		var m: Dictionary = entry[1]
		if not symbols.has(m.symbol):
			continue
		if m.move == "static" or m.move == "unique":
			continue
		if _has_investigator(nid):
			continue
		if m.move == "flying":
			msgs.append_array(_move_flying(m, nid))
		else:
			var steps: int = 2 if m.move == "fast" else 1
			for s in steps:
				if _has_investigator(nid):
					break
				var target: String = _nearest_investigator_node(nid)
				if target == "":
					break
				var path: Array = _bfs_path(nid, target)
				if path.is_empty():
					break
				var next_id: String = path[0]
				_remove_monster(nid, m)
				nodes[next_id].monsters.append(m)
				nid = next_id
				if _has_investigator(nid):
					msgs.append("%s добрался до %s." % [m.name, nodes[nid].name])
	return msgs

func _move_flying(m: Dictionary, nid: String) -> Array:
	var msgs: Array = []
	var best: String = ""
	var best_sneak: int = 999
	for inv in investigators:
		if not inv.alive or inv.other_world != "" or inv.lost:
			continue
		if inv.node == "":
			continue
		var n: Dictionary = nodes[inv.node]
		if n.type != "street":
			continue
		var s: int = skill(inv, "sneak")
		if s < best_sneak:
			best_sneak = s
			best = inv.node
	var dest: String = best if best != "" else "sky"
	if dest == nid:
		return msgs
	_remove_monster(nid, m)
	nodes[dest].monsters.append(m)
	if dest == "sky":
		msgs.append("%s поднялся в небо." % m.name)
	else:
		msgs.append("%s летит на %s." % [m.name, nodes[dest].name])
	return msgs

# ---------------------------------------------------------------- врата

func _draw_gate() -> Dictionary:
	if gate_deck.is_empty():
		gate_deck = gate_discard.duplicate(true)
		gate_discard = []
		_shuffle(gate_deck)
	if gate_deck.is_empty():
		return {"world": "dreamlands", "modifier": -1}
	return gate_deck.pop_back()

func open_gate(node_id: String) -> Dictionary:
	var n: Dictionary = nodes[node_id]
	if n.sealed:
		return {"ok": false, "sealed": true, "node": n.name}
	if n.gate != null:
		return {"ok": false, "exists": true, "node": n.name}
	var gate: Dictionary = _draw_gate()
	n.gate = gate
	n.clues = 0
	doom += 1
	var world: Dictionary = gate_world(gate)
	var result: Dictionary = {
		"ok": true, "node": n.name, "gate": gate, "world": world.name,
		"doom": doom, "monster": "", "pulled": [], "awakened": false,
	}
	var gate_limit: int = investigators.size() + GATE_AWAKEN_BONUS
	if doom >= int(ancient.doom) or open_gate_nodes().size() >= gate_limit:
		awaken()
		result["awakened"] = true
		return result
	var spawn: Dictionary = spawn_monster(node_id)
	if spawn.ok:
		result["monster"] = spawn.get("name", "")
	# сыщика в локации затягивает в Иной мир
	for inv in investigators:
		if inv.alive and inv.node == node_id and inv.other_world == "" and not inv.lost:
			inv.node = ""
			inv.other_world = gate.world
			inv.zone = 1
			inv.delayed = true
			result.pulled.append(inv.name)
	_return_lost(gate.world, node_id)
	return result

func _return_lost(world_id: String, node_id: String) -> void:
	for inv in investigators:
		if inv.alive and inv.lost and inv.lost_world == world_id:
			inv.lost = false
			inv.lost_world = ""
			inv.node = node_id
			inv.delayed = true
			add_log("%s возвращается из небытия в %s." % [inv.name, nodes[node_id].name])

func close_gate(inv: Dictionary) -> Dictionary:
	var n: Dictionary = nodes[inv.node]
	if n.gate == null:
		return {"ok": false}
	var world: Dictionary = gate_world(n.gate)
	n.gate = null
	n.explored = false
	inv.gate_trophies += 1
	gates_closed_total += 1
	add_log("%s закрывает врата в %s (%s)." % [inv.name, world.name, n.name])
	check_victory()
	return {"ok": true, "world": world.name, "node": n.name}

func seal_gate(inv: Dictionary) -> Dictionary:
	var n: Dictionary = nodes[inv.node]
	if n.gate == null or inv.clues < 5:
		return {"ok": false}
	inv.clues -= 5
	n.gate = null
	n.explored = false
	n.sealed = true
	seals_total += 1
	doom = max(0, doom - 1)
	add_log("%s запечатывает врата в %s. Знак Древних (%d/6)." % [inv.name, n.name, seals_total])
	check_victory()
	return {"ok": true, "node": n.name, "seals": seals_total}

func can_seal(inv: Dictionary) -> bool:
	return nodes[inv.node].gate != null and inv.clues >= 5

func check_victory() -> void:
	if game_finished:
		return
	if seals_total >= 6:
		finish(true, "Шесть знаков Древних замкнули круг. Аркхэм спасён.")
		return
	if open_gate_nodes().is_empty():
		var trophies: int = 0
		for inv in investigators:
			trophies += inv.gate_trophies
		if trophies >= investigators.size():
			finish(true, "Все врата закрыты, а трофеев-врат хватает для победы.")
			return

# ---------------------------------------------------------------- урон и эффекты

func devour(inv: Dictionary, reason: String) -> void:
	if not inv.alive:
		return
	inv.alive = false
	inv.health_current = 0
	inv.node = ""
	inv.other_world = ""
	inv.lost = false
	add_log("%s погибает (%s)." % [inv.name, reason])
	if alive_investigators().is_empty():
		finish(false, "Все сыщики погибли. Аркхэм остался без защиты.")

func damage(inv: Dictionary, kind: String, amount: int) -> void:
	if amount <= 0 or not inv.alive:
		return
	if kind == "health":
		inv.health_current = max(0, inv.health_current - amount)
		if inv.health_current <= 0:
			devour(inv, "смертельные раны")
	else:
		inv.sanity_current = max(0, inv.sanity_current - amount)
		if inv.sanity_current <= 0:
			devour(inv, "безумие")

func heal(inv: Dictionary, kind: String, amount: int) -> void:
	if not inv.alive:
		return
	if kind == "health":
		inv.health_current = min(inv.max_health, inv.health_current + amount)
	else:
		inv.sanity_current = min(inv.max_sanity, inv.sanity_current + amount)

func alive_investigators() -> Array:
	var res: Array = []
	for inv in investigators:
		if inv.alive:
			res.append(inv)
	return res

func apply_effect(inv: Dictionary, effect: Dictionary) -> Array:
	var msgs: Array = []
	for key in effect:
		if not inv.alive:
			break
		var value = effect[key]
		match key:
			"clues":
				inv.clues = max(0, inv.clues + int(value))
				msgs.append("Улики: %+d" % int(value))
			"money":
				inv.money = max(0, inv.money + int(value))
				msgs.append("Деньги: %+d" % int(value))
			"health":
				if int(value) < 0:
					damage(inv, "health", -int(value))
					msgs.append("Здоровье: %d" % int(value))
				else:
					heal(inv, "health", int(value))
					msgs.append("Здоровье: %+d" % int(value))
			"sanity":
				if int(value) < 0:
					damage(inv, "sanity", -int(value))
					msgs.append("Рассудок: %d" % int(value))
				else:
					heal(inv, "sanity", int(value))
					msgs.append("Рассудок: %+d" % int(value))
			"terror":
				terror = min(10, terror + int(value))
				msgs.append("Ужас: %d" % terror)
			"monster":
				for i in int(value):
					var res: Dictionary = spawn_monster(inv.node, true)
					if res.ok:
						msgs.append("Появляется %s." % res.name)
			"gate":
				var res: Dictionary = open_gate(inv.node)
				if res.ok:
					msgs.append("Открываются врата в %s!" % res.world)
					if res.awakened:
						msgs.append("Древний пробуждается!")
			"item":
				var gained: Dictionary = gain_random_item(inv)
				if not gained.is_empty():
					var item_label: String = str(gained.get("name", "предмет"))
					if str(gained.get("skill", "")) != "":
						item_label += " (+%d %s)" % [int(gained.get("bonus", 0)),
							DC.SKILLS[str(gained.skill)]]
					elif str(gained.get("use", "")) != "":
						item_label += " (расходник)"
					msgs.append("Найдено: %s." % item_label)
			"nothing":
				pass
	return msgs

func gain_random_item(inv: Dictionary) -> Dictionary:
	var options: Array = []
	for item in DC.ITEMS:
		var owned: bool = false
		for own in inv.items:
			if own.id == item.id:
				owned = true
				break
		if not owned:
			options.append(item)
	if options.is_empty():
		return {}
	var item: Dictionary = options[rng.randi_range(0, options.size() - 1)].duplicate(true)
	inv.items.append(item)
	return item

# ---------------------------------------------------------------- контакты

func draw_encounter(district_id: String) -> Dictionary:
	var deck: Array = DE.for_district(district_id)
	if deck.is_empty():
		return {"title": "Тишина", "text": "Ничего не происходит.", "effect": {"nothing": true}}
	return deck[rng.randi_range(0, deck.size() - 1)].duplicate(true)

func draw_world_encounter(world_id: String) -> Dictionary:
	var deck: Array = DE.for_world(world_id)
	if deck.is_empty():
		return {"title": "Пустота", "text": "Иной мир молчит.", "effect": {"nothing": true}}
	return deck[rng.randi_range(0, deck.size() - 1)].duplicate(true)

func encounter_text(enc: Dictionary, node_id: String) -> String:
	var node_name: String = nodes[node_id].name if nodes.has(node_id) else ""
	return str(enc.text).replace("{loc}", node_name)

# ---------------------------------------------------------------- Миф

func draw_mythos() -> Dictionary:
	if mythos_deck.is_empty():
		mythos_deck = mythos_discard.duplicate(true)
		mythos_discard = []
		_shuffle(mythos_deck)
	if mythos_deck.is_empty():
		return {}
	current_mythos = mythos_deck.pop_back()
	return current_mythos

func mythos_gate_step(card: Dictionary) -> Dictionary:
	var candidates: Array = []
	for nid in unstable_nodes():
		if not nodes[nid].sealed:
			candidates.append(nid)
	if candidates.is_empty():
		return {"kind": "none", "text": "Все нестабильные локации запечатаны."}
	var nid: String = candidates[rng.randi_range(0, candidates.size() - 1)]
	var n: Dictionary = nodes[nid]
	if n.gate != null:
		var msgs: Array = monster_surge(nid)
		return {"kind": "surge", "node": n.name, "monsters": msgs,
			"text": "В %s уже открыты врата: наплыв монстров!" % n.name}
	var res: Dictionary = open_gate(nid)
	var text: String = "В %s открываются врата в %s." % [n.name, res.get("world", "?")]
	if res.get("monster", "") != "":
		text += " Из врат выходит %s." % res.monster
	if not res.get("pulled", []).is_empty():
		text += " %s затягивает в Иной мир." % ", ".join(res.pulled)
	if res.get("awakened", false):
		text += " Древний пробуждается!"
	return {"kind": "gate", "node": n.name, "gate": res.get("gate", {}),
		"world": res.get("world", ""), "monster": res.get("monster", ""),
		"pulled": res.get("pulled", []), "text": text}

func mythos_clue_step(card: Dictionary) -> Array:
	var count: int = int(card.get("clues", 0))
	var msgs: Array = []
	if count <= 0:
		return msgs
	var places: Array = []
	for nid in unstable_nodes():
		var n: Dictionary = nodes[nid]
		if n.gate == null and not n.sealed:
			places.append(nid)
	_shuffle(places)
	for i in min(count, places.size()):
		nodes[places[i]].clues += 1
		msgs.append("Улика появляется в %s." % nodes[places[i]].name)
	return msgs

func mythos_effect_step(card: Dictionary) -> Array:
	var msgs: Array = []
	var effect: Dictionary = card.get("effect", {})
	for key in effect:
		var value = effect[key]
		match key:
			"terror":
				terror = min(10, terror + int(value))
				msgs.append("Уровень ужаса: %d." % terror)
			"doom":
				doom += int(value)
				msgs.append("Безысходность: %d/%d." % [doom, int(ancient.doom)])
				if doom >= int(ancient.doom):
					awaken()
			"all_sanity":
				for inv in alive_investigators():
					damage(inv, "sanity", -int(value))
				msgs.append("Все сыщики теряют %d рассудка." % -int(value))
			"all_health":
				for inv in alive_investigators():
					damage(inv, "health", -int(value))
				msgs.append("Все сыщики теряют %d здоровья." % -int(value))
			"all_money":
				for inv in alive_investigators():
					inv.money = max(0, inv.money + int(value))
				msgs.append("Все теряют деньги.")
			"monster":
				var gates: Array = open_gate_nodes()
				if not gates.is_empty():
					var nid: String = gates[rng.randi_range(0, gates.size() - 1)]
					for i in int(value):
						var res: Dictionary = spawn_monster(nid)
						if res.ok:
							msgs.append("%s выходит из врат в %s." % [res.name, nodes[nid].name])
			"shops_close":
				terror = min(10, terror + 1)
				msgs.append("Магазины закрываются. Ужас: %d." % terror)
			"nothing":
				pass
	return msgs

# ---------------------------------------------------------------- пробуждение

func awaken() -> void:
	if final_battle or game_finished:
		return
	add_log("Древний %s пробуждается!" % ancient.name)
	if ancient.get("devour", false):
		finish(false, "%s пробудился, и мир рассыпался в прах." % ancient.name)
		return
	final_battle = true
	ancient_hp = int(ancient.doom)
	doom = int(ancient.doom)

func finish(won: bool, text: String) -> void:
	game_finished = true
	victory = won
	end_text = text
	add_log(text)

func final_battle_attack(inv: Dictionary) -> Dictionary:
	var res: Dictionary = perform_check(inv, "fight", int(ancient.combat_mod), 0, 1)
	if res.success:
		ancient_hp = max(0, ancient_hp - res.successes)
		add_log("%s наносит Древнему %d урона (%d осталось)." % [inv.name, res.successes, ancient_hp])
	if ancient_hp <= 0:
		finish(true, "%s изгнан за пределы времени и пространства!" % ancient.name)
	return res

func final_battle_retaliate(inv: Dictionary) -> Dictionary:
	var res: Dictionary = perform_check(inv, "will", 0, 0, 1)
	if not inv.alive:
		return res
	if not res.success:
		damage(inv, "sanity", int(ancient.sanity_loss))
		damage(inv, "health", int(ancient.health_loss))
		if inv.alive:
			add_log("%s не выдерживает взгляда Древнего." % inv.name)
	return res

func score() -> Dictionary:
	var base: int = int(ancient.doom) - terror
	var gates: int = 0
	var monsters: int = 0
	var alive: int = 0
	for inv in investigators:
		gates += inv.gate_trophies
		monsters += inv.monster_trophies
		if inv.alive:
			alive += 1
	var total: int = base + gates + int(monsters / 3) + alive - seals_total
	return {"base": base, "gates": gates, "monsters": monsters, "alive": alive, "total": total}

