class_name Battle
extends Control
## 回合制战斗：速度排序、攻击/技能/道具/防御/逃跑、目标选择、暴击与 buff。
## 流程用 await 协程串联，UI 点击通过 _chosen 信号唤醒。

signal finished(result: String)
signal _chosen

const ENEMY_X := [810.0]
const HERO_X := [112.0, 286.0]
const HERO_BOTTOM := 372.0
const HERO_H := 226.0
const FIELD_H := 372.0
const MENU_POS := Vector2(578, 500)

const GOLD := Color("#ffe6a0")
const TEXT_MAIN := Color("#f0ead8")
const TEXT_DIM := Color("#9a9aac")

# 敌人立绘的显示高度与落地线（无贴图时按 130px 基准缩放占位图形）
const ENEMY_LOOK := {
	"slime": {"h": 100.0, "bottom": 300.0},
	"wolf": {"h": 126.0, "bottom": 300.0},
	"goblin": {"h": 138.0, "bottom": 302.0},
	"skeleton": {"h": 150.0, "bottom": 304.0},
	"bat": {"h": 104.0, "bottom": 262.0},
	"dragon": {"h": 236.0, "bottom": 320.0},
}

var font: Font
var party: Party
var audio: AudioDirector = null
var enemies: Array = []
var heroes: Array = []

var log_label: Label
var menu_box: GridContainer

var _log_lines: Array = []
var _choice: Dictionary = {}
var _flashes: Dictionary = {}
var _current: Dictionary = {}
var _over: bool = false
var _round_order: Array = []
var _target_side: String = ""
var _phase: String = ""
var _hint_text: String = ""
var _result_panel: bool = false
var _result_title: String = ""
var _result_body: Array = []

# 演出状态：粒子、震屏、当前行动者前移、开场横幅
var _particles: Array = []
var _shake_t: float = 0.0
var _shake_amp: float = 0.0
var _shake_vec: Vector2 = Vector2.ZERO
var _active_t: Dictionary = {}
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_col: Color = Color("#ffe6a0")
var _banner_t: float = 0.0
var _banner_dur: float = 0.0

# 绘制样式（_ready 中创建）
var _sb_log: StyleBoxFlat
var _sb_hud: StyleBoxFlat
var _sb_card: StyleBoxFlat
var _sb_card_active: StyleBoxFlat
var _sb_face: StyleBoxFlat
var _sb_chip_up: StyleBoxFlat
var _sb_chip_down: StyleBoxFlat
var _sb_chip_guard: StyleBoxFlat
var _sb_chip_dead: StyleBoxFlat
var _sb_hint: StyleBoxFlat
var _sb_modal: StyleBoxFlat
var _sb_turnbar: StyleBoxFlat
var _sb_turn_slot: StyleBoxFlat
var _sb_boss_tag: StyleBoxFlat
var _sb_btn: StyleBoxFlat
var _sb_btn_hover: StyleBoxFlat
var _sb_btn_pressed: StyleBoxFlat
var _sb_btn_disabled: StyleBoxFlat


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_styles()
	log_label = Label.new()
	log_label.position = Vector2(44, 375)
	log_label.size = Vector2(1200, 70)
	log_label.add_theme_font_size_override("font_size", 16)
	log_label.add_theme_color_override("font_color", Color("#e8e2d0"))
	log_label.add_theme_constant_override("line_spacing", 1)
	add_child(log_label)
	menu_box = GridContainer.new()
	menu_box.columns = 3
	menu_box.position = MENU_POS
	menu_box.size = Vector2(658, 140)
	menu_box.add_theme_constant_override("h_separation", 14)
	menu_box.add_theme_constant_override("v_separation", 14)
	add_child(menu_box)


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
	_sb_log = _make_sb(Color(0.05, 0.055, 0.09, 0.94), Color("#3a3f58"), 8)
	_sb_hud = _make_sb(Color(0.047, 0.05, 0.082, 0.97), Color("#343a54"), 10)
	_sb_card = _make_sb(Color("#141724"), Color("#2a2f45"), 8)
	_sb_card_active = _make_sb(Color("#1e2436"), GOLD, 8, 2)
	_sb_face = _make_sb(Color("#0e1018"), Color("#3a3f58"), 4)
	_sb_chip_up = _make_sb(Color("#3a3320"), Color("#8a7440"), 5)
	_sb_chip_down = _make_sb(Color("#3a2230"), Color("#8a4a5a"), 5)
	_sb_chip_guard = _make_sb(Color("#1c3048"), Color("#4a7ab0"), 5)
	_sb_chip_dead = _make_sb(Color("#3a1c1c"), Color("#7a3a3a"), 5)
	_sb_hint = _make_sb(Color("#10121c"), Color("#262b40"), 6)
	_sb_modal = _make_sb(Color("#12141f"), GOLD, 12, 2)
	_sb_turnbar = _make_sb(Color(0.05, 0.055, 0.09, 0.86), Color("#343a54"), 8)
	_sb_turn_slot = _make_sb(Color("#12141f"), Color("#3a3f58"), 6)
	_sb_boss_tag = _make_sb(Color("#3a1e1e"), Color("#b0683a"), 4)
	_sb_btn = _make_sb(Color("#1c2030"), Color("#3c4360"), 6)
	_sb_btn_hover = _make_sb(Color("#2a3148"), GOLD, 6, 2)
	_sb_btn_pressed = _make_sb(Color("#3a3220"), GOLD, 6, 2)
	_sb_btn_disabled = _make_sb(Color("#14161f"), Color("#242838"), 6)


func _process(delta: float) -> void:
	var dirty := false
	if not _flashes.is_empty():
		for k in _flashes.keys():
			_flashes[k] = float(_flashes[k]) - delta * 4.0
			if float(_flashes[k]) <= 0.0:
				_flashes.erase(k)
		dirty = true
	if _target_side != "":
		dirty = true
	# 粒子
	if not _particles.is_empty():
		for p in _particles:
			p["life"] = float(p["life"]) - delta
			var v: Vector2 = p["vel"]
			v.y += float(p["grav"]) * delta
			p["vel"] = v
			p["pos"] = p["pos"] + v * delta
		_particles = _particles.filter(func(p): return float(p["life"]) > 0.0)
		dirty = true
	# 震屏
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		var k := clampf(_shake_t / 0.22, 0.0, 1.0)
		_shake_vec = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_amp * k
		dirty = true
	elif _shake_vec != Vector2.ZERO or _shake_amp != 0.0:
		_shake_vec = Vector2.ZERO
		_shake_amp = 0.0
		dirty = true
	# 开场横幅
	if _banner_t < _banner_dur:
		_banner_t += delta
		dirty = true
	# 当前行动者立绘前移
	var want_key := ""
	if not _current.is_empty():
		want_key = str(_current["key"])
	for u in enemies + heroes:
		var key := str(u["key"])
		var cur := float(_active_t.get(key, 0.0))
		var tgt := 1.0 if key == want_key else 0.0
		if not is_equal_approx(cur, tgt):
			_active_t[key] = move_toward(cur, tgt, delta * 7.0)
			dirty = true
	if dirty:
		queue_redraw()


