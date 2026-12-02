# Procedural big-maze generator for 旋径 · Monument Maze.
#
# Structure: primal/dual overlay mazes (横纵交错, both faces read as real mazes).
#   * FRONT is a complete organic maze: recursive backtracker + braiding +
#     open halls + random extra loops (Jamis Buck style, jamisbuck.org/mazes).
#   * BACK is the DUAL of the front: in a grid maze every wall cell between
#     front corridors is a corridor of the complementary maze, so the back
#     face is carved from the front's walls and is itself a natural maze.
#     Front and back never overlap by accident (floor cells are disjoint).
#   * The dual splits into islands (wall-tree branches). We keep the K
#     biggest islands, wall up the rest, and punch a few sparse 门洞 (gates):
#     a gate is a cell that becomes floor on BOTH faces - the only flip
#     points. Visiting a back island costs flips, so routing is a weave.
#   * The exit sits on a back island -> the finish always goes through a flip.
#   * Doors+axes (rotation) on the front face, shards in dead ends of both.
# Every candidate is validated by the authoritative solver
# (validate_levels.solve). Seed search runs on all cores (multiprocessing).
#
# Run:  python tools/generate_levels.py
# Out:  tools/generated_levels.txt  (GDScript-ready LEVELS entries)
import multiprocessing as mp
import random
from collections import deque

from validate_levels import solve

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def _blank(w, h):
    return [['#'] * w for _ in range(h)]


