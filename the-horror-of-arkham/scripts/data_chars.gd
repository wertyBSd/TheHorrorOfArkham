class_name DataChars
extends RefCounted

const SKILLS := {
	"speed": "Скорость",
	"sneak": "Скрытность",
	"fight": "Бой",
	"will": "Воля",
	"lore": "Знание",
	"luck": "Удача",
}

## Пары навыков: сумма значений в паре постоянна, ползунки ходят друг
## против друга. В данных сыщика "pairs" задаёт сумму каждой пары.
const PAIRS := [
	["speed", "sneak"],
	["fight", "will"],
	["lore", "luck"],
]

const ITEMS := [
	{"id": "dictionary", "name": "Толстый словарь", "type": "tool",
		"skill": "lore", "bonus": 1, "price": 2,
		"desc": "Справочник по мифам и древностям. Пассивно: +1 к Знанию."},
	{"id": "lamp", "name": "Керосиновая лампа", "type": "tool",
		"skill": "lore", "bonus": 1, "price": 2,
		"desc": "Свет в тёмных архивах. Пассивно: +1 к Знанию."},
	{"id": "pistol", "name": "Револьвер", "type": "weapon",
		"skill": "fight", "bonus": 1, "price": 3,
		"desc": "Надёжное оружие детектива. Пассивно: +1 к Бою."},
	{"id": "pipe", "name": "Обрезок трубы", "type": "weapon",
		"skill": "fight", "bonus": 1, "price": 2,
		"desc": "Тяжёлая железка. Пассивно: +1 к Бою."},
	{"id": "badge", "name": "Полицейский жетон", "type": "tool",
		"skill": "will", "bonus": 1, "price": 2,
		"desc": "Власть закона придаёт уверенности. Пассивно: +1 к Воле."},
	{"id": "medkit", "name": "Аптечка", "type": "consumable",
		"use": "heal", "value": 2, "price": 2,
		"desc": "Использовать: восстановить 2 здоровья."},
	{"id": "map", "name": "Старая карта", "type": "tool",
		"skill": "luck", "bonus": 1, "price": 2,
		"desc": "Тайные тропы Аркхэма. Пассивно: +1 к Удаче."},
	{"id": "charm", "name": "Костяной амулет", "type": "tool",
		"skill": "luck", "bonus": 1, "price": 2,
		"desc": "Заряжен на удачу. Пассивно: +1 к Удаче."},
	{"id": "boots", "name": "Крепкие ботинки", "type": "tool",
		"skill": "speed", "bonus": 1, "price": 2,
		"desc": "Можно долго идти без отдыха. Пассивно: +1 к Скорости."},
	{"id": "cloak", "name": "Тёмный плащ", "type": "tool",
		"skill": "sneak", "bonus": 1, "price": 2,
		"desc": "Скрывает от чужих глаз. Пассивно: +1 к Скрытности."},
	{"id": "tonic", "name": "Успокоительная настойка", "type": "consumable",
		"use": "sanity", "value": 2, "price": 2,
		"desc": "Использовать: восстановить 2 рассудка."},
	{"id": "whiskey", "name": "Фляга виски", "type": "consumable",
		"use": "restore", "value": 1, "price": 2,
		"desc": "Использовать: +1 здоровья и +1 рассудка."},
	{"id": "knife", "name": "Охотничий нож", "type": "weapon",
		"skill": "fight", "bonus": 1, "price": 2,
		"desc": "Острый и тихий. Пассивно: +1 к Бою."},
	{"id": "tome", "name": "Запретный том", "type": "tool",
		"skill": "lore", "bonus": 1, "price": 3,
		"desc": "Знания, за которые платят рассудком. Пассивно: +1 к Знанию."},
]

