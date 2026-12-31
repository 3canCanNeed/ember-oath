extends SceneTree
## 杂项流程测试：商店、旅店、结局。
## 运行：godot --headless --path . -s res://tests/test_misc.gd

var main


func _initialize() -> void:
	_run()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.party.reset()
	main._enter_map()
	await process_frame

	main._open_shop()
	await process_frame
	main._buy("potion")
	await process_frame
	print("[M] shop: gold=", main.party.gold, " potions=", main.party.item_count("potion"))
	main.shop_close.pressed.emit()
	await process_frame
	await process_frame

	main.party.gold = 100
	main.party.members[0]["hp"] = 10
	main._handle_npc({"type": "npc", "id": "innkeeper", "x": 4, "y": 9})
	await process_frame
	await process_frame
	print("[M] inn: dialog=", main.dialog_bg.visible, " hp=", main.party.members[0]["hp"], " gold=", main.party.gold)
	main.dialog_btn.pressed.emit()
	await process_frame
	await process_frame

	main.party.flags["boss"] = true
	main._on_battle_finished("win", {"flag": "boss", "boss": true})
	await process_frame
	print("[M] ending: state=", main.state, " visible=", main.story_layer.visible, " text=", main.story_label.text)
	for i in 3:
		main.story_btn.pressed.emit()
		await process_frame
	print("[M] after ending: state=", main.state, " title=", main.title_layer.visible)
	await main._quit_game()
