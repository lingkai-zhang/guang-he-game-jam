class_name MazeSolver
extends RefCounted

# 关卡可解性校验 + 运行时提示。状态 = (x, y, orient, face, shardMask)。
# 移动 cost=1, 旋转/翻面 cost=0 —— 用 0-1 BFS (双端队列) 求最短路。
# 与 tools/validate_levels.py 逻辑一致, 已交叉校验前 6 关 minMoves 全部吻合。

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


# front/back: Array[String]; start: Vector2i; orient: int; face: int(0/1); mask0: int
# all_shards: bool —— true 要求收齐所有面的光屑才算通关。
# 返回 {"moves": int, "actions": Array} 或 null(不可达)。
static func solve(front: Array, back: Array, start: Vector2i, orient: int, face: int, mask0: int, all_shards: bool) -> Variant:
	var faces := [MazeData.parse_grid(front)]
	faces.append(MazeData.parse_grid(back) if not back.is_empty() else {})
	var H := front.size()

	# 光屑索引 (跨两面), 用于 mask
	var shard_idx := {}
	for fi in faces.size():
		var g: Dictionary = faces[fi]
		if g.is_empty():
			continue
		for pos in g:
			if g[pos]["t"] == MazeData.Cell.SHARD:
				shard_idx[Vector3i(pos.x, pos.y, fi)] = shard_idx.size()
	var full := (1 << shard_idx.size()) - 1

	var start_state := [start.x, start.y, orient, face, mask0]
	var dist := {_sk(start_state): 0}
	var prev := {}
	var dq := [start_state]

	while not dq.is_empty():
		var s = dq.pop_front()
		var k := _sk(s)
		var d: int = dist[k]
		var x: int = s[0]
		var y: int = s[1]
		var o: int = s[2]
		var fi: int = s[3]
		var m: int = s[4]

		if _is_exit(faces[fi], x, y) and (m == full if all_shards else true):
			return {"moves": d, "actions": _reconstruct(prev, k)}

		# 移动 (cost 1)
		for dv in DIRS:
			var nx: int = x + dv.x
			var ny: int = y + dv.y
			if not _walkable(faces[fi], nx, ny, o):
				continue
			var nm: int = m | _shard_bit(shard_idx, nx, ny, fi)
			var ns := [nx, ny, o, fi, nm]
			var nk := _sk(ns)
			if not dist.has(nk):
				dist[nk] = d + 1
				prev[nk] = {"p": k, "a": {"type": "move", "x": nx, "y": ny}}
				dq.push_back(ns)

		var cur = faces[fi].get(Vector2i(x, y))
		if cur:
			var t: int = cur["t"]
			# 旋转 (cost 0), 仅站在 axis
			if t == MazeData.Cell.AXIS:
				for no in [(o + 1) % 4, (o + 3) % 4]:
					var ns := [x, y, no, fi, m]
					var nk := _sk(ns)
					if not dist.has(nk):
						dist[nk] = d
						prev[nk] = {"p": k, "a": {"type": "rot", "dir": (1 if no == (o + 1) % 4 else -1), "to": no}}
						dq.push_front(ns)
			# 翻面 (cost 0), 仅站在 flip; 玩家映射 (x, H-1-y), orient 不变
			if t == MazeData.Cell.FLIP and not faces[1 - fi].is_empty():
				var nfi := 1 - fi
				var ny2 := H - 1 - y
				var nm2: int = m | _shard_bit(shard_idx, x, ny2, nfi)
				var ns := [x, ny2, o, nfi, nm2]
				var nk := _sk(ns)
				if not dist.has(nk):
					dist[nk] = d
					prev[nk] = {"p": k, "a": {"type": "flip", "to_face": nfi}}
					dq.push_front(ns)
	return null


static func _sk(s: Array) -> String:
	return "%d,%d,%d,%d,%d" % [s[0], s[1], s[2], s[3], s[4]]


static func _walkable(g: Dictionary, x: int, y: int, o: int) -> bool:
	if g.is_empty():
		return false
	var c = g.get(Vector2i(x, y))
	if c == null:
		return false
	var t: int = c["t"]
	if t == MazeData.Cell.VOID or t == MazeData.Cell.WALL:
		return false
	if t == MazeData.Cell.DOOR:
		return o == c["req"]
	return true


static func _is_exit(g: Dictionary, x: int, y: int) -> bool:
	if g.is_empty():
		return false
	var c = g.get(Vector2i(x, y))
	return c != null and c["t"] == MazeData.Cell.EXIT


static func _shard_bit(shard_idx: Dictionary, x: int, y: int, fi: int) -> int:
	var i = shard_idx.get(Vector3i(x, y, fi))
	return (1 << i) if i != null else 0


static func _reconstruct(prev: Dictionary, goal_key: String) -> Array:
	var acts := []
	var ck := goal_key
	while prev.has(ck):
		acts.push_front(prev[ck]["a"])
		ck = prev[ck]["p"]
	return acts
