extends SceneTree

# Headless 校验: godot --headless --path <proj> --script res://tools/validate.gd
# 用 GDScript 版 MazeSolver 复核全部关卡的 "仅通关" 路径;
# 小关(宽<=16)另核 "全光屑" 路径。大关的掩码态搜索太慢,
# 全光屑校验交给 tools/validate_levels.py (Python)。
# 注意: GDScript 求解器不建模翻面预算(那是 tools/validate_levels.py 的职责)。

# [clear, allshards]; allshards = -1 表示该关跳过(大迷宫)
const EXPECTED := [
	[4, 4], [10, 10], [2, 14], [32, -1], [76, -1], [106, -1], [226, -1],
]

func _initialize() -> void:
	print("=== Monument Maze level validation (GDScript solver) ===")
	var all_ok := true
	for i in MazeData.LEVELS.size():
		var L: Dictionary = MazeData.LEVELS[i]
		var front: Array = L["front"]
		var back: Array = L["back"]
		var start: Vector2i = L["start"]
		var orient: int = L["orient"]
		var mask0 := 0
		var clr = MazeSolver.solve(front, back, start, orient, 0, mask0, false)
		var cm = clr["moves"] if clr else null
		var big: bool = (front[0] as String).length() > 16
		var am: Variant = "skip"
		if not big:
			var allsh = MazeSolver.solve(front, back, start, orient, 0, mask0, true)
			am = allsh["moves"] if allsh else null
			if allsh:
				var acts: Array = allsh["actions"]
				if acts.is_empty():
					print("   WARN: allshards solution has empty action list (start on exit?)")
		var nshard := _count_shards(front) + _count_shards(back)
		var line := "%2d %-8s clear=%-4s allshards=%-4s shards=%d flips=%d" % [i + 1, L["name"], str(cm), str(am), nshard, int(L["flips"])]
		var exp: Array = EXPECTED[i]
		var ok: bool = (cm == exp[0])
		if not big and exp[1] >= 0:
			ok = ok and (am == exp[1])
		line += "  " + ("OK" if ok else ("MISMATCH exp=%s" % str(exp)))
		if not ok:
			all_ok = false
		if cm != null and int(cm) > int(L["par"]):
			line += "  WARN clear>par"
			all_ok = false
		print(line)
	print("=== RESULT: " + ("ALL OK" if all_ok else "FAILURES PRESENT") + " ===")
	quit(0 if all_ok else 1)


func _count_shards(grid: Array) -> int:
	var n := 0
	for row in grid:
		n += (row as String).count("*")
	return n
