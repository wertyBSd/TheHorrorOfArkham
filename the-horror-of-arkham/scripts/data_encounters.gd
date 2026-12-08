class_name DataEncounters
extends RefCounted

## Контакты в Аркхэме по районам. {loc} заменяется на название локации.
## Чек: skill + mod; success/fail — эффекты (см. GameState.apply_effect).
## У записи без "skill" эффект применяется сразу.

const ARKHAM := {
	"northside": [
		{"title": "Ночной поезд", "text": "В {loc} вы замечаете подозрительный багаж. Внутри что-то шевелится.",
			"skill": "luck", "mod": -1, "success": {"clues": 1}, "fail": {"monster": 1}},
		{"title": "Свежий выпуск", "text": "Редактор газеты показывает вам фотографию, которую так и не решился напечатать.",
			"skill": "lore", "mod": 0, "success": {"clues": 1, "money": 1}, "fail": {"sanity": -1}},
		{"title": "Пыльные полки", "text": "Хозяин лавки древностей предлагает странный предмет почти даром.",
			"skill": "lore", "mod": -1, "success": {"item": true}, "fail": {"money": -1}},
	],
	"uptown": [
		{"title": "Комната наверху", "text": "В {loc} ночью слышны шаги. Никто не спускается к завтраку.",
			"skill": "will", "mod": -1, "success": {"sanity": 1}, "fail": {"sanity": -2}},
		{"title": "Дежурная сестра", "text": "Сестра просит помочь успокоить пациента, который видел 'то, что живёт в стенах'.",
			"skill": "will", "mod": 0, "success": {"sanity": 2}, "fail": {"health": -1}},
		{"title": "Случайный прохожий", "text": "На улице к вам пристаёт человек в мокром пальто и бормочет предупреждение.",
			"skill": "luck", "mod": 0, "success": {"clues": 1}, "fail": {"nothing": true}},
	],
	"miskatonic": [
		{"title": "Запретный фонд", "text": "В библиотеке вы находите книгу, которую не выдавали уже сто лет.",
			"skill": "lore", "mod": -1, "success": {"clues": 2}, "fail": {"sanity": -1}},
		{"title": "Эксперимент", "text": "В лаборатории гудит аппарат, собранный по чертежам, которых не должно существовать.",
			"skill": "lore", "mod": -2, "success": {"item": true, "clues": 1}, "fail": {"health": -2}},
		{"title": "Декан нервничает", "text": "Администрация просит вас не задавать вопросов о пропавших студентах.",
			"skill": "will", "mod": 0, "success": {"money": 1}, "fail": {"sanity": -1}},
	],
	"downtown": [
		{"title": "Тихий пациент", "text": "Пациент лечебницы рисует одно и то же лицо на всех стенах.",
			"skill": "will", "mod": -1, "success": {"sanity": 1, "clues": 1}, "fail": {"sanity": -2}},
		{"title": "Митинг на площади", "text": "Проповедник кричит о конце времён. Толпа слушает слишком внимательно.",
			"skill": "will", "mod": 0, "success": {"nothing": true}, "fail": {"sanity": -1}},
		{"title": "Городской архив", "text": "В подшивках вы находите заметку о вратах, которые открылись здесь пятьдесят лет назад.",
			"skill": "lore", "mod": 0, "success": {"clues": 1}, "fail": {"nothing": true}},
	],
	"easttown": [
		{"title": "Ночной допрос", "text": "Полицейский показывает вам дело о людях, исчезнувших в одном и том же доме.",
			"skill": "luck", "mod": -1, "success": {"clues": 1, "money": 1}, "fail": {"nothing": true}},
		{"title": "Ложа", "text": "В {loc} вас приглашают на закрытое собрание. Свечи горят слишком ровно.",
			"skill": "will", "mod": -2, "success": {"money": 2}, "fail": {"sanity": -2, "monster": 1}},
		{"title": "Патруль", "text": "Патрульный просит помочь осмотреть заброшенный склад.",
			"skill": "fight", "mod": 0, "success": {"clues": 1}, "fail": {"health": -1}},
	],
	"merchant": [
		{"title": "Товар из-за грани", "text": "В универмаге продаётся вещь, которой не место в этом мире.",
			"skill": "lore", "mod": -1, "success": {"item": true}, "fail": {"sanity": -1}},
		{"title": "Сделка с незнакомцем", "text": "Человек в цилиндре предлагает обмен: тайна за тайну.",
			"skill": "luck", "mod": 0, "success": {"clues": 1, "money": 2}, "fail": {"money": -2}},
		{"title": "Остров", "text": "Лодочник отказывается плыть на остров, но берёт плату за молчание.",
			"skill": "luck", "mod": -2, "success": {"clues": 2}, "fail": {"health": -1, "sanity": -1}},
	],
	"rivertown": [
		{"title": "Могилы разрыты", "text": "На кладбище свежие следы ведут к одной из могил. Изнутри.",
			"skill": "will", "mod": -1, "success": {"clues": 1}, "fail": {"monster": 1}},
		{"title": "Эхо в пещере", "text": "Из чёрной пещеры доносится ритмичный стук, будто бьётся огромное сердце.",
			"skill": "lore", "mod": -1, "success": {"clues": 2}, "fail": {"health": -2}},
		{"title": "Трактир", "text": "Завсегдатаи рассказывают о человеке, который вернулся из ниоткуда и не стареет.",
			"skill": "will", "mod": 0, "success": {"money": 2}, "fail": {"sanity": -1}},
	],
	"frenchhill": [
		{"title": "Лесная тропа", "text": "Деревья в {loc} растут слишком правильно, будто по чертежу.",
			"skill": "sneak", "mod": -1, "success": {"clues": 1}, "fail": {"health": -1}},
		{"title": "Заброшенный дом", "text": "В особняке пахнет морем, хотя до берега много миль.",
			"skill": "luck", "mod": -1, "success": {"item": true, "clues": 1}, "fail": {"sanity": -2}},
		{"title": "Огни между деревьев", "text": "Кто-то водит хоровод вокруг старого камня и приглашает вас присоединиться.",
			"skill": "will", "mod": -2, "success": {"sanity": 1}, "fail": {"sanity": -2, "monster": 1}},
	],
	"southside": [
		{"title": "Историческое общество", "text": "Хранитель показывает журнал, где ваше имя уже вписано. Датой раньше.",
			"skill": "lore", "mod": -1, "success": {"clues": 2}, "fail": {"sanity": -2}},
		{"title": "Южная церковь", "text": "Пастор просит помочь с обрядом, который никогда не упоминается в библии.",
			"skill": "will", "mod": 0, "success": {"sanity": 2}, "fail": {"sanity": -1}},
		{"title": "Поздний ужин", "text": "В закусочной Велмы вас угощают бесплатно, но просят не смотреть в окно.",
			"skill": "luck", "mod": 0, "success": {"health": 2}, "fail": {"health": -1}},
	],
}

