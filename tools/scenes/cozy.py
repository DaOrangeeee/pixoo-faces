"""Cozy night scenes, in clear shapes and strong light."""
from kit import *

def loop(t, k=1, ph=0.): return np.sin(TAU * (k * t + ph))
def flame(X, Y, cx, base, w, h, t, seed=0):
    """How hot it is at every place of a fire, 0 to 1. It licks upwards and closes its loop."""
    v = (base - Y) / h; n = fbm(X * .22 + seed, Y * .16 + t * 6, 0, 3, 40 + seed, py=6) - .5; x = (X - cx + n * w * 1.5 * np.clip(v, 0, 1)) / w; body = 1 - np.abs(x) / np.clip(1.02 - np.clip(v, 0, 1) ** 1.35, .02, 9); return np.clip(body, 0, 1) * step(-.05, .06, v) * step(1.08, .55, v + n * .5)
FIRE = ((0, 'b01c08'), (.3, 'f05a10'), (.6, 'ffb028'), (.85, 'ffe880'), (1, 'fffbe0'))
def snowfall(o, t, seed, n, floor=64, a=.9):
    r = np.random.default_rng(seed)
    for _ in range(n): x, y, k, ph, b = r.uniform(0, 64), r.uniform(0, 64), int(r.integers(1, 3)), r.random(), r.uniform(.45, 1); yy = (y + 64 * k * t) % 64; xx = (x + 2.2 * np.sin(TAU * (t + ph))) % 64; yy < floor and dot(o, int(xx) + .5, int(yy) + .5, 'eef4ff', a * b)

@scene('campfire', 'Campfire', 'A crackling campfire beside a tent, under the pines and the stars.', 36, 8)
def campfire():
    s = 4; X, Y = grid(s); st = Stars(5, 60, 30, 3); r = np.random.default_rng(3); sp = [(r.uniform(-4, 4), r.random(), int(r.integers(1, 3)), r.uniform(-5, 7)) for _ in range(16)]
    def frame(t):
        fl = .88 + .12 * loop(t, 5) * loop(t, 3, .2); img = sky(s, (0, '050a26'), (.5, '122058'), (.75, '2c3470')).copy(); m = edge(circle(X, Y, 53, 9, 4.6), s); glow(img, X, Y, 53, 9, 9, '8ca0ff', .25); over(img, 'f0f0ff', m); over(img, 'c4c8e4', edge(circle(X, Y, 54.4, 10.2, 1.2), s) * m); hill = 40 - 7 * fbm(X * .05, 0, 0, 3, 8); over(img, '0c1434', edge(hill - Y, s))
        for x, h, b in ((4, 34, 50), (13, 27, 48), (60, 36, 51), (51, 25, 47), (31, 17, 45), (23, 20, 46), (41, 19, 46)): pine(img, X, Y, x, b, h, '07131c' if h > 22 else '0a1830', s, 'c0561c' if h > 22 else None, 1 if x > 34 else -1)
        g = Y > 46 + .8 * np.sin(X * .3); far = np.hypot((X - 36) / 1.5, (Y - 56) * 1.3); lit = np.exp(-(far / 15) ** 2) * fl; ground = ramp(fbm(X * .35, Y * .6, 0, 3, 4), (.2, '0c1a18'), (.8, '1c3428')) + lit[..., None] * hexc('d8641c') * .95; img = np.where(g[..., None], ground, img)
        tent = shape(X, Y, [(2, 56), (15, 34), (28, 56)]); e = edge(tent, s); c = ramp((X - 2) / 26, (0, '7c3018'), (.5, 'e08434'), (1, 'ffb858')) * (.72 + .28 * fl) ; img = img * (1 - e[..., None]) + c * e[..., None]; over(img, '3c1810', edge(shape(X, Y, [(12, 56), (15, 41), (19, 56)]), s)); over(img, 'ffd890', edge(bone(X, Y, 15, 34, 28, 56, .35), s) * .8); over(img, 'd8a060', edge(bone(X, Y, 15, 33.5, 15, 35.5, .4), s))
        for a, b in ((30, 59), (37, 60.2)): over(img, '4c2614', edge(bone(X, Y, a - 1, 61, b - 16, 58.4, 1.5), s)); 
        over(img, '5c3018', edge(bone(X, Y, 34, 60.6, 48, 57.6, 1.5), s)); over(img, '7c4420', edge(bone(X, Y, 34, 57.6, 48, 60.6, 1.5), s)); [over(img, 'd8a878', edge(circle(X, Y, a, b, 1.1), s)) for a, b in ((48, 60.6), (48, 57.6))]
        glow(img, X, Y, 41, 49, 14, 'ff7a1c', .42 * fl); f = np.maximum(flame(X, Y, 41, 59, 6.6, 25 * fl, t), np.maximum(flame(X, Y, 37.5, 59, 3.6, 14, (t + .3) % 1, 2), flame(X, Y, 44.6, 59, 3.4, 15, (t + .6) % 1, 5))); m = step(.02, .2, f)[..., None]; img = img * (1 - m) + ramp(f, *FIRE) * m
        o = down(img, s); hide = np.clip(down((o.repeat(s, 0).repeat(s, 1).max(-1) > .5) * 1., s)[..., 0], 0, 1); st.draw(o, t, .9, hide)
        for x, ph, k, d in sp: q = (ph + k * t) % 1; dot(o, int(41 + x + d * q + 1.4 * np.sin(q * 9 + x)) + .5, int(46 - q * 40) + .5, 'ffb040', (1 - q) * 1.1)
        return o
    return frame

