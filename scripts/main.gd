extends Node
## 主控：标题、剧情、地图、战斗、商店、结局与存档。

const FONT_PATH := "res://fonts/simhei.ttf"
const SPEAKER_PORTRAIT := {"艾德里安": "adrian", "莉娅": "lia"}

var font: Font
var party: Party
var audio: AudioDirector
var map_view: MapView
var battle: Battle
var state: String = "boot"

var ui: CanvasLayer
var hud: Control
var hud_label: Label
var hud_hint: Label

var dialog_bg: Panel
var dialog_name: Label
var dialog_text: Label
var dialog_btn: Button
var dialog_avatar_frame: ColorRect
var dialog_avatar_back: ColorRect
var dialog_avatar: TextureRect

var title_layer: Control
var title_menu: VBoxContainer
var story_layer: Control
var story_label: Label
var story_btn: Button
var story_cg: TextureRect
var story_bg: ColorRect
var story_shade: TextureRect

var shop_layer: ColorRect
var shop_gold: Label
var shop_list: VBoxContainer
var shop_close: Button
var shop_hint: Label

# 统一面板与按钮样式（与战斗界面同一套配色）
var _sb_panel: StyleBoxFlat
var _sb_btn: StyleBoxFlat
var _sb_btn_hover: StyleBoxFlat
var _sb_btn_pressed: StyleBoxFlat
var _sb_btn_disabled: StyleBoxFlat


func _ready() -> void:
	party = Party.new()
	audio = AudioDirector.new()
	audio.name = "Audio"
	add_child(audio)
	font = _load_font()
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 18
	get_tree().root.theme = th
	get_tree().auto_accept_quit = false
	_build_ui()
	_show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_game()


func _quit_game() -> void:
	if state == "quitting":
		return
	state = "quitting"
	if audio != null:
		audio.shutdown()
	await get_tree().create_timer(0.08).timeout
	get_tree().quit()


func _load_font() -> Font:
	var f := FontFile.new()
	if FileAccess.file_exists(FONT_PATH):
		f.data = FileAccess.get_file_as_bytes(FONT_PATH)
	return f


# ------------------------------------------------------------------ UI 构建

func _make_sb(bg: Color, border: Color, radius: int, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb


func _build_styles() -> void:
	_sb_panel = _make_sb(Color(0.055, 0.06, 0.095, 0.96), Color("#a8894c"), 10, 1)
	_sb_panel.shadow_color = Color(0, 0, 0, 0.45)
	_sb_panel.shadow_size = 14
	_sb_panel.shadow_offset = Vector2(0, 5)
	_sb_btn = _make_sb(Color("#1c2030"), Color("#3c4360"), 6)
	_sb_btn_hover = _make_sb(Color("#2a3148"), Color("#ffe6a0"), 6, 2)
	_sb_btn_pressed = _make_sb(Color("#3a3220"), Color("#ffe6a0"), 6, 2)
	_sb_btn_disabled = _make_sb(Color("#14161f"), Color("#242838"), 6)


func _style_button(b: Button, font_size: int = 20) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", _sb_btn)
	b.add_theme_stylebox_override("hover", _sb_btn_hover)
	b.add_theme_stylebox_override("pressed", _sb_btn_pressed)
	b.add_theme_stylebox_override("disabled", _sb_btn_disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("#ece6d6"))
	b.add_theme_color_override("font_hover_color", Color("#fff3cf"))
	b.add_theme_color_override("font_pressed_color", Color("#ffe6a0"))
	b.add_theme_color_override("font_disabled_color", Color("#5f6478"))


func _build_ui() -> void:
	_build_styles()
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.size = Vector2(1280, 720)
	# 根容器不拦截鼠标：战斗界面在 HUD 下方的默认画布层，靠它把点击透传下去
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)

	hud_label = Label.new()
	hud_label.position = Vector2(64, 20)
	hud_label.size = Vector2(900, 40)
	hud_label.add_theme_font_size_override("font_size", 19)
	hud_label.add_theme_color_override("font_color", Color("#f0ead8"))
	hud.add_child(hud_label)

	hud_hint = Label.new()
	hud_hint.position = Vector2(880, 20)
	hud_hint.size = Vector2(336, 40)
	hud_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_hint.add_theme_font_size_override("font_size", 15)
	hud_hint.add_theme_color_override("font_color", Color("#9a9aac"))
	hud_hint.text = "WASD / 方向键 移动"
	hud.add_child(hud_hint)

	_build_dialog()
	_build_shop()
	_build_title()
	_build_story()