def _carve_maze(g, w, h, rng, braid):
    # Recursive backtracker over node cells (odd,odd); corridors between them.
    g[1][1] = '.'
    stack = [(1, 1)]
    while stack:
        x, y = stack[-1]
        opts = []
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            nx, ny = x + dx, y + dy
            if 0 < nx < w - 1 and 0 < ny < h - 1 and g[ny][nx] == '#':
                opts.append((nx, ny, x + dx // 2, y + dy // 2))
        if opts:
            nx, ny, wx, wy = rng.choice(opts)
            g[wy][wx] = '.'
            g[ny][nx] = '.'
            stack.append((nx, ny))
        else:
            stack.pop()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if g[y][x] != '.':
                continue
            fl = [d for d in DIRS if g[y + d[1]][x + d[0]] != '#']
            wa = [d for d in DIRS if 0 < x + d[0] < w - 1 and 0 < y + d[1] < h - 1
                  and g[y + d[1]][x + d[0]] == '#']
            if len(fl) == 1 and wa and rng.random() < braid:
                dx, dy = rng.choice(wa)
                g[y + dy][x + dx] = '.'


def _carve_rooms(g, w, h, rng):
    # Open hall rectangles: break the 1-wide comb rhythm.
    n = max(1, (w - 2) * (h - 2) // 150)
    for _ in range(n):
        rw = rng.choice([2, 3, 4])
        rh = rng.choice([2, 2, 3])
        x0 = rng.randrange(1, w - rw - 1)
        y0 = rng.randrange(1, h - rh - 1)
        for y in range(y0, y0 + rh):
            for x in range(x0, x0 + rw):
                g[y][x] = '.'


def _extra_loops(g, w, h, rng, p):
    # Open walls that sit between two corridors: loops, density varies per face.
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            if g[y][x] != '#':
                continue
            horiz = g[y][x - 1] == '.' and g[y][x + 1] == '.'
            vert = g[y - 1][x] == '.' and g[y + 1][x] == '.'
            if (horiz or vert) and rng.random() < p:
                g[y][x] = '.'


def _deg(g, x, y):
    return sum(1 for dx, dy in DIRS if g[y + dy][x + dx] != '#')


def _bfs(g, start, w, h):
    dist = {start: 0}
    q = deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in DIRS:
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and g[ny][nx] != '#' and (nx, ny) not in dist:
                dist[(nx, ny)] = dist[(x, y)] + 1
                q.append((nx, ny))
    return dist


def _rows(g):
    return ["".join(r) for r in g]


def _front_islands(front, w, h):
    # Connected components of front WALL cells (interior) = dual-maze islands.
    seen = set()
    islands = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if front[y][x] != '#' or (x, y) in seen:
                continue
            comp = []
            q = deque([(x, y)])
            seen.add((x, y))
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for dx, dy in DIRS:
                    nx, ny = cx + dx, cy + dy
                    if 0 < nx < w - 1 and 0 < ny < h - 1 and front[ny][nx] == '#' \
                            and (nx, ny) not in seen:
                        seen.add((nx, ny))
                        q.append((nx, ny))
            islands.append(comp)
    islands.sort(key=len, reverse=True)
    return islands


def gen_level(cfg, seed):
    rng = random.Random(seed)
    w, h = cfg["w"], cfg["h"]
    front = _blank(w, h)
    braid = min(0.75, max(0.2, cfg["braid"] + rng.uniform(-0.15, 0.15)))
    _carve_maze(front, w, h, rng, braid)
    _carve_rooms(front, w, h, rng)
    _extra_loops(front, w, h, rng, rng.uniform(*cfg["loop_range"]))

    # Back face = dual maze: keep the K biggest wall islands, wall up the rest.
    islands = [c for c in _front_islands(front, w, h) if len(c) >= cfg["isl_min"]]
    K = cfg["islands"]
    if len(islands) < K:
        return None
    keep = islands[:K]
    back = _blank(w, h)
    for comp in keep:
        for (x, y) in comp:
            back[y][x] = '.'

    # Exit on the island reaching closest to the bottom-right corner.
    def corner_score(comp):
        return max(x + y for (x, y) in comp)
    exit_island = max(keep, key=corner_score)

    # Gates: island cells adjacent to a front corridor, punched through the
    # front face -> floor on BOTH faces. Sparse + spread out.
    gates = []
    min_sep = cfg["min_sep"]
    for comp in keep:
        cands = [(x, y) for (x, y) in comp
                 if any(front[y + dy][x + dx] == '.' for dx, dy in DIRS
                        if 0 < x + dx < w - 1 and 0 < y + dy < h - 1)]
        rng.shuffle(cands)
        want = cfg["gates_per_island"]
        got = 0
        for (x, y) in cands:
            if got >= want:
                break
            if any(max(abs(x - gx), abs(y - gy)) < min_sep for gx, gy in gates):
                continue
            gates.append((x, y))
            front[y][x] = '.'
            got += 1
        if got == 0:
            return None
    gate_set = set(gates)

    # Exit cell: dead end of the exit island, as close to the corner as possible.
    ecands = [p for p in exit_island if p not in gate_set]
    dead = [p for p in ecands if _deg(back, p[0], p[1]) == 1]
    pool = dead if dead else ecands
    ex, ey = max(pool, key=lambda p: (p[0] + p[1], rng.random()))
    back[ey][ex] = 'E'

    # Doors + axes on the front face.
    reserved = gate_set | {(1, 1), (ex, ey)}
    cand = [(x, y) for y in range(1, h - 1) for x in range(1, w - 1)
            if front[y][x] == '.' and _deg(front, x, y) == 2 and (x, y) not in reserved]
    rng.shuffle(cand)
    doors = []
    for (x, y) in cand:
        if len(doors) >= cfg["doors"]:
            break
        if any(abs(x - ox) + abs(y - oy) < 8 for ox, oy in doors):
            continue
        front[y][x] = str(rng.randrange(4))
        doors.append((x, y))
        reserved.add((x, y))
    axes = []
    for (dx, dy) in list(doors):
        d = _bfs(front, (dx, dy), w, h)
        spot = [p for p, dist in d.items()
                if 1 <= dist <= 6 and front[p[1]][p[0]] == '.'
                and _deg(front, p[0], p[1]) >= 2 and p not in reserved]
        if spot:
            a = min(spot, key=lambda p: d[p])
            front[a[1]][a[0]] = 'A'
            axes.append(a)
            reserved.add(a)
        else:
            front[dy][dx] = '.'
            doors.remove((dx, dy))
            reserved.discard((dx, dy))
    if len(doors) < cfg["doors"]:
        return None

    # Shards: front dead ends + back-island dead ends spread over islands.
    shard_cells = set()
    fdead = [(x, y) for y in range(1, h - 1) for x in range(1, w - 1)
             if front[y][x] == '.' and _deg(front, x, y) == 1 and (x, y) not in reserved]
    rng.shuffle(fdead)
    nf = cfg["shards"] // 2
    for (x, y) in fdead[:nf]:
        front[y][x] = '*'
        shard_cells.add((x, y))
        reserved.add((x, y))
    if len(fdead) < nf:
        return None
    nb = cfg["shards"] - nf
    per = [[] for _ in keep]
    for comp in keep:
        for p in comp:
            if p in gate_set or p == (ex, ey):
                continue
            if _deg(back, p[0], p[1]) == 1:
                per[keep.index(comp)].append(p)
    for lst in per:
        rng.shuffle(lst)
    placed = 0
    order = [i for i in range(len(keep)) if keep[i] is not exit_island] \
        + ([keep.index(exit_island)] if exit_island in keep else [])
    li = 0
    while placed < nb and li < len(order) * 4:
        i = order[li % len(order)]
        if per[i]:
            (x, y) = per[i].pop()
            back[y][x] = '*'
            shard_cells.add((x, y))
            placed += 1
        li += 1
    if placed < nb:
        return None
    # Require back shards on at least 2 distinct islands (flip economy).
    isl_of = {}
    for i, comp in enumerate(keep):
        for p in comp:
            isl_of[p] = i
    if len({isl_of[p] for p in shard_cells if p in isl_of}) < 2:
        return None

    F, Bk = _rows(front), _rows(back)
    sw = solve(F, Bk, (1, 1), 0, False, 99, "switches")
    if sw != 1:
        return None
    swa = solve(F, Bk, (1, 1), 0, True, 99, "switches")
    if swa is None:
        return None
    flips = swa + cfg["pad"]
    mv = solve(F, Bk, (1, 1), 0, False, flips, "moves")
    if mv is None or not (cfg["par_band"][0] <= mv <= cfg["par_band"][1]):
        return None
    mva = solve(F, Bk, (1, 1), 0, True, flips, "moves")
    if mva is None or mva > int(cfg["par_band"][1] * 1.8):
        return None
    return dict(front=F, back=Bk, mv=mv, mva=mva, sw=sw, swa=swa, flips=flips,
                doors=len(doors), gates=len(gates), islands=K,
                shards=cfg["shards"], seed=seed, size=(w, h))


CONFIGS = [
    dict(name="裂隙", en="THE RIFT", w=21, h=17, braid=0.25, loop_range=(0.01, 0.04),
         islands=3, isl_min=8, gates_per_island=1, min_sep=4, pad=2,
         doors=2, shards=4, par_band=(30, 160),
         obj="两面都是完整迷宫：门洞相连，翻面穿梭",
         hint="发粉的圆环是门洞：两面都能站才能翻面；出口在背面，最后必须翻过去。"),
    dict(name="织回", en="THE WEAVE", w=31, h=31, braid=0.28, loop_range=(0.01, 0.05),
         islands=4, isl_min=14, gates_per_island=1, min_sep=5, pad=2,
         doors=3, shards=4, par_band=(60, 320),
         obj="双面织径：门要转对方向，光屑藏在死胡同",
         hint="门挡路时先找同面的轴；背面的岛各自独立，规划好每次翻面。"),
    dict(name="叠境", en="OVERLAP", w=41, h=41, braid=0.30, loop_range=(0.01, 0.05),
         islands=4, isl_min=20, gates_per_island=2, min_sep=6, pad=2,
         doors=3, shards=5, par_band=(100, 500),
         obj="两座迷宫互为表里：墙的位置就是背面的路",
         hint="翻面次数有限；先收齐正面光屑，再逐岛翻到背面搜集。"),
    dict(name="终织", en="FINAL WEAVE", w=65, h=65, braid=0.32, loop_range=(0.02, 0.06),
         islands=5, isl_min=40, gates_per_island=2, min_sep=8, pad=2,
         doors=4, shards=5, par_band=(200, 1000),
         obj="终章：65×65 正反双迷宫，五座背面岛步步为营",
         hint="大迷宫里沿回环探路；门洞稀少，规划好每一次穿梭再动身。"),
]


def _try(args):
    cfg, seed = args
    try:
        return gen_level(cfg, seed)
    except Exception:
        return None


def find_level(cfg, workers):
    seeds = [(cfg, s) for s in range(4000)]
    if workers > 1:
        with mp.Pool(workers) as pool:
            for res in pool.imap_unordered(_try, seeds, chunksize=2):
                if res:
                    return res
        return None
    for args in seeds:
        res = _try(args)
        if res:
            return res
    return None


def gd_array(rows, indent):
    body = "\n".join('%s"%s",' % (indent, r) for r in rows)
    return "[\n" + body + "\n" + indent.rstrip("\t") + "\t]"


def main():
    workers = mp.cpu_count()
    print(f"workers={workers}", flush=True)
    out = []
    print(f"{'level':<8} {'size':>9} {'mv':>5} {'par':>5} {'sw':>3} {'swa':>4} {'flips':>5} "
          f"{'doors':>5} {'gates':>5} {'seed':>6}", flush=True)
    for cfg in CONFIGS:
        got = find_level(cfg, workers)
        if not got:
            print(f"{cfg['name']:<8} FAILED to find seed", flush=True)
            continue
        print(f"{cfg['name']:<8} {got['size'][0]:>4}x{got['size'][1]:<4} {got['mv']:>5} "
              f"{got['mva']:>5} {got['sw']:>3} {got['swa']:>4} {got['flips']:>5} {got['doors']:>5} "
              f"{got['gates']:>5} {got['seed']:>6}", flush=True)
        out.append("\t{\n"
                   + '\t\t"name": "%s", "en": "%s", "obj": "%s",\n' % (cfg["name"], cfg["en"], cfg["obj"])
                   + '\t\t"start": Vector2i(1, 1), "orient": 0, "par": %d, "budget": %d, "flips": %d,\n'
                     % (got["mva"], int(got["mva"] * 1.7), got["flips"])
                   + '\t\t"hint": "%s",\n' % cfg["hint"]
                   + '\t\t"front": ' + gd_array(got["front"], "\t\t\t") + ",\n"
                   + '\t\t"back": ' + gd_array(got["back"], "\t\t\t") + ",\n"
                   + "\t},")
    with open("generated_levels.txt", "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print("wrote generated_levels.txt", flush=True)


if __name__ == "__main__":
    main()
