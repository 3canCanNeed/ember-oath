class_name GameData
extends RefCounted
## 全部静态数据：技能、敌人、英雄、道具、地图、剧情文本。

const TILE := 48
const MAP_W := 24
const MAP_H := 13

# ---------------------------------------------------------------- 技能
# target 以施法者视角：enemy 单体敌人 / enemies 全体敌人 / self / ally 单个队友
const SKILLS := {
	"heavy_slash": {"name": "重斩", "mp": 5, "kind": "phys", "power": 1.7, "target": "enemy", "desc": "蓄力一击，170% 物理伤害"},
	"shield_bash": {"name": "盾击", "mp": 4, "kind": "phys", "power": 1.0, "target": "enemy", "debuff": {"stat": "atk", "amount": 0.25, "turns": 3}, "desc": "100% 伤害，并降低目标 25% 攻击 3 回合"},
	"holy_slash": {"name": "圣光斩", "mp": 10, "kind": "mag", "power": 1.8, "target": "enemy", "desc": "注入圣光的斩击，180% 魔法伤害"},
	"guard": {"name": "守护", "mp": 6, "kind": "buff", "target": "self", "buff": {"stat": "def", "amount": 0.35, "turns": 3}, "desc": "3 回合内自身防御 +35%"},
	"fire_arrow": {"name": "火焰箭", "mp": 4, "kind": "mag", "power": 1.5, "target": "enemy", "desc": "150% 魔法伤害"},
	"frost_nova": {"name": "冰霜新星", "mp": 8, "kind": "mag", "power": 1.0, "target": "enemies", "desc": "对全体敌人造成 100% 魔法伤害"},
	"heal_light": {"name": "治愈之光", "mp": 6, "kind": "heal", "power": 45, "target": "ally", "desc": "回复 45 + 魔力 点 HP"},
	"thunder": {"name": "雷击", "mp": 12, "kind": "mag", "power": 2.2, "target": "enemy", "desc": "召唤落雷，220% 魔法伤害"},
	"bite": {"name": "撕咬", "mp": 0, "kind": "phys", "power": 1.4, "target": "enemy", "desc": ""},
	"rock_throw": {"name": "投石", "mp": 0, "kind": "phys", "power": 1.2, "target": "enemy", "desc": ""},
	"bone_spear": {"name": "骨矛", "mp": 0, "kind": "phys", "power": 1.5, "target": "enemy", "desc": ""},
	"drain": {"name": "吸血", "mp": 0, "kind": "phys", "power": 1.2, "target": "enemy", "drain": 0.5, "desc": ""},
	"claw": {"name": "龙爪", "mp": 0, "kind": "phys", "power": 1.8, "target": "enemy", "desc": ""},
	"breath": {"name": "烈焰吐息", "mp": 0, "kind": "mag", "power": 1.3, "target": "enemies", "desc": ""},
	"harden": {"name": "炽鳞", "mp": 0, "kind": "buff", "target": "self", "buff": {"stat": "def", "amount": 0.3, "turns": 3}, "desc": ""},
}

# ---------------------------------------------------------------- 英雄
const HEROES := {
	"adrian": {
		"name": "艾德里安",
		"title": "见习骑士",
		"color": "#5b9bd5",
		"base": {"hp": 60, "mp": 20, "atk": 14, "def": 10, "mag": 6, "res": 8, "spd": 10},
		"growth": {"hp": 9, "mp": 3, "atk": 2, "def": 2, "mag": 1, "res": 1, "spd": 1},
		"skills": [
			{"id": "heavy_slash", "lv": 1},
			{"id": "shield_bash", "lv": 1},
			{"id": "holy_slash", "lv": 3},
			{"id": "guard", "lv": 5},
		],
	},
	"lia": {
		"name": "莉娅",
		"title": "流浪法师",
		"color": "#c07ad9",
		"base": {"hp": 42, "mp": 30, "atk": 8, "def": 6, "mag": 13, "res": 10, "spd": 11},
		"growth": {"hp": 6, "mp": 5, "atk": 1, "def": 1, "mag": 3, "res": 2, "spd": 1},
		"skills": [
			{"id": "fire_arrow", "lv": 1},
			{"id": "heal_light", "lv": 1},
			{"id": "frost_nova", "lv": 2},
			{"id": "thunder", "lv": 4},
		],
	},
}

# ---------------------------------------------------------------- 敌人
const ENEMIES := {
	"slime": {"name": "史莱姆", "hp": 24, "atk": 8, "def": 4, "mag": 4, "res": 2, "spd": 6, "exp": 8, "gold": 6, "color": "#e0b24a", "shape": "slime", "skills": []},
	"wolf": {"name": "野狼", "hp": 30, "atk": 12, "def": 5, "mag": 3, "res": 3, "spd": 14, "exp": 12, "gold": 9, "color": "#9aa0a6", "shape": "wolf", "skills": ["bite"]},
	"goblin": {"name": "哥布林", "hp": 38, "atk": 11, "def": 8, "mag": 5, "res": 4, "spd": 9, "exp": 16, "gold": 14, "color": "#8aa03c", "shape": "goblin", "skills": ["rock_throw"]},
	"skeleton": {"name": "骷髅兵", "hp": 46, "atk": 15, "def": 10, "mag": 4, "res": 5, "spd": 8, "exp": 22, "gold": 18, "color": "#e6dfc8", "shape": "skeleton", "skills": ["bone_spear"]},
	"bat": {"name": "洞窟蝙蝠", "hp": 28, "atk": 10, "def": 4, "mag": 4, "res": 3, "spd": 18, "exp": 14, "gold": 10, "color": "#9b7fd4", "shape": "bat", "skills": ["drain"]},
	"dragon": {"name": "炎龙·伊格尼斯", "hp": 345, "atk": 25, "def": 14, "mag": 18, "res": 10, "spd": 12, "exp": 150, "gold": 200, "color": "#d9534f", "shape": "dragon", "skills": ["claw", "breath", "harden"], "boss": true},
}

