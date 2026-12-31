class_name MapView
extends Node2D
## 顶视角瓦片地图：静态地面层 + 动态对象层（NPC、敌人棋子、宝箱、传送门、主角）。
## 交互通过 action 信号交给 main 处理。

signal action(kind: String, data: Dictionary)

const OFFSET := Vector2(64, 72)


class GroundLayer:
	extends Node2D
	var tiles: Array = []
	var theme: String = "field"

	func _draw() -> void:
		MapArt.draw_ground(self, tiles, theme)


var font: Font
var party: Party
var map_id: String = ""
var theme: String = "field"
var tiles: Array = []
var objects: Array = []
var player_pos: Vector2i = Vector2i(11, 5)
var player_px: Vector2 = Vector2.ZERO
var facing: Vector2i = Vector2i(0, 1)
var moving: bool = false
var input_enabled: bool = true

var _ground: GroundLayer
var _anim_time: float = 0.0
var _idle_acc: float = 0.0
var _move_tween: Tween


func _ready() -> void:
	if _ground == null:
		_ground = GroundLayer.new()
		_ground.name = "Ground"
		_ground.z_index = -1          # 地面层在对象/主角之下
		add_child(_ground)
		move_child(_ground, 0)


func load_map(id: String, at: Vector2i) -> void:
	map_id = id
	theme = id if id in ["village", "field", "cave"] else "field"
	var m: Dictionary = GameData.MAPS[id]
	tiles = m["tiles"]
	objects = m["objects"]
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	player_pos = _safe_pos(at)
	player_px = cell_center(player_pos)
	facing = Vector2i(0, 1)
	moving = false
	if _ground == null:
		_ready()
	_ground.tiles = tiles
	_ground.theme = theme
	_ground.queue_redraw()
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _safe_pos(at: Vector2i) -> Vector2i:
	## 出生点若不可通行（异常存档或地图改动），回退到最近的可行走格，避免卡在墙里
	if _walkable(at):
		return at
	if _walkable(Vector2i(11, 5)):
		return Vector2i(11, 5)
	for y in GameData.MAP_H:
		for x in GameData.MAP_W:
			if _walkable(Vector2i(x, y)):
				return Vector2i(x, y)
	return at


func _walkable(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= GameData.MAP_W or c.y >= GameData.MAP_H:
		return false
	var ch: String = tiles[c.y][c.x]
	return ch != "#" and ch != "T" and ch != "~" and ch != "H"


func cell_center(c: Vector2i) -> Vector2:
	return OFFSET + Vector2(c.x * GameData.TILE + GameData.TILE * 0.5, c.y * GameData.TILE + GameData.TILE * 0.5)


func _process(delta: float) -> void:
	_anim_time += delta
	_idle_acc += delta
	# 行走时每帧刷新；静止时约 9fps 只重绘动态层，让待机动作、余烬微光轻轻呼吸
	if moving or _idle_acc >= 0.11:
		_idle_acc = 0.0
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or moving:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var dir := Vector2i.ZERO
		match event.keycode:
			KEY_UP, KEY_W:
				dir = Vector2i(0, -1)
			KEY_DOWN, KEY_S:
				dir = Vector2i(0, 1)
			KEY_LEFT, KEY_A:
				dir = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D:
				dir = Vector2i(1, 0)
		if dir != Vector2i.ZERO:
			_try_move(dir)


func _try_move(dir: Vector2i) -> void:
	if moving:
		return
	if dir != facing:
		facing = dir
		queue_redraw()
	var target := player_pos + dir
	if target.x < 0 or target.y < 0 or target.x >= GameData.MAP_W or target.y >= GameData.MAP_H:
		return
	var ch: String = tiles[target.y][target.x]
	if ch == "#" or ch == "T" or ch == "~" or ch == "H":
		return
	var obj := object_at(target)
	if not obj.is_empty():
		match obj["type"]:
			"npc":
				action.emit("npc", obj)
				return
			"chest":
				if party.flags.get(obj["flag"], false):
					action.emit("message", {"text": "宝箱已经空了。"})
				else:
					action.emit("chest", obj)
				return
			"enemy":
				if not party.flags.get(obj["flag"], false):
					action.emit("battle", obj)
					return
			"portal":
				_move_to(target, true)
				return
	_move_to(target, false)


func object_at(c: Vector2i) -> Dictionary:
	for o in objects:
		if int(o["x"]) == c.x and int(o["y"]) == c.y:
			return o
	return {}


func _move_to(target: Vector2i, then_portal: bool) -> void:
	player_pos = target
	moving = true
	_move_tween = create_tween()
	_move_tween.tween_method(_set_player_px, player_px, cell_center(target), 0.1)
	await _move_tween.finished
	moving = false
	queue_redraw()
	if then_portal:
		var obj := object_at(target)
		if not obj.is_empty():
			action.emit("portal", obj)


func _set_player_px(v: Vector2) -> void:
	player_px = v
	queue_redraw()


# ------------------------------------------------------------------ 动态层绘制

func _draw() -> void:
	# 对象与主角按纵向位置排序，走到 NPC / 怪物身后时自然被遮挡
	var items: Array = []
	for o in objects:
		if o["type"] == "enemy" and party.flags.get(o["flag"], false):
			continue
		items.append({"y": float(int(o["y"])), "obj": o})
	items.append({"y": float(player_pos.y) + 0.01, "obj": null})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for it in items:
		if it["obj"] == null:
			MapArt.draw_hero(self, player_px, facing, _anim_time, moving)
		else:
			MapArt.draw_object(self, it["obj"], party.flags, _anim_time, font)