func _build_dialog() -> void:
	dialog_bg = Panel.new()
	dialog_bg.add_theme_stylebox_override("panel", _sb_panel)
	dialog_bg.position = Vector2(140, 496)
	dialog_bg.size = Vector2(1000, 190)
	dialog_bg.visible = false
	hud.add_child(dialog_bg)

	# 左侧金色装饰条
	var accent := ColorRect.new()
	accent.color = Color("#ffe6a0cc")
	accent.position = Vector2(0, 26)
	accent.size = Vector2(4, 138)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_bg.add_child(accent)

	# 左侧头像（只有主角发言时显示）
	dialog_avatar_frame = ColorRect.new()
	dialog_avatar_frame.color = Color("#ffe6a0aa")
	dialog_avatar_frame.position = Vector2(24, 18)
	dialog_avatar_frame.size = Vector2(152, 152)
	dialog_avatar_frame.visible = false
	dialog_bg.add_child(dialog_avatar_frame)

	dialog_avatar_back = ColorRect.new()
	dialog_avatar_back.color = Color("#1c1c2a")
	dialog_avatar_back.position = Vector2(26, 20)
	dialog_avatar_back.size = Vector2(148, 148)
	dialog_avatar_back.visible = false
	dialog_bg.add_child(dialog_avatar_back)

	dialog_avatar = TextureRect.new()
	dialog_avatar.position = Vector2(30, 24)
	dialog_avatar.size = Vector2(140, 140)
	dialog_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialog_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dialog_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_avatar.visible = false
	dialog_bg.add_child(dialog_avatar)

	dialog_name = Label.new()
	dialog_name.position = Vector2(30, 16)
	dialog_name.size = Vector2(600, 30)
	dialog_name.add_theme_font_size_override("font_size", 22)
	dialog_name.add_theme_color_override("font_color", Color("#ffe6a0"))
	dialog_bg.add_child(dialog_name)

	dialog_text = Label.new()
	dialog_text.position = Vector2(30, 54)
	dialog_text.size = Vector2(940, 100)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	dialog_text.add_theme_font_size_override("font_size", 20)
	dialog_text.add_theme_color_override("font_color", Color("#f0ead8"))
	dialog_bg.add_child(dialog_text)

	dialog_btn = Button.new()
	dialog_btn.text = "继续"
	dialog_btn.position = Vector2(820, 126)
	dialog_btn.size = Vector2(150, 48)
	_style_button(dialog_btn, 19)
	dialog_bg.add_child(dialog_btn)


