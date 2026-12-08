class_name DataMythos
extends RefCounted

## Карты Мифа. gate — всегда случайная нестабильная локация.
## move — символы Иных миров, чьи монстры идут в этот раунд.
## effect — дополнительный эффект (terror/all_sanity/all_health/...).

const CARDS := [
	{"title": "Шёпот из-под земли", "text": "Из канализационных решёток доносится хор голосов.",
		"clues": 1, "move": ["circle", "square"], "effect": {"terror": 1}},
	{"title": "Звёзды встали не так", "text": "Созвездия сложились в знак, которого нет ни в одном атласе.",
		"clues": 2, "move": ["star", "triangle"], "effect": {"all_sanity": -1}},
	{"title": "Ночь длинных теней", "text": "Тени отделяются от людей и идут по своим делам.",
		"clues": 1, "move": ["moon", "hexagon"], "effect": {"terror": 1, "all_sanity": -1}},
	{"title": "Слухи о пропавших", "text": "Газеты пишут о семьях, исчезнувших за одну ночь.",
		"clues": 3, "move": ["circle"], "effect": {"terror": 1}},
	{"title": "Кровавая луна", "text": "Луна над Аркхэмом приобретает цвет старой раны.",
		"clues": 1, "move": ["triangle", "star", "moon"], "effect": {"all_health": -1}},
	{"title": "Дурной ветер", "text": "Ветер приносит запах моря и гниющей плоти даже в центр города.",
		"clues": 2, "move": ["square", "hexagon"], "effect": {"all_sanity": -1}},
	{"title": "Двери открываются", "text": "В городе слышен скрип тысяч петель.",
		"clues": 0, "move": ["circle", "triangle"], "effect": {"doom": 1}},
	{"title": "Проповедь в парке", "text": "На площади собирается толпа и слушает человека без лица.",
		"clues": 2, "move": ["square"], "effect": {"all_sanity": -1, "terror": 1}},
	{"title": "Торговцы уезжают", "text": "Витрины закрываются одна за другой. Город пустеет.",
		"clues": 1, "move": ["star", "moon"], "effect": {"terror": 2}},
	{"title": "Крысы бегут", "text": "Крысы покидают город, не оглядываясь.",
		"clues": 2, "move": ["hexagon", "circle"], "effect": {"terror": 1}},
	{"title": "Затмение", "text": "Солнце гаснет на несколько минут. Никто не выходит на улицу.",
		"clues": 1, "move": ["moon", "star", "triangle"], "effect": {"all_sanity": -2}},
	{"title": "Ритуал у реки", "text": "На берегу находят круг из соли и янтаря.",
		"clues": 2, "move": ["triangle"], "effect": {"monster": 1}},
	{"title": "Тишина в порту", "text": "Корабли стоят на рейде, но ни один матрос не выходит на берег.",
		"clues": 3, "move": ["square", "moon"], "effect": {"nothing": true}},
	{"title": "Зов из колодца", "text": "Из старого колодца доносится ваше собственное имя.",
		"clues": 1, "move": ["circle", "hexagon"], "effect": {"all_health": -1, "terror": 1}},
	{"title": "Маски на балу", "text": "В особняке на холме танцуют до утра в масках из чужой кожи.",
		"clues": 2, "move": ["star", "square"], "effect": {"all_money": -1}},
	{"title": "Червь в фундаменте", "text": "Дома оседают, будто под городом что-то роет ходы.",
		"clues": 1, "move": ["hexagon", "triangle", "moon"], "effect": {"terror": 1}},
]
