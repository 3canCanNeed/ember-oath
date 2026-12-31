extends SceneTree
## Boss 战数值验证：把队伍拉到指定等级，自动打完炎龙。
## 运行：godot --headless --path . -s res://tests/test_boss.gd

var main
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
		var i := texts.find(want)
		if i >= 0:
			buttons[i].pressed.emit()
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
	for lv in [4, 5, 6]:
		_prefer_attack = false
		main = load("res://scenes/main.tscn").instantiate()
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
		await create_timer(0.8).timeout
		var guard := 0
		while main.battle != null and guard < 1500:
			guard += 1
			_auto_tick(main.battle)
			await create_timer(0.08).timeout
		var won: bool = main.party.flags.get("boss", false)
		var m0 = main.party.members[0]
		print("[BOSS] lv%d -> %s  ticks=%d  adrian hp %d/%d  lia hp %d/%d" % [lv, "WIN" if won else "LOSE", guard, int(m0["hp"]), int(m0["max_hp"]), int(main.party.members[1]["hp"]), int(main.party.members[1]["max_hp"])])
		await process_frame
		for i in 4:
			if main.story_layer.visible:
				main.story_btn.pressed.emit()
				await process_frame
		main.queue_free()
		await process_frame
	quit()
