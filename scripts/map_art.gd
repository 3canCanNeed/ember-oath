class_name MapArt
extends RefCounted
## 地图与小人的矢量绘制：草叶、花、水面涟漪、整栋房屋、岩石、水晶、角色与怪物棋子。
## 所有细节都由格子坐标哈希决定，同一张地图每次绘制完全一致。

const T := 48.0
const OFF := Vector2(64, 72)


# ------------------------------------------------------------------ 基础

static func _tp(x: int, y: int) -> Vector2:
	return OFF + Vector2(x * T, y * T)


static func _rnd(x: int, y: int, k: int = 0) -> float:
	var n: int = (x * 374761393 + y * 668265263 + k * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


static func _pg(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p)
	return out


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func _label(ci: CanvasItem, font: Font, center: Vector2, text: String, size: int, color: Color) -> void:
	if font == null:
		return
	var pos := center - Vector2(70, 0)
	ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 140, size, 4, Color("#0a0a10dd"))
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 140, size, color)


# ------------------------------------------------------------------ 地面

static func _snoise(x: float, y: float, seedv: int) -> float:
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var fx := x - float(x0)
	var fy := y - float(y0)
	var sx := fx * fx * (3.0 - 2.0 * fx)
	var sy := fy * fy * (3.0 - 2.0 * fy)
	var a := _rnd(x0, y0, seedv)
	var b := _rnd(x0 + 1, y0, seedv)
	var c := _rnd(x0, y0 + 1, seedv)
	var d := _rnd(x0 + 1, y0 + 1, seedv)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)


static func _ground_color(theme: String, x: int, y: int) -> Color:
	var n := _snoise(x * 0.42 + 3.1, y * 0.42 + 1.7, 91)
	var n2 := _snoise(x * 0.9 + 7.0, y * 0.9 + 5.0, 131)
	match theme:
		"cave":
			return Color("#3d3d48").lerp(Color("#4c4c59"), n)
		"village":
			return Color("#598648").lerp(Color("#64934f"), n).lerp(Color("#5d8c4c"), n2 * 0.5)
	return Color("#558a45").lerp(Color("#639b4e"), n).lerp(Color("#5a9249"), n2 * 0.5)


static func draw_ground(ci: CanvasItem, tiles: Array, theme: String) -> void:
	# 第一遍：连续底色（平滑噪声渐变，避免逐格色块拼接）
	for y in GameData.MAP_H:
		var row: String = tiles[y]
		for x in GameData.MAP_W:
			var p := _tp(x, y)
			if row[x] == "~":
				var wn := _snoise(x * 0.5 + 2.0, y * 0.5 + 4.0, 93)
				ci.draw_rect(Rect2(p, Vector2(T, T)), Color("#2c6a98").lerp(Color("#3a80b4"), wn))
			else:
				ci.draw_rect(Rect2(p, Vector2(T, T)), _ground_color(theme, x, y))
	# 第二遍：地表细节（可跨格，不会被相邻格底色盖住）
	for y in GameData.MAP_H:
		var row2: String = tiles[y]
		for x in GameData.MAP_W:
			var ch := row2[x]
			var p2 := _tp(x, y)
			if ch == "~":
				_water_detail(ci, p2, x, y, tiles)
			elif ch == "#" or ch == "T" or ch == "H" or ch == "D":
				pass
			elif theme == "cave":
				_cave_detail(ci, p2, x, y)
			elif theme == "village":
				_village_detail(ci, p2, x, y)
			else:
				_field_detail(ci, p2, x, y)
	# 第三遍：房屋、树、森林墙、洞壁
	if theme == "village":
		for h in _house_blocks(tiles):
			_draw_house(ci, h)
	for y in GameData.MAP_H:
		var row3: String = tiles[y]
		for x in GameData.MAP_W:
			var ch2 := row3[x]
			if ch2 == "#":
				if theme == "cave":
					_cave_wall(ci, _tp(x, y), x, y, tiles)
				else:
					_forest_tile(ci, _tp(x, y), x, y)
			elif ch2 == "T":
				_tree(ci, _tp(x, y), x, y)


