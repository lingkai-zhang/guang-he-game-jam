class_name MazeData
extends RefCounted

# 旋径 · Monument Maze —— 关卡数据与配色的权威来源。
# 机制/数值与网页原型 E:\GHClones\monument-maze\index.html 对齐。
# 图例: ' 'void  '#'wall  '.'floor  'A'axis  'F'flip  'E'exit  '*'shard  '0'-'3'door(req)

const TILE := 2.0            # 每格边长(世界单位)
const FLOOR_H := 0.4         # 地砖厚度(顶面在 y=0, 向下延伸)
const WALL_H := 1.1          # 墙高 ≈0.55 tile —— 修复①: 矮墙 + 陡相机减少遮挡
const DOOR_SLAB_H := 1.5     # 门 slab 高度(修复②: 实体门, 升起挡路/下沉让路)
const ROT_TIME := 0.55       # 旋转动画时长
const FLIP_TIME := 0.7       # 翻面动画时长
const STEP_TIME := 0.15      # 单步移动时长

enum Cell { VOID, WALL, FLOOR, AXIS, FLIP, DOOR, EXIT, SHARD }

# 配色 (对标网页暮色紫→珊瑚→琥珀天空 / 奶油石 / teal 轴 / 金屑 / violet 出口)
const COL_FLOOR := Color("f1e3c7")
const COL_FLOOR_ALT := Color("e9d9ba")
const COL_WALL := Color("e7d3b1")
const COL_WALL_SIDE := Color("b4956f")
const COL_AXIS := Color("4fe3d0")
const COL_AXIS_TOP := Color("dcf6f0")
const COL_EXIT := Color("b06bff")
const COL_EXIT_TOP := Color("ecd9f6")
const COL_SHARD := Color("ffd76a")
const COL_FLIP := Color("ff7ad9")
const COL_FLIP_TOP := Color("ffd9f2")
const COL_DOOR_OPEN := Color("3ddc84")
const COL_DOOR_CLOSED := Color("ff5d73")
const COL_STONE := Color("c9b391")
const COL_PLAYER := Color("fff6e8")
const COL_PLAYER_HAT := Color("ff7a6b")

const FACING := [
	{"n": "北", "l": "N", "a": "↑"},
	{"n": "东", "l": "E", "a": "→"},
	{"n": "南", "l": "S", "a": "↓"},
	{"n": "西", "l": "W", "a": "←"},
]

# 7 关: 前 3 关纯旋转 → 第 4 关(镜界)引入翻面 → 后 3 关旋转进阶。
# minMoves 已用 tools/validate_levels.py 的 (x,y,orient,face,mask) Dijkstra 校验。
const LEVELS := [
	{
		"name": "初醒", "en": "AWAKENING", "obj": "走到轴上，把地图转向门需要的方向",
		"start": Vector2i(3, 1), "orient": 1, "par": 6, "budget": 16,
		"hint": "门朝北(↑)。走到轴上按 ↺ 左转一次，让罗盘指北。",
		"front": ["       ", "   .   ", "   A   ", "   *   ", "  #0#  ", "   E   ", "       "],
		"back": [],
	},
	{
		"name": "双面", "en": "TWO FACINGS", "obj": "两扇门，两个不同的朝向",
		"start": Vector2i(1, 1), "orient": 0, "par": 13, "budget": 28,
		"hint": "先转到东(→)过第一扇门，再到第二个轴转到南(↓)。",
		"front": ["#######", "#..A###", "###.###", "###1*A#", "#####*#", "###E.2#", "#######"],
		"back": [],
	},
	{
		"name": "四向", "en": "FOUR WINDS", "obj": "四扇门各朝一方，收齐所有光屑",
		"start": Vector2i(3, 3), "orient": 0, "par": 18, "budget": 34,
		"hint": "站在中心轴上，依次转向 北·东·西 取光屑，最后转南出门。",
		"front": ["#######", "###*###", "###0###", "#*3A1*#", "###2###", "###E###", "#######"],
		"back": [],
	},
	{
		"name": "镜界", "en": "THE FLIP", "obj": "踏上翻面轴，把整座岛翻到背面",
		"start": Vector2i(1, 1), "orient": 0, "par": 32, "budget": 58,
		"hint": "踩上粉色的翻面轴(F)，整座岛会翻到背面；背面藏着光屑和另一扇门。再踩背面的翻面轴可翻回来。翻面不计步数。",
		"front": ["#######", "#..AF##", "###.###", "###1*A#", "#####*#", "###E.2#", "#######"],
		"back": ["#######", "#*....#", "#.###.#", "#.3*1.#", "#.###.#", "#.E.F##", "#######"],
	},
	{
		"name": "回廊", "en": "THE CLOISTER", "obj": "蛇形回廊，在每个轴上依次转向",
		"start": Vector2i(1, 1), "orient": 0, "par": 36, "budget": 62,
		"hint": "沿回廊走，遇到门就在附近的轴上转到对应方向：东→南→北。",
		"front": ["#########", "#...A..1#", "#######.#", "#2..A..*#", "#.#######", "#..A..0.#", "#######.#", "#E..*..A#", "#########"],
		"back": [],
	},
	{
		"name": "歧路", "en": "THE DETOUR", "obj": "死胡同里藏着光屑，别错过",
		"start": Vector2i(1, 1), "orient": 0, "par": 36, "budget": 62,
		"hint": "左侧死胡同的光屑要先转到西(←)才拿得到，那也是通往下一段的路。",
		"front": ["#########", "#...A..1#", "#######.#", "#*3.A..*#", "#.#######", "#..A..0.#", "#######.#", "#E..*..A#", "#########"],
		"back": [],
	},
	{
		"name": "终章", "en": "THE LAST TURN", "obj": "四个方向，最后一转",
		"start": Vector2i(1, 1), "orient": 0, "par": 38, "budget": 64,
		"hint": "四扇门要用到全部四个朝向：东→南→西→北，一个都不能少。",
		"front": ["#########", "#.*.A..1#", "#######.#", "#*2.A..*#", "#.#######", "#..A..3.#", "#######.#", "#E.*.0.A#", "#########"],
		"back": [],
	},
]


static func level_count() -> int:
	return LEVELS.size()


static func has_back(idx: int) -> bool:
	return not LEVELS[idx]["back"].is_empty()


# 解析单面网格 -> Dictionary[(x,y)] = {"t": Cell, "req": int}
static func parse_grid(grid: Array) -> Dictionary:
	var cells := {}
	for y in grid.size():
		var row: String = grid[y]
		for x in row.length():
			var ch := row[x]
			var t: int = Cell.VOID
			var req := -1
			match ch:
				" ": t = Cell.VOID
				"#": t = Cell.WALL
				".": t = Cell.FLOOR
				"A": t = Cell.AXIS
				"F": t = Cell.FLIP
				"E": t = Cell.EXIT
				"*": t = Cell.SHARD
				"0", "1", "2", "3":
					t = Cell.DOOR
					req = int(ch)
			cells[Vector2i(x, y)] = {"t": t, "req": req}
	return cells


# 网格坐标 -> Flip 节点下的本地坐标 (板中心为原点, 地面 y=0)
static func grid_to_local(g: Vector2i, size: Vector2i) -> Vector3:
	var cx := g.x - (size.x - 1) / 2.0
	var cy := g.y - (size.y - 1) / 2.0
	return Vector3(cx * TILE, 0.0, cy * TILE)
