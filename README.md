# 余烬之誓 · Ember Oath

西幻题材的回合制 JRPG 原型。Godot 4.8 + GDScript。地图瓦片、房屋、水面、角色与怪物棋子全部由代码矢量绘制；角色立绘、敌人立绘、战斗背景与结局 CG 为 AI 生成的图片资源（`assets/`），缺失时会自动退回代码绘制的占位图形。配乐与音效由 `tools/music.py` 程序化合成。

## 运行

- 用 Godot 4.8 打开本目录（`project.godot`），按 F5
- 或命令行：`Godot_v4.8-stable_win64.exe --path .`

## 操作

| 操作 | 说明 |
| --- | --- |
| WASD / 方向键 | 地图上移动一格 |
| 撞向 NPC | 对话 / 商店 / 旅馆 |
| 撞向宝箱 | 开箱 |
| 撞向敌人 | 进入战斗 |
| 鼠标点击 | 战斗指令、菜单、对话 |

## 内容

- 3 张地图：灰石村 → 灰石郊野 → 回响洞窟
- 2 名角色（骑士艾德里安、法师莉娅），各 4 个技能，按等级解锁
- 5 种杂兵 + Boss 炎龙·伊格尼斯
- 回合制战斗：速度排序、攻击 / 技能 / 道具 / 防御 / 逃跑、目标选择、暴击、buff 与 debuff
- 升级（经验、属性成长、习得技能）、商店、旅馆、宝箱
- 存档 / 读档（`user://save.json`），Boss 战胜利后进入结局
- 7 首循环 BGM（标题 / 村庄 / 郊野 / 洞窟 / 战斗 / Boss / 结局）与 8 个音效，切场景交叉淡入淡出

## 配乐与音效

| 曲目 | 场景 | 风格 |
| --- | --- | --- |
| `bgm_title` | 标题、开场剧情 | 70 BPM，A 小调，钢琴琶音 + 长笛主题 |
| `bgm_village` | 灰石村 | 96 BPM，C 大调，竖琴分解 + 长笛，暖色日常 |
| `bgm_field` | 灰石郊野 | 124 BPM，G 大调，轻快冒险 |
| `bgm_cave` | 回响洞窟 | 60 BPM，D 小调，低音铺底 + 稀疏钟声与长混响 |
| `bgm_battle` | 普通战斗 | 152 BPM，A 小调，八分贝斯 + 主旋律 |
| `bgm_boss` | 炎龙 Boss 战 | 168 BPM，D 小调，重鼓 + 铜管和弦 |
| `bgm_ending` | 结局 CG | 76 BPM，F 大调，钢琴 + 钟声 |

音效：`select / confirm / hit / magic / heal / chest / victory / defeat`。

- 全部由 `python tools/music.py` 合成（numpy + scipy，32kHz 单声道 16bit WAV，输出到 `assets/audio/`）；曲目用循环卷积混响，首尾无缝循环
- 运行时由 `scripts/audio.gd` 的 `AudioDirector` 管理：两路播放器交叉淡入淡出、循环点自动按曲长设置、6 路音效复用
- 改曲子：编辑 `tools/music.py` 里对应 `song_*` 函数的和弦进行、旋律字符串（`"E5:1 G5:0.5 ..."` 音名:拍数）和配器，重跑脚本后再 `godot --headless --path . --import`

## 地图与角色绘制

`scripts/map_art.gd`（`MapArt`）承载全部矢量绘制，`map_view.gd` 负责分层：