const INVESTIGATORS := [
	{
		"id": "amanda", "code": "А", "color": "#7fc8a9",
		"name": "Аманда Шарп", "title": "Студентка",
		"health": 5, "sanity": 5, "focus": 3, "money": 3,
		"skills": {"speed": 2, "sneak": 3, "fight": 1, "will": 3, "lore": 4, "luck": 2},
		"pairs": {"speed": 5, "fight": 4, "lore": 6},
		"start": "library", "items": ["dictionary"],
	},
	{
		"id": "harvey", "code": "Х", "color": "#b39ddb",
		"name": "Харви Уолтерс", "title": "Профессор",
		"health": 4, "sanity": 6, "focus": 3, "money": 3,
		"skills": {"speed": 1, "sneak": 3, "fight": 1, "will": 3, "lore": 5, "luck": 1},
		"pairs": {"speed": 4, "fight": 4, "lore": 6},
		"start": "administration", "items": ["lamp"],
	},
	{
		"id": "joe", "code": "Д", "color": "#f0b46b",
		"name": "Джо Даймонд", "title": "Частный детектив",
		"health": 7, "sanity": 4, "focus": 2, "money": 4,
		"skills": {"speed": 3, "sneak": 1, "fight": 4, "will": 2, "lore": 2, "luck": 2},
		"pairs": {"speed": 4, "fight": 6, "lore": 4},
		"start": "police", "items": ["pistol", "badge"],
	},
	{
		"id": "pete", "code": "П", "color": "#e08a7a",
		"name": "Пит «Мусорщик»", "title": "Бродяга",
		"health": 6, "sanity": 4, "focus": 2, "money": 2,
		"skills": {"speed": 3, "sneak": 2, "fight": 3, "will": 2, "lore": 1, "luck": 3},
		"pairs": {"speed": 5, "fight": 5, "lore": 4},
		"start": "hibbs", "items": ["pipe"],
	},
	{
		"id": "monterey", "code": "М", "color": "#89c2e8",
		"name": "Монтерей Джек", "title": "Археолог",
		"health": 6, "sanity": 5, "focus": 2, "money": 3,
		"skills": {"speed": 2, "sneak": 3, "fight": 2, "will": 3, "lore": 3, "luck": 3},
		"pairs": {"speed": 5, "fight": 5, "lore": 6},
		"start": "woods", "items": ["map"],
	},
	{
		"id": "mary", "code": "С", "color": "#f2d7a0",
		"name": "Сестра Мэри", "title": "Медсестра",
		"health": 5, "sanity": 7, "focus": 3, "money": 2,
		"skills": {"speed": 2, "sneak": 2, "fight": 1, "will": 4, "lore": 2, "luck": 3},
		"pairs": {"speed": 4, "fight": 5, "lore": 5},
		"start": "hospital", "items": ["medkit"],
	},
]

## Древние. doom — длина трека безысходности (она же запас сил в финальной
## битве). combat_mod — модификатор проверки Боя сыщика по Древнему.
const ANCIENTS := [
	{
		"id": "azathoth", "name": "Азатот", "doom": 14,
		"combat_mod": -6, "sanity_loss": 4, "health_loss": 4, "devour": true,
		"text": "Слепой безумный бог. Если он проснётся — игра сразу проиграна.",
	},
	{
		"id": "cthulhu", "name": "Ктулху", "doom": 11,
		"combat_mod": -4, "sanity_loss": 2, "health_loss": 2, "devour": false,
		"text": "Владыка Р'льеха. Его пробуждение сводит с ума целые города.",
	},
	{
		"id": "yig", "name": "Йиг", "doom": 10,
		"combat_mod": -2, "sanity_loss": 1, "health_loss": 2, "devour": false,
		"text": "Змеиный отец. Партия с ним самая короткая.",
	},
	{
		"id": "shub", "name": "Шуб-Ниггурат", "doom": 11,
		"combat_mod": -3, "sanity_loss": 2, "health_loss": 1, "devour": false,
		"text": "Тысяча отродий плодится в её чреве.",
	},
	{
		"id": "nyarlathotep", "name": "Ньярлатотеп", "doom": 11,
		"combat_mod": -4, "sanity_loss": 3, "health_loss": 1, "devour": false,
		"text": "Ползучий хаос. Сто тысяч масок и ни одного лица.",
	},
]