func _build_shop() -> void:
	shop_layer = ColorRect.new()
	shop_layer.color = Color(0.02, 0.02, 0.05, 0.72)
	shop_layer.position = Vector2(0, 0)
	shop_layer.size = Vector2(1280, 720)
	shop_layer.visible = false
	hud.add_child(shop_layer)

	# 居中面板
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _sb_panel)
	panel.position = Vector2(330, 86)
	panel.size = Vector2(620, 548)
	shop_layer.add_child(panel)

	var title := Label.new()
	title.text = "杂 货 铺"
	title.position = Vector2(0, 22)
	title.size = Vector2(620, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#ffe6a0"))
	panel.add_child(title)

	var line := ColorRect.new()
	line.color = Color(1.0, 0.9, 0.63, 0.32)
	line.position = Vector2(60, 84)
	line.size = Vector2(500, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)

	shop_gold = Label.new()
	shop_gold.position = Vector2(0, 98)
	shop_gold.size = Vector2(620, 30)
	shop_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_gold.add_theme_font_size_override("font_size", 20)
	shop_gold.add_theme_color_override("font_color", Color("#f0ead8"))
	panel.add_child(shop_gold)

	shop_list = VBoxContainer.new()
	shop_list.position = Vector2(110, 148)
	shop_list.size = Vector2(400, 200)
	shop_list.add_theme_constant_override("separation", 14)
	panel.add_child(shop_list)

	shop_hint = Label.new()
	shop_hint.position = Vector2(40, 384)
	shop_hint.size = Vector2(540, 36)
	shop_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_hint.add_theme_font_size_override("font_size", 16)
	shop_hint.add_theme_color_override("font_color", Color("#b9b3a0"))
	shop_hint.text = "选择要购买的道具"
	panel.add_child(shop_hint)

	shop_close = Button.new()
	shop_close.text = "离开"
	shop_close.position = Vector2(210, 468)
	shop_close.size = Vector2(200, 54)
	_style_button(shop_close, 20)
	panel.add_child(shop_close)


func _build_title() -> void:
	title_layer = Control.new()
	title_layer.size = Vector2(1280, 720)
	title_layer.visible = false
	hud.add_child(title_layer)

	var bg := ColorRect.new()
	bg.color = Color("#0e0e16")
	bg.position = Vector2(0, 0)
	bg.size = Vector2(1280, 720)
	title_layer.add_child(bg)

	# 标题背景：暮色中的灰石村，压暗后让立绘与文字更突出
	var bg_tex := Portraits.backdrop("village")
	if bg_tex != null:
		var bgt := TextureRect.new()
		bgt.texture = bg_tex
		bgt.position = Vector2(0, 0)
		bgt.size = Vector2(1280, 720)
		bgt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bgt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bgt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_layer.add_child(bgt)
		var shade := ColorRect.new()
		shade.color = Color(0.04, 0.04, 0.09, 0.68)
		shade.position = Vector2(0, 0)
		shade.size = Vector2(1280, 720)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_layer.add_child(shade)

	# 两侧半身立绘
	_add_title_portrait("adrian", "艾德里安 · 见习骑士", 28.0, false)
	_add_title_portrait("lia", "莉娅 · 流浪法师", 1252.0, true)

	var t := Label.new()
	t.text = "余 烬 之 誓"
	t.position = Vector2(0, 150)
	t.size = Vector2(1280, 90)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 66)
	t.add_theme_color_override("font_color", Color("#ffe6a0"))
	title_layer.add_child(t)

	var sub := Label.new()
	sub.text = "EMBER OATH  ·  西幻回合制 RPG"
	sub.position = Vector2(0, 248)
	sub.size = Vector2(1280, 40)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color("#8a8aa0"))
	title_layer.add_child(sub)

	var vb := VBoxContainer.new()
	vb.position = Vector2(530, 360)
	vb.size = Vector2(220, 280)
	vb.add_theme_constant_override("separation", 18)
	title_layer.add_child(vb)
	title_menu = vb

	var b_new := Button.new()
	b_new.text = "新游戏"
	b_new.custom_minimum_size = Vector2(220, 58)
	_style_button(b_new, 22)
	b_new.pressed.connect(_on_new_game)
	vb.add_child(b_new)

	var b_cont := Button.new()
	b_cont.text = "继续游戏"
	b_cont.custom_minimum_size = Vector2(220, 58)
	_style_button(b_cont, 22)
	b_cont.disabled = not party.has_save()
	b_cont.pressed.connect(_on_continue)
	vb.add_child(b_cont)

	var b_quit := Button.new()
	b_quit.text = "退出"
	b_quit.custom_minimum_size = Vector2(220, 58)
	_style_button(b_quit, 22)
	b_quit.pressed.connect(_quit_game)
	vb.add_child(b_quit)