# ------------------------------------------------------------------ 开始

func start(unit_ids: Array) -> void:
	enemies = []
	for i in unit_ids.size():
		enemies.append(_make_enemy(unit_ids[i], i))
	heroes = []
	for i in party.members.size():
		heroes.append(_make_hero(party.members[i], i))
	_assign_enemy_names()
	_log_lines.clear()
	_round_order = []
	_target_side = ""
	_phase = ""
	_hint_text = ""
	_result_panel = false
	_particles.clear()
	_shake_t = 0.0
	_shake_amp = 0.0
	_shake_vec = Vector2.ZERO
	_active_t.clear()
	var names: Array = []
	var boss_fight := false
	for e in enemies:
		names.append(e["name"])
		if e.get("boss", false):
			boss_fight = true
	_log("遭遇了 %s！" % "、".join(names))
	# 开场横幅
	_banner_text = "首 领 战" if boss_fight else "遭 遇 战"
	_banner_sub = "、".join(names)
	_banner_col = Color("#ffb3a0") if boss_fight else GOLD
	_banner_t = 0.0
	_banner_dur = 1.15
	queue_redraw()
	await get_tree().create_timer(1.2).timeout
	await _battle_loop()


func _make_hero(m: Dictionary, idx: int) -> Dictionary:
	return {
		"side": "hero", "idx": idx, "key": "h%d" % idx, "id": m["id"],
		"name": m["name"], "color": m["color"], "shape": "hero", "level": int(m["level"]),
		"hp": int(m["hp"]), "max_hp": int(m["max_hp"]),
		"mp": int(m["mp"]), "max_mp": int(m["max_mp"]),
		"atk": int(m["atk"]), "def": int(m["def"]), "mag": int(m["mag"]),
		"res": int(m["res"]), "spd": int(m["spd"]),
		"skills": party.skills_of(m),
		"guard": false, "buffs": {}, "dead": int(m["hp"]) <= 0,
		"exp": 0, "gold": 0,
	}


func _make_enemy(id: String, idx: int) -> Dictionary:
	var e: Dictionary = GameData.ENEMIES[id]
	return {
		"side": "enemy", "idx": idx, "key": "e%d" % idx,
		"name": e["name"], "color": e["color"], "shape": e["shape"], "level": 1,
		"hp": int(e["hp"]), "max_hp": int(e["hp"]),
		"mp": 0, "max_mp": 0,
		"atk": int(e["atk"]), "def": int(e["def"]), "mag": int(e["mag"]),
		"res": int(e["res"]), "spd": int(e["spd"]),
		"skills": e["skills"], "boss": e.get("boss", false),
		"guard": false, "buffs": {}, "dead": false,
		"exp": int(e["exp"]), "gold": int(e["gold"]),
	}


func _assign_enemy_names() -> void:
	var seen: Dictionary = {}
	for e in enemies:
		var base: String = e["name"]
		if seen.has(base):
			seen[base] = int(seen[base]) + 1
			e["name"] = "%s %s" % [base, String.chr(64 + int(seen[base]))]
		else:
			seen[base] = 0


# ------------------------------------------------------------------ 主循环

func _battle_loop() -> void:
	while not _over:
		var pre := _check_end()
		if pre != "":
			await _finish(pre)
			return
		var order := _turn_order()
		if order.is_empty():
			return
		_round_order = order
		queue_redraw()
		for u in order:
			if _over:
				break
			if u["dead"]:
				continue
			if u["side"] == "hero":
				await _hero_turn(u)
			else:
				await _enemy_turn(u)
			var res := _check_end()
			if res != "":
				await _finish(res)
				return
		if _over:
			break
		_tick_buffs()


func _turn_order() -> Array:
	var all: Array = []
	all.append_array(enemies)
	all.append_array(heroes)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a["spd"]) == float(b["spd"]):
			return a["side"] == "hero"
		return float(a["spd"]) > float(b["spd"])
	)
	return all


func _tick_buffs() -> void:
	for u in enemies + heroes:
		for stat in u["buffs"].keys():
			var b: Dictionary = u["buffs"][stat]
			b["turns"] = int(b["turns"]) - 1
			if int(b["turns"]) <= 0:
				u["buffs"].erase(stat)


func _check_end() -> String:
	if _alive("enemy").is_empty():
		return "win"
	if _alive("hero").is_empty():
		return "lose"
	return ""


func _sync_heroes() -> void:
	for h in heroes:
		party.members[int(h["idx"])]["hp"] = int(h["hp"])
		party.members[int(h["idx"])]["mp"] = int(h["mp"])


# ------------------------------------------------------------------ 行动

func _hero_turn(u: Dictionary) -> void:
	if u["dead"]:
		return
	u["guard"] = false          # 防御姿态持续到自己的下一次行动开始
	_current = u
	queue_redraw()
	var action := await _choose_action(u)
	_clear_menu()
	_phase = "行动中"
	_hint_text = ""
	queue_redraw()
	match action.get("kind", ""):
		"attack":
			await _do_attack(u, action["target"])
		"skill":
			await _do_skill(u, action["id"], action["target"])
		"item":
			await _do_item(u, action["id"], action["target"])
		"defend":
			u["guard"] = true
			_log("%s 摆出防御姿态。" % u["name"])
			await _wait(0.4)
		"flee":
			await _do_flee()
	_current = {}
	_phase = ""
	queue_redraw()


func _enemy_turn(u: Dictionary) -> void:
	if u["dead"]:
		return
	_current = u
	_phase = "行动中"
	_hint_text = ""
	queue_redraw()
	await _wait(0.25)
	var targets := _alive("hero")
	if targets.is_empty():
		_current = {}
		_phase = ""
		queue_redraw()
		return
	var sid := ""
	if not u["skills"].is_empty() and randf() < 0.45:
		sid = u["skills"][randi() % u["skills"].size()]
	if sid != "":
		var sk: Dictionary = GameData.SKILLS[sid]
		var tgt: Dictionary = u
		if sk["target"] != "self":
			tgt = targets[randi() % targets.size()]
		await _do_skill(u, sid, tgt)
	else:
		await _do_attack(u, targets[randi() % targets.size()])
	_current = {}
	_phase = ""
	queue_redraw()


func _do_attack(u: Dictionary, target: Dictionary) -> void:
	if target.is_empty() or target["dead"]:
		target = _first_alive(_other_side(u))
		if target.is_empty():
			return
	await _wait(0.15)
	var r := _calc_damage(u, target, "phys", 1.0)
	_sfx("hit", -3.0, 1.12 if u["side"] == "hero" else 0.92)
	_apply_damage(target, r["dmg"])
	_log("%s 攻击 %s，造成 %d 点伤害%s" % [u["name"], target["name"], r["dmg"], "（暴击！）" if r["crit"] else ""])
	_spawn_number(target, r["dmg"], r["crit"], false)
	_burst(_unit_pos(target), Color("#ffd24a") if r["crit"] else Color("#ff9a6a"), 16 if r["crit"] else 9)
	_shake(0.22, 6.0 if r["crit"] else (3.5 if u["side"] == "enemy" else 2.5))
	await _wait(0.55)


