extends SceneTree

# Headless 校验: godot --headless --path <proj> --script res://tools/validate.gd
# 用 GDScript 版 MazeSolver 复核全部关卡的 "仅通关" 与 "全光屑" 两条路径。

func _initialize() -> void:
	var expected := [
		[4, 4], [10, 10], [2, 14], [null, null], [30, 30], [30, 30], [30, 30],
	]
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
		var allsh = MazeSolver.solve(front, back, start, orient, 0, mask0, true)
		var cm = clr["moves"] if clr else null
		var am = allsh["moves"] if allsh else null
		var nshard := _count_shards(front) + _count_shards(back)
		var line := "%2d %-8s clear=%-4s allshards=%-4s shards=%d" % [i + 1, L["name"], str(cm), str(am), nshard]
		if expected[i][0] != null:
			var ok: bool = (cm == expected[i][0] and am == expected[i][1])
			line += "  " + ("OK" if ok else ("MISMATCH exp=%s" % str(expected[i])))
			if not ok:
				all_ok = false
		else:
			if cm == null or am == null:
				line += "  UNSOLVABLE(flip level)"
				all_ok = false
			else:
				line += "  (flip lvl, par=%d budget=%d)" % [L["par"], L["budget"]]
				if am > L["par"]:
					line += "  WARN allshards>par"
		print(line)
		# 动作重建自检: 全光屑解的首动作应存在
		if allsh:
			var acts: Array = allsh["actions"]
			if acts.is_empty():
				print("   WARN: allshards solution has empty action list (start on exit?)")
	print("=== RESULT: " + ("ALL OK" if all_ok else "FAILURES PRESENT") + " ===")
	quit(0 if all_ok else 1)


func _count_shards(grid: Array) -> int:
	var n := 0
	for row in grid:
		n += (row as String).count("*")
	return n
