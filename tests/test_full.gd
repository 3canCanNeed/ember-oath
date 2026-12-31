extends SceneTree
## 真实输入全流程通关测试：鼠标点菜单、键盘走地图，从新游戏一路打到结局。
## 运行：godot --path . -s res://tests/test_full.gd （需要窗口；固定随机种子保证可复现）

var main
var rng_seed := 20261231
var _last_pick := ""
var _last_skill := ""


func _initialize() -> void:
	_run()


# ------------------------------------------------------------------ 输入模拟

func _click(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	Input.parse_input_event(mv)
	await process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		Input.parse_input_event(ev)
		await process_frame


func _click_btn(b: Button) -> void:
	await _click(b.get_global_rect().get_center())


func _press(code: Key, wait: float = 0.22) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await create_timer(wait).timeout


func _dir_key(d: Vector2i) -> Key:
	if d == Vector2i(0, -1):
		return KEY_UP
	if d == Vector2i(0, 1):
		return KEY_DOWN
	if d == Vector2i(-1, 0):
		return KEY_LEFT
	return KEY_RIGHT


# ------------------------------------------------------------------ 地图寻路

func _blocked(c: Vector2i, goal: Vector2i) -> bool:
	var tiles: Array = GameData.MAPS[main.party.map_id]["tiles"]
	if c.x < 0 or c.y < 0 or c.x >= GameData.MAP_W or c.y >= GameData.MAP_H:
		return true
	var ch: String = tiles[c.y][c.x]
	if ch == "#" or ch == "T" or ch == "~" or ch == "H":
		return true
	if c != goal and not main.map_view.object_at(c).is_empty():
		return true
	return false


func _bfs(start: Vector2i, goal: Vector2i) -> Array:
	if start == goal:
		return []
	var prev := {start: start}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if prev.has(n) or _blocked(n, goal):
				continue
			prev[n] = cur
			queue.append(n)
	if not prev.has(goal):
		return []
	var path: Array = []
	var c := goal
	while c != start:
		path.push_front(c)
		c = prev[c]
	return path


func _walk_to(goal: Vector2i) -> bool:
	var path := _bfs(main.map_view.player_pos, goal)
	if path.is_empty() and main.map_view.player_pos != goal:
		print("[F] FAIL 无法寻路到 ", goal, " 从 ", main.map_view.player_pos)
		return false
	for step in path:
		var cur: Vector2i = main.map_view.player_pos
		var d: Vector2i = step - cur
		var step_obj: Dictionary = main.map_view.object_at(step)
		var map_before: String = main.party.map_id
		await _press(_dir_key(d), 0.28)
		if not step_obj.is_empty() and step_obj["type"] == "portal":
			await create_timer(0.35).timeout
			if main.party.map_id != map_before:
				return true
		if main.map_view.player_pos != step:
			print("[F] FAIL 行走未到达 ", step, " 当前 ", main.map_view.player_pos)
			return false
	return true


func _approach(target: Vector2i) -> bool:
	## 走到目标相邻格并撞上去触发交互
	var cands: Array = []
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var c: Vector2i = target + d
		if not _blocked(c, c):
			var path := _bfs(main.map_view.player_pos, c)
			if not path.is_empty() or main.map_view.player_pos == c:
				cands.append({"cell": c, "len": path.size(), "dir": -d})
	if cands.is_empty():
		print("[F] FAIL 没有可站立的相邻格 ", target)
		return false
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["len"]) < int(b["len"]))
	var pick: Dictionary = cands[0]
	if not await _walk_to(pick["cell"]):
		return false
	await _press(_dir_key(pick["dir"]))
	return true


# ------------------------------------------------------------------ 对话与战斗

func _find_btn(node: Node, prefix: String) -> Button:
	for c in node.get_children():
		if c is Button and c.text.begins_with(prefix) and not c.disabled:
			return c
	return null


func _close_dialog() -> void:
	for i in 20:
		if not main.dialog_bg.visible:
			return
		await _click_btn(main.dialog_btn)
		await create_timer(0.15).timeout


