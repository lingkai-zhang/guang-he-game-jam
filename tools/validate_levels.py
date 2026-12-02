"""Same-coordinate face-weave validator for 旋径 · Monument Maze.

Model (post-redesign):
  * flip = switch face at the SAME (x,y); allowed only when the player's current
    cell is walkable on the target face (walk-gate). No flip pads, no remap.
  * flip is limited per level (flip_budget). Moves cost 1; rotate/flip cost 0 moves.
  * cost="moves"    -> min moves subject to flips <= flip_budget  (=> par)
  * cost="switches" -> min flips to clear (moves free)            (=> min-switches)
Validates both "clear only" and "all shards".

Level data is parsed straight from scripts/maze_data.gd (the game's authority),
so this validator always checks what actually ships.
Run: python tools/validate_levels.py
"""
import heapq
import os
import re
import sys

VOID, WALL, FLOOR, AXIS, DOOR, EXIT, SHARD = range(7)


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


def solve(front, back, start, orient0, all_shards, flip_budget=99, cost="moves"):
    faces = [parse(front), parse(back) if back else None]
    if faces[1] is None:
        flip_budget = 0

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

    MOVE_C = 1 if cost == "moves" else 0
    FLIP_C = 0 if cost == "moves" else 1
    fcap = flip_budget if cost == "moves" else 16

    sx, sy = start
    s0 = (sx, sy, orient0, 0, shard_bit(0, sx, sy), 0)
    dist = {s0: 0}
    pq = [(0, s0)]
    DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    while pq:
        d, (x, y, o, fi, m, f) = heapq.heappop(pq)
        if dist.get((x, y, o, fi, m, f), 1e9) < d:
            continue
        if is_exit(fi, x, y) and (m == full if all_shards else True):
            return d
        for dx, dy in DIRS:
            nx, ny = x + dx, y + dy
            if not walkable(fi, nx, ny, o):
                continue
            ns = (nx, ny, o, fi, m | shard_bit(fi, nx, ny), f)
            nd = d + MOVE_C
            if nd < dist.get(ns, 1e9):
                dist[ns] = nd
                heapq.heappush(pq, (nd, ns))
        t = faces[fi].get((x, y), (VOID,))[0]
        if t == AXIS:
            for no in ((o + 1) % 4, (o + 3) % 4):
                ns = (x, y, no, fi, m, f)
                if d < dist.get(ns, 1e9):
                    dist[ns] = d
                    heapq.heappush(pq, (d, ns))
        if faces[1] is not None and f < fcap and walkable(1 - fi, x, y, o):
            ns = (x, y, o, 1 - fi, m | shard_bit(1 - fi, x, y), f + 1)
            nd = d + FLIP_C
            if nd < dist.get(ns, 1e9):
                dist[ns] = nd
                heapq.heappush(pq, (nd, ns))
    return None


_HEADER_RE = re.compile(
    r'"name":\s*"([^"]+)".*?"start":\s*Vector2i\((\d+),\s*(\d+)\),\s*'
    r'"orient":\s*(\d+),\s*"par":\s*(\d+),\s*"budget":\s*(\d+),\s*"flips":\s*(\d+)',
    re.DOTALL)
_GRID_RE = re.compile(r'"(front|back)":\s*\[(.*?)\]', re.DOTALL)


def load_levels_from_gdscript(path):
    src = open(path, encoding='utf-8').read()
    body = src.split('const LEVELS := [', 1)[1]
    levels = []
    chunks = re.split(r'\n\t\{', body)
    for ch in chunks[1:]:
        ch = '{' + ch
        m = _HEADER_RE.search(ch)
        if not m:
            continue
        grids = {}
        for gm in _GRID_RE.finditer(ch):
            grids[gm.group(1)] = re.findall(r'"([^"]*)"', gm.group(2))
        levels.append(dict(
            name=m.group(1),
            start=(int(m.group(2)), int(m.group(3))),
            orient=int(m.group(4)),
            par=int(m.group(5)),
            budget=int(m.group(6)),
            flips=int(m.group(7)),
            front=grids.get('front', []),
            back=grids.get('back', []),
        ))
    return levels


# Regression expectations keyed by level name: (clear_moves, allshard_moves), (sw, swa)
EXPECTED = {
    "初醒": ((4, 4), (0, 0)),
    "双面": ((10, 10), (0, 0)),
    "四向": ((2, 14), (0, 0)),
    "裂隙": ((32, 190), (1, 5)),
    "织回": ((76, 234), (1, 5)),
    "叠境": ((106, 222), (1, 7)),
    "终织": ((226, None), (1, None)),
}

# all-shards Dijkstra on 65x64 with shard masks is slow in plain Python; opt out per level.
SKIP_ALLSHARDS_ABOVE = 48  # grid width threshold


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    levels = load_levels_from_gdscript(os.path.join(root, 'scripts', 'maze_data.gd'))
    print(f"{'level':<10} {'size':>8} {'mv':>5} {'allsh':>6} {'sw':>4} {'swa':>5} "
          f"{'par':>5} {'budget':>7} {'flips':>6}  flag")
    bad = False
    for L in levels:
        back = L.get("back") or None
        fb = L.get("flips", 99)
        w = len(L['front'][0]) if L['front'] else 0
        mv = solve(L["front"], back, L["start"], L["orient"], False, fb, "moves")
        sw = solve(L["front"], back, L["start"], L["orient"], False, 99, "switches")
        if w > SKIP_ALLSHARDS_ABOVE:
            mva = swa = 'skip'
        else:
            mva = solve(L["front"], back, L["start"], L["orient"], True, fb, "moves")
            swa = solve(L["front"], back, L["start"], L["orient"], True, 99, "switches")
        flag = []
        if mv is None:
            flag.append("UNSOLVABLE")
        else:
            if mv > L['par']:
                flag.append(f"clear>par({L['par']})")
            if mva != 'skip' and mva is not None and mva > L['budget']:
                flag.append(f"allsh>budget({L['budget']})")
            if sw is not None and fb < sw:
                flag.append(f"flips<sw({sw})")
        em, esw = EXPECTED.get(L['name'], (None, None))
        if em:
            if em[0] is not None and mv != em[0]:
                flag.append(f"MV exp={em[0]}")
            if em[1] is not None and mva not in ('skip', em[1]):
                flag.append(f"ALLSH exp={em[1]}")
        if esw:
            if esw[0] is not None and sw != esw[0]:
                flag.append(f"SW exp={esw[0]}")
            if esw[1] is not None and swa not in ('skip', esw[1]):
                flag.append(f"SWA exp={esw[1]}")
        if flag:
            bad = True
        print(f"{L['name']:<10} {str(w) + 'x' + str(len(L['front'])):>8} "
              f"{str(mv):>5} {str(mva):>6} {str(sw):>4} {str(swa):>5} "
              f"{L['par']:>5} {L['budget']:>7} {fb:>6}  {'; '.join(flag) or 'OK'}")
    print("RESULT:", "FAIL" if bad else "ALL OK")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