## Монстры. move: normal/static/fast/unique/flying.
## combat, horror — модификаторы проверок Боя и Воли (отрицательные).
## toughness — сколько успехов нужно, чтобы убить.
const MONSTERS := [
	{"id": "ghoul", "name": "Гуль", "move": "normal", "symbol": "circle",
		"combat": -1, "damage": 1, "horror": -1, "horror_damage": 1, "toughness": 1, "awareness": 0},
	{"id": "cultist", "name": "Культист", "move": "normal", "symbol": "square",
		"combat": 0, "damage": 1, "horror": -1, "horror_damage": 1, "toughness": 1, "awareness": 0},
	{"id": "dark_young", "name": "Тёмная молодь", "move": "static", "symbol": "hexagon",
		"combat": 0, "damage": 1, "horror": 0, "horror_damage": 0, "toughness": 1, "awareness": 1},
	{"id": "byakhee", "name": "Байт", "move": "fast", "symbol": "triangle",
		"combat": -1, "damage": 2, "horror": -2, "horror_damage": 2, "toughness": 1, "awareness": 0},
	{"id": "shoggoth", "name": "Шоггот", "move": "normal", "symbol": "triangle",
		"combat": -2, "damage": 2, "horror": -2, "horror_damage": 2, "toughness": 2, "awareness": -1},
	{"id": "hound", "name": "Пёс Тиндалоса", "move": "unique", "symbol": "star",
		"combat": -1, "damage": 1, "horror": -1, "horror_damage": 1, "toughness": 1, "awareness": 0},
	{"id": "migo", "name": "Ми-го", "move": "flying", "symbol": "moon",
		"combat": -2, "damage": 2, "horror": -1, "horror_damage": 2, "toughness": 1, "awareness": 0},
	{"id": "nightgaunt", "name": "Ночной призрак", "move": "flying", "symbol": "moon",
		"combat": -3, "damage": 2, "horror": -2, "horror_damage": 3, "toughness": 2, "awareness": 0},
	{"id": "dhole", "name": "Дхоул", "move": "normal", "symbol": "square",
		"combat": -2, "damage": 2, "horror": -1, "horror_damage": 2, "toughness": 2, "awareness": 0},
	{"id": "vampire", "name": "Вампир", "move": "normal", "symbol": "star",
		"combat": -2, "damage": 2, "horror": -1, "horror_damage": 2, "toughness": 2, "awareness": 0},
	{"id": "deep_one", "name": "Глубинный", "move": "normal", "symbol": "triangle",
		"combat": -3, "damage": 3, "horror": -2, "horror_damage": 2, "toughness": 2, "awareness": 0},
	{"id": "spawn", "name": "Старшее порождение", "move": "normal", "symbol": "hexagon",
		"combat": -2, "damage": 3, "horror": -3, "horror_damage": 3, "toughness": 3, "awareness": -1},
	{"id": "ghost", "name": "Призрак", "move": "flying", "symbol": "circle",
		"combat": -3, "damage": 2, "horror": -2, "horror_damage": 2, "toughness": 1, "awareness": 0},
	{"id": "crawler", "name": "Слепой ползун", "move": "normal", "symbol": "star",
		"combat": -2, "damage": 1, "horror": -1, "horror_damage": 2, "toughness": 2, "awareness": 0},
]

static func item_by_id(item_id: String) -> Dictionary:
	for item in ITEMS:
		if item.id == item_id:
			return item.duplicate(true)
	return {}

static func investigator_by_id(inv_id: String) -> Dictionary:
	for inv in INVESTIGATORS:
		if inv.id == inv_id:
			return inv.duplicate(true)
	return {}

static func ancient_by_id(ancient_id: String) -> Dictionary:
	for a in ANCIENTS:
		if a.id == ancient_id:
			return a.duplicate(true)
	return {}

static func monster_by_id(monster_id: String) -> Dictionary:
	for m in MONSTERS:
		if m.id == monster_id:
			return m.duplicate(true)
	return {}