@scene('firefly-forest', 'Firefly forest', 'Fireflies dance between glowing mushrooms in a moonlit forest.', 40, 9)
def fireflies():
    s = 4; X, Y = grid(s); r = np.random.default_rng(11); fly = [(r.uniform(4, 60), r.uniform(14, 54), r.uniform(3, 8), r.uniform(2, 6), r.random(), r.random(), int(r.integers(1, 3))) for _ in range(17)]
    trunks = [(9, 2.2, '0c3038'), (27, 1.7, '0c3038'), (38, 2, '0c3038'), (54, 1.8, '0c3038'), (18, 3, '07202c'), (47, 3.3, '07202c'), (2, 5, '030e18'), (61, 5.4, '030e18')]
    def frame(t):
        img = ramp(Y / 64 + .12 * np.abs(X - 32) / 32, (0, '2c8478'), (.35, '145060'), (.8, '0a2438'), (1.1, '061020')).copy(); glow(img, X, Y, 33, 14, 12, 'c8ffe0', .5); over(img, 'f4fff0', edge(circle(X, Y, 33, 14, 5.4), s)); over(img, 'cfe8d4', edge(circle(X, Y, 34.5, 15.6, 1.4), s)); over(img, 'cfe8d4', edge(circle(X, Y, 31, 12.4, .8), s))
        for a, w in ((-.34, 5), (-.05, 4), (.3, 6)): d = np.abs((X - 33) - (Y - 14) * a) / (w * (.4 + Y / 60)); add(img, '78d8b8', np.clip(1 - d, 0, 1) * step(10, 26, Y) * step(60, 34, Y) * (.17 + .04 * loop(t, 1, a)))
        for x, w, c in trunks:
            b = .7 * np.sin(Y * .13 + x); over(img, c, edge(np.abs(X - x - b) - w * (.7 + .5 * step(40, 60, Y)), s)); over(img, '3c9c90', edge(np.abs(X - x - b - (w * .72 if x < 33 else -w * .72)) - .3, s) * (.55 if w > 2.5 else .3)); d = 1 if x < 33 else -1; over(img, c, edge(bone(X, Y, x, 22 + x % 7, x + d * 6, 13 + x % 5, w * .3, .3), s))
        for k in range(9): over(img, '05141c', edge(oval(X, Y, k * 8 + (k % 2) * 2, -1 + (k % 3), 7, 6), s))
        h = 53 + 1.5 * np.sin(X * .22) + np.sin(X * .6) * .5; over(img, '08201c', edge(h - Y, s)); blade = 2.6 * np.abs(np.sin(X * 1.9 + .25 * loop(t))) * (.6 + .4 * np.sin(X * .7)); over(img, '0f3c30', edge(h - blade - Y, s) * (Y < h + 1))
        for x, y, z, c, ph in ((13, 57, 1.3, '40ffd8', 0), (18, 60, .8, '40ffd8', .3), (49, 58, 1.2, 'ff70d0', .5), (44, 61, .75, 'ff70d0', .8), (31, 61, .9, '80c0ff', .15)):
            p = .8 + .2 * loop(t, 1, ph); glow(img, X, Y, x, y - 3 * z, 7 * z, c, .5 * p); over(img, 'e4f4f0', edge(bone(X, Y, x, y, x, y - 3 * z, .75 * z), s)); cap = np.maximum(oval(X, Y, x, y - 3 * z, 3.6 * z, 2.9 * z), Y - (y - 2.8 * z)); over(img, hexc(c) * p, edge(cap, s)); [over(img, 'ffffff', edge(circle(X, Y, x + a * z, y - b * z, .5 * z), s)) for a, b in ((-1.4, 4), (1, 4.7))]
        o = down(img, s)
        for x, y, a, b, p1, p2, k in fly:
            u, v = x + a * np.sin(TAU * (t + p1)), y + b * np.sin(TAU * (2 * t + p2)); q = np.clip(np.sin(TAU * (k * t + p1 + p2)) * 1.3 + .35, 0, 1); i, j = int(u), int(v)
            if q > 0 and 0 <= i < 64 and 0 <= j < 64: o[j, i] = o[j, i] * (1 - q) + hexc('fbffa0') * q * 1.1; [dot(o, i + .5 + dx, j + .5 + dy, 'b8e830', .42 * q) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]; [dot(o, i + .5 + dx, j + .5 + dy, 'b8e830', .16 * q) for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1))]
        return o
    return frame