func _add_title_portrait(id: String, caption: String, x: float, align_right: bool) -> void:
	var tex := Portraits.hero(id)
	if tex == null:
		return
	var h := 560.0
	var w := h * float(tex.get_width()) / float(tex.get_height())
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = Vector2(x - w if align_right else x, 720.0 - h)
	tr.size = Vector2(w, h)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_layer.add_child(tr)

	var cap := Label.new()
	cap.text = caption
	cap.position = Vector2(tr.position.x, 684)
	cap.size = Vector2(w, 26)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_size_override("font_size", 16)
	cap.add_theme_color_override("font_color", Color("#ddd6c4"))
	cap.add_theme_constant_override("outline_size", 5)
	cap.add_theme_color_override("font_outline_color", Color("#0b0b12"))
	title_layer.add_child(cap)


func _build_story() -> void:
	story_layer = Control.new()
	story_layer.size = Vector2(1280, 720)
	story_layer.visible = false
	hud.add_child(story_layer)

	story_cg = TextureRect.new()
	story_cg.position = Vector2(0, 0)
	story_cg.size = Vector2(1280, 720)
	story_cg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	story_cg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	story_cg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_cg.visible = false
	story_layer.add_child(story_cg)

	var bg := ColorRect.new()
	bg.color = Color("#08080e")
	bg.position = Vector2(0, 0)
	bg.size = Vector2(1280, 720)
	story_layer.add_child(bg)
	story_bg = bg

	story_shade = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.02, 0.06, 0.0))
	grad.set_color(1, Color(0.02, 0.02, 0.06, 0.82))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 128
	story_shade.texture = gt
	story_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	story_shade.stretch_mode = TextureRect.STRETCH_SCALE
	story_shade.position = Vector2(0, 400)
	story_shade.size = Vector2(1280, 320)
	story_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_shade.visible = false
	story_layer.add_child(story_shade)

	story_label = Label.new()
	story_label.position = Vector2(140, 200)
	story_label.size = Vector2(1000, 300)
	story_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_label.add_theme_font_size_override("font_size", 30)
	story_label.add_theme_color_override("font_color", Color("#e8e2d0"))
	story_layer.add_child(story_label)

	story_btn = Button.new()
	story_btn.text = "继续"
	story_btn.position = Vector2(540, 560)
	story_btn.size = Vector2(200, 56)
	_style_button(story_btn, 22)
	story_layer.add_child(story_btn)


# ------------------------------------------------------------------ 标题 / 剧情

func _show_title() -> void:
	state = "title"
	audio.play_music("title")
	if map_view != null:
		map_view.input_enabled = false
	title_layer.visible = true
	story_layer.visible = false
	dialog_bg.visible = false
	shop_layer.visible = false
	hud_label.visible = false
	hud_hint.visible = false
	_refresh_title_buttons()


func _refresh_title_buttons() -> void:
	for c in title_menu.get_children():
		if c is Button and c.text == "继续游戏":
			c.disabled = not party.has_save()


func _on_new_game() -> void:
	party.reset()
	title_layer.visible = false
	await _play_story(GameData.STORY_INTRO)
	_enter_map()


func _on_continue() -> void:
	if party.load_game():
		title_layer.visible = false
		_enter_map()
	else:
		# 存档损坏或不可读：刷新标题菜单，把“继续游戏”置灰
		_refresh_title_buttons()


func _play_story(lines: Array, cg_name: String = "") -> void:
	state = "story"
	story_layer.visible = true
	if cg_name == "ending":
		audio.play_music("ending", 1.4)
	var cg: Texture2D = Portraits.cg(cg_name) if cg_name != "" else null
	var has_cg := cg != null
	story_cg.visible = has_cg
	story_shade.visible = has_cg
	story_bg.visible = not has_cg
	if has_cg:
		story_cg.texture = cg
		story_label.position = Vector2(140, 536)
		story_label.size = Vector2(1000, 112)
		story_label.add_theme_font_size_override("font_size", 26)
		story_btn.position = Vector2(540, 656)
		story_btn.size = Vector2(200, 46)
		story_btn.add_theme_font_size_override("font_size", 20)
	else:
		story_label.position = Vector2(140, 200)
		story_label.size = Vector2(1000, 300)
		story_label.add_theme_font_size_override("font_size", 30)
		story_btn.position = Vector2(540, 560)
		story_btn.size = Vector2(200, 56)
		story_btn.add_theme_font_size_override("font_size", 22)
	for line in lines:
		story_label.text = line
		await story_btn.pressed
		audio.play_sfx("select", -4.0)
	story_layer.visible = false


