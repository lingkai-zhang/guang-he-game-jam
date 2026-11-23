"""Face-aware Dijkstra level validator for 旋径 · Monument Maze.

State = (x, y, orient, face, shardMask). Moves cost 1; rotate/flip are free.
Validates both "clear only" and "all shards" paths exist for every level.
Run: python tools/validate_levels.py
"""
import heapq

VOID, WALL, FLOOR, AXIS, FLIP, DOOR, EXIT, SHARD = range(8)


def parse(grid):
    cells = {}
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch == ' ':
                t, req = VOID, None
            elif ch == '#':
                t, req = WALL, None
            elif ch == '.':
                t, req = FLOOR, None
            elif ch == 'A':
                t, req = AXIS, None
            elif ch == 'F':
                t, req = FLIP, None
            elif ch == 'E':
                t, req = EXIT, None
            elif ch == '*':
                t, req = SHARD, None
            elif ch in '0123':
                t, req = DOOR, int(ch)
            else:
                t, req = VOID, None
            cells[(x, y)] = (t, req)
    return cells


def solve(front, back, start, orient0, all_shards):
    H = len(front)
    W = len(front[0])
    faces = [parse(front), parse(back) if back else None]

    # shard index across both faces
    shard_idx = {}
    for fi, g in enumerate(faces):
        if g is None:
            continue
        for (x, y), (t, _) in g.items():
            if t == SHARD:
                shard_idx[(fi, x, y)] = len(shard_idx)
    full = (1 << len(shard_idx)) - 1

    def walkable(fi, x, y, o):
        g = faces[fi]
        if g is None or (x, y) not in g:
            return False
        t, req = g[(x, y)]
        if t in (VOID, WALL):
            return False
        if t == DOOR:
            return o == req
        return True

    def shard_bit(fi, x, y):
        i = shard_idx.get((fi, x, y))
        return (1 << i) if i is not None else 0

    def is_exit(fi, x, y):
        g = faces[fi]
        return g is not None and (x, y) in g and g[(x, y)][0] == EXIT

    sx, sy = start
    s0 = (sx, sy, orient0, 0, shard_bit(0, sx, sy))
    start_state = (sx, sy, orient0, 0, shard_bit(0, sx, sy))
    dist = {start_state: 0}
    pq = [(0, start_state)]
    DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    while pq:
        d, (x, y, o, fi, m) = heapq.heappop(pq)
        if dist.get((x, y, o, fi, m), 1e9) < d:
            continue
        # goal test
        if is_exit(fi, x, y) and (m == full if all_shards else True):
            return d
        # move
        for dx, dy in DIRS:
            nx, ny = x + dx, y + dy
            if not walkable(fi, nx, ny, o):
                continue
            nm = m | shard_bit(fi, nx, ny)
            ns = (nx, ny, o, fi, nm)
            nd = d + 1
            if nd < dist.get(ns, 1e9):
                dist[ns] = nd
                heapq.heappush(pq, (nd, ns))
        cur = faces[fi].get((x, y))
        if cur:
            t, _ = cur
            # rotate (free) on axis
            if t == AXIS:
                for no in ((o + 1) % 4, (o + 3) % 4):
                    ns = (x, y, no, fi, m)
                    if d < dist.get(ns, 1e9):
                        dist[ns] = d
                        heapq.heappush(pq, (d, ns))
            # flip (free) on flip cell
            if t == FLIP and faces[1 - fi] is not None:
                ny2 = H - 1 - y
                nfi = 1 - fi
                nm = m | shard_bit(nfi, x, ny2)
                ns = (x, ny2, o, nfi, nm)
                if d < dist.get(ns, 1e9):
                    dist[ns] = d
                    heapq.heappush(pq, (d, ns))
    return None


LEVELS = [
    dict(name="初醒", start=(3, 1), orient=1, par=6, budget=16, exp=(4, 4),
         front=["       ", "   .   ", "   A   ", "   *   ", "  #0#  ", "   E   ", "       "]),
    dict(name="双面", start=(1, 1), orient=0, par=13, budget=28, exp=(10, 10),
         front=["#######", "#..A###", "###.###", "###1*A#", "#####*#", "###E.2#", "#######"]),
    dict(name="四向", start=(3, 3), orient=0, par=18, budget=34, exp=(2, 14),
         front=["#######", "###*###", "###0###", "#*3A1*#", "###2###", "###E###", "#######"]),
    dict(name="回廊", start=(1, 1), orient=0, par=36, budget=62, exp=(30, 30),
         front=["#########", "#...A..1#", "#######.#", "#2..A..*#", "#.#######",
                "#..A..0.#", "#######.#", "#E..*..A#", "#########"]),
    dict(name="歧路", start=(1, 1), orient=0, par=36, budget=62, exp=(30, 30),
         front=["#########", "#...A..1#", "#######.#", "#*3.A..*#", "#.#######",
                "#..A..0.#", "#######.#", "#E..*..A#", "#########"]),
    dict(name="终章", start=(1, 1), orient=0, par=38, budget=64, exp=(30, 30),
         front=["#########", "#.*.A..1#", "#######.#", "#*2.A..*#", "#.#######",
                "#..A..3.#", "#######.#", "#E.*.0.A#", "#########"]),
    dict(name="翻面教学 L4'", start=(1, 1), orient=0, par=None, budget=None, exp=None,
         front=["#######", "#..AF##", "###.###", "###1*A#", "#####*#", "###E.2#", "#######"],
         back=["#######", "#*....#", "#.###.#", "#.3*1.#", "#.###.#", "#.E.F##", "#######"]),
]

if __name__ == "__main__":
    print(f"{'level':<14} {'clear':>6} {'allshards':>10} {'shards':>7}  expected")
    for L in LEVELS:
        back = L.get("back")
        # count shards across faces
        nshard = sum(row.count('*') for row in L["front"])
        if back:
            nshard += sum(row.count('*') for row in back)
        clr = solve(L["front"], back, L["start"], L["orient"], False)
        allsh = solve(L["front"], back, L["start"], L["orient"], True)
        exp = L.get("exp")
        flag = ""
        if exp:
            ok = (clr == exp[0] and allsh == exp[1])
            flag = "OK" if ok else f"MISMATCH exp={exp}"
        print(f"{L['name']:<14} {str(clr):>6} {str(allsh):>10} {nshard:>7}  {flag}")
        if clr is not None and L.get("par") is None:
            print(f"    -> suggested par(all-shards)={allsh}, budget={allsh*2 if allsh else '?'}")