- **GroundLayer**（`z_index = -1`）：静态地面只画一次。连续噪声渐变底色（不再有逐格色块）、草叶与三色野花、低频成片的踩实土面、水面岸沿/涟漪/睡莲、洞窟岩面/裂纹/苔藓/发光水晶
- **整栋房屋**：按 `H`/`D` 连通块识别，一次画出红瓦屋顶（瓦片纹、屋脊、烟囱）、木构架墙、亮灯窗户与花箱、双开门、门边挂灯和门前石板路
- **森林边界与树**：分层树冠、高光、结果的树
- **对象**：村长（白须木杖）、商人（宽檐帽）、旅店老板（围裙发髻）、告示牌；5 种敌人 + 炎龙小棋子（带浮动与光晕）；宝箱分开启/关闭两态；洞窟入口石拱与出口石阶门洞
- **主角**：四方向视图（正面/背面圆盾/左右持剑）、行走摆腿与身体起伏、发丝眼睛高光、肩甲与佩剑；与对象按纵向坐标排序遮挡
- **动态**：`_process` 在移动时逐帧重绘、静止时约 9fps 重绘动态层，用于待机浮动、宝箱微光、传送门余烬脉动

## 文件结构

```
project.godot          项目配置（1280×720，GL Compatibility）
scenes/main.tscn       唯一场景，挂 main.gd
scripts/
  data.gd              GameData：技能、英雄、敌人、道具、地图、剧情文本
  party.gd             Party：角色成长、背包、金币、标记、存档
  main.gd              主控：标题 / 剧情 / 地图 / 战斗 / 商店 / 结局
  map_view.gd          MapView：地面层 + 动态层、格子移动、对象交互
  map_art.gd           MapArt：地面 / 房屋 / 树 / 洞壁 / 角色与怪物棋子的矢量绘制
  battle.gd            Battle：回合制战斗逻辑与界面
  portraits.gd         Portraits：立绘 / 头像 / 敌人 / 背景 / CG 贴图加载
  audio.gd             AudioDirector：BGM 交叉淡入淡出与音效复用
assets/
  portraits/           主角半身立绘（透明 PNG）+ 对话头像裁切参数 + raw/ 原图
  enemies/             5 种杂兵 + 炎龙 Boss 立绘（透明 PNG）+ raw/ 原图
  backgrounds/         bg_village / bg_field / bg_cave（战斗与标题背景）
  cg/ending.png        结局 CG
assets/audio/          bgm_*.wav 七首循环配乐 + sfx_*.wav 八个音效
tools/matte.py         把文生图的“伪透明”原图抠成透明 PNG（green / white / alpha 三种模式）
tools/music.py         程序化合成全部配乐与音效（改曲后重跑）
fonts/simhei.ttf       中文字体
tests/                 无头测试脚本与截图脚本
screenshots/           运行截图
```

## 美术接入位置

- **标题界面**：左右两张主角立绘 + 压暗的灰石村背景（`main.gd: _build_title`）
- **对话头像**：`_show_dialog` 按说话人查 `SPEAKER_PORTRAIT`（艾德里安 / 莉娅），左侧显示头像；Boss 战前有两人各一句台词
- **战斗**：`battle.gd` 用 `Portraits.hero / enemy` 画立绘，`Portraits.backdrop(party.map_id)` 画战斗背景；无贴图时退回 `_draw_enemy_shape` 的占位图形
- **战斗界面**：全部由 `battle.gd` 的 `_draw` 与 StyleBoxFlat 样式绘制——左上行动顺序条、消息窗、带主角头像的英雄状态卡（HP/MP、等级、称号、防御/增益/减益/倒下标签、当前行动者金框）、敌方名字牌（血条数值、首领标签）、选目标时的四角框与浮动箭头、右侧指令区（当前行动者 + 阶段提示 + 按钮悬停说明条）、胜负结算弹窗
- **战斗演出**：开场「遭遇战 / 首领战」横幅（约 1.15 秒，滑入淡出）；受击 / 暴击 / 治疗 / 增益 / 减益 / 吸血各自颜色的粒子（`_burst`）；命中与范围技能的轻微震屏（`_shake`，只抖战场不抖面板）；当前行动者立绘前移并放大 5% + 背后柔光，行动结束平滑归位
- **统一面板风格**：对话、商店、标题菜单、剧情按钮与战斗界面共用同一套深色圆角面板 + 金色描边 + 按钮三态样式（`main.gd: _build_styles / _style_button`）；商店为居中面板，悬停道具按钮在面板内显示效果说明；对话面板左侧带金色装饰条
- **结局 CG**：`_play_story(lines, "ending")` 带 CG 时会切到 CG + 底部渐变压暗的排版