static func _field_detail(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	var cl := _snoise(x * 0.33 + 2.0, y * 0.33 + 9.0, 77)
	if cl > 0.58:
		_blades(ci, p, x, y, 5, Color("#7dbb62"), Color("#44763c"), 6.0)
	else:
		_blades(ci, p, x, y, 2, Color("#74b05c"), Color("#4a7d41"), 5.0)
	# 花：成片但稀疏，白 / 黄 / 紫三色
	var fl := _snoise(x * 0.27 + 11.0, y * 0.27 + 4.0, 53)
	if fl > 0.68 and _rnd(x, y, 8) > 0.35:
		var fc := p + Vector2(9.0 + 28.0 * _rnd(x, y, 9), 9.0 + 28.0 * _rnd(x, y, 10))
		var col := Color("#f6f2e4")
		if _rnd(x, y, 11) <= 0.55:
			col = Color("#f4d15c") if _rnd(x, y, 12) > 0.5 else Color("#c79ae8")
		_flower(ci, fc, col, x + y)
		if _rnd(x, y, 13) > 0.55:
			_flower(ci, fc + Vector2(10.0 - 5.0 * _rnd(x, y, 14), 6.0), col, x * 3 + y)


static func _village_detail(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	_blades(ci, p, x, y, 2, Color("#7bb160"), Color("#496f3e"), 5.0)
	# 踩实的土面：低频噪声成片出现，柔和边缘
	var dn := _snoise(x * 0.36 + 5.0, y * 0.36 + 2.0, 61)
	if dn > 0.66:
		var dc := p + Vector2(12.0 + 24.0 * _rnd(x, y, 21), 12.0 + 24.0 * _rnd(x, y, 22))
		ellipse(ci, dc, 26.0, 17.0, Color("#8a7c58a8"))
		ellipse(ci, dc + Vector2(-3, -2), 16.0, 9.0, Color("#978a6678"))
		if _rnd(x, y, 23) > 0.4:
			ci.draw_circle(dc + Vector2(7, 4), 1.7, Color("#6d6045"))
		if _rnd(x, y, 24) > 0.5:
			ci.draw_circle(dc + Vector2(-8, 5), 1.4, Color("#6d6045"))
	elif dn < 0.34 and _rnd(x, y, 25) > 0.55:
		_blades(ci, p + Vector2(6, 6), x, y, 3, Color("#84bb66"), Color("#4c7542"), 5.0)
	if _rnd(x, y, 26) > 0.86:
		_flower(ci, p + Vector2(10.0 + 26.0 * _rnd(x, y, 27), 10.0 + 26.0 * _rnd(x, y, 28)),
			Color("#f4d15c") if _rnd(x, y, 29) > 0.5 else Color("#f6f2e4"), x + y)


static func _cave_detail(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	# 大块岩面
	var rn := _snoise(x * 0.3 + 8.0, y * 0.3 + 3.0, 67)
	if rn > 0.64:
		var c := p + Vector2(14.0 + 20.0 * _rnd(x, y, 61), 14.0 + 20.0 * _rnd(x, y, 62))
		ellipse(ci, c, 21.0, 15.0, Color(0.24, 0.24, 0.3, 0.45))
		ellipse(ci, c + Vector2(-3, -3), 13.0, 8.0, Color(0.33, 0.33, 0.4, 0.4))
	# 碎石
	if _rnd(x, y, 30) > 0.68:
		var sp := p + Vector2(10.0 + 26.0 * _rnd(x, y, 31), 10.0 + 26.0 * _rnd(x, y, 32))
		ellipse(ci, sp, 3.2, 2.2, Color("#5f5f70"))
		ci.draw_circle(sp + Vector2(-0.8, -0.8), 1.1, Color("#7a7a8c"))
	# 裂纹
	if _rnd(x, y, 33) > 0.84:
		var c0 := p + Vector2(10.0 + 22.0 * _rnd(x, y, 34), 20.0 + 8.0 * _rnd(x, y, 35))
		ci.draw_polyline(_pg([c0, c0 + Vector2(7, -4), c0 + Vector2(12, 2), c0 + Vector2(20, -3)]), Color("#2c2c35cc"), 1.5)
	# 苔藓
	var mn := _snoise(x * 0.4 + 1.0, y * 0.4 + 6.0, 39)
	if mn > 0.73:
		var mc := p + Vector2(14.0 + 20.0 * _rnd(x, y, 36), 14.0 + 20.0 * _rnd(x, y, 37))
		ellipse(ci, mc, 10.0, 6.5, Color("#3f6046aa"))
		ellipse(ci, mc + Vector2(-2, -1.5), 5.5, 3.2, Color("#4f7654aa"))


static func _blades(ci: CanvasItem, p: Vector2, x: int, y: int, n: int, light: Color, dark: Color, h: float) -> void:
	for i in n:
		var bx := p.x + 3.0 + _rnd(x, y, 10 + i) * (T - 6.0)
		var by := p.y + 7.0 + _rnd(x, y, 30 + i) * (T - 9.0)
		var col := light if _rnd(x, y, 50 + i) > 0.45 else dark
		var lean := (_rnd(x, y, 70 + i) - 0.5) * 5.0
		ci.draw_line(Vector2(bx, by), Vector2(bx + lean, by - h - 2.0 * _rnd(x, y, 90 + i)), col, 1.4)


static func _flower(ci: CanvasItem, c: Vector2, col: Color, seedv: int) -> void:
	ci.draw_line(c, c + Vector2(0, 5), Color("#3f6a36"), 1.2)
	for i in 4:
		var a := TAU * float(i) / 4.0 + float(seedv % 3) * 0.5
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * 2.1, 1.8, col)
	ci.draw_circle(c, 1.3, Color("#ffe27a"))


static func _water_detail(ci: CanvasItem, p: Vector2, x: int, y: int, tiles: Array) -> void:
	var up: bool = y > 0 and tiles[y - 1][x] == "~"
	var down: bool = y < GameData.MAP_H - 1 and tiles[y + 1][x] == "~"
	var left: bool = x > 0 and tiles[y][x - 1] == "~"
	var right: bool = x < GameData.MAP_W - 1 and tiles[y][x + 1] == "~"
	# 岸沿：深色水线 + 浅色浪边
	if not up:
		ci.draw_rect(Rect2(p, Vector2(T, 4)), Color("#1c4a72"))
		ci.draw_rect(Rect2(p, Vector2(T, 2)), Color("#4d7a54"))
		ci.draw_line(p + Vector2(0, 5), p + Vector2(T, 5), Color("#6fb8e0aa"), 1.4)
	if not down:
		ci.draw_rect(Rect2(p + Vector2(0, T - 4), Vector2(T, 4)), Color("#1c4a72"))
		ci.draw_line(p + Vector2(0, T - 5), p + Vector2(T, T - 5), Color("#6fb8e0aa"), 1.4)
	if not left:
		ci.draw_rect(Rect2(p, Vector2(4, T)), Color("#1c4a72"))
		ci.draw_rect(Rect2(p, Vector2(2, T)), Color("#4d7a54"))
		ci.draw_line(p + Vector2(5, 0), p + Vector2(5, T), Color("#6fb8e0aa"), 1.4)
	if not right:
		ci.draw_rect(Rect2(p + Vector2(T - 4, 0), Vector2(4, T)), Color("#1c4a72"))
		ci.draw_line(p + Vector2(T - 5, 0), p + Vector2(T - 5, T), Color("#6fb8e0aa"), 1.4)
	# 岸边碎石
	if not up and _rnd(x, y, 100) > 0.45:
		ellipse(ci, p + Vector2(10.0 + 26.0 * _rnd(x, y, 101), 2.0), 4.2, 2.4, Color("#9aa3a8"))
	if not left and _rnd(x, y, 102) > 0.55:
		ellipse(ci, p + Vector2(2.0, 12.0 + 24.0 * _rnd(x, y, 103)), 2.4, 3.8, Color("#9aa3a8"))
	# 涟漪
	for i in 2:
		var rx := p.x + 6.0 + _rnd(x, y, 110 + i) * (T - 24.0)
		var ry := p.y + 9.0 + _rnd(x, y, 130 + i) * (T - 18.0)
		var w := 10.0 + _rnd(x, y, 150 + i) * 8.0
		ci.draw_line(Vector2(rx, ry), Vector2(rx + w * 0.5, ry - 1.6), Color("#7cc0e4aa"), 1.6)
		ci.draw_line(Vector2(rx + w * 0.5, ry - 1.6), Vector2(rx + w, ry), Color("#7cc0e4aa"), 1.6)
	# 睡莲（成簇、稀疏）
	if up and left and _snoise(x * 0.45 + 3.0, y * 0.45 + 3.0, 171) > 0.62 and _rnd(x, y, 172) > 0.45:
		var c := p + Vector2(15.0 + 16.0 * _rnd(x, y, 173), 15.0 + 16.0 * _rnd(x, y, 174))
		ellipse(ci, c, 8.0, 5.6, Color("#3f7a44"))
		ellipse(ci, c + Vector2(-1.5, -1.0), 4.6, 2.8, Color("#57a05a"))
		ci.draw_line(c, c + Vector2(6.5, -3.2), Color("#3a7fb0"), 1.8)
		if _rnd(x, y, 175) > 0.5:
			ci.draw_circle(c + Vector2(-1, -1), 2.6, Color("#f2b8d0"))
			ci.draw_circle(c + Vector2(-1, -1), 1.1, Color("#fff0b8"))
	if _rnd(x, y, 180) > 0.66:
		ci.draw_circle(p + Vector2(8.0 + 30.0 * _rnd(x, y, 181), 8.0 + 30.0 * _rnd(x, y, 182)), 1.3, Color("#ffffff88"))


# ------------------------------------------------------------------ 植被与洞壁

static func _forest_tile(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color("#22391c"))
	for i in 4:
		var cx := p.x + T * (0.1 + 0.8 * _rnd(x, y, 210 + i))
		var cy := p.y + T * (0.16 + 0.72 * _rnd(x, y, 230 + i))
		var r := 16.0 + 9.0 * _rnd(x, y, 250 + i)
		ci.draw_circle(Vector2(cx, cy + 3.0), r, Color("#1a3016"))
	for i in 4:
		var cx2 := p.x + T * (0.1 + 0.8 * _rnd(x, y, 210 + i))
		var cy2 := p.y + T * (0.14 + 0.72 * _rnd(x, y, 230 + i))
		var r2 := 14.0 + 8.0 * _rnd(x, y, 250 + i)
		ci.draw_circle(Vector2(cx2, cy2), r2, Color("#25471f"))
		ci.draw_circle(Vector2(cx2 - r2 * 0.3, cy2 - r2 * 0.3), r2 * 0.56, Color("#316030"))
		ci.draw_circle(Vector2(cx2 - r2 * 0.45, cy2 - r2 * 0.45), r2 * 0.26, Color("#47823c"))


static func _canopy(ci: CanvasItem, c: Vector2, r: float, dark: Color, mid: Color, light: Color, seedv: int) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.18), r, dark)
	ci.draw_circle(c + Vector2(-r * 0.42, r * 0.22), r * 0.62, dark)
	ci.draw_circle(c + Vector2(r * 0.4, r * 0.24), r * 0.6, dark)
	ci.draw_circle(c + Vector2(-r * 0.12, -r * 0.06), r * 0.82, mid)
	ci.draw_circle(c + Vector2(r * 0.34, -r * 0.16), r * 0.52, mid)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.28), r * 0.44, light)
	ci.draw_circle(c + Vector2(r * 0.16, -r * 0.42), r * 0.26, light)
	if seedv % 2 == 0:
		ci.draw_circle(c + Vector2(r * 0.52, r * 0.06), r * 0.2, light)


