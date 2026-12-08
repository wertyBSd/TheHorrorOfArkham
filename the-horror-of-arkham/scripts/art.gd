class_name Art
extends RefCounted

## Загрузка необязательной графики. Если файла нет — возвращается null,
## и интерфейс работает как раньше (без картинки).
##
## PNG читается напрямую через Image, поэтому картинку можно просто положить
## в assets/art/ и запустить игру без открытия редактора Godot.

const ROOT := "res://assets/art/"

static var _cache: Dictionary = {}

static func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex

static func menu_bg() -> Texture2D:
	return _load(ROOT + "ui/menu_bg.png")

static func portrait(inv_id: String) -> Texture2D:
	return _load(ROOT + "portraits/" + inv_id + ".png")

static func ancient(ancient_id: String) -> Texture2D:
	return _load(ROOT + "ancients/" + ancient_id + ".png")

static func monster(monster_id: String) -> Texture2D:
	return _load(ROOT + "monsters/" + monster_id + ".png")

static func world(world_id: String) -> Texture2D:
	return _load(ROOT + "worlds/" + world_id + ".png")

static func location(location_id: String) -> Texture2D:
	return _load(ROOT + "locations/" + location_id + ".png")
