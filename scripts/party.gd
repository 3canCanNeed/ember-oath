class_name Party
extends RefCounted
## 队伍状态：角色成长、背包、金币、剧情标记、地图位置与存档。

const SAVE_PATH := "user://save.json"

var members: Array = []
var gold: int = 0
var items: Dictionary = {}
var flags: Dictionary = {}
var map_id: String = "village"
var pos: Vector2i = Vector2i(11, 5)


func _init() -> void:
	reset()


func reset() -> void:
	members.clear()
	members.append(make_member("adrian"))
	members.append(make_member("lia"))
	gold = 30
	items = {"potion": 3, "ether": 1}
	flags = {}
	map_id = "village"
	pos = Vector2i(11, 5)


func make_member(id: String) -> Dictionary:
	var h: Dictionary = GameData.HEROES[id]
	var m := {
		"id": id,
		"name": h["name"],
		"title": h["title"],
		"color": h["color"],
		"level": 1,
		"exp": 0,
		"hp": 0,
		"max_hp": 0,
		"mp": 0,
		"max_mp": 0,
		"atk": 0,
		"def": 0,
		"mag": 0,
		"res": 0,
		"spd": 0,
	}
	recalc(m)
	m["hp"] = m["max_hp"]
	m["mp"] = m["max_mp"]
	return m


func recalc(m: Dictionary) -> void:
	var h: Dictionary = GameData.HEROES[m["id"]]
	var lv: int = int(m["level"]) - 1
	m["max_hp"] = int(h["base"]["hp"]) + int(h["growth"]["hp"]) * lv
	m["max_mp"] = int(h["base"]["mp"]) + int(h["growth"]["mp"]) * lv
	m["atk"] = int(h["base"]["atk"]) + int(h["growth"]["atk"]) * lv
	m["def"] = int(h["base"]["def"]) + int(h["growth"]["def"]) * lv
	m["mag"] = int(h["base"]["mag"]) + int(h["growth"]["mag"]) * lv
	m["res"] = int(h["base"]["res"]) + int(h["growth"]["res"]) * lv
	m["spd"] = int(h["base"]["spd"]) + int(h["growth"]["spd"]) * lv


func exp_to_next(level: int) -> int:
	return 15 + level * 10


func skills_of(m: Dictionary) -> Array:
	var out: Array = []
	for s in GameData.HEROES[m["id"]]["skills"]:
		if int(s["lv"]) <= int(m["level"]):
			out.append(s["id"])
	return out


func gain_exp(amount: int) -> Array:
	var msgs: Array = []
	for m in members:
		m["exp"] = int(m["exp"]) + amount
		while int(m["exp"]) >= exp_to_next(int(m["level"])):
			m["exp"] = int(m["exp"]) - exp_to_next(int(m["level"]))
			m["level"] = int(m["level"]) + 1
			recalc(m)
			m["hp"] = m["max_hp"]
			m["mp"] = m["max_mp"]
			msgs.append("%s 升到了 Lv%d！" % [m["name"], m["level"]])
			for s in GameData.HEROES[m["id"]]["skills"]:
				if int(s["lv"]) == int(m["level"]):
					msgs.append("%s 习得技能「%s」" % [m["name"], GameData.SKILLS[s["id"]]["name"]])
	return msgs


func add_item(id: String, count: int = 1) -> void:
	items[id] = int(items.get(id, 0)) + count


func remove_item(id: String, count: int = 1) -> bool:
	var have: int = int(items.get(id, 0))
	if have < count:
		return false
	items[id] = have - count
	if int(items[id]) <= 0:
		items.erase(id)
	return true


func item_count(id: String) -> int:
	return int(items.get(id, 0))


func heal_all() -> void:
	for m in members:
		m["hp"] = m["max_hp"]
		m["mp"] = m["max_mp"]


func alive_members() -> Array:
	var out: Array = []
	for m in members:
		if int(m["hp"]) > 0:
			out.append(m)
	return out


func is_wiped() -> bool:
	for m in members:
		if int(m["hp"]) > 0:
			return false
	return true


func save_game() -> void:
	var data := {
		"members": members,
		"gold": gold,
		"items": items,
		"flags": flags,
		"map": map_id,
		"pos": [pos.x, pos.y],
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _walkable(map_id: String, p: Vector2i) -> bool:
	if not GameData.MAPS.has(map_id):
		return false
	if p.x < 0 or p.y < 0 or p.x >= GameData.MAP_W or p.y >= GameData.MAP_H:
		return false
	var ch: String = GameData.MAPS[map_id]["tiles"][p.y][p.x]
	return ch != "#" and ch != "T" and ch != "~" and ch != "H"


## 读取并校验存档，返回整理后的字典；文件缺失或内容无效时返回 {}。
## 只做校验与归一化，不修改当前队伍状态。
func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parser.data
	var raw_members = d.get("members", [])
	if typeof(raw_members) != TYPE_ARRAY or raw_members.is_empty():
		return {}
	var members_out: Array = []
	for raw in raw_members:
		if typeof(raw) != TYPE_DICTIONARY:
			return {}
		var id := str(raw.get("id", ""))
		if not GameData.HEROES.has(id):
			return {}
		if members_out.size() >= 2:
			break
		var m := make_member(id)
		for k in raw:
			m[k] = raw[k]
		m["id"] = id
		m["name"] = GameData.HEROES[id]["name"]
		m["title"] = GameData.HEROES[id]["title"]
		m["color"] = GameData.HEROES[id]["color"]
		m["level"] = maxi(1, int(m.get("level", 1)))
		m["exp"] = maxi(0, int(m.get("exp", 0)))
		recalc(m)
		m["hp"] = clampi(int(m.get("hp", m["max_hp"])), 0, int(m["max_hp"]))
		m["mp"] = clampi(int(m.get("mp", m["max_mp"])), 0, int(m["max_mp"]))
		members_out.append(m)
	if members_out.is_empty():
		return {}
	var items_out: Dictionary = {}
	var raw_items = d.get("items", {})
	if typeof(raw_items) == TYPE_DICTIONARY:
		for k in raw_items:
			var iid := str(k)
			var n := int(raw_items[k])
			if GameData.ITEMS.has(iid) and n > 0:
				items_out[iid] = n
	var flags_out: Dictionary = {}
	var raw_flags = d.get("flags", {})
	if typeof(raw_flags) == TYPE_DICTIONARY:
		for k in raw_flags:
			flags_out[str(k)] = bool(raw_flags[k])
	var map_out := str(d.get("map", "village"))
	if not GameData.MAPS.has(map_out):
		map_out = "village"
	var pos_out := Vector2i(11, 5)
	var raw_pos = d.get("pos", [])
	if typeof(raw_pos) == TYPE_ARRAY and raw_pos.size() == 2:
		pos_out = Vector2i(int(raw_pos[0]), int(raw_pos[1]))
	if not _walkable(map_out, pos_out):
		map_out = "village"
		pos_out = Vector2i(11, 5)
	return {
		"members": members_out,
		"gold": maxi(0, int(d.get("gold", 0))),
		"items": items_out,
		"flags": flags_out,
		"map": map_out,
		"pos": pos_out,
	}


func has_save() -> bool:
	return not _read_save().is_empty()


func load_game() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	members = d["members"]
	gold = int(d["gold"])
	items = d["items"]
	flags = d["flags"]
	map_id = str(d["map"])
	pos = d["pos"]
	if is_wiped():
		heal_all()
	return true