static func _tree(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	var c := p + Vector2(T * 0.5, T * 0.5)
	ellipse(ci, c + Vector2(2, 17), 17.0, 6.0, Color(0, 0, 0, 0.22))
	ci.draw_rect(Rect2(c.x - 4, c.y + 2, 8, 16), Color("#5a3d26"))
	ci.draw_rect(Rect2(c.x - 4, c.y + 2, 3, 16), Color("#7a5432"))
	ci.draw_line(Vector2(c.x + 2, c.y + 7), Vector2(c.x + 6, c.y + 3), Color("#5a3d26"), 2.0)
	ci.draw_line(Vector2(c.x - 2, c.y + 8), Vector2(c.x - 6, c.y + 4), Color("#5a3d26"), 2.0)
	_canopy(ci, c + Vector2(0, -8), 19.0, Color("#254d26"), Color("#356c32"), Color("#4f9444"), x + y)
	# 总结几颗果子
	if _rnd(x, y, 300) > 0.5:
		for i in 3:
			var a := TAU * _rnd(x, y, 310 + i) + float(i)
			var rr := 5.0 + 9.0 * _rnd(x, y, 320 + i)
			var fp := c + Vector2(cos(a) * rr, -8.0 + sin(a) * rr * 0.7)
			ci.draw_circle(fp, 2.3, Color("#eb9a36"))
			ci.draw_circle(fp + Vector2(-0.6, -0.7), 0.9, Color("#ffd27a"))


static func _cave_wall(ci: CanvasItem, p: Vector2, x: int, y: int, tiles: Array) -> void:
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color("#1e1e27"))
	ci.draw_colored_polygon(_pg([p + Vector2(2, 4), p + Vector2(26, 1), p + Vector2(46, 8), p + Vector2(40, 26), p + Vector2(10, 24)]), Color("#343441"))
	ci.draw_colored_polygon(_pg([p + Vector2(10, 24), p + Vector2(40, 26), p + Vector2(46, 46), p + Vector2(4, 44)]), Color("#2a2a34"))
	ci.draw_line(p + Vector2(4, 5), p + Vector2(26, 2), Color("#474758"), 1.8)
	ci.draw_line(p + Vector2(26, 2), p + Vector2(46, 8), Color("#404050"), 1.4)
	if _rnd(x, y, 401) > 0.5:
		ci.draw_line(p + Vector2(26, 2), p + Vector2(21, 23), Color("#17171e"), 1.4)
		ci.draw_line(p + Vector2(21, 23), p + Vector2(41, 27), Color("#17171e"), 1.2)
	if _rnd(x, y, 402) > 0.6:
		ci.draw_line(p + Vector2(10, 24), p + Vector2(6, 43), Color("#17171e"), 1.2)
	if _rnd(x, y, 410) > 0.72 and _near_floor(tiles, x, y):
		_crystal(ci, p + Vector2(12.0 + 22.0 * _rnd(x, y, 411), 12.0 + 20.0 * _rnd(x, y, 412)), x + y)


