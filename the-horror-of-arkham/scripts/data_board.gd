class_name DataBoard
extends RefCounted

## Поле Аркхэма: 9 районов, у каждой локации свой id.
## Уличная зона района создаётся автоматически (street_<district>).
## unstable — нестабильная локация: только в ней открываются врата.
## shop — магазин (закрывается при высоком уровне ужаса).
## special — особое место (heal/sanity/clue/ally) для контактов.

const DISTRICTS := [
	{
		"id": "northside", "name": "Нортсайд",
		"locations": [
			{"id": "train_station", "name": "Ж/д вокзал", "unstable": true},
			{"id": "newspaper", "name": "Редакция газеты"},
			{"id": "curiosite", "name": "Лавка древностей", "shop": true},
		],
	},
	{
		"id": "uptown", "name": "Аптаун",
		"locations": [
			{"id": "ma_boarding", "name": "Комнаты Ма", "special": "ally"},
			{"id": "hospital", "name": "Больница Св. Марии", "special": "heal"},
		],
	},
	{
		"id": "miskatonic", "name": "Университет Мискатоник",
		"locations": [
			{"id": "administration", "name": "Администрация", "unstable": true},
			{"id": "library", "name": "Библиотека", "special": "clue"},
			{"id": "science", "name": "Дом науки", "unstable": true},
		],
	},
	{
		"id": "downtown", "name": "Даунтаун",
		"locations": [
			{"id": "asylum", "name": "Лечебница Аркхэма", "special": "sanity"},
			{"id": "independence", "name": "Площадь Независимости", "unstable": true},
		],
	},
	{
		"id": "easttown", "name": "Исттаун",
		"locations": [
			{"id": "police", "name": "Полицейский участок"},
			{"id": "silver_lodge", "name": "Ложа Серебряных Сумерек", "unstable": true},
		],
	},
	{
		"id": "merchant", "name": "Торговый квартал",
		"locations": [
			{"id": "general_store", "name": "Универмаг", "shop": true},
			{"id": "ye_olde", "name": "Ye Olde Magick Shoppe", "shop": true},
			{"id": "unvisited_isle", "name": "Непосещаемый остров", "unstable": true},
		],
	},
	{
		"id": "rivertown", "name": "Ривертаун",
		"locations": [
			{"id": "graveyard", "name": "Кладбище", "unstable": true},
			{"id": "black_cave", "name": "Чёрная пещера", "unstable": true},
			{"id": "hibbs", "name": "Трактир Хибба"},
		],
	},
	{
		"id": "frenchhill", "name": "Френч-Хилл",
		"locations": [
			{"id": "woods", "name": "Леса", "unstable": true},
			{"id": "old_mansion", "name": "Старый особняк", "unstable": true},
		],
	},
	{
		"id": "southside", "name": "Саутсайд",
		"locations": [
			{"id": "historical", "name": "Историческое общество", "unstable": true},
			{"id": "south_church", "name": "Южная церковь", "special": "sanity"},
			{"id": "velmas", "name": "Закусочная Велмы", "special": "heal"},
		],
	},
]

## Раскладка районов на поле (колонка, строка) в сетке 3x3.
const LAYOUT := {
	"northside": Vector2i(0, 0),
	"uptown": Vector2i(1, 0),
	"miskatonic": Vector2i(2, 0),
	"easttown": Vector2i(0, 1),
	"downtown": Vector2i(1, 1),
	"frenchhill": Vector2i(2, 1),
	"merchant": Vector2i(0, 2),
	"rivertown": Vector2i(1, 2),
	"southside": Vector2i(2, 2),
}

## Иные миры: две зоны и цвета контактов.
const WORLDS := [
	{"id": "dreamlands", "name": "Страна снов", "colors": ["blue", "yellow"],
		"zones": ["Побережье сна", "Запретный город"]},
	{"id": "great_race", "name": "Город великой расы", "colors": ["yellow", "green"],
		"zones": ["Библиотека знаний", "Машины времени"]},
	{"id": "yuggoth", "name": "Юггот", "colors": ["red", "blue"],
		"zones": ["Тёмные туннели", "Грибные сады"]},
	{"id": "rlyeh", "name": "Р'льех", "colors": ["green", "red"],
		"zones": ["Затонувший город", "Трон Ктулху"]},
	{"id": "abyss", "name": "Бездна", "colors": ["blue", "green"],
		"zones": ["Бесконечные ступени", "Двор Ньярлатотепа"]},
	{"id": "leng", "name": "Плато Лэнг", "colors": ["yellow", "red"],
		"zones": ["Ледяная пустошь", "Монастырь"]},
	{"id": "elder_things", "name": "Город Старших", "colors": ["blue", "green"],
		"zones": ["Лаборатории", "Геометрические залы"]},
	{"id": "kadath", "name": "Кадат", "colors": ["red", "yellow"],
		"zones": ["Ступени к Кадату", "Дворец"]},
]

## Жетоны врат. modifier — модификатор проверки при закрытии.
const GATES := [
	{"world": "dreamlands", "modifier": -1},
	{"world": "great_race", "modifier": -2},
	{"world": "yuggoth", "modifier": -1},
	{"world": "rlyeh", "modifier": -3},
	{"world": "abyss", "modifier": -2},
	{"world": "leng", "modifier": -1},
	{"world": "elder_things", "modifier": -2},
	{"world": "kadath", "modifier": -3},
]

const COLOR_NAMES := {
	"red": "красный",
	"blue": "синий",
	"green": "зелёный",
	"yellow": "жёлтый",
}

static func world_by_id(world_id: String) -> Dictionary:
	for w in WORLDS:
		if w.id == world_id:
			return w
	return {}