func _do_skill(u: Dictionary, sid: String, target: Dictionary) -> void:
	var sk: Dictionary = GameData.SKILLS[sid]
	u["mp"] = maxi(0, int(u["mp"]) - int(sk["mp"]))
	_log("%s 使用「%s」！" % [u["name"], sk["name"]])
	_sfx("magic", -4.0, 1.0 if u["side"] == "hero" else 0.85)
	await _wait(0.3)
	match sk["kind"]:
		"phys", "mag":
			var targets: Array = []
			if sk["target"] == "enemies":
				targets = _alive(_other_side(u))
			else:
				if target.is_empty() or target["dead"]:
					target = _first_alive(_other_side(u))
				if not target.is_empty():
					targets = [target]
			for t in targets:
				var r := _calc_damage(u, t, sk["kind"], float(sk["power"]))
				_sfx("hit", -5.0, 1.25 if sk["kind"] == "mag" else 1.05)
				_apply_damage(t, r["dmg"])
				_log("  %s 受到 %d 点伤害%s" % [t["name"], r["dmg"], "（暴击！）" if r["crit"] else ""])
				_spawn_number(t, r["dmg"], r["crit"], false)
				_burst(_unit_pos(t), Color("#ffb070") if sk["kind"] == "phys" else Color("#a8d4ff"), 10)
				if sk.has("drain"):
					var heal := int(round(r["dmg"] * float(sk["drain"])))
					u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + heal)
					_log("  %s 吸取了 %d 点生命。" % [u["name"], heal])
					_spawn_number(u, heal, false, true)
					_burst(_unit_pos(u), Color("#7be07b"), 8, 90.0, -120.0)
				if sk.has("debuff"):
					_apply_buff(t, sk["debuff"]["stat"], -float(sk["debuff"]["amount"]), int(sk["debuff"]["turns"]))
					_log("  %s 的%s下降了。" % [t["name"], _stat_name(sk["debuff"]["stat"])])
					_burst(_unit_pos(t), Color("#c9a0ff"), 6, 80.0, -60.0, 0.6)
			_shake(0.24, 5.0 if sk["target"] == "enemies" else (4.0 if u["side"] == "enemy" else 3.0))
			await _wait(0.6)
		"heal":
			var amount := int(sk["power"]) + int(round(_eff(u, "mag")))
			target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + amount)
			_sfx("heal", -5.0)
			_log("  %s 回复了 %d 点 HP。" % [target["name"], amount])
			_spawn_number(target, amount, false, true)
			_burst(_unit_pos(target) + Vector2(0, -10), Color("#7be07b"), 12, 90.0, -140.0, 0.7)
			await _wait(0.55)
		"buff":
			_apply_buff(u, sk["buff"]["stat"], float(sk["buff"]["amount"]), int(sk["buff"]["turns"]))
			_log("  %s 的%s提升了。" % [u["name"], _stat_name(sk["buff"]["stat"])])
			_burst(_unit_pos(u) + Vector2(0, -10), Color("#ffe6a0"), 10, 80.0, -120.0, 0.7)
			await _wait(0.45)


func _do_item(u: Dictionary, iid: String, target: Dictionary) -> void:
	var it: Dictionary = GameData.ITEMS[iid]
	party.remove_item(iid, 1)
	if it["kind"] == "heal_hp":
		var amount := int(it["value"])
		target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + amount)
		_sfx("heal", -5.0)
		_log("%s 使用%s，%s 回复了 %d 点 HP。" % [u["name"], it["name"], target["name"], amount])
		_spawn_number(target, amount, false, true)
		_burst(_unit_pos(target) + Vector2(0, -10), Color("#7be07b"), 12, 90.0, -140.0, 0.7)
	elif it["kind"] == "heal_mp":
		var amount := int(it["value"])
		target["mp"] = mini(int(target["max_mp"]), int(target["mp"]) + amount)
		_sfx("magic", -6.0, 1.3)
		_log("%s 使用%s，%s 回复了 %d 点 MP。" % [u["name"], it["name"], target["name"], amount])
		_spawn_number(target, amount, false, true)
		_burst(_unit_pos(target) + Vector2(0, -10), Color("#8ab8f5"), 12, 90.0, -140.0, 0.7)
	await _wait(0.55)


func _do_flee() -> void:
	for e in enemies:
		if e.get("boss", false):
			_log("强敌封住了退路，无法逃跑！")
			await _wait(0.5)
			return
	if randf() < 0.6:
		_log("成功逃走了！")
		await _wait(0.4)
		_finish("flee")
	else:
		_log("逃跑失败！")
		await _wait(0.5)


# ------------------------------------------------------------------ 结算

func _finish(res: String) -> void:
	if _over:
		return
	_over = true
	_sync_heroes()
	_clear_menu()
	_current = {}
	if res == "win":
		var exp := 0
		var gold := 0
		for e in enemies:
			exp += int(e["exp"])
			gold += int(e["gold"])
		party.gold += gold
		var msgs := party.gain_exp(exp)
		var body: Array = ["获得 %d 经验、%d 金币" % [exp, gold]]
		body.append_array(msgs)
		_sfx("victory", -2.0)
		_show_result("战 斗 胜 利", body)
		await _chosen
		finished.emit("win")
	elif res == "lose":
		_sfx("defeat", -2.0)
		_show_result("全 军 覆 没", ["队伍全灭了……", "回到村庄休整后重新出发。"])
		await _chosen
		finished.emit("lose")
	else:
		finished.emit("flee")


func _show_result(title: String, body: Array) -> void:
	_clear_menu()
	_result_title = title
	_result_body = body
	_result_panel = true
	_phase = ""
	_hint_text = ""
	_target_side = ""
	log_label.visible = false
	menu_box.position = Vector2(540, 474)
	_add_button("继续", func() -> void: _pick({"type": "continue"}), Vector2(200, 54), "")
	queue_redraw()


# ------------------------------------------------------------------ 数值

func _eff(u: Dictionary, stat: String) -> float:
	var v: float = float(u[stat])
	if u["buffs"].has(stat):
		v *= (1.0 + float(u["buffs"][stat]["amount"]))
	return v


func _calc_damage(attacker: Dictionary, target: Dictionary, kind: String, power: float) -> Dictionary:
	var atk_val: float
	var def_val: float
	if kind == "phys":
		atk_val = _eff(attacker, "atk")
		def_val = _eff(target, "def")
	else:
		atk_val = _eff(attacker, "mag") * 1.15
		def_val = _eff(target, "res")
	var dmg: float = atk_val * power - def_val * 0.8
	dmg = maxf(dmg, 1.0)
	var crit := randf() < 0.1
	if crit:
		dmg *= 1.5
	if target["guard"]:
		dmg *= 0.5
	dmg *= randf_range(0.92, 1.08)
	return {"dmg": maxi(1, int(round(dmg))), "crit": crit}