static func _near_floor(tiles: Array, x: int, y: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = Vector2i(x, y) + d
		if n.x < 0 or n.y < 0 or n.x >= GameData.MAP_W or n.y >= GameData.MAP_H:
			continue
		if tiles[n.y][n.x] != "#":
			return true
	return false


static func _crystal(ci: CanvasItem, c: Vector2, seedv: int) -> void:
	ci.draw_circle(c, 13.0, Color(0.55, 0.45, 1.0, 0.10))
	ci.draw_circle(c, 8.0, Color(0.62, 0.52, 1.0, 0.16))
	var cols := [Color("#8f7bff"), Color("#b39dff"), Color("#6d5ad6")]
	for i in 3:
		var h := 9.0 + 5.0 * _rnd(seedv, i, 420)
		var w := 3.2 + 1.6 * _rnd(seedv, i, 421)
		var bx := c.x + (float(i) - 1.0) * 4.2
		var tip := Vector2(bx + (float(i) - 1.0) * 2.0, c.y - h * 0.5)
		ci.draw_colored_polygon(_pg([Vector2(bx - w, c.y + 5), Vector2(bx, c.y + 6), Vector2(bx + w, c.y + 5), tip]), cols[i])
		ci.draw_line(Vector2(bx - w * 0.3, c.y + 2), tip, Color(1, 1, 1, 0.45), 1.0)


# ------------------------------------------------------------------ 房屋

static func _house_blocks(tiles: Array) -> Array:
	var seen := {}
	var out: Array = []
	for y in GameData.MAP_H:
		for x in GameData.MAP_W:
			var ch: String = tiles[y][x]
			if not (ch == "H" or ch == "D") or seen.has(Vector2i(x, y)):
				continue
			var stack: Array = [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			var minx := x
			var maxx := x
			var miny := y
			var maxy := y
			var doors: Array = []
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				if tiles[c.y][c.x] == "D":
					doors.append(c)
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
				maxy = maxi(maxy, c.y)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= GameData.MAP_W or n.y >= GameData.MAP_H:
						continue
					var nch: String = tiles[n.y][n.x]
					if (nch == "H" or nch == "D") and not seen.has(n):
						seen[n] = true
						stack.append(n)
			out.append({"x0": minx, "x1": maxx, "y0": miny, "y1": maxy, "doors": doors})
	return out


static func _draw_house(ci: CanvasItem, h: Dictionary) -> void:
	var x0: int = int(h["x0"])
	var x1: int = int(h["x1"])
	var y0: int = int(h["y0"])
	var y1: int = int(h["y1"])
	var px := OFF.x + x0 * T
	var py := OFF.y + y0 * T
	var w := (x1 - x0 + 1) * T
	var hh := (y1 - y0 + 1) * T
	var wall_h := T
	var roof_h := hh - wall_h
	var wall_y := py + roof_h
	var dx0 := 99999.0
	var dx1 := -99999.0
	for d in h["doors"]:
		var dc: Vector2i = d
		dx0 = minf(dx0, OFF.x + dc.x * T)
		dx1 = maxf(dx1, OFF.x + (dc.x + 1) * T)

	# 门前石板路
	var apron_y := y1 + 1
	if apron_y < GameData.MAP_H:
		for ax in range(x0, x1 + 1):
			if ax >= 0 and ax < GameData.MAP_W:
				_cobble(ci, OFF + Vector2(ax * T, apron_y * T), ax, apron_y)
	# 墙基阴影
	ci.draw_rect(Rect2(px - 4, wall_y + wall_h - 4, w + 8, 12), Color(0, 0, 0, 0.25))
	# 墙体
	ci.draw_rect(Rect2(px, wall_y, w, wall_h), Color("#d8c6a4"))
	ci.draw_rect(Rect2(px, wall_y, w, 8), Color("#a8967a"))
	ci.draw_rect(Rect2(px + 3, wall_y + 8, w - 6, wall_h - 14), Color("#e2d2b2"))
	# 木构架
	for bx: float in [0.0, w * 0.5, w]:
		var bx_abs := px + bx
		if bx > 0.5 and bx < w - 0.5 and dx1 > dx0 and bx_abs > dx0 - 4.0 and bx_abs < dx1 + 4.0:
			continue
		ci.draw_rect(Rect2(bx_abs - 3, wall_y, 6, wall_h), Color("#6b4a2f"))
		ci.draw_rect(Rect2(bx_abs - 3, wall_y, 2, wall_h), Color("#8a6440"))
	ci.draw_rect(Rect2(px, wall_y + 8, w, 4), Color("#6b4a2f"))
	# 石基
	ci.draw_rect(Rect2(px, wall_y + wall_h - 7, w, 7), Color("#8d8375"))
	for i in range(0, int(w), 18):
		ci.draw_line(Vector2(px + i, wall_y + wall_h - 7), Vector2(px + i, wall_y + wall_h), Color("#6f675c"), 1.2)

	# 窗
	var segs: Array = []
	if dx1 > dx0:
		if dx0 - px > 34.0:
			segs.append([px, dx0])
		if px + w - dx1 > 34.0:
			segs.append([dx1, px + w])
	else:
		segs.append([px, px + w])
	for s: Array in segs:
		var sx: float = float(s[0])
		var ex: float = float(s[1])
		var mid := (sx + ex) * 0.5
		_window(ci, mid, wall_y + 13.0)
		if ex - sx > 118.0:
			_window(ci, sx + 26.0, wall_y + 13.0)
			_window(ci, ex - 26.0, wall_y + 13.0)

	# 门
	if dx1 > dx0:
		var dcx := (dx0 + dx1) * 0.5
		var dw := minf(62.0, dx1 - dx0 - 8.0)
		var dh := 34.0
		var dtop := wall_y + wall_h - 6.0 - dh
		ci.draw_rect(Rect2(dcx - dw * 0.5 - 4, dtop - 3, dw + 8, dh + 5), Color("#4a3020"))
		ci.draw_circle(Vector2(dcx, dtop + 2), dw * 0.5 + 4.0, Color("#4a3020"))
		ci.draw_rect(Rect2(dcx - dw * 0.5, dtop + 2, dw, dh), Color("#7d5330"))
		ci.draw_circle(Vector2(dcx, dtop + 2), dw * 0.5, Color("#7d5330"))
		# 门板竖缝
		for k: float in [-0.3, 0.0, 0.3]:
			ci.draw_line(Vector2(dcx + k * dw, dtop + 2), Vector2(dcx + k * dw, dtop + dh), Color("#5c3c20"), 1.4)
		# 铁箍
		ci.draw_rect(Rect2(dcx - dw * 0.5, dtop + 10, dw, 4), Color("#3a3a45"))
		ci.draw_rect(Rect2(dcx - dw * 0.5, dtop + dh - 10, dw, 4), Color("#3a3a45"))
		# 门环
		ci.draw_circle(Vector2(dcx - dw * 0.22, dtop + 22), 2.6, Color("#e6c06a"))
		ci.draw_circle(Vector2(dcx + dw * 0.22, dtop + 22), 2.6, Color("#e6c06a"))
		# 门边挂灯
		var lx := dx0 - 6.0
		if lx < px + 4.0:
			lx = dx1 + 6.0
		ci.draw_line(Vector2(lx, wall_y + 12), Vector2(lx, wall_y + 18), Color("#3a2a20"), 2.0)
		ci.draw_circle(Vector2(lx, wall_y + 23), 10.0, Color(1.0, 0.82, 0.5, 0.16))
		ci.draw_rect(Rect2(lx - 4, wall_y + 18, 8, 10), Color("#ffd27a"))
		ci.draw_rect(Rect2(lx - 4, wall_y + 18, 8, 10), Color("#6b4a2f"), false, 1.4)
		# 台阶
		ci.draw_rect(Rect2(dcx - dw * 0.5 - 8, wall_y + wall_h - 6, dw + 16, 7), Color("#a8a091"))
		ci.draw_rect(Rect2(dcx - dw * 0.5 - 8, wall_y + wall_h - 6, dw + 16, 2), Color("#c2baa8"))

	# 屋顶
	var top_y := py - 6.0
	var eave_y := wall_y + 4.0
	var inset := 32.0
	ci.draw_colored_polygon(_pg([
		Vector2(px - 8 + inset, top_y), Vector2(px + w + 8 - inset, top_y),
		Vector2(px + w + 12, eave_y), Vector2(px - 12, eave_y)]), Color("#a4473a"))
	# 瓦片横纹与瓦缝
	var rows := 7
	for i in range(1, rows):
		var tt := float(i) / float(rows)
		var yy := lerpf(top_y + 3.0, eave_y - 2.0, tt)
		var lx2 := lerpf(px - 8 + inset, px - 12, tt) + 5.0
		var rx2 := lerpf(px + w + 8 - inset, px + w + 12, tt) - 5.0
		ci.draw_line(Vector2(lx2, yy), Vector2(rx2, yy), Color("#7d3428"), 1.6)
		var n := int((rx2 - lx2) / 15.0)
		for j in n:
			var xx := lx2 + (float(j) + (0.5 if i % 2 == 0 else 0.0)) * 15.0
			if xx < rx2:
				ci.draw_line(Vector2(xx, yy), Vector2(xx, yy + (eave_y - top_y - 4.0) / float(rows)), Color("#8c3b2d"), 1.2)
	# 屋脊高光与檐口
	ci.draw_line(Vector2(px - 2 + inset, top_y + 2), Vector2(px + w + 2 - inset, top_y + 2), Color("#d6866a"), 3.0)
	ci.draw_line(Vector2(px - 12, eave_y), Vector2(px + w + 12, eave_y), Color("#5e2a22"), 4.0)
	ci.draw_line(Vector2(px - 12, eave_y - 3), Vector2(px + w + 12, eave_y - 3), Color("#c06a52"), 1.6)
	# 烟囱
	var chx := px + w * 0.74
	ci.draw_rect(Rect2(chx, py - 16, 18, 32), Color("#8b7a6c"))
	ci.draw_rect(Rect2(chx - 2, py - 20, 22, 6), Color("#6f6055"))
	ci.draw_rect(Rect2(chx, py - 16, 6, 32), Color("#a08e7f"))
	ci.draw_line(Vector2(chx, py + 1), Vector2(chx + 18, py + 1), Color("#6f6055"), 1.5)
	ci.draw_line(Vector2(chx, py + 8), Vector2(chx + 18, py + 8), Color("#6f6055"), 1.5)
	ci.draw_line(Vector2(chx, py + 15), Vector2(chx + 18, py + 15), Color("#6f6055"), 1.5)


static func _window(ci: CanvasItem, cx: float, y: float) -> void:
	ellipse(ci, Vector2(cx, y + 12), 24.0, 20.0, Color(1.0, 0.82, 0.5, 0.12))
	ci.draw_rect(Rect2(cx - 14, y - 2, 28, 28), Color("#4a3020"))
	ci.draw_rect(Rect2(cx - 11, y + 2, 22, 20), Color("#ffd98a"))
	ci.draw_rect(Rect2(cx - 11, y + 2, 22, 7), Color("#ffe9b8"))
	ci.draw_line(Vector2(cx, y + 2), Vector2(cx, y + 22), Color("#6b4a2f"), 2.0)
	ci.draw_line(Vector2(cx - 11, y + 12), Vector2(cx + 11, y + 12), Color("#6b4a2f"), 2.0)
	ci.draw_rect(Rect2(cx - 14, y + 26, 28, 6), Color("#6b4a2f"))
	ci.draw_rect(Rect2(cx - 14, y + 26, 28, 2), Color("#8a6440"))
	for i in 3:
		var fx := cx - 8.0 + i * 8.0
		ci.draw_circle(Vector2(fx, y + 25), 2.8, Color("#4f8a3f"))
		ci.draw_circle(Vector2(fx, y + 23.4), 1.9, Color("#e86a7a") if i % 2 == 0 else Color("#f2d05a"))


static func _cobble(ci: CanvasItem, p: Vector2, x: int, y: int) -> void:
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color("#8f8a7c"))
	ci.draw_rect(Rect2(p, Vector2(T, 2)), Color("#6f6a5e"))
	for j in 4:
		for i in 4:
			var off := 0.5 if j % 2 == 1 else 0.0
			var cx := p.x + (i + 0.5 + off) * 12.0
			var cy := p.y + (j + 0.5) * 12.0
			if cx > p.x + T - 3.0:
				continue
			var col := Color("#a39d8e") if _rnd(x * 4 + i, y * 4 + j, 500) > 0.42 else Color("#7d7768")
			ellipse(ci, Vector2(cx, cy), 5.2, 4.6, col)


# ------------------------------------------------------------------ 地图对象

static func draw_object(ci: CanvasItem, o: Dictionary, flags: Dictionary, t: float, font: Font) -> void:
	var p := _tp(int(o["x"]), int(o["y"]))
	var c := p + Vector2(T * 0.5, T * 0.5)
	match o["type"]:
		"npc":
			_draw_npc(ci, o["id"], c, t, font)
		"enemy":
			if flags.get(o["flag"], false):
				return
			_draw_enemy_token(ci, o, c, t, font)
		"chest":
			_draw_chest(ci, c, flags.get(o["flag"], false), t)
		"portal":
			_draw_portal(ci, o, c, font)


static func _npc_palette(role: String) -> Dictionary:
	match role:
		"elder":
			return {"robe": "#8a6f9e", "sleeve": "#7a5f8e", "legs": "#4a4a5c", "belt": "#c9a24a", "hair": "#e8e4dc"}
		"merchant":
			return {"robe": "#c07a3a", "sleeve": "#a8662e", "legs": "#4a3a2c", "belt": "#5a3d24", "hair": "#4a3324"}
		"innkeeper":
			return {"robe": "#8a5a3c", "sleeve": "#74492e", "legs": "#4a3a2c", "belt": "#e8dcc0", "hair": "#6b4426"}
	return {"robe": "#7a7a8a", "sleeve": "#6a6a7a", "legs": "#44444c", "belt": "#5a3d24", "hair": "#4a3324"}


static func _draw_npc(ci: CanvasItem, id: String, c: Vector2, t: float, font: Font) -> void:
	var npc: Dictionary = GameData.NPCS[id]
	var role: String = npc["role"]
	if role == "sign":
		_draw_sign(ci, c)
		_label(ci, font, Vector2(c.x, c.y + 36.0), npc["name"], 11, Color("#ffffff"))
		return
	var bob := sin(t * 2.1 + float(absi(hash(id)) % 7) * 0.9) * 1.1
	var feet := Vector2(c.x, c.y + 19.0 + bob)
	ellipse(ci, Vector2(c.x, c.y + 21.0), 14.0, 5.0, Color(0, 0, 0, 0.28))
	var pal := _npc_palette(role)
	# 腿与靴
	ci.draw_rect(Rect2(feet.x - 8, feet.y - 12, 6, 10), Color(pal["legs"]))
	ci.draw_rect(Rect2(feet.x + 2, feet.y - 12, 6, 10), Color(pal["legs"]))
	ci.draw_rect(Rect2(feet.x - 9, feet.y - 4, 8, 4), Color("#33241a"))
	ci.draw_rect(Rect2(feet.x + 1, feet.y - 4, 8, 4), Color("#33241a"))
	# 手臂
	ci.draw_rect(Rect2(feet.x - 16, feet.y - 30, 5, 14), Color(pal["sleeve"]))
	ci.draw_rect(Rect2(feet.x + 11, feet.y - 30, 5, 14), Color(pal["sleeve"]))
	ci.draw_circle(Vector2(feet.x - 13.5, feet.y - 15.5), 2.8, Color("#f0d2ae"))
	ci.draw_circle(Vector2(feet.x + 13.5, feet.y - 15.5), 2.8, Color("#f0d2ae"))
	# 躯干
	ci.draw_rect(Rect2(feet.x - 12, feet.y - 32, 24, 22), Color(pal["robe"]))
	ci.draw_rect(Rect2(feet.x - 12, feet.y - 32, 8, 22), Color(pal["robe"]).lightened(0.12))
	ci.draw_rect(Rect2(feet.x - 12, feet.y - 14, 24, 4), Color(pal["belt"]))
	ci.draw_rect(Rect2(feet.x - 2.5, feet.y - 15, 5, 6), Color("#e6c06a"))
	# 围裙（旅店老板）
	if role == "innkeeper":
		ci.draw_rect(Rect2(feet.x - 7, feet.y - 27, 14, 15), Color("#efe6d2"))
		ci.draw_line(Vector2(feet.x - 7, feet.y - 27), Vector2(feet.x - 10, feet.y - 31), Color("#efe6d2"), 1.6)
		ci.draw_line(Vector2(feet.x + 7, feet.y - 27), Vector2(feet.x + 10, feet.y - 31), Color("#efe6d2"), 1.6)
	# 头
	ci.draw_circle(Vector2(feet.x, feet.y - 42), 10.5, Color(pal["hair"]))
	ci.draw_circle(Vector2(feet.x, feet.y - 40), 9.0, Color("#f2d5b3"))
	ci.draw_circle(Vector2(feet.x - 4.5, feet.y - 46.5), 5.2, Color(pal["hair"]))
	ci.draw_circle(Vector2(feet.x + 0.5, feet.y - 47.5), 5.6, Color(pal["hair"]))
	ci.draw_circle(Vector2(feet.x + 5.0, feet.y - 46.5), 4.8, Color(pal["hair"]))
	ci.draw_circle(Vector2(feet.x - 3.4, feet.y - 39.6), 1.4, Color("#2a2430"))
	ci.draw_circle(Vector2(feet.x + 3.4, feet.y - 39.6), 1.4, Color("#2a2430"))
	if role == "elder":
		# 白眉与长须、木杖
		ci.draw_line(Vector2(feet.x - 5.5, feet.y - 43.5), Vector2(feet.x - 1.5, feet.y - 43.5), Color("#f0ece4"), 1.8)
		ci.draw_line(Vector2(feet.x + 1.5, feet.y - 43.5), Vector2(feet.x + 5.5, feet.y - 43.5), Color("#f0ece4"), 1.8)
		ci.draw_colored_polygon(_pg([Vector2(feet.x - 6, feet.y - 36), Vector2(feet.x + 6, feet.y - 36),
			Vector2(feet.x + 3, feet.y - 22), Vector2(feet.x, feet.y - 19), Vector2(feet.x - 3, feet.y - 22)]), Color("#eeeae2"))
		ci.draw_line(Vector2(feet.x + 18, feet.y - 44), Vector2(feet.x + 17, feet.y + 1), Color("#7a5432"), 2.6)
		ci.draw_circle(Vector2(feet.x + 18, feet.y - 46), 4.0, Color("#b08a4a"))
		ci.draw_circle(Vector2(feet.x + 18, feet.y - 46), 1.8, Color("#8fe0c8"))
	elif role == "merchant":
		# 宽檐帽、小胡子
		ellipse(ci, Vector2(feet.x, feet.y - 48), 16.0, 4.4, Color("#5a3d24"))
		ci.draw_rect(Rect2(feet.x - 8, feet.y - 57, 16, 10), Color("#6b4a2f"))
		ci.draw_rect(Rect2(feet.x - 8, feet.y - 50, 16, 3), Color("#d9b35c"))
		ci.draw_line(Vector2(feet.x - 4.5, feet.y - 36), Vector2(feet.x, feet.y - 35), Color("#4a3324"), 1.8)
		ci.draw_line(Vector2(feet.x + 4.5, feet.y - 36), Vector2(feet.x, feet.y - 35), Color("#4a3324"), 1.8)
		ci.draw_circle(Vector2(feet.x + 13.0, feet.y - 18), 5.0, Color("#c9a24a"))
		ci.draw_circle(Vector2(feet.x + 13.0, feet.y - 18), 2.6, Color("#e6c06a"))
	elif role == "innkeeper":
		# 发髻
		ci.draw_circle(Vector2(feet.x, feet.y - 51), 4.6, Color(pal["hair"]))
		ci.draw_rect(Rect2(feet.x - 5, feet.y - 49, 10, 2.4), Color("#d9b35c"))
	_label(ci, font, Vector2(c.x, c.y + 38.0), npc["name"], 11, Color("#ffffff"))


static func _draw_sign(ci: CanvasItem, c: Vector2) -> void:
	ellipse(ci, c + Vector2(0, 19), 11.0, 4.0, Color(0, 0, 0, 0.25))
	ci.draw_rect(Rect2(c.x - 2.5, c.y - 6, 5, 25), Color("#6b4a2f"))
	ci.draw_rect(Rect2(c.x - 16, c.y - 24, 32, 21), Color("#a9855a"))
	ci.draw_rect(Rect2(c.x - 16, c.y - 24, 32, 3), Color("#c2a074"))
	ci.draw_rect(Rect2(c.x - 16, c.y - 24, 32, 21), Color("#5a3d24"), false, 2.0)
	ci.draw_rect(Rect2(c.x - 11, c.y - 19, 22, 12), Color("#f0e2c0"))
	ci.draw_line(Vector2(c.x - 8, c.y - 16), Vector2(c.x + 8, c.y - 16), Color("#6b5a44"), 1.4)
	ci.draw_line(Vector2(c.x - 8, c.y - 12), Vector2(c.x + 4, c.y - 12), Color("#6b5a44"), 1.4)


static func _draw_chest(ci: CanvasItem, c: Vector2, opened: bool, t: float) -> void:
	var fy := c.y + 17.0
	ellipse(ci, Vector2(c.x, fy), 15.0, 5.0, Color(0, 0, 0, 0.28))
	if opened:
		ci.draw_rect(Rect2(c.x - 14, fy - 36, 28, 10), Color("#7a4e26"))
		ci.draw_rect(Rect2(c.x - 14, fy - 36, 28, 10), Color("#c9a24a"), false, 2.0)
		ci.draw_rect(Rect2(c.x - 14, fy - 20, 28, 20), Color("#8a5a2c"))
		ci.draw_rect(Rect2(c.x - 14, fy - 20, 28, 20), Color("#5c3a1a"), false, 2.0)
		ci.draw_rect(Rect2(c.x - 11, fy - 17, 22, 6), Color("#1c140e"))
		ci.draw_rect(Rect2(c.x - 14, fy - 6, 28, 3), Color("#c9a24a"))
		ci.draw_rect(Rect2(c.x - 14, fy - 20, 4, 20), Color("#c9a24a"))
		ci.draw_rect(Rect2(c.x + 10, fy - 20, 4, 20), Color("#c9a24a"))
		var a := 0.2 + 0.12 * sin(t * 2.0 + c.x)
		ci.draw_circle(Vector2(c.x, fy - 25.0), 2.0, Color(1.0, 0.9, 0.6, a))
	else:
		ci.draw_rect(Rect2(c.x - 14, fy - 16, 28, 16), Color("#8a5a2c"))
		ci.draw_circle(Vector2(c.x, fy - 16), 14.0, Color("#9a6632"))
		ci.draw_rect(Rect2(c.x - 14, fy - 16, 28, 5), Color("#9a6632"))
		ci.draw_line(Vector2(c.x - 9, fy - 14), Vector2(c.x - 9, fy - 2), Color("#6f4720"), 1.2)
		ci.draw_line(Vector2(c.x + 9, fy - 14), Vector2(c.x + 9, fy - 2), Color("#6f4720"), 1.2)
		ci.draw_rect(Rect2(c.x - 14, fy - 16, 4, 16), Color("#d9b35c"))
		ci.draw_rect(Rect2(c.x + 10, fy - 16, 4, 16), Color("#d9b35c"))
		ci.draw_line(Vector2(c.x - 14, fy - 11), Vector2(c.x + 14, fy - 11), Color("#8a6a2a"), 1.6)
		ci.draw_rect(Rect2(c.x - 4, fy - 13, 8, 9), Color("#f0cf7a"))
		ci.draw_circle(Vector2(c.x, fy - 9), 1.6, Color("#5c3a1a"))
		var glow := 0.5 + 0.5 * sin(t * 2.6 + c.x)
		ci.draw_circle(Vector2(c.x + 11, fy - 24), 1.9, Color(1.0, 0.93, 0.65, 0.3 + 0.35 * glow))
		ci.draw_circle(Vector2(c.x - 9, fy - 27), 1.3, Color(1.0, 0.93, 0.65, 0.2 + 0.3 * (1.0 - glow)))


static func _draw_portal(ci: CanvasItem, o: Dictionary, c: Vector2, font: Font) -> void:
	var label_y := c.y + 58.0
	if label_y > 700.0:
		label_y = c.y + 33.0
	if o.get("kind", "") == "cave":
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.002)
		ellipse(ci, Vector2(c.x, c.y + 18), 24.0, 7.0, Color(0, 0, 0, 0.3))
		# 石拱
		ellipse(ci, Vector2(c.x, c.y - 2), 22.0, 24.0, Color("#6b5a4a"))
		ellipse(ci, Vector2(c.x - 6, c.y - 10), 14.0, 12.0, Color("#8a7660"))
		ellipse(ci, Vector2(c.x, c.y + 1), 16.0, 18.0, Color("#12121a"))
		ellipse(ci, Vector2(c.x, c.y + 4), 11.0, 12.0, Color("#08080c"))
		for a: float in [-2.4, -1.7, -1.0, -0.3]:
			var p1 := Vector2(c.x + cos(a) * 22.0, c.y - 2.0 - sin(a) * 24.0)
			var p2 := Vector2(c.x + cos(a) * 16.0, c.y + 1.0 - sin(a) * 18.0)
			ci.draw_line(p1, p2, Color("#4a3d32"), 1.6)
		# 深处的余烬微光
		ci.draw_circle(Vector2(c.x, c.y + 8), 5.0, Color(1.0, 0.45, 0.2, 0.18 + 0.14 * pulse))
		ci.draw_circle(Vector2(c.x + 2, c.y + 10), 2.2, Color(1.0, 0.62, 0.3, 0.35 + 0.25 * pulse))
		# 藤蔓
		ci.draw_line(Vector2(c.x - 18, c.y - 22), Vector2(c.x - 12, c.y - 14), Color("#3f6a36"), 2.0)
		ci.draw_line(Vector2(c.x + 16, c.y - 24), Vector2(c.x + 13, c.y - 15), Color("#3f6a36"), 2.0)
		_label(ci, font, Vector2(c.x, label_y), "洞窟入口", 11, Color("#ffe6a0"))
	else:
		# 石制门洞：双柱 + 横梁 + 向下的台阶（整块收在本格内，不遮挡上方站立的角色）
		ellipse(ci, Vector2(c.x, c.y + 20), 25.0, 6.0, Color(0, 0, 0, 0.3))
		ci.draw_rect(Rect2(c.x - 24, c.y - 18, 8, 34), Color("#7d7a88"))
		ci.draw_rect(Rect2(c.x + 16, c.y - 18, 8, 34), Color("#7d7a88"))
		ci.draw_rect(Rect2(c.x - 24, c.y - 18, 2.5, 34), Color("#9d9aa8"))
		ci.draw_rect(Rect2(c.x + 16, c.y - 18, 2.5, 34), Color("#9d9aa8"))
		ci.draw_rect(Rect2(c.x - 28, c.y - 26, 56, 10), Color("#6a6775"))
		ci.draw_rect(Rect2(c.x - 28, c.y - 26, 56, 3), Color("#9d9aa8"))
		ci.draw_rect(Rect2(c.x - 18, c.y - 16, 36, 33), Color("#15151c"))
		for i in 4:
			var sw := 34.0 - i * 5.0
			var sy := c.y - 14.0 + i * 7.5
			ci.draw_rect(Rect2(c.x - sw * 0.5, sy, sw, 4.6), Color("#74727f") if i % 2 == 0 else Color("#5f5d6b"))
			ci.draw_rect(Rect2(c.x - sw * 0.5, sy + 4.6, sw, 2.4), Color("#2b2a33"))
		ci.draw_colored_polygon(_pg([Vector2(c.x, c.y + 22.5), Vector2(c.x - 5.5, c.y + 16.0), Vector2(c.x + 5.5, c.y + 16.0)]), Color("#ffe6a0"))
		_label(ci, font, Vector2(c.x, label_y), "出口", 11, Color("#ffe6a0"))