换图只需要替换 `assets/` 下的同名 PNG，再跑一次 `godot --headless --path . --import`。
新图若是绿幕/白底伪透明原图，先 `python tools/matte.py <green|white|alpha> 原图 输出.png --height 420`。

## 存档与健壮性

- 存档在 `user://save.json`；`Party._read_save` 读取时会校验结构并归一化：未知英雄 / 未知或非正数量的道具（例如已删除的旧道具）会被丢弃，等级与属性按等级重算，HP/MP 夹在合法范围，非法地图编号或不可通行的坐标回退到灰石村起点；全员 0 HP 的存档会先恢复满状态
- “继续游戏”按钮是否可用以存档能否通过校验为准；读档失败会把按钮置灰，不会卡在标题
- 存档前 `_save_game()` 会把队伍坐标同步成地图上的实际站位，读档回到原处
- 地图出生点若不可通行会回退到最近的可行走格；进入未知地图编号会回退到灰石村
- 战斗：0 HP 的英雄入场即为阵亡状态；同类增益/减益只刷新时长并取更强一档（不无限叠加，上限 ±75%）；防御姿态持续到自己的下一次行动开始；开场与每轮开始都会检查胜负，避免空阵营卡死

## 扩展方式

大部分内容都在 `scripts/data.gd` 里，改数据即可：

- **加敌人**：往 `ENEMIES` 加一条，地图 `objects` 里用 `{"type": "enemy", "x": .., "y": .., "units": ["新id"], "flag": "唯一标记"}`
- **加技能**：往 `SKILLS` 加一条，英雄 `skills` 里按等级挂上
- **加地图**：往 `MAPS` 加一张 24×13 的字符地图（`#` 墙/树、`.` 地面、`T` 树、`~` 水、`H` 房屋、`D` 门），再用 `portal` 连接
- **改剧情**：`STORY_INTRO` / `STORY_ENDING` 两个数组

## 测试

```bash
# 完整流程冒烟（开场 → 对话 → 战斗 → 传送 → 存档）
godot --headless --path . -s res://tests/test_flow.gd

# 商店 / 旅店 / 结局
godot --headless --path . -s res://tests/test_misc.gd

# Boss 战数值（Lv4 大概率输、Lv5 起稳定可赢）
godot --headless --path . -s res://tests/test_boss.gd

# Boss 胜率统计（改数值后校准用，参数：等级 局数）
godot --headless --path . -s res://tests/tune_boss.gd -- 5 6

# 音频冒烟（加载全部曲目与音效、循环参数、切歌后只剩一路在播）
godot --headless --path . -s res://tests/test_audio.gd

# 真实输入全流程通关（需要窗口）：鼠标点菜单、键盘走地图，从新游戏打到结局
godot --path . -s res://tests/test_full.gd

# 生成截图（需要窗口）
godot --path . -s res://tests/test_shots.gd
```

> 无头（`--headless`）模式下音频驱动是 Dummy，脚本直接退出时引擎可能打印
> “resources still in use at exit” 告警，这是假驱动未回收播放对象的正常现象；
> 窗口模式下走 `_quit_game()` 退出不会出现。

退出时请走标题界面的“退出”或关闭窗口：`main.gd` 会先停掉音频再延迟几毫秒退出（`auto_accept_quit = false`），避免残留播放对象告警。

截图脚本会输出 16 张：标题、开场、村庄、NPC 对话、郊野、洞窟、商店、郊野战（菜单/技能/选目标）、洞窟战、Boss 战前对话两张、Boss 战、结局 CG 两张。