@scene('night-train', 'Night train', 'A train with bright windows crosses an old bridge under the moon.', 40, 9)
def train():
    s = 4; X, Y = grid(s); st = Stars(15, 70, 26, 3); car = ['.bbbbbbbbbbbbbbbbb.', 'bbbbbbbbbbbbbbbbbbb', 'bywybywybywybywybyb', 'byyybyyybyyybyyybyb', 'rrrrrrrrrrrrrrrrrrr', 'bbbbbbbbbbbbbbbbbbb', '.kk.kk.......kk.kk.']; loco = ['....bbbbbbbbbbb...', '...bbbbbbbbbbbbbb.', '..bbbybbbbbbbbwwbb', '.bbbbybbbbbbbbwwwb', 'rrrrrrrrrrrrrrrrrr', 'bbbbbbbbbbbbbbbbbl', '..kk.kk.....kk.kk.']; pal = {'b': '3c4c84', 'y': 'ffd060', 'w': 'fff4c0', 'r': 'e04848', 'k': '10142c', 'l': 'ffffff'}
    def frame(t):
        img = sky(s, (0, '060a2c'), (.35, '1c2468'), (.6, '4c3c90'), (.75, '7c5098')).copy(); glow(img, X, Y, 47, 14, 15, 'b0a8ff', .4); m = edge(circle(X, Y, 47, 14, 8), s); over(img, 'fff4dc', m); [over(img, 'dccfc0', edge(circle(X, Y, a, b, c), s) * m) for a, b, c in ((44, 12, 1.8), (49.5, 16.5, 2.3), (49, 9.8, 1.1))]
        for b, a, f, sd, c in ((40, 18, .05, 3, '2c2c6c'), (46, 14, .075, 9, '1a2050')): h = b - a * fbm(X * f, 0, 0, 4, sd); over(img, c, edge(h - Y, s)); over(img, '6c60b0', edge(np.abs(Y - h) - .35, s) * .5)
        water = Y > 53; ref = np.exp(-((X - 47) / 5) ** 2) * (np.sin(Y * 3.1 + 1.4 * np.sin(X * .5 + TAU * t) - TAU * 2 * t) > .1); wc = ramp((Y - 53) / 11, (0, '2c2c78'), (1, '0a0e30')); img = np.where(water[..., None], wc, img); add(img, 'ffe8c0', ref * water * .7)
        o = down(img, s); st.draw(o, t, .9, np.clip((np.arange(64)[:, None] - 20) / 8 + np.zeros((64, 64)), 0, 1) + down(m, s)[..., 0]); x = -76 + 150 * ((t + .55) % 1); y = 26
        for k in range(12): q = k / 12; px = x + 60 - 5 - q * 34; 0 <= px < 64 and [dot(o, int(px + dx) + .5, int(24.5 - q * 6 + dy + .6 * np.sin(k * 2 + TAU * 3 * t)) + .5, 'c8c0f0', .5 * (1 - q)) for dx in (0, 1) for dy in (0, 1)]
        lit = np.zeros((64, 64))
        for n, a in enumerate((car, car, car, loco)): art(o, int(round(x)) + n * 20, y, a, pal)
        i = int(round(x)) + 78
        for k in range(18): [0 <= i + k < 64 and dot(o, i + k + .5, y + 5.5 + w, 'fff0b0', .5 * (1 - k / 18) * (1 - abs(w) / 4)) for w in range(-1 - k // 6, 2 + k // 6)]
        br = np.zeros(X.shape + (3,)); deck = rect(X, Y, 0, 33, 64, 3.4); arch = np.full(X.shape, 9.)
        for cx in (-1, 15.3, 31.6, 47.9, 64.2): arch = np.minimum(arch, np.minimum(oval(X, Y, cx, 45, 6.4, 7.6), rect(X, Y, cx - 6.4, 45, 12.8, 30)))
        body = np.maximum(rect(X, Y, -2, 35, 68, 22), -arch); a = np.maximum(edge(deck, s), edge(body, s)); br += ramp((Y - 33) / 22, (0, '6c5c8c'), (.3, '4c4070'), (1, '241e44')); br *= (.86 + .14 * (((Y // 2.4 + X // 4) % 2) > 0))[..., None]; over(br, 'a898c8', edge(rect(X, Y, 0, 33, 64, .8), s)); A = down(a, s); o = o * (1 - A) + down(br, s) * A
        for n in range(4):
            for w in range(4 if n < 3 else 1): wx = int(round(x)) + n * 20 + 2 + w * 4; 0 <= wx < 64 and [dot(o, wx + .5 + .5 * np.sin(j * 2 + TAU * 2 * t), 55.5 + j, 'ffc860', .5 * (1 - j / 8)) for j in range(0, 8, 2)]
        return o
    return frame

@scene('lighthouse', 'Lighthouse', 'A lighthouse sweeps its beam over a dark, stormy sea.', 40, 9)
def lighthouse():
    s = 4; X, Y = grid(s); st = Stars(25, 45, 28, 2)
    def frame(t):
        img = sky(s, (0, '040818'), (.45, '0e2048'), (.68, '24447c')).copy(); a = np.zeros(64)
        n = fbm(X * .06 - 0, Y * .1, .8 * loop(t), 4, 6); over(img, '1c3058', step(.5, .72, n) * (Y < 40) * .75); lx, ly = 45, 17.5; ang = TAU * t; reach = np.cos(ang); wide = 1 - np.abs(np.sin(ang)) * .75
        for sgn in (1, -1):
            c = reach * sgn; d = (X - lx) * np.sign(c); ok = d > 0; w = 1.2 + d * .17; b = np.clip(1 - np.abs(Y - ly - d * .05) / w, 0, 1) ** .7 * ok * np.exp(-d / (12 + 50 * abs(c))) * abs(c) ** .6; add(img, 'fff0b0', b * .85)
        near = np.clip(np.abs(np.sin(ang)) * 1.2 - .35, 0, 1); glow(img, X, Y, lx, ly, 6 + 9 * near, 'fff4c0', .35 + .75 * near)
        for k, (b, h, f, v, c1, c2) in enumerate(((42, 1.1, .3, 1, '1c4c84', '0e2c58'), (47, 1.6, .22, -1, '1a4478', '0a2048'), (53, 2.2, .16, 1, '14386c', '06142e'), (59, 2, .19, -1, '0e2a54', '040c20'))):
            y = b + h * np.sin(X * TAU / 64 * round(f * 64 / TAU * 2) / 2 * 2 + v * TAU * t + k) + .5 * h * np.sin(X * TAU / 64 * (5 + k) - v * TAU * 2 * t); m = edge(y - Y, s)[..., None]; img = img * (1 - m) + ramp((Y - b + 2) / 9, (0, c1), (1, c2)) * m; over(img, 'b8e0ff', edge(np.abs(Y - y) - .32, s) * step(.2, .9, np.sin(X * TAU / 64 * (3 + k) + v * TAU * t + k)))
            if k == 0:
                for x, y0, r in ((45, 47, 9), (37, 49, 6), (54, 49, 7), (60, 51, 4.5)): over(img, '1a2238', edge(oval(X, Y, x, y0, r, r * .62), s)); over(img, '4c5c84', edge(np.abs(oval(X, Y, x, y0, r, r * .62) + .5) - .4, s) * (Y < y0 - 1) * .8)
                hw = 3.1 + (Y - 21) * .085; tw = np.maximum(np.abs(X - lx) - hw, np.maximum(21 - Y, Y - 44)); u = np.clip((X - lx) / hw, -1, 1); stripe = ((Y - 21) // 5.8) % 2 == 0; c = np.where(stripe[..., None], hexc('e8384a'), hexc('f4f4fa')) * (.95 - .5 * np.clip(u + .1, 0, 1))[..., None]; e = edge(tw, s)[..., None]; img = img * (1 - e) + c * e; over(img, '141a30', edge(rect(X, Y, 44.2, 38.5, 2, 4, .8), s)); over(img, 'ffd870', edge(rect(X, Y, 44.4, 29, 1.3, 1.8, .4), s))
                over(img, '242c48', edge(rect(X, Y, 40, 20, 10, 1.5), s)); over(img, hexc('fff0a0') * (.75 + .25 * near), edge(rect(X, Y, 42.6, 15, 4.8, 5), s)); [over(img, '242c48', edge(rect(X, Y, q, 15, .6, 5), s)) for q in (42.2, 44.7, 47.2)]; over(img, 'c02c40', edge(shape(X, Y, [(41.4, 15.2), (45, 10.6), (48.6, 15.2)]), s)); over(img, 'e8e8f0', edge(circle(X, Y, 45, 10.4, .7), s))
        o = down(img, s); st.draw(o, t, .8); bx = 13 + 1.2 * loop(t); by = 44.5 + .9 * loop(t, 1, .3); art(o, bx - 5, by - 5, ['....w......', '....ww.....', '....www....', '....wwww...', '....m......', 'rrrrrrrrrrr', '.rrrrrrrrr.', '..ddddddd..'], {'w': 'e8ecf8', 'm': '8c6040', 'r': 'd87830', 'd': '7c3c1c'}); dot(o, int(bx) + 4.5, int(by) - .5, 'ffe080', 1); return o
    return frame

@scene('window-cat', 'Cat at the window', 'A cat watches the snow fall over the city from a warm room.', 40, 10)
def cat():
    s = 4; X, Y = grid(s); r = np.random.default_rng(8); homes = [(8 + k * 6, int(r.integers(9, 24)), int(r.integers(0, 99))) for k in range(8)]
    def frame(t):
        img = sky(s, (0, '0c1444'), (.5, '34408c'), (.72, '6c5ca8')).copy(); over(img, 'f4f0ff', edge(circle(X, Y, 43, 13, 4), s)); glow(img, X, Y, 43, 13, 8, 'b8b8ff', .3)
        for x, h, k in homes: over(img, '141c48' if k % 2 else '1c2458', edge(rect(X, Y, x, 46 - h, 5.6, h), s))
        o = down(img, s)
        for x, h, k in homes:
            for a in range(2):
                for b in range(h // 3 - 1):
                    v = (k + a * 7 + b * 5) % 10
                    if v < 5 or (v == 6 and loop(t, 1, k / 9) > 0): o[46 - h + 2 + b * 3, x + 1 + a * 2] = hexc('ffd470' if v % 2 else 'ffb050')
        snowfall(o, t, 4, 34, 46); wall = np.zeros(X.shape + (3,)); lamp = np.exp(-((X - 60) ** 2 + (Y - 30) ** 2) / 900); wall += ramp(lamp, (0, '3c1c34'), (.6, '9c4c40'), (1, 'e08850')); [over(wall, '000000', edge(np.abs(X - k * 8 - 2) - .3, s) * .12) for k in range(8)]
        hole = np.minimum(rect(X, Y, 7, 5, 23, 41), rect(X, Y, 32, 5, 23, 41)); fr = np.minimum(rect(X, Y, 4, 2, 54, 47, 1), 99); w = edge(hole, s); over(wall, 'f0d8b8', edge(fr, s)); over(wall, 'b08870', edge(np.abs(hole - .5) - .5, s) * .8); over(wall, 'f8e4c8', edge(rect(X, Y, 1, 47, 62, 4), s)); over(wall, 'a87860', edge(rect(X, Y, 1, 50.4, 62, 1), s))
        for sx in (0, 1): cx = 3.5 if sx == 0 else 57; d = rect(X, Y, cx - 4.5, -2, 9, 50 + 1 * 0); fold = .75 + .25 * np.sin((X - cx) * 2.4); e = edge(d, s)[..., None]; wall = wall * (1 - e) + hexc('c83c50') * fold[..., None] * e; w = w * (1 - edge(d, s))
        over(wall, '5c3020', edge(rect(X, Y, 0, 57, 64, 8), s)); over(wall, '8c5030', edge(rect(X, Y, 0, 57, 64, 1), s))
        A = down(w, s); o = o * A + down(wall, s) * (1 - A); c = np.zeros(X.shape); q = lambda d: np.maximum(c, edge(d, s)); breath = .25 * loop(t, 2)
        c = q(oval(X, Y, 25, 41, 6.6 + breath * .4, 7.6 + breath)); c = q(oval(X, Y, 25, 30.5, 5, 4.3)); [None for _ in ()]; tw = 1 if .55 < t < .62 else 0
        c = q(shape(X, Y, [(20.4, 29), (20.6 - tw, 23.2), (24.4, 27)])); c = q(shape(X, Y, [(29.6, 29), (29.4, 23.2), (25.6, 27)])); c = q(rect(X, Y, 20, 42, 10, 6, 2)); sw = loop(t); px, py = 30.5, 46.5
        for k in range(14): u = k / 13; nx, ny = 30.5 + 9 * u + sw * 2.4 * u * u, 46.8 + 5 * u - 9 * u ** 3 * (1 if sw > -9 else 1); c = q(bone(X, Y, px, py, nx, ny, 1.25)); px, py = nx, ny
        cat_ = np.zeros(X.shape + (3,)) + hexc('181428'); over(cat_, '6c5890', edge(np.abs(oval(X, Y, 25, 41, 6.6, 7.6) + .5) - .5, s) * (X > 27) * .9); over(cat_, '6c5890', edge(np.abs(oval(X, Y, 25, 30.5, 5, 4.3) + .4) - .4, s) * (X > 26) * .9); A = down(c, s); o = o * (1 - A) + down(cat_, s) * A
        if not (.3 < t < .35 or .8 < t < .85): o[30, 23] = o[30, 26] = hexc('ffe060'); o[31, 23] = o[31, 26] = hexc('90b030')
        else: o[31, 23] = o[31, 26] = hexc('6c5890')
        art(o, 43, 38, ['..g..g...', '.gg.gg.g.', '..gggg.gg', 'g..ggggg.', '.gg.gg...', '...ggg...', '.oooooo..', '.dooooo..', '..doooo..'], {'g': '50b060', 'o': 'e07840', 'd': 'a04c28'}); art(o, 11, 44, ['www.', 'wwww', 'www.'], {'w': 'f4f4ff'}); [dot(o, int(12.5 + .8 * np.sin(k * 1.6 + TAU * t)) + .5, 43.5 - (k * 1.3 + 4 * ((t * 2) % 1)) % 6, 'ffffff', .4) for k in range(3)]; return o
    return frame

@scene('snowy-cabin', 'Snowy cabin', 'A cabin with warm windows while the snow falls.', 40, 9)
def cabin():
    s = 4; X, Y = grid(s); st = Stars(35, 40, 24, 2)
    def snow_pine(img, x, b, h):
        m = pine(img, X, Y, x, b, h, '12483c', s); n = np.zeros(X.shape); steps = max(3, int(h / 3.2)); w = h * .3
        for k in range(steps): top = b - h + k * h * .86 / steps; half = w * (k + 1.35) / steps; v = (Y - top) / (h * 1.25 / steps + .6); n = np.maximum(n, step(.1, .3, v) * step(.75, .5, v + .15 * np.sin(X * 2.3)) * (np.abs(X - x) < half * v + .4))
        over(img, 'dcecff', n * m * .95)
    def frame(t):
        img = sky(s, (0, '081038'), (.4, '1c2c70'), (.7, '4c589c')).copy(); over(img, 'fcf8ec', edge(circle(X, Y, 12, 11, 5), s)); over(img, '0f1a50', edge(circle(X, Y, 14.4, 9.6, 4.4), s)); h = 38 - 12 * fbm(X * .06, 0, 0, 4, 12); m = edge(h - Y, s)[..., None]; img = img * (1 - m) + ramp((Y - h) / 14, (0, 'a8bce8'), (.3, '5c74b4'), (1, '2c3c7c')) * m
        for x, b, z in ((5, 46, 17), (13, 47, 13), (60, 46, 19), (52, 46, 13)): snow_pine(img, x, b, z)
        g = 46 + 1.6 * np.sin(X * .11 + 1); m = edge(g - Y, s)[..., None]; img = img * (1 - m) + ramp((Y - 45) / 19, (0, 'c4d4f8'), (.5, '8ca4dc'), (1, '5468b0')) * m; w = .9 + .1 * loop(t, 3); add(img, 'ff9c40', np.exp(-(((X - 34) / 12) ** 2 + ((Y - 55) / 3.6) ** 2)) * .55 * w)
        over(img, '5c3424', edge(rect(X, Y, 22, 36, 24, 15), s)); [over(img, '3c2018', edge(np.abs(Y - k) - .3, s) * edge(rect(X, Y, 22, 36, 24, 15), s)) for k in (39, 42, 45, 48)]; [over(img, '8c5a38', edge(np.abs(Y - k - .8) - .25, s) * edge(rect(X, Y, 22, 36, 24, 15), s) * .8) for k in (39, 42, 45, 48)]
        over(img, '6c4c48', edge(rect(X, Y, 39, 20, 4.6, 9), s)); over(img, 'f0f6ff', edge(rect(X, Y, 38.4, 19, 5.8, 1.8, .8), s)); roof = shape(X, Y, [(18, 37), (34, 22.6), (50, 37)]); over(img, 'eef4ff', edge(roof, s)); over(img, 'a8bce4', edge(roof, s) * step(33, 40, X) * .7); over(img, '4c2c20', edge(shape(X, Y, [(23.5, 37), (34, 27.6), (44.5, 37)]), s)); over(img, hexc('ffc860') * w, edge(circle(X, Y, 34, 33, 1.6), s))
        for x in (24.5, 39): over(img, hexc('ffd060') * w, edge(rect(X, Y, x, 40, 5, 5), s)); over(img, '3c2018', edge(np.minimum(np.abs(X - x - 2.5), np.abs(Y - 42.5)) - .3, s) * edge(rect(X, Y, x, 40, 5, 5), s)); over(img, 'f4faff', edge(rect(X, Y, x - .6, 45, 6.2, 1), s)); glow(img, X, Y, x + 2.5, 42.5, 6, 'ff9c30', .28 * w)
        over(img, 'c84038', edge(rect(X, Y, 31.4, 41, 5.2, 10), s)); over(img, 'ffd070', edge(circle(X, Y, 35.6, 46.4, .5), s)); over(img, '2c8c4c', edge(np.abs(circle(X, Y, 34, 44, 1.2)) - .6, s))
        for k in range(9): q = (k / 9 + t) % 1; over(img, 'd8dcf4', edge(circle(X, Y, 41.5 + 5 * q + 1.6 * np.sin(q * 7), 18 - q * 17, .8 + 2.6 * q), s) * .55 * (1 - q))
        o = down(img, s); st.draw(o, t, .8, np.clip((np.arange(64)[:, None] - 16) / 6 + np.zeros((64, 64)), 0, 1)); art(o, 8, 48, ['...kk...', '..kkkk..', '...ww...', '..wkkw..', '..wwow..', '.wwwwww.', 'bwwkwwwb', '.wwkwww.', '..wwww..'], {'w': 'f4faff', 'k': '1c2038', 'o': 'ff8c30', 'b': '6c4430'}); snowfall(o, t, 14, 46); return o
    return frame

@scene('night-drive', 'Night drive', 'A sports car heads for the neon lights of the city.', 30, 6)
def drive():
    s = 4; X, Y = grid(s); st = Stars(45, 45, 20, 2); r = np.random.default_rng(6); B = [(k * 4.3 - 1, r.uniform(5, 17) * (1.25 - abs(k - 7) / 9), int(r.integers(0, 50))) for k in range(16)]
    def frame(t):
        img = sky(s, (0, '0a0628'), (.3, '3c1068'), (.5, 'c02c8c')).copy(); m = edge(circle(X, Y, 32, 22, 10), s); band = np.where((Y > 20) & (((Y - 20) % 3.2) < 1 + (Y - 20) * .08), 0, 1); glow(img, X, Y, 32, 22, 18, 'ff4ca0', .4); img = img * (1 - (m * band)[..., None]) + ramp((Y - 12) / 20, (0, 'fff070'), (.5, 'ff9c50'), (1, 'ff3c8c')) * (m * band)[..., None]
        for x, h, k in B: over(img, '140a38', edge(rect(X, Y, x, 34 - h, 4, h), s)); over(img, '7c40d0', edge(rect(X, Y, x, 34 - h, 4, .5), s))
        z = np.clip(Y - 33.5, .01, 99); depth = 14 / z; road = np.abs(X - 32) / (z * .92 + 1); on = Y > 33.5; ground = np.zeros(X.shape + (3,)) + hexc('10062c'); gx = np.abs(((X - 32) / z * 1.5) % 1 - .5) > .5 - .06 - .02 * depth; gy = np.abs((depth * 2.2 + t * 2) % 1 - .5) > .5 - .05 - .035 * depth; over(ground, 'c030e0', ((gx | gy) & (road > 1)) * np.clip(.35 + z / 30, 0, 1)); over(ground, '1a1430', edge((road - 1) * z * .9, s)); over(ground, '30f0ff', edge((np.abs(road - .97) - .035) * z, s)); over(ground, 'fff4d0', edge((np.abs(road) - .028) * z, s) * (((depth * 2.2 + t * 2) % 1) < .5)); img = np.where(on[..., None], ground, img)
        o = down(img, s); st.draw(o, t, .8, np.clip((np.arange(64)[:, None] - 14) / 5 + np.zeros((64, 64)), 0, 1))
        for x, h, k in B:
            for a in range(1, 4, 2):
                for b in range(2, int(h) - 1, 3): v = (k + a * 5 + b * 3) % 9; i, j = int(x + a), int(34 - h + b); 0 <= i < 64 and v < 4 and o.__setitem__((j, i), hexc(('ffd860', '40f0ff', 'ff60c0', 'ffd860')[v]))
        for side in (-1, 1):
            for k in range(3): q = ((k + 2 * t) / 3) % 1; z1 = 1.2 + 30 * q ** 2.4; x = 32 + side * (z1 * 1.25 + 2); y0 = 33.5 + z1; h = z1 * .95 + 1; [0 <= int(x) < 64 and 0 <= int(y0 - j) < 64 and o.__setitem__((int(y0 - j), int(x)), hexc('5c4c90')) for j in range(int(h))]; [dot(o, int(x) - side * d + .5, int(y0 - h) + .5, '80f8ff', 1.2 - .25 * d) for d in range(1 + int(h / 5))]
        y = 47 + (1 if loop(t, 4) > .6 else 0); art(o, 20, y, ['......kkkkkkkkkkkk......', '....kkggggggggggggkk....', '...kgggggwgggggggggkk...', '..kkggggwggggggggggkkk..', '.ppppppppppppppppppppppp', 'pppppppppppppppppppppppp', 'prrrrrppkkkkkkkkpprrrrrp', 'pRRRRRppkyyyyyykppRRRRRp', 'pppppppppppppppppppppppp', '.kkkkkkkkkkkkkkkkkkkkkk.', '.KKKKK............KKKKK.', '.KKKKK............KKKKK.'], {'k': '1c1438', 'g': '2c3c80', 'w': '90c0ff', 'p': '6c2ce0', 'r': 'ff3048', 'R': 'ff90a0', 'y': 'f0f0ff', 'K': '08060f'})
        for x in (23, 40): [dot(o, x + d + .5, y + 12.5 + j, 'ff3050', .4 * (1 - j / 4)) for d in range(-1, 3) for j in range(0, 4) if y + 12 + j < 64]
        return o
    return frame

@scene('noodle-bar', 'Noodle bar', 'Steam and neon at a tiny street kitchen on a rainy night.', 36, 8)
def noodles():
    s = 4; X, Y = grid(s); r = np.random.default_rng(17); rain = [(r.uniform(0, 70), r.uniform(0, 64), int(r.integers(2, 4)), r.uniform(.3, .7)) for _ in range(34)]
    def frame(t):
        img = sky(s, (0, '0a0c28'), (1, '1c1444')).copy(); [over(img, '10143c', edge(rect(X, Y, x, y, w, 60), s)) for x, y, w in ((-1, 6, 11), (54, 2, 11), (10, 14, 8))]
        buzz = 1 if not (.42 < t < .46 or .5 < t < .52) else .35; warm = .93 + .07 * loop(t, 3); over(img, 'ffb858', edge(rect(X, Y, 11, 25, 42, 16), s)); k = ramp((Y - 25) / 16, (0, 'ffe08c'), (1, 'c85c24')) * warm; e = edge(rect(X, Y, 11, 25, 42, 16), s)[..., None]; img = img * (1 - e) + k * e
        [over(img, 'a04c28', edge(rect(X, Y, 14 + n * 6.2, 28, 3.6, .8), s)) for n in range(6)]; [over(img, ('d84040', '50a0c0', '60b060')[n % 3], edge(rect(X, Y, 15 + n * 3.4, 25.6, 1.6, 2.6, .4), s)) for n in range(11)]
        over(img, '3c2028', edge(circle(X, Y, 34, 32.6, 3.5), s)); over(img, 'ffdcb8', edge(circle(X, Y, 34, 32.8, 2.7), s)); over(img, 'ffffff', edge(rect(X, Y, 31, 28.2, 6, 2.6, 1), s)); over(img, 'd83c3c', edge(rect(X, Y, 31, 30.4, 6, .8), s)); over(img, 'f4f4fc', edge(oval(X, Y, 34, 39, 5, 4.6), s)); over(img, '34406c', edge(shape(X, Y, [(32.4, 35), (35.6, 35), (34, 38)]), s))
        for n in range(6): x = 9 + n * 7.8; over(img, 'd83448' if n % 2 == 0 else 'f8f0e4', edge(shape(X, Y, [(x, 18), (x + 7.8, 18), (x + 7.8, 25), (x + 3.9, 26.6), (x, 25)]), s))
        over(img, '7c4428', edge(rect(X, Y, 8, 41, 48, 3), s)); over(img, 'c07840', edge(rect(X, Y, 8, 41, 48, .9), s)); over(img, '4c2420', edge(rect(X, Y, 10, 44, 44, 10), s)); [over(img, '6c3828', edge(rect(X, Y, 12 + n * 5.4, 45.4, 3.6, 7.4), s)) for n in range(8)]
        for x in (18, 27, 45): over(img, '8c94b4', edge(rect(X, Y, x - .5, 49, 1, 6), s)); over(img, 'd84050', edge(rect(X, Y, x - 2.6, 47.4, 5.2, 1.8, .8), s))
        for x, ph in ((8, 0), (56, .4)): a = .09 * loop(t, 1, ph); lx = x + 6 * a; over(img, '2c2040', edge(bone(X, Y, x, 20, lx, 26, .3), s)); glow(img, X, Y, lx, 30, 8, 'ff5030', .5 * warm); over(img, hexc('ff5838') * warm, edge(oval(X, Y, lx, 30, 3.1, 4), s)); over(img, 'ffc060', edge(oval(X, Y, lx, 30.4, 1.2, 2.8), s) * .8); over(img, '2c1c30', edge(rect(X, Y, lx - 1.6, 25.7, 3.2, 1), s)); over(img, '2c1c30', edge(rect(X, Y, lx - 1.6, 33.3, 3.2, 1), s))
        o = down(img, s); L = lambda c, q: hexc(c) * q; art(o, 13, 4, ['n..n.nnn.nnn.nnn.n...nnnn.', 'nn.n.n.n.n.n.n.n.n...n....', 'nnnn.n.n.n.n.n.n.n...nnn..', 'n.nn.n.n.n.n.n.n.n...n....', 'n..n.nnn.nnn.nnn..nn.nnnn.'][:0] or ['p..p.ppp.ppp.pp..p...ppp', 'pp.p.p.p.p.p.p.p.p...p..', 'p.pp.p.p.p.p.p.p.p...pp.', 'p..p.p.p.p.p.p.p.p...p..', 'p..p.ppp.ppp.pp..ppp.ppp'], {'p': L('ff70c8', buzz)}); 
        for j in range(3, 11): [dot(o, i + .5, j + .5, 'ff2ca0', .16 * buzz) for i in range(11, 39)]
        art(o, 42, 2, ['.c..c..c..', '..c..c..c.', '.c..c..c..', 'cccccccccc', 'cccccccccc', '.cccccccc.', '..cccccc..', '...cccc...'], {'c': L('40e8ff', .8 + .2 * loop(t, 2))})
        art(o, 20, 37, ['.y.y.', 'wwwww', '.www.'], {'w': 'f8f8ff', 'y': 'ffe070'}); art(o, 42, 37, ['.y.y.', 'wwwww', '.www.'], {'w': 'f8f8ff', 'y': 'ffe070'})
        for cx in (22, 44):
            for k in range(6): q = (k / 6 + t) % 1; dot(o, int(cx + 1.8 * np.sin(q * 7 + cx)) + .5, int(36 - q * 11) + .5, 'ffffff', .55 * (1 - q))
        ref = o[24:54][::-1].copy(); n = 10
        for j in range(n): src = ref[min(29, j * 3)]; sh = int(round(1.2 * np.sin(j * 1.9 + TAU * t))); o[54 + j] = np.roll(src, sh, 0) * (.6 - j * .035) + hexc('0c0c28') * .5
        for x, y, k, a in rain: yy = (y + 64 * k * t) % 64; xx = x - yy * .12; [0 <= xx < 64 and 0 <= yy - j < 64 and dot(o, int(xx) + .5, int(yy - j) + .5, '90b8f0', a * (.8 - .3 * j)) for j in range(3)]
        return o
    return frame