static func _draw_enemy_token(ci: CanvasItem, o: Dictionary, c: Vector2, t: float, font: Font) -> void:
	var units: Array = o["units"]
	var first: Dictionary = GameData.ENEMIES[units[0]]
	var boss: bool = o.get("boss", false)
	var ph := float(int(o["x"]) * 3 + int(o["y"]))
	var bob := sin(t * 2.8 + ph) * 2.0
	var col := Color(first["color"])
	var fy := c.y + 18.0
	ellipse(ci, Vector2(c.x, fy), 19.0 if boss else 13.0, 6.0, Color(0, 0, 0, 0.3))
	var b := Vector2(c.x, fy - 14.0 + bob)
	match first["shape"]:
		"slime":
			ellipse(ci, b + Vector2(0, 8), 15.0, 13.0, col.darkened(0.18))
			ellipse(ci, b + Vector2(0, 6), 14.0, 12.0, col)
			ellipse(ci, b + Vector2(-5, 1), 6.0, 4.0, col.lightened(0.4))
			ci.draw_circle(b + Vector2(-5, 6), 2.4, Color("#2a2430"))
			ci.draw_circle(b + Vector2(5, 6), 2.4, Color("#2a2430"))
			ci.draw_circle(b + Vector2(-5.6, 5.2), 0.8, Color("#ffffff"))
			ci.draw_circle(b + Vector2(4.4, 5.2), 0.8, Color("#ffffff"))
			ci.draw_arc(b + Vector2(0, 8), 4.0, 0.3, PI - 0.3, 8, Color("#2a2430"), 1.6)
		"wolf":
			ci.draw_colored_polygon(_pg([b + Vector2(-14, 2), b + Vector2(-22, -6), b + Vector2(-11, -4)]), col.darkened(0.2))
			ci.draw_colored_polygon(_pg([b + Vector2(12, 2), b + Vector2(20, -8), b + Vector2(10, -6)]), col.darkened(0.1))
			ellipse(ci, b + Vector2(0, 5), 14.0, 9.0, col.darkened(0.12))
			ci.draw_colored_polygon(_pg([b + Vector2(-8, -2), b + Vector2(-11, -12), b + Vector2(-2, -6)]), col.darkened(0.25))
			ci.draw_colored_polygon(_pg([b + Vector2(8, -2), b + Vector2(11, -12), b + Vector2(2, -6)]), col.darkened(0.25))
			ci.draw_circle(b + Vector2(0, -2), 10.0, col)
			ci.draw_colored_polygon(_pg([b + Vector2(-5, 2), b + Vector2(5, 2), b + Vector2(0, 9)]), Color("#e8ddd0"))
			ci.draw_circle(b + Vector2(-4, -3), 1.9, Color("#ffcf4a"))
			ci.draw_circle(b + Vector2(4, -3), 1.9, Color("#ffcf4a"))
			ci.draw_circle(b + Vector2(-4, -3), 0.9, Color("#2a2430"))
			ci.draw_circle(b + Vector2(4, -3), 0.9, Color("#2a2430"))
			ci.draw_circle(b + Vector2(0, 5.5), 1.8, Color("#2a2430"))
		"goblin":
			ci.draw_colored_polygon(_pg([b + Vector2(-10, -3), b + Vector2(-22, -9), b + Vector2(-11, 4)]), col.darkened(0.1))
			ci.draw_colored_polygon(_pg([b + Vector2(10, -3), b + Vector2(22, -9), b + Vector2(11, 4)]), col.darkened(0.1))
			ellipse(ci, b + Vector2(0, 8), 10.0, 9.0, col.darkened(0.2))
			ci.draw_circle(b + Vector2(0, -4), 11.0, col)
			ci.draw_circle(b + Vector2(-4, -5), 2.3, Color("#ffe066"))
			ci.draw_circle(b + Vector2(4, -5), 2.3, Color("#ffe066"))
			ci.draw_circle(b + Vector2(-4, -5), 1.0, Color("#2a1a10"))
			ci.draw_circle(b + Vector2(4, -5), 1.0, Color("#2a1a10"))
			ci.draw_line(Vector2(b.x - 4, b.y + 2), Vector2(b.x + 4, b.y + 2), Color("#3a2a1a"), 1.8)
			# 小匕首
			ci.draw_line(Vector2(b.x + 12, b.y + 8), Vector2(b.x + 19, b.y - 3), Color("#cfd8e3"), 2.2)
			ci.draw_line(Vector2(b.x + 10, b.y + 3), Vector2(b.x + 15, b.y + 5), Color("#7a5432"), 2.0)
		"skeleton":
			ci.draw_line(Vector2(b.x - 9, b.y + 4), Vector2(b.x + 9, b.y - 12), Color("#8a7a5a"), 2.0)
			ci.draw_circle(b + Vector2(0, -3), 10.5, col)
			ci.draw_circle(b + Vector2(-4, -4), 2.8, Color("#2a2a33"))
			ci.draw_circle(b + Vector2(4, -4), 2.8, Color("#2a2a33"))
			ci.draw_circle(b + Vector2(-4, -4), 1.0, Color("#8fd8ff"))
			ci.draw_circle(b + Vector2(4, -4), 1.0, Color("#8fd8ff"))
			ci.draw_line(Vector2(b.x - 3, b.y + 3), Vector2(b.x + 3, b.y + 3), Color("#4a4a55"), 1.6)
			for i in 3:
				ci.draw_line(Vector2(b.x - 5, b.y + 8 + i * 3.2), Vector2(b.x + 5, b.y + 8 + i * 3.2), col.darkened(0.15), 1.8)
		"bat":
			ci.draw_colored_polygon(_pg([b + Vector2(-5, -2), b + Vector2(-24, -12), b + Vector2(-18, 4), b + Vector2(-6, 5)]), col.darkened(0.28))
			ci.draw_colored_polygon(_pg([b + Vector2(5, -2), b + Vector2(24, -12), b + Vector2(18, 4), b + Vector2(6, 5)]), col.darkened(0.28))
			ci.draw_colored_polygon(_pg([b + Vector2(-5, -6), b + Vector2(-8, -15), b + Vector2(-1, -8)]), col.darkened(0.1))
			ci.draw_colored_polygon(_pg([b + Vector2(5, -6), b + Vector2(8, -15), b + Vector2(1, -8)]), col.darkened(0.1))
			ci.draw_circle(b + Vector2(0, -1), 8.0, col)
			ci.draw_circle(b + Vector2(-3, -2), 2.1, Color("#ff5fd0"))
			ci.draw_circle(b + Vector2(3, -2), 2.1, Color("#ff5fd0"))
			ci.draw_circle(b + Vector2(-3, -2), 0.8, Color("#ffffff"))
			ci.draw_circle(b + Vector2(3, -2), 0.8, Color("#ffffff"))
			ci.draw_line(Vector2(b.x - 2, b.y + 4), Vector2(b.x, b.y + 6), Color("#ffffff"), 1.4)
			ci.draw_line(Vector2(b.x + 2, b.y + 4), Vector2(b.x, b.y + 6), Color("#ffffff"), 1.4)
		"dragon":
			_dragon_token(ci, b, col, t + ph)
	var title: String = "炎龙" if boss else str(first["name"])
	if units.size() > 1:
		title = "%s ×%d" % [title, units.size()]
	_label(ci, font, Vector2(c.x, c.y + 58.0 if boss else c.y + 46.0), title, 12 if boss else 11,
		Color("#ffd27a") if boss else Color("#ffffff"))