func _battle_auto() -> void:
	var guard := 0
	while main.battle != null and guard < 900:
		guard += 1
		var b = main.battle
		var texts: Array = []
		var btns: Array = []
		for c in b.menu_box.get_children():
			if c is Button:
				btns.append(c)
				texts.append(c.text)
		if btns.is_empty():
			await create_timer(0.1).timeout
			continue
		var click_btn: Button = null
		if "继续" in texts:
			click_btn = _find_btn(b.menu_box, "继续")
		elif "攻击" in texts:
			var low: Dictionary = {}
			for h in b.heroes:
				if h["dead"]:
					continue
				if float(h["hp"]) / float(h["max_hp"]) < 0.42:
					if low.is_empty() or float(h["hp"]) / float(h["max_hp"]) < float(low["hp"]) / float(low["max_hp"]):
						low = h
			var can_heal: bool = not low.is_empty() and main.party.item_count("potion") > 0
			if can_heal:
				_last_pick = "item"
				click_btn = _find_btn(b.menu_box, "道具")
			elif not low.is_empty() and not b._current.is_empty() and b._current.get("side", "") == "hero":
				click_btn = _find_btn(b.menu_box, "技能")
				_last_pick = "skill_heal"
			elif not b._current.is_empty() and b._current.get("side", "") == "hero":
				click_btn = _find_btn(b.menu_box, "技能")
				_last_pick = "skill"
			else:
				click_btn = _find_btn(b.menu_box, "攻击")
				_last_pick = "attack"
			if click_btn == null:
				click_btn = _find_btn(b.menu_box, "攻击")
				_last_pick = "attack"
		elif "返回" in texts and _is_skill_menu(texts):
			# 技能菜单
			var cur: Dictionary = b._current
			var want_heal: bool = _last_pick == "skill_heal"
			var chosen: Button = null
			_last_skill = ""
			if want_heal:
				chosen = _find_btn(b.menu_box, "治愈之光")
				if chosen != null:
					_last_skill = "治愈之光"
			if chosen == null:
				var alive_enemies: int = b._alive("enemy").size()
				var pref: Array = []
				if cur.get("id", "") == "lia":
					if alive_enemies >= 2:
						pref = ["冰霜新星", "火焰箭", "雷击"]
					elif b.enemies.size() == 1 and b.enemies[0].get("boss", false):
						pref = ["雷击", "火焰箭", "冰霜新星"]
					else:
						pref = ["火焰箭", "雷击", "冰霜新星"]
				else:
					pref = ["重斩", "盾击", "圣光斩", "守护"]
				for name in pref:
					chosen = _find_btn(b.menu_box, name)
					if chosen != null:
						_last_skill = name
						break
			if chosen == null:
				click_btn = _find_btn(b.menu_box, "返回")
				_last_pick = "back"
			else:
				click_btn = chosen
				_last_pick = "skill"
		elif "返回" in texts and _is_item_menu(texts):
			var first: Button = null
			for c in btns:
				if c.text != "返回" and not c.disabled:
					first = c
					break
			if first != null:
				click_btn = first
				_last_pick = "item_use"
			else:
				click_btn = _find_btn(b.menu_box, "返回")
		elif "返回" in texts:
			# 目标选择
			var want_ally: bool = _last_pick == "item_use" or _last_skill == "治愈之光"
			if want_ally:
				var low2: Dictionary = {}
				for h in b.heroes:
					if h["dead"]:
						continue
					if low2.is_empty() or float(h["hp"]) / float(h["max_hp"]) < float(low2["hp"]) / float(low2["max_hp"]):
						low2 = h
				if not low2.is_empty():
					click_btn = _find_btn(b.menu_box, str(low2["name"]))
			if click_btn == null:
				for c in btns:
					if c.text != "返回" and not c.disabled:
						click_btn = c
						break
		else:
			click_btn = _find_btn(b.menu_box, "返回")
		if click_btn != null:
			await _click_btn(click_btn)
		await create_timer(0.1).timeout
	if guard >= 900:
		print("[F] FAIL 战斗超时未结束")


func _is_skill_menu(texts: Array) -> bool:
	for t in texts:
		if "MP" in str(t):
			return true
	return false


func _is_item_menu(texts: Array) -> bool:
	for t in texts:
		if " x" in str(t):
			return true
	return false


# ------------------------------------------------------------------ 主流程