# ---------------------------------------------------------------- 道具
const ITEMS := {
	"potion": {"name": "治疗药水", "price": 30, "kind": "heal_hp", "value": 60, "target": "ally", "desc": "回复 60 HP"},
	"ether": {"name": "魔力药水", "price": 40, "kind": "heal_mp", "value": 30, "target": "ally", "desc": "回复 30 MP"},
	"hi_potion": {"name": "高级治疗药水", "price": 90, "kind": "heal_hp", "value": 150, "target": "ally", "desc": "回复 150 HP"},
}

const SHOP_STOCK := ["potion", "ether", "hi_potion"]

# ---------------------------------------------------------------- NPC
const NPCS := {
	"elder": {"name": "村长", "color": "#d9b36c", "role": "elder"},
	"merchant": {"name": "商人", "color": "#e0a040", "role": "merchant"},
	"innkeeper": {"name": "旅店老板", "color": "#b98a5a", "role": "innkeeper"},
	"sign": {"name": "告示牌", "color": "#a08a6a", "role": "sign"},
}

# ---------------------------------------------------------------- 剧情
const STORY_INTRO := [
	"灰石村的夜晚被火光撕裂。",
	"一头炎龙自北方的回响洞窟苏醒，吞没了半片田垄，也带走了村里的安宁。",
	"村长把最后一点积蓄塞进你手里：\n「艾德里安，带上莉娅，去洞窟看看吧。村子的希望就交给你们了。」",
	"—— 你们踏上了讨伐之路。",
]

const STORY_ENDING := [
	"炎龙倒下，余烬散入夜空。",
	"灰石村重新亮起了灯，田垄上又有了人声。",
	"「余烬之誓」 · 完",
]

# ---------------------------------------------------------------- 地图
const MAPS := {
	"village": {
		"name": "灰石村",
		"tiles": [
			"########################",
			"#TT....TTT.....TTTTT...#",
			"#T.....HHHH............#",
			"#......HHHH............#",
			"#......HDDH............#",
			"#......................#",
			"#...~~~~.......TT......#",
			"#...~~~~...............#",
			"#......TT..............#",
			"#T....TTTT.........TT..#",
			"#T.....................#",
			"#TT....................#",
			"###########..###########",
		],
		"objects": [
			{"type": "npc", "id": "elder", "x": 10, "y": 5},
			{"type": "npc", "id": "merchant", "x": 16, "y": 3},
			{"type": "npc", "id": "innkeeper", "x": 4, "y": 9},
			{"type": "npc", "id": "sign", "x": 14, "y": 7},
			{"type": "portal", "x": 11, "y": 12, "to": "field", "tx": 11, "ty": 1, "kind": "exit"},
		],
	},
	"field": {
		"name": "灰石郊野",
		"tiles": [
			"########################",
			"#TTT....TTT.......TTTT.#",
			"#T.....................#",
			"#T....~~~~~............#",
			"#.....~~~~~....TT......#",
			"#......................#",
			"#..TTT.................#",
			"#..TTT.....TTT.........#",
			"#..........TTT.........#",
			"#T.....................#",
			"#T....TT...............#",
			"#TT....................#",
			"###########..###########",
		],
		"objects": [
			{"type": "portal", "x": 11, "y": 12, "to": "village", "tx": 11, "ty": 11, "kind": "exit"},
			{"type": "portal", "x": 20, "y": 5, "to": "cave", "tx": 10, "ty": 11, "kind": "cave"},
			{"type": "enemy", "x": 5, "y": 3, "units": ["slime", "slime"], "flag": "f_e1"},
			{"type": "enemy", "x": 14, "y": 6, "units": ["wolf"], "flag": "f_e2"},
			{"type": "enemy", "x": 8, "y": 9, "units": ["slime", "goblin"], "flag": "f_e3"},
			{"type": "enemy", "x": 17, "y": 3, "units": ["wolf"], "flag": "f_e4"},
			{"type": "enemy", "x": 13, "y": 10, "units": ["goblin", "goblin"], "flag": "f_e5"},
			{"type": "chest", "x": 22, "y": 1, "item": "potion", "count": 2, "flag": "c_f1"},
		],
	},
	"cave": {
		"name": "回响洞窟",
		"tiles": [
			"########################",
			"#####..........#########",
			"#####..........#########",
			"#####..####....#########",
			"#####..####....#########",
			"#####..####....#########",
			"#####..........#########",
			"##########..############",
			"##########..############",
			"#####..........#########",
			"#####..........#########",
			"#####..........#########",
			"##########..############",
		],
		"objects": [
			{"type": "portal", "x": 10, "y": 12, "to": "field", "tx": 20, "ty": 6, "kind": "exit"},
			{"type": "enemy", "x": 7, "y": 10, "units": ["skeleton", "skeleton"], "flag": "c_e1"},
			{"type": "enemy", "x": 12, "y": 9, "units": ["bat", "bat"], "flag": "c_e2"},
			{"type": "enemy", "x": 6, "y": 4, "units": ["skeleton", "bat"], "flag": "c_e3"},
			{"type": "enemy", "x": 12, "y": 4, "units": ["skeleton", "skeleton"], "flag": "c_e4"},
			{"type": "chest", "x": 6, "y": 1, "item": "hi_potion", "count": 1, "flag": "c_c1"},
			{"type": "enemy", "x": 9, "y": 1, "units": ["dragon"], "flag": "boss", "boss": true},
		],
	},
}
