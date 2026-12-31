extends SceneTree
## 调参脚本：统计指定等级自动打炎龙的胜率（调 Boss 数值时用）。
## 运行：godot --headless --path . -s res://tests/tune_boss.gd -- <等级> <局数>

var _prefer_attack := false


func _initialize() -> void:
	_run()


func _auto_tick(b) -> void:
	var buttons: Array = []
	for c in b.menu_box.get_children():
		if c is Button:
			buttons.append(c)
	if buttons.is_empty():
		return
	var texts: Array = []
	for c in buttons:
		texts.append(c.text)
	if "攻击" in texts:
		var want := "攻击" if _prefer_attack else "技能"
		buttons[texts.find(want)].pressed.emit()
		return
	if "继续" in texts:
		buttons[texts.find("继续")].pressed.emit()
		return
	var is_skill_menu := false
	for t in texts:
		if "MP" in t:
			is_skill_menu = true
			break
	if is_skill_menu:
		for i in buttons.size():
			if "MP" in buttons[i].text and not buttons[i].disabled:
				buttons[i].pressed.emit()
				return
		_prefer_attack = true
		for i in buttons.size():
			if buttons[i].text == "返回":
				buttons[i].pressed.emit()
				return
		return
	for i in buttons.size():
		if buttons[i].text != "返回" and not buttons[i].disabled:
			buttons[i].pressed.emit()
			return


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var lv := int(args[0]) if args.size() > 0 else 5
	var rounds := int(args[1]) if args.size() > 1 else 5
	var wins := 0
	for r in rounds:
		_prefer_attack = false
		var main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		for m in main.party.members:
			m["level"] = lv
			main.party.recalc(m)
			m["hp"] = m["max_hp"]
			m["mp"] = m["max_mp"]
		main.party.items = {"potion": 5, "ether": 3}
		main.party.map_id = "cave"
		main.party.pos = Vector2i(10, 11)
		main._enter_map()
		await process_frame
		main._start_battle({"units": ["dragon"], "flag": "boss", "boss": true})
		await create_timer(0.5).timeout
		var guard := 0
		while main.battle != null and guard < 2000:
			guard += 1
			_auto_tick(main.battle)
			await create_timer(0.04).timeout
		if main.party.flags.get("boss", false):
			wins += 1
		main.queue_free()
		await process_frame
	print("[TUNE] lv%d wins %d/%d" % [lv, wins, rounds])
	quit()