const OTHER_WORLD := {
	"dreamlands": [
		{"title": "Запретный город", "text": "Вы идёте по улицам, где дома сложены из чужой памяти.",
			"skill": "lore", "mod": -1, "success": {"clues": 1}, "fail": {"sanity": -2}},
		{"title": "Сделка со сновидцем", "text": "Существо предлагает провести вас кратчайшей дорогой.",
			"skill": "will", "mod": -1, "success": {"money": 2, "clues": 1}, "fail": {"sanity": -1}},
	],
	"great_race": [
		{"title": "Машина времени", "text": "Стеклянные цилиндры показывают ваше будущее. В нём нет вас.",
			"skill": "lore", "mod": -1, "success": {"clues": 2}, "fail": {"sanity": -2}},
		{"title": "Библиотека знаний", "text": "Разумные грибы шепчут ответы на вопросы, которые вы ещё не задали.",
			"skill": "luck", "mod": -1, "success": {"clues": 1, "item": true}, "fail": {"nothing": true}},
	],
	"yuggoth": [
		{"title": "Грибные сады", "text": "Туннели дышат. Стены покрыты влажной испариной.",
			"skill": "sneak", "mod": -1, "success": {"clues": 1}, "fail": {"health": -2}},
		{"title": "Контейнеры", "text": "В цилиндрах хранятся мозги в растворе. Один из них смотрит на вас.",
			"skill": "lore", "mod": -2, "success": {"clues": 2}, "fail": {"sanity": -2}},
	],
	"rlyeh": [
		{"title": "Затонувший город", "text": "Геометрия здесь невозможна, но вы всё равно идёте вперёд.",
			"skill": "will", "mod": -2, "success": {"clues": 1}, "fail": {"sanity": -3}},
		{"title": "Трон", "text": "Огромная тень шевелится во сне. Один глаз приоткрывается.",
			"skill": "luck", "mod": -2, "success": {"clues": 2}, "fail": {"health": -2, "sanity": -2}},
	],
	"abyss": [
		{"title": "Бесконечные ступени", "text": "Каждый шаг уводит вниз, но лестница не кончается.",
			"skill": "sneak", "mod": -1, "success": {"clues": 1}, "fail": {"health": -2}},
		{"title": "Двор", "text": "Смеющийся бог в маске предлагает вам роль в своей пьесе.",
			"skill": "will", "mod": -2, "success": {"clues": 2, "money": 2}, "fail": {"sanity": -2, "monster": 1}},
	],
	"leng": [
		{"title": "Ледяная пустошь", "text": "Холод проникает в мысли. Вдалеке воют собаки без хозяев.",
			"skill": "will", "mod": -1, "success": {"clues": 1}, "fail": {"health": -2}},
		{"title": "Монастырь", "text": "Монахи-полулюди предлагают остаться навсегда. Всего на одну ночь.",
			"skill": "lore", "mod": -1, "success": {"clues": 2}, "fail": {"sanity": -2}},
	],
	"elder_things": [
		{"title": "Геометрические залы", "text": "Стены поворачиваются, открывая дорогу, которой не было.",
			"skill": "luck", "mod": -1, "success": {"clues": 1}, "fail": {"health": -1}},
		{"title": "Лаборатории", "text": "Биологические машины всё ещё работают. Одна из них смотрит на вас.",
			"skill": "lore", "mod": -2, "success": {"item": true, "clues": 1}, "fail": {"sanity": -2}},
	],
	"kadath": [
		{"title": "Ступени", "text": "Подъём отнимает больше сил, чем должен.",
			"skill": "fight", "mod": -1, "success": {"clues": 1}, "fail": {"health": -2}},
		{"title": "Дворец", "text": "Хозяин дворца задаёт загадку, ответ на которую знает только безумец.",
			"skill": "lore", "mod": -2, "success": {"clues": 2}, "fail": {"sanity": -3}},
	],
}

static func for_district(district_id: String) -> Array:
	return ARKHAM.get(district_id, [])

static func for_world(world_id: String) -> Array:
	return OTHER_WORLD.get(world_id, [])
