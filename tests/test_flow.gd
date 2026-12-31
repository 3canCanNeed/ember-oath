extends SceneTree
## 无头冒烟测试：模拟完整流程（开场 → 对话 → 战斗 → 传送 → 存档）。
## 运行：godot --headless --path . -s res://tests/test_flow.gd

var main


func _initialize() -> void:
	_run()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	print("[T] title state = ", main.state)

	main._on_new_game()
	for i in 4:
		await process_frame
		main.story_btn.pressed.emit()
	await process_frame
	await process_frame
	print("[T] after intro state = ", main.state, " map = ", main.party.map_id, " pos = ", main.party.pos)

	# 与村长对话
	main.map_view._try_move(Vector2i(-1, 0))
	await process_frame
	await process_frame
	print("[T] dialog visible = ", main.dialog_bg.visible, " text = ", main.dialog_text.text.replace("\n", " / "))
	main.dialog_btn.pressed.emit()
	await process_frame
	await process_frame
	print("[T] potion after elder = ", main.party.item_count("potion"), " flag = ", main.party.flags.get("met_elder", false))

	# 传送去野外
	main._handle_portal({"to": "field", "tx": 11, "ty": 1})
	await process_frame
	print("[T] portal -> map = ", main.party.map_id, " pos = ", main.party.pos)

	# 开宝箱（宝箱在 (22,1)，从下方 (22,2) 向上撞）
	main.party.pos = Vector2i(22, 2)
	main.map_view.load_map("field", Vector2i(22, 2))
	main.map_view._try_move(Vector2i(0, -1))
	await process_frame
	await process_frame
	print("[T] chest dialog = ", main.dialog_bg.visible, " potions = ", main.party.item_count("potion"))
	main.dialog_btn.pressed.emit()
	await process_frame

	# 战斗：野外第一组敌人
	var enemy_obj = main.map_view.object_at(Vector2i(5, 3))
	print("[T] enemy obj = ", enemy_obj)
	main._start_battle(enemy_obj)
	await create_timer(0.8).timeout
	var guard := 0
	while main.battle != null and guard < 600:
		guard += 1
		var b = main.battle
		if b.menu_box.get_child_count() > 0:
			var pick: Button = null
			for c in b.menu_box.get_children():
				if c is Button and c.text != "返回":
					pick = c
					break
			if pick != null:
				pick.pressed.emit()
		await create_timer(0.12).timeout
	print("[T] battle done in ", guard, " ticks; state = ", main.state, " flag = ", main.party.flags.get("f_e1", false))
	print("[T] after battle: gold = ", main.party.gold, " lv = ", main.party.members[0]["level"], " hp = ", main.party.members[0]["hp"], "/", main.party.members[0]["max_hp"])

	# 存档 / 读档
	main.party.save_game()
	var p2 := Party.new()
	var ok := p2.load_game()
	print("[T] save/load ok = ", ok, " map = ", p2.map_id, " gold = ", p2.gold, " lv = ", p2.members[0]["level"], " flag = ", p2.flags.get("f_e1", false))

	# 洞窟 Boss 战（直接跑）
	main._handle_portal({"to": "cave", "tx": 10, "ty": 11})
	await process_frame
	print("[T] portal -> map = ", main.party.map_id, " pos = ", main.party.pos)

	await main._quit_game()