func _sfx(name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if audio != null:
		audio.play_sfx(name, vol_db, pitch)


func _apply_damage(target: Dictionary, dmg: int) -> void:
	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	_flashes[target["key"]] = 1.0
	if int(target["hp"]) <= 0:
		target["dead"] = true
		_log("%s 倒下了！" % target["name"])
	queue_redraw()


func _apply_buff(u: Dictionary, stat: String, amount: float, turns: int) -> void:
	# 同类效果只刷新时长并取更强的一档，不无限叠加；正负效果互相抵消
	var cur := 0.0
	var cur_turns := 0
	if u["buffs"].has(stat):
		cur = float(u["buffs"][stat]["amount"])
		cur_turns = int(u["buffs"][stat]["turns"])
	var merged := amount
	if cur != 0.0:
		if signf(cur) == signf(amount):
			merged = cur if absf(cur) >= absf(amount) else amount
		else:
			merged = cur + amount
	merged = clampf(merged, -0.75, 0.75)
	if absf(merged) < 0.001:
		u["buffs"].erase(stat)
	else:
		u["buffs"][stat] = {"amount": merged, "turns": maxi(cur_turns, turns)}


func _stat_name(stat: String) -> String:
	match stat:
		"atk": return "攻击"
		"def": return "防御"
		"mag": return "魔力"
		"res": return "魔抗"
		"spd": return "速度"
	return stat


func _units(side: String) -> Array:
	return enemies if side == "enemy" else heroes


func _other_side(u: Dictionary) -> String:
	return "hero" if u["side"] == "enemy" else "enemy"


func _alive(side: String) -> Array:
	var out: Array = []
	for u in _units(side):
		if not u["dead"]:
			out.append(u)
	return out


func _first_alive(side: String) -> Dictionary:
	var a := _alive(side)
	return a[0] if not a.is_empty() else {}


# ------------------------------------------------------------------ 菜单交互

func _pick(c: Dictionary) -> void:
	_choice = c
	_chosen.emit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _clear_menu() -> void:
	for c in menu_box.get_children():
		menu_box.remove_child(c)
		c.queue_free()


func _set_hint(t: String) -> void:
	if _hint_text == t:
		return
	_hint_text = t
	queue_redraw()


func _style_button(b: Button, font_size: int = 19) -> void:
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
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color("#5f6478"))


func _add_button(text: String, cb: Callable, sz: Vector2 = Vector2(210, 62), tip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = sz
	_style_button(b)
	b.pressed.connect(cb)
	if tip != "":
		b.mouse_entered.connect(func() -> void: _set_hint(tip))
	menu_box.add_child(b)
	return b


func _choose_action(u: Dictionary) -> Dictionary:
	while true:
		_clear_menu()
		menu_box.position = MENU_POS
		_phase = "选择行动"
		_hint_text = "选择行动指令"
		_add_button("攻击", func() -> void: _pick({"type": "attack"}), Vector2(210, 62), "普通攻击：对一名敌人造成物理伤害")
		_add_button("技能", func() -> void: _pick({"type": "skill"}), Vector2(210, 62), "消耗 MP 释放技能")
		_add_button("道具", func() -> void: _pick({"type": "item"}), Vector2(210, 62), "使用背包中的道具")
		_add_button("防御", func() -> void: _pick({"type": "defend"}), Vector2(210, 62), "受到的伤害减半，持续到下次行动")
		_add_button("逃跑", func() -> void: _pick({"type": "flee"}), Vector2(210, 62), "尝试脱离战斗（首领战无法逃跑）")
		queue_redraw()
		await _chosen
		var c: Dictionary = _choice
		match c["type"]:
			"attack":
				var t := await _choose_target("enemy")
				if t.is_empty():
					continue
				return {"kind": "attack", "target": t}
			"skill":
				var sid := await _choose_skill(u)
				if sid == "":
					continue
				var sk: Dictionary = GameData.SKILLS[sid]
				if sk["target"] == "self":
					return {"kind": "skill", "id": sid, "target": u}
				if sk["target"] == "enemies":
					return {"kind": "skill", "id": sid, "target": {}}
				var t2 := await _choose_target("hero" if sk["target"] == "ally" else "enemy")
				if t2.is_empty():
					continue
				return {"kind": "skill", "id": sid, "target": t2}
			"item":
				var iid := await _choose_item()
				if iid == "":
					continue
				var t3 := await _choose_target("hero")
				if t3.is_empty():
					continue
				return {"kind": "item", "id": iid, "target": t3}
			"defend":
				return {"kind": "defend"}
			"flee":
				return {"kind": "flee"}
	return {}


func _choose_target(side: String) -> Dictionary:
	var cands := _alive(side)
	if cands.is_empty():
		return {}
	if cands.size() == 1:
		return cands[0]
	_clear_menu()
	_phase = "选择目标"
	_hint_text = "选择一名队友作为目标" if side == "hero" else "选择一名敌人作为目标"
	_target_side = side
	_add_button("返回", func() -> void: _pick({"type": "cancel"}), Vector2(210, 62), "返回上一级")
	for u in cands:
		_add_button(str(u["name"]), _target_cb(u), Vector2(210, 62), "%s  HP %d / %d" % [u["name"], int(u["hp"]), int(u["max_hp"])])
	queue_redraw()
	await _chosen
	_target_side = ""
	queue_redraw()
	var c: Dictionary = _choice
	if c["type"] == "target":
		return c["unit"]
	return {}


func _target_cb(u: Dictionary) -> Callable:
	return func() -> void: _pick({"type": "target", "unit": u})


func _skill_cb(sid: String) -> Callable:
	return func() -> void: _pick({"type": "skill", "id": sid})


func _item_cb(iid: String) -> Callable:
	return func() -> void: _pick({"type": "item", "id": iid})


func _choose_skill(u: Dictionary) -> String:
	_clear_menu()
	_phase = "选择技能"
	_hint_text = "选择技能 · 悬停查看效果"
	_add_button("返回", func() -> void: _pick({"type": "cancel"}), Vector2(210, 62), "返回上一级")
	for sid in u["skills"]:
		var sk: Dictionary = GameData.SKILLS[sid]
		var enough: bool = int(u["mp"]) >= int(sk["mp"])
		var tip := "%s（消耗 %d MP）" % [sk["desc"], int(sk["mp"])] if enough else "MP 不足，无法使用（需要 %d MP）" % int(sk["mp"])
		var b := _add_button("%s %dMP" % [sk["name"], sk["mp"]], _skill_cb(sid), Vector2(210, 62), tip)
		if not enough:
			b.disabled = true
			b.text = "%s %dMP（不足）" % [sk["name"], sk["mp"]]
	queue_redraw()
	await _chosen
	var c: Dictionary = _choice
	if c["type"] == "skill":
		var sk2: Dictionary = GameData.SKILLS[c["id"]]
		if int(u["mp"]) < int(sk2["mp"]):
			_log("MP 不足！")
			await _wait(0.4)
			return ""
		return c["id"]
	return ""


func _choose_item() -> String:
	_clear_menu()
	_phase = "选择道具"
	_hint_text = "选择道具 · 悬停查看效果"
	_add_button("返回", func() -> void: _pick({"type": "cancel"}), Vector2(210, 62), "返回上一级")
	var any := false
	for iid in party.items:
		var n := int(party.items[iid])
		if n <= 0:
			continue
		any = true
		var it: Dictionary = GameData.ITEMS[iid]
		_add_button("%s x%d" % [it["name"], n], _item_cb(iid), Vector2(210, 62), "%s（剩余 %d 个）" % [it["desc"], n])
	if not any:
		_log("背包里没有可用的道具。")
		await _wait(0.5)
		return ""
	queue_redraw()
	await _chosen
	var c: Dictionary = _choice
	if c["type"] == "item":
		return c["id"]
	return ""


# ------------------------------------------------------------------ 日志与飘字

func _log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > 3:
		_log_lines.pop_front()
	log_label.text = "\n".join(_log_lines)


func _spawn_number(u: Dictionary, value: int, crit: bool, heal: bool) -> void:
	var l := Label.new()
	if heal:
		l.text = "+%d" % value
	else:
		l.text = ("%d!" % value) if crit else str(value)
	l.add_theme_font_size_override("font_size", 30 if crit else 24)
	l.add_theme_color_override("font_color", Color("#7be07b") if heal else (Color("#ffd24a") if crit else Color("#ff6b6b")))
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.position = _unit_pos(u) + Vector2(-30, -70)
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "position", l.position + Vector2(0, -44), 0.55)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.55)
	t.tween_callback(l.queue_free)


