extends SceneTree
## 截图脚本：跑一遍主要画面并保存 PNG。
## 运行：godot --path . -s res://tests/test_shots.gd

var main


func _initialize() -> void:
	_run()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	print("[SHOT] ", name)


func _wait_menu(min_buttons: int, tries: int = 100) -> void:
	for i in tries:
		await create_timer(0.1).timeout
		if main.battle != null and main.battle.menu_box.get_child_count() >= min_buttons:
			return


func _drop_battle() -> void:
	if main.battle != null:
		main.battle.queue_free()
		main.battle = null
	main.state = "map"
	main.hud_label.visible = true
	main.hud_hint.visible = true
	await create_timer(0.3).timeout


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	await _shot("01_title")

	main._on_new_game()
	await create_timer(0.4).timeout
	await _shot("02_story")
	for i in 4:
		main.story_btn.pressed.emit()
		await create_timer(0.15).timeout
	await create_timer(0.4).timeout
	await _shot("03_village")

	main.map_view._try_move(Vector2i(-1, 0))
	await create_timer(0.4).timeout
	await _shot("04_dialog")
	main.dialog_btn.pressed.emit()
	await create_timer(0.3).timeout

	main._handle_portal({"to": "field", "tx": 11, "ty": 1})
	await create_timer(0.4).timeout
	await _shot("05_field")

	main._handle_portal({"to": "cave", "tx": 10, "ty": 11})
	await create_timer(0.4).timeout
	await _shot("06_cave")

	main._open_shop()
	await create_timer(0.4).timeout
	await _shot("07_shop")
	main.shop_close.pressed.emit()
	await create_timer(0.3).timeout

	# 郊野战斗（田野背景）：主菜单 / 技能菜单 / 选择目标
	main._handle_portal({"to": "field", "tx": 11, "ty": 1})
	await create_timer(0.3).timeout
	main._start_battle({"units": ["goblin", "slime", "wolf"], "flag": "shot"})
	await _wait_menu(5)
	await create_timer(0.3).timeout
	await _shot("08_battle")
	main.battle.menu_box.get_child(1).pressed.emit()
	await create_timer(0.3).timeout
	await _shot("09_skill_menu")
	main.battle.menu_box.get_child(1).pressed.emit()
	await create_timer(0.3).timeout
	await _shot("10_target")
	await _drop_battle()

	# 洞窟普通战（洞窟背景）
	main._handle_portal({"to": "cave", "tx": 10, "ty": 11})
	await create_timer(0.3).timeout
	main._start_battle({"units": ["skeleton", "skeleton", "bat"], "flag": "shot2"})
	await _wait_menu(5)
	await create_timer(0.3).timeout
	await _shot("11_cave_battle")
	await _drop_battle()

	# Boss 战前对话（主角头像）→ 炎龙 Boss 战
	main._handle_battle_trigger({"units": ["dragon"], "flag": "shot_boss", "boss": true})
	await create_timer(0.5).timeout
	await _shot("12_boss_talk_adrian")
	main.dialog_btn.pressed.emit()
	await create_timer(0.4).timeout
	await _shot("13_boss_talk_lia")
	main.dialog_btn.pressed.emit()
	await _wait_menu(5)
	await create_timer(0.4).timeout
	await _shot("14_boss_battle")
	await _drop_battle()

	# 结局 CG
	main._show_ending()
	await create_timer(0.6).timeout
	await _shot("15_ending")
	main.story_btn.pressed.emit()
	await create_timer(0.3).timeout
	main.story_btn.pressed.emit()
	await create_timer(0.3).timeout
	await _shot("16_ending_last")
	quit()
