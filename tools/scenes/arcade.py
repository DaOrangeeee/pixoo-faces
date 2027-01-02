"""Little games that play themselves, and screensavers like on old computers. All names and looks are our own."""
from kit import *
import random
def box(o, x, y, w, h, c, a=1.):
    x0, y0, x1, y1 = max(0, int(x)), max(0, int(y)), min(N, int(x + w)), min(N, int(y + h))
    if x1 > x0 and y1 > y0: o[y0:y1, x0:x1] += (hexc(c) - o[y0:y1, x0:x1]) * a
def brick(o, x, y, w, h, c, a=1.): c = hexc(c); box(o, x, y, w, h, c * .55, a); box(o, x, y, w - 1, h - 1, c, a); box(o, x, y, w - 1, 1, c + (1 - c) * .55, a); box(o, x, y, 1, h - 1, c + (1 - c) * .35, a)
def around(r, cells, size):
    """A closed way through a grid: it walks around a small random tree, so it never crosses itself."""
    n = size // 2; tree = {(r.randrange(n), r.randrange(n))}; link = set()
    while len(tree) < cells:
        a = r.choice(sorted(tree)); d = r.choice([(1, 0), (-1, 0), (0, 1), (0, -1)]); b = (a[0] + d[0], a[1] + d[1])
        if 0 <= b[0] < n and 0 <= b[1] < n and b not in tree: tree.add(b); link |= {(a, b), (b, a)}
    nxt = {}
    for (x, y) in tree:
        X, Y = 2 * x, 2 * y; go = lambda dx, dy: ((x, y), (x + dx, y + dy)) in link
        nxt[X, Y] = (X, Y - 1) if go(0, -1) else (X + 1, Y); nxt[X + 1, Y] = (X + 2, Y) if go(1, 0) else (X + 1, Y + 1); nxt[X + 1, Y + 1] = (X + 1, Y + 2) if go(0, 1) else (X, Y + 1); nxt[X, Y + 1] = (X - 1, Y + 1) if go(-1, 0) else (X, Y)
    p = [min(nxt)]
    while nxt[p[-1]] != p[0]: p.append(nxt[p[-1]])
    return p