func _shake(t: float, amp: float) -> void:
	_shake_t = maxf(_shake_t, t)
	_shake_amp = maxf(_shake_amp, amp)


func _burst(center: Vector2, col: Color, n: int, speed: float = 150.0, gravity: float = 280.0, life: float = 0.5) -> void:
	for i in n:
		var ang := randf() * TAU
		var sp := randf_range(0.35, 1.0) * speed
		var lf := randf_range(0.55, 1.0) * life
		_particles.append({
			"pos": center + Vector2(randf_range(-12.0, 12.0), randf_range(-16.0, 12.0)),
			"vel": Vector2(cos(ang), sin(ang) * 0.85) * sp,
			"life": lf, "max": lf,
			"col": col, "size": randf_range(2.5, 5.5), "grav": gravity,
		})
	queue_redraw()


# ------------------------------------------------------------------ 绘制工具

func _text(pos: Vector2, text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = 0) -> void:
	if outline > 0:
		draw_string_outline(font, pos, text, align, width, size, outline, Color(0, 0, 0, 0.82))
	draw_string(font, pos, text, align, width, size, col)


func _tw(text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _diamond(center: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)
	]), col)


func _hp_color(ratio: float) -> Color:
	if ratio > 0.5:
		return Color("#4ade80")
	if ratio > 0.25:
		return Color("#f5b942")
	return Color("#ef5350")


# ------------------------------------------------------------------ 绘制

func _enemy_center_x(idx: int) -> float:
	var n := enemies.size()
	if n <= 1:
		return 810.0
	if n == 2:
		return 650.0 if idx == 0 else 970.0
	if idx == 0:
		return 500.0
	if idx == 1:
		return 790.0
	return 1080.0


func _enemy_rect(u: Dictionary) -> Rect2:
	var look: Dictionary = ENEMY_LOOK.get(u["shape"], {"h": 130.0, "bottom": 300.0})
	var h := float(look["h"])
	var cx := _enemy_center_x(int(u["idx"]))
	var tex := Portraits.enemy(u["shape"])
	var w := h * 0.95
	if tex != null:
		w = h * float(tex.get_width()) / float(tex.get_height())
	return Rect2(cx - w * 0.5, float(look["bottom"]) - h, w, h)


func _hero_rect(u: Dictionary) -> Rect2:
	var tex := Portraits.hero(u.get("id", ""))
	var h := HERO_H
	var w := h * 0.705
	if tex != null:
		w = h * float(tex.get_width()) / float(tex.get_height())
	var cx := float(HERO_X[int(u["idx"])])
	return Rect2(cx - w * 0.5, HERO_BOTTOM - h, w, h)


func _unit_rect(u: Dictionary) -> Rect2:
	return _enemy_rect(u) if u["side"] == "enemy" else _hero_rect(u)


func _unit_pos(u: Dictionary) -> Vector2:
	var r := _unit_rect(u)
	return r.position + r.size * 0.5


func _draw() -> void:
	# 战场（含震屏偏移）
	draw_set_transform(_shake_vec, 0.0, Vector2.ONE)
	_draw_backdrop()
	if not _result_panel:
		_draw_turn_order()
	for e in enemies:
		if not e["dead"]:
			_draw_enemy(e)
	for h in heroes:
		_draw_hero(h)
	if not _result_panel:
		_draw_target_markers()
	_draw_particles()
	if _banner_t < _banner_dur and _banner_text != "":
		_draw_banner()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 消息窗（不随震屏抖动）
	draw_style_box(_sb_log, Rect2(20, 372, 1240, 78))
	draw_rect(Rect2(30, 388, 3, 46), Color(GOLD, 0.7))
	_draw_hud()
	if _result_panel:
		_draw_result()


func _draw_backdrop() -> void:
	var bg: Texture2D = Portraits.backdrop(party.map_id) if party != null else null
	if bg == null:
		draw_rect(Rect2(0, 0, 1280, 720), Color("#101018"))
		draw_rect(Rect2(0, 236, 1280, 128), Color("#1a2a1e"))
		draw_line(Vector2(0, 236), Vector2(1280, 236), Color("#2c4430"), 2.0)
		return
	# 场景背景图铺满战斗区（按比例居中裁切）
	var iw := float(bg.get_width())
	var ih := float(bg.get_height())
	var sc := maxf(1280.0 / iw, FIELD_H / ih)
	var w := iw * sc
	var h := ih * sc
	draw_texture_rect(bg, Rect2((1280.0 - w) * 0.5, (FIELD_H - h) * 0.5, w, h), false)
	draw_rect(Rect2(0, 0, 1280, FIELD_H), Color(0.04, 0.04, 0.09, 0.2))
	# 底部分段渐暗，让名字与血条更清楚
	for i in 10:
		var a := float(i + 1) / 10.0
		draw_rect(Rect2(0, FIELD_H - 100 + i * 10, 1280, 10), Color(0.02, 0.02, 0.05, 0.55 * a))


func _draw_ground_shadow(center: Vector2, radius: float) -> void:
	draw_set_transform(center + _shake_vec, 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.36))
	draw_set_transform(_shake_vec, 0.0, Vector2.ONE)


func _draw_particles() -> void:
	for p in _particles:
		var k := clampf(float(p["life"]) / float(p["max"]), 0.0, 1.0)
		var c: Color = p["col"]
		c.a = k
		draw_circle(p["pos"], float(p["size"]) * (0.35 + 0.65 * k), c)