static func _dragon_token(ci: CanvasItem, b: Vector2, col: Color, t: float) -> void:
	var flap := sin(t * 3.2) * 3.0
	# 火焰光晕
	ci.draw_circle(b + Vector2(0, 4), 28.0, Color(1.0, 0.4, 0.15, 0.10))
	ci.draw_circle(b + Vector2(0, 4), 19.0, Color(1.0, 0.45, 0.2, 0.12))
	# 双翼
	ci.draw_colored_polygon(_pg([b + Vector2(-8, -2), b + Vector2(-34, -16 - flap), b + Vector2(-27, 5 - flap * 0.3), b + Vector2(-10, 8)]), col.darkened(0.32))
	ci.draw_colored_polygon(_pg([b + Vector2(8, -2), b + Vector2(34, -16 - flap), b + Vector2(27, 5 - flap * 0.3), b + Vector2(10, 8)]), col.darkened(0.32))
	ci.draw_line(Vector2(b.x - 8, b.y - 2), Vector2(b.x - 30, b.y - 12 - flap), col.darkened(0.12), 2.0)
	ci.draw_line(Vector2(b.x + 8, b.y - 2), Vector2(b.x + 30, b.y - 12 - flap), col.darkened(0.12), 2.0)
	# 身体
	ellipse(ci, b + Vector2(0, 8), 15.0, 13.0, col.darkened(0.18))
	ci.draw_circle(b + Vector2(0, -3), 13.0, col)
	ci.draw_circle(b + Vector2(-4, -7), 5.0, col.lightened(0.18))
	# 角
	ci.draw_colored_polygon(_pg([b + Vector2(-9, -13), b + Vector2(-13, -24), b + Vector2(-3, -15)]), Color("#3a2a26"))
	ci.draw_colored_polygon(_pg([b + Vector2(9, -13), b + Vector2(13, -24), b + Vector2(3, -15)]), Color("#3a2a26"))
	# 眼与口鼻
	ci.draw_circle(b + Vector2(-5, -5), 3.0, Color("#ffe066"))
	ci.draw_circle(b + Vector2(5, -5), 3.0, Color("#ffe066"))
	ci.draw_circle(b + Vector2(-5, -5), 1.2, Color("#2a1410"))
	ci.draw_circle(b + Vector2(5, -5), 1.2, Color("#2a1410"))
	ci.draw_colored_polygon(_pg([b + Vector2(-5, 3), b + Vector2(5, 3), b + Vector2(0, 9)]), Color("#ffb347"))
	# 胸口熔火裂纹
	ci.draw_line(Vector2(b.x - 3, b.y + 8), Vector2(b.x, b.y + 12), Color("#ffb347"), 1.8)
	ci.draw_line(Vector2(b.x + 3, b.y + 8), Vector2(b.x, b.y + 12), Color("#ffb347"), 1.8)


