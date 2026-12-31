class_name Portraits
extends RefCounted
## 立绘 / 插画贴图加载：直接解码 res:// 下的 PNG，不依赖编辑器导入缓存。
## 贴图缺失时返回 null，调用方退回代码绘制的占位图形。

const HERO := {
	"adrian": "res://assets/portraits/adrian_portrait.png",
	"lia": "res://assets/portraits/lia_portrait.png",
}

const ENEMY := {
	"slime": "res://assets/enemies/slime.png",
	"wolf": "res://assets/enemies/wolf.png",
	"goblin": "res://assets/enemies/goblin.png",
	"skeleton": "res://assets/enemies/skeleton.png",
	"bat": "res://assets/enemies/bat.png",
	"dragon": "res://assets/enemies/dragon.png",
}

# 对话头像裁切：x 起点比例、y 起点比例、边长（相对原图高度）
const HERO_FACE := {
	"adrian": [0.16, 0.02, 0.42],
	"lia": [0.11, 0.02, 0.44],
}

static var _cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D"):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		# 未导入（例如刚放进来还没跑 --import）时直接解码原图
		var img := Image.new()
		if img.load(path) == OK and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex


static func hero(id: String) -> Texture2D:
	return _tex(HERO.get(id, ""))


static func enemy(shape: String) -> Texture2D:
	return _tex(ENEMY.get(shape, ""))


static func backdrop(map_id: String) -> Texture2D:
	return _tex("res://assets/backgrounds/bg_%s.png" % map_id)


static func cg(name: String) -> Texture2D:
	return _tex("res://assets/cg/%s.png" % name)


static func hero_face(id: String) -> Texture2D:
	var key := "face:" + id
	if _cache.has(key):
		return _cache[key]
	var base := hero(id)
	if base == null:
		return null
	var h := float(base.get_height())
	var w := float(base.get_width())
	var c: Array = HERO_FACE.get(id, [0.0, 0.0, 1.0])
	var at := AtlasTexture.new()
	at.atlas = base
	at.region = Rect2(w * float(c[0]), h * float(c[1]), h * float(c[2]), h * float(c[2]))
	_cache[key] = at
	return at