func _draw_banner() -> void:
	var t := _banner_t
	var d := _banner_dur
	var a := 1.0
	if t < 0.16:
		a = t / 0.16
	elif t > d - 0.24:
		a = maxf(0.0, (d - t) / 0.24)
	var e := 1.0 - pow(1.0 - clampf(t / 0.2, 0.0, 1.0), 3.0)
	var cy := 178.0
	var bw := 780.0 * e
	var x0 := 640.0 - bw * 0.5
	draw_rect(Rect2(x0, cy - 34.0, bw, 68.0), Color(0.04, 0.04, 0.07, 0.8 * a))
	draw_rect(Rect2(x0, cy - 34.0, bw, 2.0), Color(GOLD, 0.85 * a))
	draw_rect(Rect2(x0, cy + 32.0, bw, 2.0), Color(GOLD, 0.85 * a))
	if e > 0.5:
		_diamond(Vector2(x0, cy), 5.0, Color(GOLD, a))
		_diamond(Vector2(x0 + bw, cy), 5.0, Color(GOLD, a))
	_text(Vector2(0, cy + 15.0), _banner_text, 42, Color(_banner_col, a), HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 5)
	if _banner_sub != "":
		_text(Vector2(0, cy + 62.0), _banner_sub, 18, Color(0.92, 0.89, 0.8, a), HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 4)


func _draw_turn_order() -> void:
	var order: Array = _round_order if not _round_order.is_empty() else _turn_order()
	var units: Array = []
	for u in order:
		if not u["dead"]:
			units.append(u)
	if units.is_empty():
		return
	var x0 := 22.0
	var y0 := 14.0
	var slot := 36.0
	var gap := 6.0
	var caption_w := 74.0
	var w := caption_w + units.size() * (slot + gap) + 8.0
	draw_style_box(_sb_turnbar, Rect2(x0, y0, w, slot + 12.0))
	_text(Vector2(x0 + 10.0, y0 + 27.0), "行动顺序", 14, Color("#d8d2be"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 3)
	for i in units.size():
		var u: Dictionary = units[i]
		var bx := x0 + caption_w + i * (slot + gap)
		var by := y0 + 6.0
		var box := Rect2(bx, by, slot, slot)
		var cur: bool = not _current.is_empty() and _current.get("key", "") == u["key"]
		draw_style_box(_sb_turn_slot, box)
		var face := Portraits.hero_face(u.get("id", "")) if u["side"] == "hero" else null
		if face != null:
			draw_texture_rect(face, box.grow(-2.0), false)
		else:
			var c := Color(u["color"])
			draw_rect(box.grow(-2.0), c.darkened(0.1) if u["side"] == "enemy" else c.darkened(0.35))
			_text(Vector2(bx, by + 25.0), str(u["name"]).substr(0, 1), 18, Color("#ffffff"), HORIZONTAL_ALIGNMENT_CENTER, slot, 3)
		if cur:
			draw_rect(box.grow(1.0), GOLD, false, 2.0)


func _draw_target_markers() -> void:
	if _target_side == "":
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var col := Color(1.0, 0.9, 0.63, 0.5 + 0.45 * pulse)
	for u in _units(_target_side):
		if u["dead"]:
			continue
		var r := _unit_rect(u)
		_draw_corner_frame(r.grow(6.0), col)
		var ax := r.position.x + r.size.x * 0.5
		var ay := r.position.y - 24.0 + 6.0 * pulse
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax - 11, ay - 14), Vector2(ax + 11, ay - 14), Vector2(ax, ay)
		]), Color(1.0, 0.9, 0.63, 0.9))


func _draw_corner_frame(r: Rect2, col: Color) -> void:
	var l := 18.0
	var w := 3.0
	draw_line(r.position, r.position + Vector2(l, 0), col, w)
	draw_line(r.position, r.position + Vector2(0, l), col, w)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - l, r.position.y), col, w)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + l), col, w)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + l, r.end.y), col, w)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - l), col, w)
	draw_line(r.end, Vector2(r.end.x - l, r.end.y), col, w)
	draw_line(r.end, Vector2(r.end.x, r.end.y - l), col, w)


func _draw_enemy(u: Dictionary) -> void:
	var r := _enemy_rect(u)
	var cx := _enemy_center_x(int(u["idx"]))
	var k := clampf(float(_active_t.get(u["key"], 0.0)), 0.0, 1.0)
	# 当前行动者前移 + 略微放大（底边保持落地）
	if k > 0.0:
		var grow := r.size * (0.05 * k)
		r = Rect2(r.position - Vector2(grow.x * 0.5 + 16.0 * k, grow.y), r.size + grow)
	var bottom := r.position.y + r.size.y
	var flash := clampf(float(_flashes.get(u["key"], 0.0)), 0.0, 1.0)
	var tex := Portraits.enemy(u["shape"])
	var boss: bool = u.get("boss", false)
	_draw_ground_shadow(Vector2(cx - 16.0 * k, bottom - 2.0), r.size.x * 0.44)
	if k > 0.0:
		# 当前行动者背后的柔光
		var gc := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.52)
		draw_set_transform(gc + _shake_vec, 0.0, Vector2(0.82, 1.12))
		draw_circle(Vector2.ZERO, r.size.x * 0.52, Color(GOLD, 0.09 * k))
		draw_circle(Vector2.ZERO, r.size.x * 0.40, Color(GOLD, 0.10 * k))
		draw_set_transform(_shake_vec, 0.0, Vector2.ONE)
	if tex != null:
		var mod := Color(1, 1, 1).lerp(Color(1.0, 0.42, 0.42), flash)
		draw_texture_rect(tex, r, false, mod)
	else:
		_draw_enemy_shape(u, Vector2(cx, r.position.y + r.size.y * 0.55), r.size.y / 130.0, flash)
	# 名字牌
	var nsize := 19 if boss else 17
	_label(Vector2(cx - 150.0, bottom + 19.0), str(u["name"]), 300.0, nsize, Color("#ffffff"))
	if boss:
		var nw := _tw(str(u["name"]), nsize)
		var tag_w := _tw("首领", 12) + 14.0
		var tx := cx - nw * 0.5 - tag_w - 8.0
		draw_style_box(_sb_boss_tag, Rect2(tx, bottom + 3.0, tag_w, 20.0))
		_text(Vector2(tx, bottom + 18.0), "首领", 12, Color("#ffd9a0"), HORIZONTAL_ALIGNMENT_CENTER, tag_w)
	# 血条与数值
	var bw := 168.0 if boss else 124.0
	var by := bottom + 25.0
	_bar(Vector2(cx - bw * 0.5, by), bw, 10.0, int(u["hp"]), int(u["max_hp"]), Color("#e05a5a"))
	_label(Vector2(cx - 70.0, by + 23.0), "%d / %d" % [int(u["hp"]), int(u["max_hp"])], 140.0, 13, Color("#ddd6c4"))
	# 当前行动者指示
	if not _current.is_empty() and _current.get("key", "") == u["key"]:
		var ax := r.position.x - 12.0
		var ay := r.position.y + r.size.y * 0.4
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax - 8, ay - 8), Vector2(ax + 4, ay), Vector2(ax - 8, ay + 8)
		]), GOLD)


func _label(pos: Vector2, text: String, width: float, size: int, col: Color) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