@scene('falling-blocks', 'Falling blocks', 'A block game that plays itself and always gets a perfect clear.', 40, 15)
def blocks():
    S = {'I': ['1111'], 'O': ['11', '11'], 'T': ['111', '010'], 'S': ['011', '110'], 'Z': ['110', '011'], 'J': ['100', '111'], 'L': ['001', '111']}; C = dict(I='30d8f0', O='ffd23c', T='b45cf8', S='5ce06c', Z='ff5468', J='4c80ff', L='ff9a38'); turns = []
    for k, m in S.items():
        g = [[int(v) for v in l] for l in m]; seen = set()
        for _ in range(4):
            g = [list(l) for l in zip(*g[::-1])]; c = sorted((i, j) for j, l in enumerate(g) for i, v in enumerate(l) if v); x0, y0 = c[0]; f = tuple((a - x0, b - y0) for a, b in c)
            if f not in seen: seen.add(f); turns.append((k, f))
    def fill(r):
        free = {(x, y) for x in range(10) for y in range(6, 10)}; put = []; left = [4000]
        def go():
            left[0] -= 1
            if not free: return True
            if left[0] < 0: return False
            x, y = min(free)
            for k, f in r.sample(turns, len(turns)):
                c = {(x + a, y + b) for a, b in f}
                if c <= free and sum(p[0] == k for p in put) < 2:
                    free.difference_update(c); put.append((k, c))
                    if go(): return True
                    put.pop(); free.update(c)
            return False
        return put if go() else None
    for seed in range(4000):
        put = fill(random.Random(seed)); order = []
        if not put: continue
        rest = list(put)
        while rest:
            ok = [p for p in rest if not any((x, y + d) in q[1] for x, y in p[1] for d in range(1, 10) for q in rest if q is not p)]
            if not ok: break
            p = min(ok, key=lambda p: (-max(y for _, y in p[1]), (len(order) * 7 + min(x for x, _ in p[1])) % 10)); order.append(p); rest.remove(p)
        if not rest: break
    def frame(t):
        f = int(round(t * 40)) % 40; o = np.zeros((N, N, 3)) + hexc('0c0e22'); box(o, 1, 1, 62, 62, '2c3468'); box(o, 2, 2, 60, 60, '080a18')
        for x in range(10):
            for y in range(10): box(o, 2 + x * 6, 2 + y * 6, 5, 5, '10142c')
        at = lambda x, y, c, a=1.: brick(o, 2 + x * 6, 2 + y * 6, 6, 6, c, a); n = min(10, f // 3)
        if f < 33:
            for k, c in order[:n]: [at(x, y, C[k]) for x, y in c]
        if n < 10:
            k, c = order[n]; up = [1, .5, 0][f % 3] * max(1, min(y for _, y in c)); [at(x, y, C[k], .2) for x, y in c]; [at(x, y - int(round(up)), C[k]) for x, y in c]
        elif f < 37:
            w = (.35, .8, 1, .55)[min(3, max(0, f - 33))] if f >= 33 else (.15, .6, .2)[f - 30]
            if f < 33: box(o, 2, 38, 60, 24, 'ffffff', w)
            else: k = f - 33; box(o, 2 + k * 7, 38, 60 - k * 14, 24, 'ffffff', w)
            if f > 31: art(o, 17, 15, ['ggg.ggg.ggg.ggg.g.g', 'g...g...g...g...g.g', 'ggg.ggg.ggg.ggg.g.g', '..g.g...g...g......', 'ggg.ggg.ggg.ggg.g.g'][:0] or ['n..n.nnn.nnn.nnn.n', 'nn.n..n..n...n...n', 'n.nn..n..n...nn..n', 'n..n..n..n...n....', 'n..n.nnn.nnn.nnn.n'], {'n': 'ffe070'})
        return o
    return frame

@scene('snake-game', 'Snake', 'A snake that hunts apples, grows, and starts over.', 40, 13)
def snake():
    r = random.Random(11)
    while True:
        p = around(r, 20, 16)
        if max(x for x, _ in p) - min(x for x, _ in p) > 11 and max(y for _, y in p) - min(y for _, y in p) > 11: break
    L = len(p); x0 = (16 - min(x for x, _ in p) - max(x for x, _ in p) - 1) // 2; y0 = (16 - min(y for _, y in p) - max(y for _, y in p) - 1) // 2; p = [(x + x0, y + y0) for x, y in p]; food = [10, 22, 34, 46, 58]
    def frame(t):
        f = int(round(t * 40)) % 40; o = np.zeros((N, N, 3))
        for x in range(16):
            for y in range(16): box(o, x * 4, y * 4, 4, 4, '12351f' if (x + y) % 2 else '0f2d1b')
        h = 2 * f; size = 6 + 4 * sum(h >= q for q in food); size -= max(0, h - 64) * 20 // 14; size = max(6, size)
        nf = next((q for q in food if q > h), None) or (food[0] if h > 64 else None)
        if nf: x, y = p[nf]; u = (f % 4 < 2); art(o, x * 4, y * 4 - 1, ['.ng.', 'rrr.', 'rwrr', 'rrrr', '.rr.'] if u else ['.n..', 'rrrg', 'rwrr', 'rrrr', '.rr.'], {'r': 'ff4450', 'w': 'ffc0c0', 'n': '8c5830', 'g': '70e060'})
        for k in range(size - 1, -1, -1):
            x, y = p[(h - k) % L]; x1, y1 = p[(h - k + 1) % L]; c = hexc('c8ff60') * (1 - .55 * k / size) + hexc('18a058') * (.55 * k / size); c = c if k % 2 else c * .86; dx, dy = x1 - x, y1 - y
            box(o, x * 4 + .5, y * 4 + .5, 3, 3, c); k and box(o, x * 4 + (.5 if dx == 0 else min(0, dx) * 2 + 1), y * 4 + (.5 if dy == 0 else min(0, dy) * 2 + 1), 3 + abs(dx) * 1, 3 + abs(dy) * 1, c)
        x, y = p[h % L]; x1, y1 = p[(h + 1) % L]; dx, dy = x1 - x, y1 - y; box(o, x * 4, y * 4, 4, 4, 'd8ff70'); px, py = (1 if dx >= 0 else 1, 1)
        for e in (0, 3): box(o, x * 4 + (e if dy else (2 if dx > 0 else 1)), y * 4 + (e if dx else (2 if dy > 0 else 1)), 1, 1, '0a1810')
        return o
    return frame

@scene('maze-chase', 'Maze chase', 'A small robot collects lights while three slimes are right behind it.', 40, 9)
def maze():
    r = random.Random(5)
    while True:
        p = around(r, 5, 6)
        if {x for x, _ in p} >= {0, 5} and {y for _, y in p} >= {0, 5} or r.random() < .002: break
    P = lambda a: (6 + a[0] * 10.4, 6 + a[1] * 10.4); ways = {(a, b) for a, b in zip(p, p[1:] + p[:1])}; seen = set(p); allc = [(x, y) for x in range(6) for y in range(6)]
    while len(seen) < 36:
        a = r.choice(sorted(seen)); d = r.choice([(1, 0), (-1, 0), (0, 1), (0, -1)]); b = (a[0] + d[0], a[1] + d[1])
        if b in allc and b not in seen: seen.add(b); ways.add((a, b))
    for _ in range(9):
        a = r.choice(allc); d = r.choice([(1, 0), (0, 1)]); b = (a[0] + d[0], a[1] + d[1]); b in allc and ways.add((a, b))
    s = 4; X, Y = grid(s); d = np.full(X.shape, 99.)
    for a, b in ways: (x0, y0), (x1, y1) = P(a), P(b); d = np.minimum(d, rect(X, Y, min(x0, x1) - 3.7, min(y0, y1) - 3.7, abs(x1 - x0) + 7.4, abs(y1 - y0) + 7.4, 1))
    base = down(ramp(np.clip(d / 4, 0, 1), (0, '20c890'), (.28, '18a078'), (.34, '12382e'), (1, '0c2820')) * (d > 0)[..., None] + (d <= 0)[..., None] * hexc('040c0a'), s); L = len(p) * 2; route = []
    for a, b in zip(p, p[1:] + p[:1]): (x0, y0), (x1, y1) = P(a), P(b); route += [(x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2)]
    other = {((P(a)[0] * (1 - q) + P(b)[0] * q), (P(a)[1] * (1 - q) + P(b)[1] * q)) for a, b in ways for q in (0, .5, 1)}; other = [v for v in other if all(abs(v[0] - w[0]) + abs(v[1] - w[1]) > 1 for w in route)]
    def spot(v): v = v % L; i = int(v); q = v - i; a, b = route[i], route[(i + 1) % L]; return a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q, b[0] - a[0], b[1] - a[1]
    def frame(t):
        o = base.copy(); h = t * L; f = int(round(t * 40)); [box(o, x, y, 1, 1, '9c8c60') for x, y in other]
        for i, (x, y) in enumerate(route):
            gone = (h - i) % L
            if gone > 15 or gone < .01 and False: box(o, x - (1 if i % 10 == 0 else 0), y - (1 if i % 10 == 0 else 0), 2 if i % 10 == 0 else 1, 2 if i % 10 == 0 else 1, 'fff0a0')
        for n, c in enumerate(('ff5470', '40e0d0', 'ffa040')):
            x, y, dx, dy = spot(h - 5 - n * 3.4); j = (f + n) % 2; e = 1 if dx > .1 else -1 if dx < -.1 else 0; q = [(0, 0), (1, -1)][j]; box(o, x - 2, y - 2 - q[1], 5, 5, hexc(c) * .8); box(o, x - 3, y - q[1] - 0, 7, 3 - j, c); box(o, x - 1, y - 3 - q[1], 3, 1, hexc(c) * .8); box(o, x - 1 + e, y - 2 - q[1], 3, 3, 'ffffff'); box(o, x + (1 if e > 0 else -1 if e < 0 else 0), y - 1 - q[1], 1, 1, '100820')
        x, y, dx, dy = spot(h); glow(o, *np.meshgrid(np.arange(64) + .5, np.arange(64) + .5), x, y, 7, 'ffe060', .22); e = dx < -.1; art(o, x - 3, y - 4, ['...r...', '...g...', '.ggggg.', '.gkkkkg', '.gkykyg', '.ggggg.', '.s...s.' if f % 2 else '..s.s..'], {'g': 'f4f6ff', 'k': '182050', 'y': '60ffd0', 'r': 'ff5060', 's': 'a0a8c8'}, e)
        return o
    return frame

@scene('brick-breaker', 'Brick breaker', 'Paddle, ball and bricks that burst, without anyone playing.', 40, 8)
def bricks():
    r = random.Random(3); K = 5; col = ['ff5468', 'ff9a38', 'ffd23c', '5ce06c', '40b8ff']; pad = [12, 38, 52, 22, 44]; hit = []; gone = {}
    for k in range(K):
        x = (pad[k] + pad[(k + 1) % K]) / 2; c = int(x // 8); free = [q for q in range(5) if (c, q) not in gone]; y = max(free); f = k * 8 + 4; hit.append((x, 7 + y * 5 + 5, c, y))
        for a, b in ((c, y), (c - 1, y), (c + 1, y), (c, y - 1)): 0 <= a < 8 and 0 <= b < 5 and gone.setdefault((a, b), f)
    def ball(f):
        f = f % 40; k = int(f // 8); q = (f % 8) / 4; x0, x1 = pad[k], pad[(k + 1) % K]; hx, hy = hit[k][:2]; return (x0 + (hx - x0) * q, 56 + (hy - 56) * q) if q <= 1 else (hx + (x1 - hx) * (q - 1), hy + (56 - hy) * (q - 1))
    def frame(t):
        f = t * 40; o = ramp(np.repeat(np.arange(64)[:, None] / 64, 64, 1), (0, '181038'), (1, '060614')).copy(); box(o, 0, 0, 64, 2, '5860a0')
        for a in range(8):
            for b in range(5):
                g = gone.get((a, b)); x, y = a * 8, 6 + b * 5
                if g is None or f < g: brick(o, x, y, 8, 5, col[b])
                elif f >= 37: brick(o, x, y, 8, 5, col[b], (f - 36) / 4)
                elif f - g < 4:
                    for m in range(7): rr = random.Random(a * 50 + b * 9 + m); v = f - g; box(o, x + 4 + rr.uniform(-2.2, 2.2) * v, y + 2 + rr.uniform(-1.4, .6) * v + .5 * v * v, 1 + (v < 2), 1 + (v < 2), col[b], 1 - v / 5)
        for k in range(5, 0, -1): x, y = ball(f - k * .35); box(o, x - 1, y - 1, 2, 2, '60d8ff', .5 - k * .08)
        x, y = ball(f); box(o, x - 1, y - 1, 3, 3, 'ffffff'); k = int(f // 8); q = step(.1, .9, (f % 8) / 8); px = pad[k] + (pad[(k + 1) % K] - pad[k]) * q; box(o, px - 7, 59, 15, 3, '40b8ff'); box(o, px - 7, 59, 15, 1, 'c0f0ff'); box(o, px - 7, 59, 3, 3, 'ff5468'); box(o, px + 5, 59, 3, 3, 'ff5468')
        return o
    return frame

@scene('pipes', 'Pipes', 'Shiny pipes grow until the screen is full, like on an old computer.', 40, 12)
def pipes():
    r = random.Random(21); G = 9; used = {}; runs = []; cols = ['ff5468', '40c8ff', 'ffd23c', '5ce06c', 'c078ff']
    for c in cols:
        free = [(x, y) for x in range(G) for y in range(G) if (x, y) not in used]; a = r.choice(free); way = [a]; used[a] = 1; d = None
        for _ in range(40):
            go = [(u, v) for u, v in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= a[0] + u < G and 0 <= a[1] + v < G and (a[0] + u, a[1] + v) not in used]
            if not go or len(way) > 15: break
            d = d if d in go and r.random() < .6 else r.choice(go); a = (a[0] + d[0], a[1] + d[1]); used[a] = 1; way.append(a)
        runs.append((c, way))
    s = 4; X, Y = grid(s); P = lambda a: (4 + a[0] * 7, 4 + a[1] * 7)
    def tube(img, c, x0, y0, x1, y1, w): d = bone(X, Y, x0, y0, x1, y1, 0); m = edge(d - w, s); side = (X - x0) if abs(x1 - x0) < abs(y1 - y0) else (Y - y0); lit = np.clip(1 - np.abs(side / w + .35), 0, 1); img *= 1 - m[..., None]; img += (hexc(c) * (.28 + .75 * lit)[..., None] + (lit ** 6)[..., None] * .55) * m[..., None]
    def frame(t):
        f = t * 40; img = np.zeros(X.shape + (3,)) + hexc('05060e'); g = min(f, 31) / 31
        for n, (c, way) in enumerate(runs):
            v = np.clip(g * 1.35 - n * .07, 0, 1) * (len(way) - 1)
            if v <= 0: continue
            for i in range(int(np.ceil(v))):
                q = min(1, v - i); (x0, y0), (x1, y1) = P(way[i]), P(way[i + 1]); tube(img, c, x0, y0, x0 + (x1 - x0) * q, y0 + (y1 - y0) * q, 1.9)
            for i in range(int(v) + 1):
                if i == 0 or i == len(way) - 1 or (way[i - 1][0] != way[i + 1][0] and way[i - 1][1] != way[i + 1][1]):
                    x, y = P(way[i]); d = circle(X, Y, x, y, 2.9); m = edge(d, s)[..., None]; l = np.clip(1 - np.hypot(X - x + 1, Y - y + 1) / 3.6, 0, 1); img = img * (1 - m) + (hexc(c) * (.3 + .8 * l)[..., None] + (l ** 5)[..., None] * .6) * m
        o = down(img, s)
        if f >= 34: k = (f - 33) / 6; rr = np.random.default_rng(1).random((16, 16)); m = np.repeat(np.repeat(rr < k, 4, 0), 4, 1); o[m] = hexc('05060e')
        return o
    return frame

@scene('bouncing-smile', 'Bouncing smile', 'A smile floats from edge to edge and changes color at every bump.', 40, 11)
def smile():
    tri = lambda v: abs((v % 1) * 2 - 1); cs = ['ffd23c', 'ff5c8c', '40d8ff', '70e870', 'c084ff', 'ff9448']; M = ['....bbbbbbbbbb....', '..bbbbbbbbbbbbbb..', '.bbbbbbbbbbbbbbbb.', '.bbbbkkbbbbkkbbbb.', 'bbbbbkkbbbbkkbbbbb', 'bbbbbkkbbbbkkbbbbb', 'bbbbbbbbbbbbbbbbbb', 'bbbkbbbbbbbbbbkbbb', 'bbbkkbbbbbbbbkkbbb', '.bbbkkkbbbbkkkbbb.', '.bbbbbkkkkkkbbbbb.', '..bbbbbbbbbbbbbb..', '....bbbbbbbbbb....']
    def at(t): return 46 * tri(2 * t + .2), 51 * tri(t + .37)
    bumps = sorted([((k / 2 - .2) / 2) % 1 for k in range(4)] + [((k / 2 - .37)) % 1 for k in range(2)])
    def frame(t):
        o = np.zeros((N, N, 3)) + hexc('06070f'); col = lambda u: cs[sum(b <= u % 1 for b in bumps) % 6]
        for k in range(7, 0, -1): u = t - k * .012; x, y = at(u); m = np.zeros((N, N, 3)); art(m, x, y, M, {'b': col(u), 'k': col(u)}); o += m * (.16 - k * .02)
        x, y = at(t); near = min(min((t - b) % 1, 1) for b in bumps); glow(o, *np.meshgrid(np.arange(64) + .5, np.arange(64) + .5), x + 9, y + 6.5, 16, col(t), .22 + (.35 if near < .04 else 0)); art(o, x, y, M, {'b': col(t), 'k': '14121c'}); return o
    return frame

@scene('neon-ribbons', 'Neon ribbons', 'Glowing lines swing and fold over each other.', 40, 9)
def ribbons():
    s = 3; X, Y = grid(s); r = np.random.default_rng(8); R = [(c, [(r.uniform(18, 29), r.integers(1, 3), r.random(), r.uniform(18, 29), r.integers(1, 3), r.random()) for _ in range(4)]) for c in (('ff3c9c', 'ffb040'), ('30d8ff', '7060ff'))]
    def frame(t):
        img = np.zeros(X.shape + (3,)) + hexc('04040c')
        for (c0, c1), pts in R:
            for k in range(6, -1, -1):
                u = t - k * .016; q = [(32 + a * np.sin(TAU * (m * u + p)), 32 + b * np.sin(TAU * (n * u + w))) for a, m, p, b, n, w in pts]; c = hexc(c0) * (1 - k / 6) + hexc(c1) * (k / 6)
                for i in range(4): d = bone(X, Y, *q[i], *q[(i + 1) % 4], 0); img += c * (edge(d - .55, s) * (1 - k * .12) + .05 * np.exp(-d / 2.2))[..., None]
        return np.clip(down(img, s), 0, 1)
    return frame

@scene('code-rain', 'Code rain', 'Green signs pour down the screen.', 40, 9)
def rain():
    r = np.random.default_rng(4); S = (r.random((40, 5, 3)) < .58); S[:, 2, 1] = True; C = [[(int(r.integers(0, 78)), int(r.integers(1, 3)), int(r.integers(6, 12))) for _ in range(1)] for k in range(16)]; G = r.integers(0, 40, (16, 13))
    def frame(t):
        f = int(round(t * 40)) % 40; o = np.zeros((N, N, 3)) + hexc('010803')
        for x in range(16):
            for y in range(11):
                best = 0; head = False
                for at, sp, n in C[x]: d = ((at + sp * 78 * t) / 6 - y) % 13; v = max(0, 1 - d / n) if d < n else 0; best = max(best, v); head |= d < 1
                if best <= 0: continue
                g = S[(G[x, y] + (f // 5 if (x * 7 + y * 3) % 5 == 0 else 0)) % 40]; c = hexc('d8ffe0') if head else hexc('20f060') * best ** 1.1
                for j in range(5):
                    for i in range(3):
                        if g[j, i] and y * 6 + j - 1 in range(64): o[y * 6 + j - 1, x * 4 + i] = c
        return o
    return frame