func _fight(target: Vector2i, label: String) -> bool:
	if not await _approach(target):
		return false
	await create_timer(0.35).timeout
	var guard := 0
	while main.battle == null and guard < 30:
		guard += 1
		await create_timer(0.1).timeout
	if main.battle == null:
		print("[F] FAIL 未进入战斗 ", label)
		return false
	await _battle_auto()
	await create_timer(0.4).timeout
	if main.battle != null:
		print("[F] FAIL 战斗未结束 ", label)
		return false
	return true


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout

	# 标题 → 新游戏 → 开场剧情
	await _click_btn(main.title_menu.get_child(0))
	await create_timer(0.2).timeout
	for i in 6:
		if main.state == "map":
			break
		await _click_btn(main.story_btn)
		await create_timer(0.15).timeout
	print("[F] 开场完成 state=", main.state, " map=", main.party.map_id, " audio=", main.audio._current_id)

	# 村长
	await _press(KEY_LEFT)
	await create_timer(0.2).timeout
	print("[F] 村长对话=", main.dialog_bg.visible, " 药水=", main.party.item_count("potion"))
	await _close_dialog()
	await create_timer(0.2).timeout

	# 旅店休息一次
	if await _approach(Vector2i(4, 9)):
		await create_timer(0.3).timeout
		await _close_dialog()
		await create_timer(0.2).timeout
		print("[F] 旅馆后 金币=", main.party.gold, " hp=", main.party.members[0]["hp"])

	# 村庄出口 → 郊野
	if not await _walk_to(Vector2i(11, 12)):
		await main._quit_game()
		return
	await create_timer(0.5).timeout
	print("[F] 进入 ", main.party.map_id, " pos=", main.party.pos, " audio=", main.audio._current_id)

	# 郊野：5 组敌人 + 宝箱
	var field_enemies := [Vector2i(14, 6), Vector2i(5, 3), Vector2i(8, 9), Vector2i(17, 3), Vector2i(13, 10)]
	for e in field_enemies:
		if not await _fight(e, "field " + str(e)):
			await main._quit_game()
			return
	print("[F] 郊野清完 等级=", main.party.members[0]["level"], "/", main.party.members[1]["level"], " 金币=", main.party.gold, " hp=", main.party.members[0]["hp"], "/", main.party.members[1]["hp"])
	if await _approach(Vector2i(22, 1)):
		await create_timer(0.3).timeout
		await _close_dialog()
		await create_timer(0.2).timeout
	print("[F] 郊野宝箱=", main.party.flags.get("c_f1", false))

	# 洞窟入口
	if not await _walk_to(Vector2i(20, 5)):
		await main._quit_game()
		return
	await create_timer(0.5).timeout
	print("[F] 进入 ", main.party.map_id, " pos=", main.party.pos, " audio=", main.audio._current_id)

	# 洞窟：4 组敌人 + 宝箱
	for e in [Vector2i(7, 10), Vector2i(12, 9), Vector2i(6, 4), Vector2i(12, 4)]:
		if not await _fight(e, "cave " + str(e)):
			await main._quit_game()
			return
	if await _approach(Vector2i(6, 1)):
		await create_timer(0.3).timeout
		await _close_dialog()
		await create_timer(0.2).timeout
	print("[F] 洞窟清完 等级=", main.party.members[0]["level"], "/", main.party.members[1]["level"], " 金币=", main.party.gold, " hp=", main.party.members[0]["hp"], "/", main.party.members[1]["hp"], " 宝箱=", main.party.flags.get("c_c1", false))

	# 先回村补满再去打 Boss（真实走回出口）
	if main.party.members[0]["hp"] < 40 or main.party.members[1]["hp"] < 30:
		if await _walk_to(Vector2i(10, 12)):
			await create_timer(0.5).timeout
			if await _walk_to(Vector2i(11, 12)):
				await create_timer(0.5).timeout
				if await _approach(Vector2i(4, 9)):
					await create_timer(0.3).timeout
					await _close_dialog()
					await create_timer(0.2).timeout
					print("[F] 回村休整后 hp=", main.party.members[0]["hp"], "/", main.party.members[1]["hp"], " 金币=", main.party.gold)
					await _walk_to(Vector2i(11, 12))
					await create_timer(0.5).timeout
					await _walk_to(Vector2i(20, 5))
					await create_timer(0.5).timeout
					print("[F] 再次进入 ", main.party.map_id, " pos=", main.party.pos)

	# Boss
	if not await _approach(Vector2i(9, 1)):
		await main._quit_game()
		return
	await create_timer(0.4).timeout
	for i in 3:
		if main.dialog_bg.visible:
			await _close_dialog()
		if main.battle != null:
			break
		await create_timer(0.2).timeout
	await create_timer(0.5).timeout
	if main.battle == null:
		print("[F] FAIL Boss 战未开始")
		await main._quit_game()
		return
	await _battle_auto()
	await create_timer(0.6).timeout
	print("[F] Boss 结果: state=", main.state, " flag=", main.party.flags.get("boss", false), " audio=", main.audio._current_id)

	# 结局 → 标题
	for i in 8:
		if main.state == "title":
			break
		await _click_btn(main.story_btn)
		await create_timer(0.25).timeout
	await create_timer(0.3).timeout
	print("[F] 结局后 state=", main.state, " title=", main.title_layer.visible, " audio=", main.audio._current_id)
	var flags_ok := true
	for f in ["met_elder", "f_e1", "f_e2", "f_e3", "f_e4", "f_e5", "c_f1", "c_e1", "c_e2", "c_e3", "c_e4", "c_c1", "boss"]:
		if not main.party.flags.get(f, false):
			flags_ok = false
			print("[F] 缺失标记 ", f)
	print("[F] 全流程结果: flags_ok=", flags_ok, " lv=", main.party.members[0]["level"], "/", main.party.members[1]["level"], " gold=", main.party.gold)
	await main._quit_game()