func _enter_map() -> void:
	if not GameData.MAPS.has(party.map_id):
		party.map_id = "village"
		party.pos = Vector2i(11, 5)
	state = "map"
	hud_label.visible = true
	hud_hint.visible = true
	if map_view == null:
		map_view = MapView.new()
		map_view.party = party
		map_view.font = font
		add_child(map_view)
		map_view.action.connect(_on_map_action)
	map_view.load_map(party.map_id, party.pos)
	map_view.input_enabled = true
	_play_map_music()
	_update_hud()


func _play_map_music() -> void:
	var id: String = party.map_id
	if id not in ["village", "field", "cave"]:
		id = "village"
	audio.play_music(id)


func _update_hud() -> void:
	var parts: Array = []
	for m in party.members:
		parts.append("%s Lv%d %d/%d" % [m["name"], m["level"], int(m["hp"]), int(m["max_hp"])])
	var map_name: String = GameData.MAPS[party.map_id]["name"] if GameData.MAPS.has(party.map_id) else "?"
	hud_label.text = "%s   %s   金币 %d" % [map_name, "  ·  ".join(parts), party.gold]


# ------------------------------------------------------------------ 地图交互

func _on_map_action(kind: String, data: Dictionary) -> void:
	if state != "map":
		return
	match kind:
		"npc":
			await _handle_npc(data)
		"chest":
			await _handle_chest(data)
		"battle":
			await _handle_battle_trigger(data)
		"portal":
			_handle_portal(data)
		"message":
			map_view.input_enabled = false
			await _show_dialog("", data["text"])
			map_view.input_enabled = true


func _show_dialog(speaker: String, text: String) -> void:
	dialog_name.text = speaker
	dialog_text.text = text
	var face: Texture2D = Portraits.hero_face(SPEAKER_PORTRAIT.get(speaker, "")) if SPEAKER_PORTRAIT.has(speaker) else null
	var has_face := face != null
	dialog_avatar_frame.visible = has_face
	dialog_avatar_back.visible = has_face
	dialog_avatar.visible = has_face
	if has_face:
		dialog_avatar.texture = face
		dialog_name.position = Vector2(190, 16)
		dialog_text.position = Vector2(190, 52)
		dialog_text.size = Vector2(770, 100)
	else:
		dialog_name.position = Vector2(30, 16)
		dialog_text.position = Vector2(30, 54)
		dialog_text.size = Vector2(940, 100)
	dialog_bg.visible = true
	audio.play_sfx("select", -4.0)
	await dialog_btn.pressed
	dialog_bg.visible = false


func _handle_battle_trigger(obj: Dictionary) -> void:
	if obj.get("boss", false) and not party.flags.get("boss_intro", false):
		party.flags["boss_intro"] = true
		map_view.input_enabled = false
		await _show_dialog("艾德里安", "「……就是它。鳞甲比传闻里还厚。」")
		await _show_dialog("莉娅", "「防御交给我，你负责把剑递到它脸上。」")
	_start_battle(obj)


func _handle_npc(obj: Dictionary) -> void:
	map_view.input_enabled = false
	var id: String = obj["id"]
	var role: String = GameData.NPCS[id]["role"]
	match role:
		"elder":
			if not party.flags.get("met_elder", false):
				party.flags["met_elder"] = true
				party.add_item("potion", 2)
				_save_game()
				await _show_dialog("村长", "「炎龙盘踞在北边郊野深处的回响洞窟。\n带上这些药水，路上小心。」\n\n（获得 治疗药水 x2）")
			else:
				await _show_dialog("村长", "「洞窟入口在郊野的东侧。\n那畜生的鳞甲很硬，记得让莉娅的法术先削弱它。」")
		"merchant":
			await _open_shop()
		"innkeeper":
			if party.gold < 10:
				await _show_dialog("旅店老板", "「住一晚要 10 金币，你手头不太够啊。」")
			else:
				party.gold -= 10
				party.heal_all()
				_save_game()
				await _show_dialog("旅店老板", "「睡个好觉吧，年轻人。」\n\n（全队 HP / MP 已回满，花费 10 金币）")
				_update_hud()
		"sign":
			await _show_dialog("告示牌", "「讨伐炎龙者，赏金 200 金币。\n—— 灰石村自治会」")
	_update_hud()
	map_view.input_enabled = true