# ------------------------------------------------------------------ 主角

static func draw_hero(ci: CanvasItem, p: Vector2, facing: Vector2i, t: float, moving: bool) -> void:
	var fx := p.x
	var fy := p.y + 19.0
	var sw := 0.0
	var bob := 0.0
	if moving:
		var phase := t * 11.0
		sw = sin(phase) * 3.2
		bob = -absf(sin(phase)) * 1.5
	ellipse(ci, Vector2(fx, fy + 1.0), 13.5, 4.8, Color(0, 0, 0, 0.32))
	if facing.x < 0 or facing.x > 0:
		_hero_side(ci, fx, fy + bob, sw, facing.x > 0)
	else:
		_hero_front(ci, fx, fy + bob, sw, facing.y < 0)


static func _hero_front(ci: CanvasItem, fx: float, fy: float, sw: float, back: bool) -> void:
	# 腿
	ci.draw_rect(Rect2(fx - 8 + sw, fy - 11, 6, 10), Color("#3b4a66"))
	ci.draw_rect(Rect2(fx + 2 - sw, fy - 11, 6, 10), Color("#33415a"))
	ci.draw_rect(Rect2(fx - 9 + sw, fy - 4, 8, 4), Color("#5a3d26"))
	ci.draw_rect(Rect2(fx + 1 - sw, fy - 4, 8, 4), Color("#5a3d26"))
	# 外袍下摆与胸甲
	ci.draw_rect(Rect2(fx - 11, fy - 22, 22, 13), Color("#3f5f8f"))
	ci.draw_rect(Rect2(fx - 11, fy - 10, 22, 2), Color("#e2c47a"))
	ci.draw_rect(Rect2(fx - 10, fy - 31, 20, 12), Color("#557fb8"))
	ci.draw_rect(Rect2(fx - 10, fy - 31, 7, 12), Color("#6d97cd"))
	ci.draw_line(Vector2(fx, fy - 31), Vector2(fx, fy - 20), Color("#3c5e90"), 1.2)
	# 腰带
	ci.draw_rect(Rect2(fx - 10, fy - 21, 20, 3), Color("#6b4a2f"))
	ci.draw_rect(Rect2(fx - 2.5, fy - 22.5, 5, 6), Color("#e6c06a"))
	# 肩甲
	ci.draw_circle(Vector2(fx - 12, fy - 29), 5.2, Color("#bcc7d6"))
	ci.draw_circle(Vector2(fx + 12, fy - 29), 5.2, Color("#a8b4c4"))
	ci.draw_circle(Vector2(fx - 13, fy - 30), 2.0, Color("#e8eff7"))
	# 手臂与手
	ci.draw_rect(Rect2(fx - 15, fy - 26, 4, 10), Color("#4a6fa5"))
	ci.draw_rect(Rect2(fx + 11, fy - 26, 4, 10), Color("#4a6fa5"))
	ci.draw_circle(Vector2(fx - 13, fy - 15.2), 2.7, Color("#f0d2ae"))
	ci.draw_circle(Vector2(fx + 13, fy - 15.2), 2.7, Color("#f0d2ae"))
	if back:
		# 背面：圆盾 + 后脑头发
		ci.draw_circle(Vector2(fx, fy - 25), 9.5, Color("#8d6a3c"))
		ci.draw_circle(Vector2(fx, fy - 25), 9.5, Color("#5a3d24"), false, 1.8)
		ci.draw_circle(Vector2(fx, fy - 25), 3.4, Color("#c9a24a"))
		ci.draw_circle(Vector2(fx - 3, fy - 28), 1.6, Color("#b98d52"))
		ci.draw_circle(Vector2(fx, fy - 42), 10.0, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx - 3, fy - 45), 4.0, Color("#523a2c"))
		ci.draw_rect(Rect2(fx - 9.5, fy - 41, 3.2, 8), Color("#3a2a20"))
		ci.draw_rect(Rect2(fx + 6.3, fy - 41, 3.2, 8), Color("#3a2a20"))
	else:
		# 脸
		ci.draw_circle(Vector2(fx, fy - 40), 9.2, Color("#f2d5b3"))
		ci.draw_circle(Vector2(fx, fy - 43), 10.0, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx - 4.6, fy - 45.5), 5.4, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx + 0.5, fy - 46.5), 5.8, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx + 5.0, fy - 45.5), 5.0, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx - 1.5, fy - 47.5), 2.6, Color("#523a2c"))
		ci.draw_circle(Vector2(fx - 9.8, fy - 41), 2.6, Color("#3a2a20"))
		ci.draw_circle(Vector2(fx + 9.8, fy - 41), 2.6, Color("#3a2a20"))
		# 眼睛
		ci.draw_circle(Vector2(fx - 3.7, fy - 39.2), 1.6, Color("#2a2430"))
		ci.draw_circle(Vector2(fx + 3.7, fy - 39.2), 1.6, Color("#2a2430"))
		ci.draw_circle(Vector2(fx - 3.3, fy - 39.8), 0.6, Color("#ffffff"))
		ci.draw_circle(Vector2(fx + 4.1, fy - 39.8), 0.6, Color("#ffffff"))
		ci.draw_line(Vector2(fx - 1.6, fy - 34.6), Vector2(fx + 1.6, fy - 34.6), Color("#b07d6a"), 1.3)
	# 佩剑
	ci.draw_line(Vector2(fx + 14, fy - 15), Vector2(fx + 19, fy - 38), Color("#cfd8e3"), 2.6)
	ci.draw_line(Vector2(fx + 17.6, fy - 36), Vector2(fx + 19.6, fy - 38.5), Color("#f0f4f8"), 1.2)
	ci.draw_line(Vector2(fx + 12.5, fy - 19), Vector2(fx + 18, fy - 18), Color("#c9a24a"), 2.6)