func _draw_enemy_shape(u: Dictionary, center: Vector2, s: float, flash: float) -> void:
	var col := Color(u["color"])
	col = col.lerp(Color("#ffffff"), flash)
	var dark := Color("#20202a")
	draw_set_transform(center + _shake_vec, 0.0, Vector2(s, s))
	var p := Vector2.ZERO
	match u["shape"]:
		"slime":
			draw_circle(p + Vector2(0, 4), 34.0, col)
			draw_circle(p + Vector2(-12, -6), 5.0, dark)
			draw_circle(p + Vector2(12, -6), 5.0, dark)
			draw_arc(p + Vector2(0, -2), 12.0, 0.3, PI - 0.3, 12, dark, 3.0)
		"wolf":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-28, -16), p + Vector2(-16, -50), p + Vector2(-6, -22)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(28, -16), p + Vector2(16, -50), p + Vector2(6, -22)]), col)
			draw_circle(p, 32.0, col)
			draw_circle(p + Vector2(-11, -4), 4.5, dark)
			draw_circle(p + Vector2(11, -4), 4.5, dark)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 12), p + Vector2(7, 12), p + Vector2(0, 22)]), Color("#f0e0d0"))
		"goblin":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-28, -14), p + Vector2(-56, -24), p + Vector2(-30, 4)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(28, -14), p + Vector2(56, -24), p + Vector2(30, 4)]), col)
			draw_circle(p, 32.0, col)
			draw_circle(p + Vector2(-11, -5), 5.0, dark)
			draw_circle(p + Vector2(11, -5), 5.0, dark)
			draw_line(p + Vector2(-8, 12), p + Vector2(8, 12), dark, 3.0)
		"skeleton":
			draw_circle(p, 30.0, col)
			draw_circle(p + Vector2(-11, -7), 6.5, dark)
			draw_circle(p + Vector2(11, -7), 6.5, dark)
			draw_rect(Rect2(p + Vector2(-10, 14), Vector2(20, 4)), dark)
			draw_rect(Rect2(p + Vector2(-6, 20), Vector2(4, 5)), dark)
			draw_rect(Rect2(p + Vector2(2, 20), Vector2(4, 5)), dark)
		"bat":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -6), p + Vector2(-62, -30), p + Vector2(-48, 8), p + Vector2(-18, 12)]), col.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([p + Vector2(14, -6), p + Vector2(62, -30), p + Vector2(48, 8), p + Vector2(18, 12)]), col.darkened(0.15))
			draw_circle(p, 24.0, col)
			draw_circle(p + Vector2(-8, -4), 4.0, dark)
			draw_circle(p + Vector2(8, -4), 4.0, dark)
		"dragon":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -12), p + Vector2(-96, -66), p + Vector2(-82, 12), p + Vector2(-36, 28)]), col.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([p + Vector2(30, -12), p + Vector2(96, -66), p + Vector2(82, 12), p + Vector2(36, 28)]), col.darkened(0.25))
			draw_circle(p, 48.0, col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -40), p + Vector2(-16, -74), p + Vector2(-4, -42)]), col.lightened(0.2))
			draw_colored_polygon(PackedVector2Array([p + Vector2(26, -40), p + Vector2(16, -74), p + Vector2(4, -42)]), col.lightened(0.2))
			draw_circle(p + Vector2(-17, -8), 8.0, Color("#ffe066"))
			draw_circle(p + Vector2(17, -8), 8.0, Color("#ffe066"))
			draw_circle(p + Vector2(-17, -8), 3.5, dark)
			draw_circle(p + Vector2(17, -8), 3.5, dark)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 16), p + Vector2(12, 16), p + Vector2(0, 34)]), Color("#ffe066"))
	draw_set_transform(_shake_vec, 0.0, Vector2.ONE)


func _draw_hero(u: Dictionary) -> void:
	var r := _hero_rect(u)
	var cx := float(HERO_X[int(u["idx"])])
	var k := clampf(float(_active_t.get(u["key"], 0.0)), 0.0, 1.0)
	# 当前行动者前移 + 略微放大（底边保持落地）
	if k > 0.0 and not u["dead"]:
		var grow := r.size * (0.05 * k)
		r = Rect2(r.position - Vector2(grow.x * 0.5 - 16.0 * k, grow.y), r.size + grow)
		var gc := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.52)
		draw_set_transform(gc + _shake_vec, 0.0, Vector2(0.82, 1.12))
		draw_circle(Vector2.ZERO, r.size.x * 0.52, Color(GOLD, 0.09 * k))
		draw_circle(Vector2.ZERO, r.size.x * 0.40, Color(GOLD, 0.10 * k))
		draw_set_transform(_shake_vec, 0.0, Vector2.ONE)
	var p := Vector2(cx + 16.0 * k, 316.0)
	var tex := Portraits.hero(u.get("id", ""))
	var flash := clampf(float(_flashes.get(u["key"], 0.0)), 0.0, 1.0)
	if tex != null:
		var mod := Color(1, 1, 1)
		if u["dead"]:
			mod = Color(0.34, 0.36, 0.45, 0.82)
		elif flash > 0.0:
			mod = Color(1, 1, 1).lerp(Color(1.0, 0.45, 0.45), flash)
		draw_texture_rect(tex, r, false, mod)
	else:
		var col := Color(u["color"])
		if u["dead"]:
			col = col.darkened(0.55)
		draw_circle(p + Vector2(0, 14), 14.0, Color("#00000055"))
		draw_rect(Rect2(p + Vector2(-14, -6), Vector2(28, 24)), col)
		draw_circle(p + Vector2(0, -18), 12.0, Color("#f0d8b8") if not u["dead"] else Color("#8a8a8a"))
	if u["guard"]:
		draw_rect(r.grow(3.0), Color("#ffe6a0cc"), false, 2.0)
	if u["dead"]:
		draw_line(r.position + Vector2(r.size.x * 0.22, r.size.y * 0.64), r.position + Vector2(r.size.x * 0.8, r.size.y * 0.94), Color("#ff5555"), 4.0)
	var name_col := Color("#8f8f9e") if u["dead"] else Color("#ffffff")
	_label(Vector2(cx + 16.0 * k - 80.0, r.position.y - 8.0), str(u["name"]), 160.0, 15, name_col)
	if not _current.is_empty() and _current.get("key", "") == u["key"]:
		var ax := r.position.x - 14.0
		var ay := r.position.y + 34.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 8, ay - 8), Vector2(ax + 4, ay), Vector2(ax - 8, ay + 8)]), GOLD)


func _draw_hud() -> void:
	draw_style_box(_sb_hud, Rect2(20, 456, 1240, 250))
	# 顶部金线与角饰
	draw_rect(Rect2(40, 459, 1200, 1), Color(GOLD, 0.45))
	_diamond(Vector2(32, 459.5), 3.5, Color(GOLD, 0.75))
	_diamond(Vector2(1248, 459.5), 3.5, Color(GOLD, 0.75))
	# 左右分隔
	draw_rect(Rect2(556, 472, 1, 216), Color("#2c3044"))
	_diamond(Vector2(556.5, 580), 4.0, Color("#5a6080"))
	for i in heroes.size():
		_draw_hero_card(heroes[i], i)
	_draw_command_panel()


