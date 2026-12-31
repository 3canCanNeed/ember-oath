extends SceneTree
## 音频冒烟测试：全部曲目与音效可加载、BGM 循环参数正确、切换与音效播放不报错。
## 运行：godot --headless --path . -s res://tests/test_audio.gd

func _init() -> void:
	var dir := AudioDirector.new()
	root.add_child(dir)
	await process_frame
	var ok := 0
	var fail := 0
	for id in AudioDirector.BGM:
		var s: AudioStream = dir._load_stream(AudioDirector.BGM[id], true)
		if s == null:
			print("[A] FAIL bgm %s 无法加载" % id)
			fail += 1
			continue
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			var loop_ok: bool = w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_end > 0
			var length: float = w.get_length()
			print("[A] %-8s %5.2fs loop=%s end=%d fmt=%d rate=%d" % [id, length, str(loop_ok), w.loop_end, w.format, w.mix_rate])
			if loop_ok and length > 5.0:
				ok += 1
			else:
				fail += 1
		else:
			print("[A] %-8s 非 AudioStreamWAV: %s" % [id, str(s.get_class())])
			ok += 1
	for name in AudioDirector.SFX:
		var s2: AudioStream = dir._load_stream(AudioDirector.SFX[name], false)
		if s2 == null:
			print("[A] FAIL sfx %s 无法加载" % name)
			fail += 1
			continue
		var len2: float = s2.get_length()
		if len2 > 0.03:
			ok += 1
			print("[A] sfx %-8s %5.2fs" % [name, len2])
		else:
			fail += 1
			print("[A] FAIL sfx %s 长度异常 %.3f" % [name, len2])
	# 切换与播放（连续快速切歌后只应剩一路在播）
	dir.play_music("title")
	dir.play_music("battle")
	dir.play_music("boss")
	dir.play_music("cave")
	dir.play_music("boss")
	dir.play_sfx("hit")
	dir.play_sfx("heal")
	await create_timer(1.2).timeout
	var busy := 0
	for p in dir._players:
		if p.playing:
			busy += 1
	print("[A] bgm players playing=%d current=%s" % [busy, dir._current_id])
	if busy == 1 and dir._current_id == "boss":
		ok += 1
	else:
		fail += 1
	dir.stop_music(0.1)
	await create_timer(0.2).timeout
	print("[A] after stop playing=%d" % int(dir._players[0].playing or dir._players[1].playing))
	print("[A] RESULT ok=%d fail=%d" % [ok, fail])
	dir.shutdown()
	await process_frame
	dir.queue_free()
	await process_frame
	quit(1 if fail > 0 else 0)