static func _hero_side(ci: CanvasItem, fx: float, fy: float, sw: float, right: bool) -> void:
	var d := 1.0 if right else -1.0
	# 两条腿前后摆动
	ci.draw_rect(Rect2(fx - d * sw - 3, fy - 11, 6, 10), Color("#33415a"))
	ci.draw_rect(Rect2(fx + d * sw - 3, fy - 11, 6, 10), Color("#3b4a66"))
	ci.draw_rect(Rect2(fx - d * sw - 4, fy - 4, 8, 4), Color("#4a3222"))
	ci.draw_rect(Rect2(fx + d * sw - 3, fy - 4, 8, 4), Color("#5a3d26"))
	# 外袍与胸甲
	ci.draw_rect(Rect2(fx - 9, fy - 22, 18, 13), Color("#3f5f8f"))
	ci.draw_rect(Rect2(fx - 9, fy - 10, 18, 2), Color("#e2c47a"))
	ci.draw_rect(Rect2(fx - 9, fy - 31, 18, 12), Color("#557fb8"))
	ci.draw_rect(Rect2(fx - d * 9 - (2.0 if right else 0.0), fy - 31, 5, 12), Color("#3c5e90"))
	ci.draw_rect(Rect2(fx - 9, fy - 21, 18, 3), Color("#6b4a2f"))
	# 肩甲
	ci.draw_circle(Vector2(fx + d * 1.0, fy - 29), 5.2, Color("#bcc7d6"))
	ci.draw_circle(Vector2(fx + d * 0.2, fy - 30.2), 2.0, Color("#e8eff7"))
	# 手臂（前伸握剑）
	ci.draw_rect(Rect2(fx + d * 4.0 - 2.2, fy - 26, 4.4, 11), Color("#4a6fa5"))
	ci.draw_circle(Vector2(fx + d * 6.6, fy - 15.0), 2.7, Color("#f0d2ae"))
	# 头
	ci.draw_circle(Vector2(fx, fy - 43), 10.0, Color("#3a2a20"))
	ci.draw_circle(Vector2(fx + d * 2.0, fy - 40), 8.8, Color("#f2d5b3"))
	ci.draw_circle(Vector2(fx - d * 0.8, fy - 46.2), 6.0, Color("#3a2a20"))
	ci.draw_circle(Vector2(fx - d * 6.0, fy - 42.0), 4.0, Color("#3a2a20"))
	ci.draw_circle(Vector2(fx + d * 5.2, fy - 39.4), 1.6, Color("#2a2430"))
	ci.draw_circle(Vector2(fx + d * 5.8, fy - 40.0), 0.6, Color("#ffffff"))
	ci.draw_line(Vector2(fx + d * 3.4, fy - 35.0), Vector2(fx + d * 5.4, fy - 35.0), Color("#b07d6a"), 1.2)
	# 剑
	ci.draw_line(Vector2(fx + d * 10.5, fy - 14), Vector2(fx + d * 12.8, fy - 35), Color("#dfe7f0"), 2.8)
	ci.draw_line(Vector2(fx + d * 12.2, fy - 33), Vector2(fx + d * 13.0, fy - 35.5), Color("#ffffff"), 1.2)
	ci.draw_line(Vector2(fx + d * 7.6, fy - 17), Vector2(fx + d * 13.8, fy - 16), Color("#c9a24a"), 2.6)
	ci.draw_line(Vector2(fx + d * 10.2, fy - 17), Vector2(fx + d * 9.4, fy - 12), Color("#6b4a2f"), 2.4)