func _draw_hero_card(h: Dictionary, i: int) -> void:
	var rect := Rect2(34.0, 470.0 + i * 112.0, 510.0, 106.0)
	var active: bool = not _current.is_empty() and _current.get("key", "") == h["key"]
	var dead: bool = h["dead"]
	draw_style_box(_sb_card_active if active else _sb_card, rect)
	if active:
		draw_rect(Rect2(rect.position.x, rect.position.y + 18.0, 4.0, rect.size.y - 36.0), GOLD)
	# 头像
	var prect := Rect2(rect.position.x + 14.0, rect.position.y + 13.0, 80.0, 80.0)
	var face := Portraits.hero_face(h.get("id", ""))
	draw_style_box(_sb_face, prect.grow(2.0))
	if face != null:
		var mod := Color(0.45, 0.47, 0.56, 0.9) if dead else Color(1, 1, 1)
		draw_texture_rect(face, prect, false, mod)
	else:
		draw_rect(prect, Color(h["color"]).darkened(0.35 if dead else 0.1))
		_text(Vector2(prect.position.x, prect.position.y + 54.0), str(h["name"]).substr(0, 1), 36, Color("#ffffff"), HORIZONTAL_ALIGNMENT_CENTER, prect.size.x, 3)
	draw_rect(prect.grow(2.0), GOLD if active else Color("#5a6080"), false, 2.0 if active else 1.0)
	# 名字 / 称号 / 等级
	var tx := prect.end.x + 14.0
	var ty := rect.position.y
	var name_col := Color("#8f8f9e") if dead else Color("#ffffff")
	_text(Vector2(tx, ty + 28.0), str(h["name"]), 21, name_col)
	var title := str(GameData.HEROES.get(h.get("id", ""), {}).get("title", ""))
	if title != "":
		_text(Vector2(tx + _tw(str(h["name"]), 21) + 10.0, ty + 27.0), title, 14, Color("#5f6278") if dead else Color("#8f93aa"))
	_text(Vector2(rect.end.x - 84.0, ty + 27.0), "Lv %d" % int(h["level"]), 17, Color("#7a7460") if dead else GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 70.0)
	# HP / MP
	var bx := tx + 28.0
	var bw := 262.0
	var hp_ratio := float(int(h["hp"])) / maxf(1.0, float(int(h["max_hp"])))
	_text(Vector2(tx, ty + 54.0), "HP", 13, Color("#8fd6a0"))
	_bar(Vector2(bx, ty + 42.0), bw, 15.0, int(h["hp"]), int(h["max_hp"]), Color("#4a4f60") if dead else _hp_color(hp_ratio))
	_text(Vector2(rect.end.x - 100.0, ty + 56.0), "%d / %d" % [int(h["hp"]), int(h["max_hp"])], 15, Color("#cfe8cf"), HORIZONTAL_ALIGNMENT_RIGHT, 86.0)
	_text(Vector2(tx, ty + 78.0), "MP", 13, Color("#8ab8f5"))
	_bar(Vector2(bx, ty + 67.0), bw, 12.0, int(h["mp"]), int(h["max_mp"]), Color("#3a4154") if dead else Color("#60a5fa"))
	_text(Vector2(rect.end.x - 100.0, ty + 79.0), "%d / %d" % [int(h["mp"]), int(h["max_mp"])], 15, Color("#cfe0f5"), HORIZONTAL_ALIGNMENT_RIGHT, 86.0)
	# 状态标签
	var chips: Array = []
	if dead:
		chips.append(["已倒下", Color("#ff9a9a"), _sb_chip_dead])
	else:
		if h["guard"]:
			chips.append(["防御中", Color("#9fd0ff"), _sb_chip_guard])
		for stat in h["buffs"]:
			var b: Dictionary = h["buffs"][stat]
			var amt := int(round(float(b["amount"]) * 100.0))
			if amt > 0:
				chips.append(["%s +%d%%" % [_stat_name(stat), amt], Color("#ffe6a0"), _sb_chip_up])
			else:
				chips.append(["%s %d%%" % [_stat_name(stat), amt], Color("#ffa0b0"), _sb_chip_down])
	var cx := tx
	var cy := ty + 82.0
	for c in chips:
		var cw := _tw(str(c[0]), 13) + 16.0
		if cx + cw > rect.end.x - 14.0:
			break
		draw_style_box(c[2], Rect2(cx, cy, cw, 20.0))
		_text(Vector2(cx, cy + 15.0), str(c[0]), 13, c[1], HORIZONTAL_ALIGNMENT_CENTER, cw)
		cx += cw + 6.0


func _draw_command_panel() -> void:
	var x := 578.0
	# 当前行动者
	if not _current.is_empty():
		var actor := str(_current["name"])
		var is_enemy: bool = _current["side"] == "enemy"
		if is_enemy:
			_text(Vector2(x, 488.0), "◆ %s 行动中" % actor, 19, Color("#ffb3a0"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 3)
		else:
			_text(Vector2(x, 488.0), "▶ %s 的回合" % actor, 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 3)
	if _phase != "":
		_text(Vector2(1100.0, 487.0), _phase, 15, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 136.0)
	# 底部提示条
	if not _result_panel:
		draw_style_box(_sb_hint, Rect2(x, 650, 658, 40))
		var hint := _hint_text if _hint_text != "" else " "
		_text(Vector2(x, 676.0), hint, 15, Color("#b9b3a0"), HORIZONTAL_ALIGNMENT_CENTER, 658.0)


func _draw_result() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.05, 0.62))
	draw_style_box(_sb_modal, Rect2(340, 176, 600, 364))
	# 标题
	_text(Vector2(340, 242), _result_title, 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 4)
	var tw := _tw(_result_title, 34)
	var tx := 640.0 - tw * 0.5
	_diamond(Vector2(tx - 20.0, 226.0), 5.0, Color(GOLD, 0.9))
	_diamond(Vector2(tx + tw + 20.0, 226.0), 5.0, Color(GOLD, 0.9))
	draw_rect(Rect2(372, 262, 536, 1), Color(GOLD, 0.3))
	# 正文
	var n := maxi(1, _result_body.size())
	var body_top := 278.0
	var body_h := 168.0
	var lh := minf(32.0, body_h / float(n))
	var fs := 21
	if n > 6:
		fs = 16
	elif n > 4:
		fs = 18
	var y0 := body_top + (body_h - lh * float(n)) * 0.5 + float(fs) * 0.85
	for i in _result_body.size():
		var line: String = str(_result_body[i])
		var col := TEXT_MAIN
		if "升到了" in line:
			col = GOLD
		elif "习得" in line:
			col = Color("#a8d4ff")
		_text(Vector2(356, y0 + i * lh), line, fs, col, HORIZONTAL_ALIGNMENT_CENTER, 568.0, 3)


func _bar(pos: Vector2, w: float, h: float, cur: int, mx: int, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Color("#171923"))
	var ratio := clampf(float(cur) / maxf(1.0, float(mx)), 0.0, 1.0)
	if ratio > 0.0:
		var fw := maxf(2.0, w * ratio)
		draw_rect(Rect2(pos, Vector2(fw, h)), col)
		draw_rect(Rect2(pos, Vector2(fw, maxf(2.0, h * 0.38))), col.lightened(0.28))
	draw_rect(Rect2(pos, Vector2(w, h)), Color("#00000099"), false, 1.0)