func _handle_chest(obj: Dictionary) -> void:
	map_view.input_enabled = false
	var it: Dictionary = GameData.ITEMS[obj["item"]]
	party.add_item(obj["item"], int(obj["count"]))
	party.flags[obj["flag"]] = true
	map_view.refresh()
	_save_game()
	audio.play_sfx("chest")
	await _show_dialog("宝箱", "获得了 %s x%d。" % [it["name"], int(obj["count"])])
	map_view.input_enabled = true


## 存档前把队伍坐标同步为地图上的实际站位，读档才能回到原处
func _save_game() -> void:
	if map_view != null and state == "map":
		party.pos = map_view.player_pos
	party.save_game()


func _handle_portal(obj: Dictionary) -> void:
	party.map_id = obj["to"]
	party.pos = Vector2i(int(obj["tx"]), int(obj["ty"]))
	map_view.load_map(party.map_id, party.pos)
	map_view.input_enabled = true
	_play_map_music()
	_save_game()
	_update_hud()


func _open_shop() -> void:
	shop_hint.text = "选择要购买的道具"
	shop_layer.visible = true
	_refresh_shop()
	await shop_close.pressed
	shop_layer.visible = false
	_update_hud()


func _refresh_shop() -> void:
	shop_gold.text = "持有金币：%d" % party.gold
	for c in shop_list.get_children():
		shop_list.remove_child(c)
		c.queue_free()
	for iid in GameData.SHOP_STOCK:
		var it: Dictionary = GameData.ITEMS[iid]
		var b := Button.new()
		b.text = "%s  —  %d 金币" % [it["name"], int(it["price"])]
		b.custom_minimum_size = Vector2(400, 56)
		_style_button(b, 20)
		var tip := "%s：%s" % [it["name"], it["desc"]]
		b.mouse_entered.connect(func() -> void: shop_hint.text = tip)
		b.pressed.connect(_buy.bind(iid))
		shop_list.add_child(b)


func _buy(iid: String) -> void:
	var it: Dictionary = GameData.ITEMS[iid]
	if party.gold < int(it["price"]):
		shop_gold.text = "金币不足！"
		audio.play_sfx("select", -2.0, 0.7)
		return
	party.gold -= int(it["price"])
	party.add_item(iid, 1)
	_save_game()
	audio.play_sfx("confirm", -2.0)
	_refresh_shop()


# ------------------------------------------------------------------ 战斗

func _start_battle(obj: Dictionary) -> void:
	map_view.input_enabled = false
	hud_label.visible = false
	hud_hint.visible = false
	state = "battle"
	audio.play_music("boss" if obj.get("boss", false) else "battle", 0.5)
	battle = Battle.new()
	battle.party = party
	battle.font = font
	battle.audio = audio
	add_child(battle)
	battle.finished.connect(_on_battle_finished.bind(obj))
	battle.start(obj["units"])


func _on_battle_finished(result: String, obj: Dictionary) -> void:
	if battle != null:
		battle.queue_free()
		battle = null
	state = "map"
	hud_label.visible = true
	hud_hint.visible = true
	if result == "win":
		party.flags[obj["flag"]] = true
		map_view.refresh()
		if obj.get("boss", false):
			_show_ending()
			return
	elif result == "lose":
		party.heal_all()
		party.map_id = "village"
		party.pos = Vector2i(11, 5)
		map_view.load_map(party.map_id, party.pos)
	_save_game()
	_play_map_music()
	_update_hud()
	map_view.input_enabled = true


func _show_ending() -> void:
	map_view.input_enabled = false
	state = "ending"
	hud_label.visible = false
	hud_hint.visible = false
	await _play_story(GameData.STORY_ENDING, "ending")
	_show_title()
