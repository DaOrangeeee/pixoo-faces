"""Deep sky scenes. They are worked out as amounts of light, like a camera would collect them, and only then turned into colors."""
from kit import *

def blur(a, r):
    k = np.arange(-int(3 * r) - 1, int(3 * r) + 2); w = np.exp(-(k / r) ** 2 / 2); w /= w.sum(); p = len(k) // 2
    for ax in (0, 1): b = np.pad(a, [(p, p) if i == ax else (0, 0) for i in range(a.ndim)], mode='edge'); a = sum(w[i] * np.take(b, np.arange(i, i + a.shape[ax]), axis=ax) for i in range(len(k)))
    return a
def expose(a, s, k=1., bloom=.3, sat=1.12):
    """Light to picture: bright parts bleed a little into their surroundings and never burn out to flat white."""
    a = down(a, s) * k; a = a + blur(a, 5.) * bloom * .3; l = a.max(-1, keepdims=True); m = 1 - np.exp(-l); o = a / (l + 1e-9) * m; o = o + (1 - o) * np.clip((l - 1.6) / 6, 0, .85); g = o.mean(-1, keepdims=True); return np.clip(g + (o - g) * sat, 0, 1)
def splat(shape, s, x, y, c, w):
    """Adds many small stars at once."""
    i, j = np.floor(x * s).astype(int), np.floor(y * s).astype(int); ok = (i >= 0) & (j >= 0) & (i < N * s) & (j < N * s); k = j[ok] * N * s + i[ok]; return np.stack([np.bincount(k, (w * c[:, q])[ok], (N * s) ** 2) for q in range(3)], -1).reshape(N * s, N * s, 3) * s * s
class Field:
    """Stars like in a telescope picture: many faint ones, a few bright ones with spikes."""
    def __init__(s, seed, n=120, bright=4, spots=None):
        r = np.random.default_rng(seed); tint = [hexc(c) for c in ('ffffff', 'b8d0ff', 'ffdcb0', '9cbcff', 'ffc08c')]; s.a = [(int(r.integers(0, 64)) + .5, int(r.integers(0, 64)) + .5, tint[r.choice(5, p=[.35, .25, .18, .14, .08])], .1 + .9 * r.random() ** 5, r.random(), int(r.integers(1, 3))) for _ in range(n)]
        s.b = [(x, y, hexc(c), b, i / 5, 1 + i % 2) for i, (x, y, c, b) in enumerate(spots)] if spots is not None else [(int(r.integers(4, 60)) + .5, int(r.integers(4, 60)) + .5, tint[r.integers(0, 4)], r.uniform(.7, 1), r.random(), int(r.integers(1, 3))) for _ in range(bright)]
    def draw(s, o, t, hide=None, a=1.):
        see = lambda x, y: a * (1 if hide is None else 1 - np.clip(hide[min(63, int(y)), min(63, int(x))], 0, 1))
        for x, y, c, b, ph, sp in s.a: dot(o, x, y, c, b * see(x, y) * (.75 + .25 * np.sin(TAU * (sp * t + ph))))
        for x, y, c, b, ph, sp in s.b:
            v = b * see(x, y) * (.82 + .18 * np.sin(TAU * (sp * t + ph))); dot(o, x, y, 'ffffff', v * 1.3)
            for k in (1, 2, 3):
                for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)): dot(o, x + dx, y + dy, c, v * (.5, .14, 0)[k - 1])
            for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)): dot(o, x + dx, y + dy, c, v * .05)
        return np.clip(o, 0, 1)

def spiral(cx, cy, size, tilt, turn, wind, seed, core, inner, outer, pink, dust, lit=1., bulge=1., arms=2.4, s=4, field=None, way=1):
    """A two-armed galaxy. Both halves are alike, so half a turn closes the loop."""
    X, Y = grid(s); x, y = (X - cx) / size, (Y - cy) / size; u = x * np.cos(turn) + y * np.sin(turn); v = (-x * np.sin(turn) + y * np.cos(turn)) / tilt; r = np.hypot(u, v) + 1e-6; th = np.arctan2(v, u) * way; L = np.log(r); rnd = np.random.default_rng(seed); field = field or Field(seed + 1)
    n = 9000; pr = np.clip(rnd.exponential(.34, n) + .05, 0, 1.25); on = rnd.random(n) < .72; pa = wind * np.log(pr) + rnd.normal(0, .3, n) * np.where(on, 1, 6) + .12; pb = rnd.random(n) ** 7 * 2.6 + .05; tint = np.array([hexc(c) for c in (outer, 'ffffff', inner, pink)])[rnd.choice(4, n, p=[.5, .25, .17, .08])]; pz = rnd.normal(0, .02, n)
    def frame(t):
        p = th - np.pi * t; a = p - wind * L; w = np.mod(a / np.pi, 1); arm = .5 + .5 * np.cos(2 * a); arm2 = .5 + .5 * np.cos(4 * a + 1.9 + L)
        # torn along the arms, as the turning pulls clouds into long threads
        big = fbm(w * 6, L * 3 + 20, 0, 4, seed, px=6); fine = fbm(np.mod(w + L * .3, 1) * 22, L * 11 + 40, 0, 3, seed + 40, px=22); grit = noise(np.mod(w, 1) * 64, r * 30, 0, seed + 60, px=64); thread = 1 - np.abs(2 * fine - 1); disk = np.exp(-r * 2.1) * (1 - step(.85, 1.2, r + .25 * (big - .5)))
        body = disk * (.03 + 2.1 * arm ** arms * step(.2, .75, big * .6 + fine * .5) + .8 * arm2 ** 3 * step(.4, .7, big)) * (.25 + 1.5 * grit)
        lane = np.clip((.5 + .5 * np.cos(2 * a + .95)) ** 4 * (.5 + 1.1 * thread) + step(.7, .93, thread) * .9 * step(.1, .25, r), 0, 1.6) * step(.05, .16, r)
        c = ramp(r, (0, core), (.16, inner), (.34, hexc(inner) * .5 + hexc(outer) * .5), (.46, outer), (1.1, hexc(outer) * .85)); img = c * (body * 8.5)[..., None]; blob = arm ** 1.6 * step(.53, .6, fbm(w * 11, L * 7 + 7, 0, 2, seed + 9, px=11)) * step(.24, .36, r) * (1 - step(.95, 1.1, r)); img *= (1 - .75 * blob)[..., None]; add(img, pink, blob * (.5 + 1.2 * grit) * 2.6 * np.exp(-r * .7))
        A = (pa + np.pi * t); xs = []
        for f in (0, np.pi): q = (A + f) * way; U, V = pr * np.cos(q), pr * np.sin(q) * tilt + pz; img += splat(X.shape, s, cx + size * (U * np.cos(turn) - V * np.sin(turn)), cy + size * (U * np.sin(turn) + V * np.cos(turn)), tint, pb * .055 * (.35 + pr))
        img *= np.exp(-lane[..., None] * dust * (1 - hexc('e8a878') * .55)); b = np.hypot(x, y * (1 + .6 * (1 - tilt))); add(img, core, 3.2 * bulge * np.exp(-(b / .085) ** 1.1)); add(img, inner, .34 * bulge * np.exp(-(b / .24) ** 1.3)); add(img, hexc(outer) * .5, .03 * np.exp(-(r / .8) ** 2)); o = expose(img, s, lit); return field.draw(o, t, hide=o.max(-1) * 1.5)
    return frame

@scene('spiral-galaxy', 'Whirlpool galaxy', 'A great spiral galaxy turning, with blue arms and pink star nurseries.', 40, 16)
def whirlpool(): return spiral(32, 32, 33, .82, -.5, 2.9, 8, 'ffd890', 'ff9c48', '2f7cff', 'ff3c8c', 2.6, .8)
@scene('andromeda', 'Andromeda', 'Our big neighbor galaxy, seen from the side, with golden light and dark dust.', 40, 18)
def andromeda(): return spiral(32, 32, 42, .34, -.62, 4.4, 23, 'ffe0a0', 'ffa050', '5a78ff', 'ff4c98', 3.0, .8, 1.5, 1.7, field=Field(5, 150, 0, [(50.5, 46.5, 'ffe0b0', .55), (9.5, 9.5, 'a8c8ff', .8)]))
@scene('purple-galaxy', 'Violet galaxy', 'A galaxy in violet and teal, close enough to fill the sky.', 40, 17)
def violet(): return spiral(27, 36, 50, .62, .55, 2.3, 61, 'ffe8ff', 'ff58c0', '6a34ff', '20f0e0', 2.4, .8, .95, 2.6, way=-1)

@scene('sombrero-galaxy', 'Sombrero galaxy', 'A glowing galaxy from the edge, cut by a dark ring of dust.', 40, 14)
def sombrero():
    s = 4; X, Y = grid(s); q = -.2; x = ((X - 32) * np.cos(q) + (Y - 32) * np.sin(q)) / 30; y = (-(X - 32) * np.sin(q) + (Y - 32) * np.cos(q)) / 30; f = Field(33, 130, 0, [(11.5, 13.5, 'a8c8ff', .8), (52.5, 53.5, 'ffd0a0', .6)]); flat = .19; r = np.hypot(x, y / flat); th = np.arctan2(y / flat, x); rnd = np.random.default_rng(4); gx, gy = rnd.normal(0, .42, 90), rnd.normal(0, .3, 90)
    def frame(t):
        w = np.mod(th / TAU - t, 1); n = step(.2, .8, fbm(w * 40, r * 14, 0, 3, 3, px=40)); n2 = fbm(w * 12, r * 5, 0, 3, 13, px=12); halo = np.exp(-(np.hypot(x, y * 1.45) / .23) ** .95); img = ramp(np.hypot(x, y * 1.4), (0, 'fff4dc'), (.25, 'ffd8a0'), (.6, 'c89ce0'), (1, '6c78d8')) * (halo * 3.4)[..., None]; disk = np.exp(-((r - .55) / .36) ** 2) * (.1 + 1.9 * step(.3, .7, n2)); add(img, 'ffd0a8', disk * .5)
        ring = np.exp(-((r - .85) / .14) ** 2) * (.35 + 1.25 * n); inner = np.exp(-((r - .66) / .05) ** 2) * n2 * .55; front = step(-.015, .02, y); cut = (ring * (.5 + 4.6 * front) + inner * (.2 + front)) ; img *= np.exp(-cut[..., None] * (1.25 - hexc('d87848') * .75)); add(img, 'ff9a78', ring * .2 * (1 - front)); add(img, '9cb4ff', np.exp(-((r - 1.01) / .055) ** 2) * (.15 + n) * .5); add(img, 'fff8e8', np.exp(-(np.hypot(x, y * 1.2) / .045) ** 2) * 2.5)
        o = expose(img, s, .82, .4)
        for a, b in zip(gx, gy): dot(o, 32 + a * 30, 32 + b * 30, 'ffe8c8', .22)
        return f.draw(o, t, hide=o.max(-1) * 1.4)
    return frame

@scene('galaxy-collision', 'Colliding galaxies', 'Two galaxies dance around each other and pull out long tails of stars.', 40, 13)
def collision():
    s = 4; rnd = np.random.default_rng(12); G = []; parts = []
    # the pull of two heavy centers on many light stars, worked out from before they meet
    P = np.array([[-4.2, 1.5, 0.], [4.2, -1.5, 0.]]); V = np.array([[.3, .05, 0.], [-.3, -.05, 0.]]); M = [1.0, .8]; n = 26000
    for g, (inc, spin) in enumerate(((.3, -1), (-.45, -1))):
        r = .15 + 2.1 * rnd.random(n) ** .8; a = rnd.uniform(0, TAU, n); arm = rnd.random(n) < .55; a = np.where(arm, 2.2 * np.log(r) + np.pi * rnd.integers(0, 2, n) + rnd.normal(0, .28, n), a); v = np.sqrt(M[g] * r * r / (r * r + .12) ** 1.5) * spin; p = np.stack([r * np.cos(a), r * np.sin(a), rnd.normal(0, .06, n)], 1); w = np.stack([-v * np.sin(a), v * np.cos(a), np.zeros(n)], 1); c, d = np.cos(inc), np.sin(inc); R = np.array([[1, 0, 0], [0, c, -d], [0, d, c]]); parts.append((p @ R.T + P[g], w @ R.T + V[g], r))
    p = np.concatenate([q[0] for q in parts]); v = np.concatenate([q[1] for q in parts]); r0 = np.concatenate([q[2] for q in parts]); dt = .03
    pull = lambda at: sum(M[g] * (P[g] - at) / (((P[g] - at) ** 2).sum(-1, keepdims=True) + .12) ** 1.5 for g in (0, 1))
    near = 99
    for _ in range(1500):
        gap = np.linalg.norm(P[1] - P[0]); near = min(near, gap)
        if near < 3.2 and gap > 4.4: break      # just after they have passed each other
        v = v + pull(p) * dt; f = M[1] * (P[1] - P[0]) / (((P[1] - P[0]) ** 2).sum() + .3) ** 1.5; drag = 1 - .012 * dt * (np.hypot(*(P[1] - P[0])[:2]) < 3); V = np.array([V[0] + f * dt, V[1] - f * M[0] / M[1] * dt]) * drag; p = p + v * dt; P = P + V * dt
    mid = P.mean(0); p, P = p - mid, P - mid; size = 6.9; g = np.repeat([0, 1], n); young = rnd.random(2 * n) < .35; c = np.where(young[:, None], hexc('6ca0ff'), np.where(g[:, None] == 0, hexc('ffb478'), hexc('ff9cc0'))); far = np.clip((r0 - .5) / 1.6, 0, 1)[:, None]; c = c * (1 - far * .75) + hexc('4c88ff') * far * .75; knot = rnd.random(2 * n) < .004; c = np.where(knot[:, None], hexc('ff5c9c'), c); w = np.where(knot, 26, 1.) * rnd.random(2 * n) ** 2 * np.clip(.35 + r0 * .55, 0, 1.5); X, Y = grid(s); f = Field(71, 120, 3)
    def frame(t):
        a, b = .4 * np.sin(TAU * t), .3 + .2 * np.cos(TAU * t); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]) @ np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]]); q = p @ R.T; e = P @ R.T; img = splat(X.shape, s, 32 + q[:, 0] * size, 32 + q[:, 1] * size, c, w * .05); img = img * .8 + blur(img, 1.2) * .7 + blur(img, 6) * .12
        for k, col in ((0, 'ffe0b0'), (1, 'ffd0d8')): x, y = 32 + e[k, 0] * size, 32 + e[k, 1] * size; h = np.hypot(X - x, Y - y); add(img, col, 2.6 * np.exp(-(h / 1.3) ** 1.1) + .16 * np.exp(-(h / 6) ** 1.3))
        o = expose(img, s, 1.25, .4); return f.draw(o, t, hide=o.max(-1) * 1.6)
    return frame

def ridges(x, y, z, o, seed, pz): return 1 - np.abs(2 * fbm(x, y, z, o, seed, pz=pz) - 1)
@scene('star-nursery', 'Star nursery', 'Tall towers of gas and dust where new stars are born.', 40, 14)
def pillars():
    s = 4; X, Y = grid(s); f = Field(14, 90, 0, [(47.5, 9.5, 'a8d8ff', 1), (8.5, 20.5, 'ffe0c0', .75), (57.5, 34.5, 'c0dcff', .7), (30.5, 5.5, 'ffc8a0', .55)]); wx = fbm(X * .07, Y * .07, 0, 5, 3) - .5; wy = fbm(X * .07 + 9, Y * .07, 0, 5, 4) - .5; x, y = X + wx * 15, Y + wy * 12; rough = (fbm(X * .22, Y * .2, 0, 4, 21) - .5) * 5
    d = np.minimum.reduce([bone(x, y, 20, 14, 15, 70, 4.6, 9), bone(x, y, 24, 17, 27, 26, 2.2, 3), bone(x, y, 36, 27, 33, 70, 3.4, 8), bone(x, y, 48, 39, 46, 72, 2.6, 8), 56 + 3 * np.sin(X * .2) - y]) + rough; thick = step(.8, -3.2, d); rim = np.exp(-((d + .5) / .8) ** 2); dx, dy = np.gradient(blur(d, 3)); lit = np.clip(.5 - (dx * .85 + dy * -.5) / (np.hypot(dx, dy) + 1e-6) * .6, 0, 1)
    tex = fbm(x * .3, y * .2, 0, 4, 33); tex = tex * .5 + .5 * (1 - np.abs(2 * fbm(x * .2, y * .16, 0, 4, 35) - 1))
    def frame(t):
        A, B = np.cos(TAU * t) * .35, np.sin(TAU * t) * .35; n = fbm(X * .045 + A + wx, Y * .045 + B, 0, 5, 7); m = fbm(X * .06 - B, Y * .06 + A + wy, 0, 5, 17); img = ramp(Y / 64, (0, '1456a0'), (.4, '1c8c9c'), (.7, 'b08840'), (1, 'd8602c')) * (step(.25, .85, n) ** 1.6 * 1.9 * (.45 + 1.1 * ridges(X * .11 + wx * 3, Y * .11 + A, 0, 4, 71, 0) ** 2))[..., None]; add(img, '30c8d0', step(.48, .8, m) * .55 * (1 - Y / 90)); add(img, 'ffb050', np.exp(-((X - 47) ** 2 + (Y - 10) ** 2) / 420) * .3 * (.5 + n))
        body = ramp(tex + lit * .35 - .2, (.1, '0c0508'), (.4, '4a1c14'), (.62, 'a84c22'), (.9, 'f0a050')) * (.35 + .9 * lit)[..., None]; img = img * (1 - thick)[..., None] + body * thick[..., None]; shimmer = .85 + .3 * noise(X * .12 + A * 3, Y * .12 + B * 3, 0, 55); add(img, 'ffc070', rim * lit ** 1.3 * 2.4 * shimmer); add(img, '70e8e0', np.exp(-((d - 1.6) / 1.7) ** 2) * lit * .4); add(img, 'ffffff', np.exp(-((X - 21) ** 2 + (Y - 13) ** 2) / 1.4) * (1.6 + .8 * np.sin(TAU * t * 2)))
        o = expose(img, s, 1.15, .3, 1.2); return f.draw(o, t, hide=down(thick, s)[..., 0])
    return frame

@scene('cosmic-cliffs', 'Cosmic cliffs', 'Glowing mountains of gas under a deep blue sky full of stars.', 40, 14)
def cliffs():
    s = 4; X, Y = grid(s); f = Field(27, 130, 0, [(12.5, 9.5, 'b0d0ff', 1), (41.5, 14.5, 'ffe8d0', .8), (55.5, 6.5, 'a8c8ff', .65), (27.5, 21.5, 'ffd0b0', .5)]); w = fbm(X * .06, Y * .06, 0, 5, 2) - .5; h = 33 - 13 * (fbm(X[0] * .055, 0, 0, 5, 15) - .5)[None] * 2 + 6 * np.sin(X * .075 + .8) + w * 11; d = Y - h; g = step(-.6, 1.4, d)
    def frame(t):
        A, B = np.cos(TAU * t) * .3, np.sin(TAU * t) * .3; n = fbm(X * .05 + A, Y * .05 + B, 0, 5, 8); img = ramp(Y / 40, (0, '081c58'), (.6, '1c5ca8'), (1, '58a8d8')) * (.18 + n ** 2 * 1.5)[..., None]; up = np.exp(-np.clip(-d, 0, 99) / 6) * (1 - g); steam = ridges(X * .14 + w * 2, Y * .05 + B * .6, 0, 4, 19, 0); add(img, '90d0f0', up * (.12 + steam ** 3 * .8)); r = ridges(X * .1 + w * 2.6 + A * .2, Y * .12 + w + B * .2, 0, 4, 5, 0); r2 = ridges(X * .3 + w * 3, Y * .34 + A * .3, 0, 3, 6, 0); deep = np.clip(d / 32, 0, 1)
        q = r * .74 + r2 * .26 - deep * .28; c = ramp(q, (.3, '080306'), (.48, '5a1a12'), (.6, 'c8501c'), (.72, 'ff9a3c'), (.85, 'fff0c8')) * (.3 + 1.5 * np.clip(q, 0, 1) ** 1.6)[..., None]; img = img * (1 - g)[..., None] + c * g[..., None]; add(img, 'ffc890', np.exp(-((d - .9) / 1.2) ** 2) * (.5 + .9 * noise(X * .3 + A, Y * .1 + B, 0, 41))); add(img, 'ff5a78', g * step(.55, .8, fbm(X * .08 + 5, Y * .08 + A * .5, 0, 3, 29)) * .3)
        for x, y, c2 in ((17.5, 47.5, 'ffe0c0'), (38.5, 52.5, 'c8dcff'), (52.5, 42.5, 'fff0d8'), (30.5, 41.5, 'ffc0a0')): add(img, c2, 2.4 * np.exp(-((X - x) ** 2 + (Y - y) ** 2) / .55) * (.8 + .3 * np.sin(TAU * (t + x))))
        o = expose(img, s, 1.3, .3, 1.15); return f.draw(o, t, hide=down(g, s)[..., 0])
    return frame

@scene('eye-nebula', 'Eye of the sky', 'The glowing shells an old star left behind, like a giant eye.', 40, 13)
def eye():
    s = 4; X, Y = grid(s); f = Field(52, 130, 3); q = .5; x, y = (X - 32) / 26, (Y - 32) / 26; u, v = x * np.cos(q) + y * np.sin(q), (-x * np.sin(q) + y * np.cos(q)) / .8; r = np.hypot(u, v); th = np.mod(np.arctan2(v, u) / TAU, 1)
    def frame(t):
        A = np.sin(TAU * t); n = fbm(th * 10, r * 2.4 + .25 * A, 0, 5, 3, px=10); R = r * (1 + .22 * (n - .5)) * (1 + .018 * A); hair = step(.2, .8, fbm(th * 60, r * 2.6 - .35 * A, 0, 2, 7, px=60)); shell = np.exp(-((R - .67) / .12) ** 2) * (.45 + 1.3 * hair); shell2 = np.exp(-((R - .86 - .05 * np.sin(th * TAU * 2)) / .1) ** 2) * (.2 + 1.2 * hair ** 1.4); inn = np.exp(-(R / .5) ** 4)
        img = ramp(R, (0, '2a5cd8'), (.35, '28a8e0'), (.52, '40e0c0'), (.62, 'e8e070'), (.72, 'ff8a30'), (.88, 'e82c38'), (1.1, '70102c')) * (inn * (.1 + .75 * n * (.4 + hair)) + shell * 1.75 + shell2 * 1.05 + .11 * np.exp(-(r / .95) ** 6))[..., None]; add(img, 'c01838', np.exp(-((R - 1.12) / .13) ** 2) * hair ** 2 * .7)
        knots = step(.6, .8, hair) * np.exp(-((R - .5) / .07) ** 2); add(img, 'ffd8a0', knots * .8); o = expose(img, s, 1.05, .35, 1.2); f.draw(o, t, hide=o.max(-1) * .8); dot(o, 32, 32, 'ffffff', 1.4 + .3 * np.sin(TAU * t * 2)); return np.clip(o, 0, 1)
    return frame

@scene('nebula-flight', 'Nebula flight', 'Fly on and on through colorful clouds and past the stars.', 40, 11)
def flight():
    s = 3; X, Y = grid(s); x, y = (X - 32) / 32, (Y - 32) / 32; rnd = np.random.default_rng(6); st = [(rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.random(), hexc(['ffffff', 'b0d0ff', 'ffd8b8', 'ffb0e0'][rnd.integers(0, 4)]), rnd.uniform(.4, 1)) for _ in range(130)]; L = 4
    def frame(t):
        img = np.zeros(X.shape + (3,)); total = 0
        for k in range(L):
            z = (k + t) / L; zoom = 2 ** (-z * 2.6 + 1.7); w = np.sin(np.pi * z) ** 1.5; sd = 0; ox, oy = k * 0 + 7.3, 3.1; X1, Y1 = x * zoom, y * zoom; a = z * .5; X1, Y1 = X1 * np.cos(a) - Y1 * np.sin(a) + ox, X1 * np.sin(a) + Y1 * np.cos(a) + oy; wx = fbm(X1 * .8, Y1 * .8, 0, 3, 3 + sd) - .5; n = fbm(X1 * 1.6 + wx * 1.8, Y1 * 1.6 - wx, 0, 5, 11 + sd); r = 1 - np.abs(2 * fbm(X1 * 2.4 - wx * 2, Y1 * 2.4, 0, 5, 23 + sd) - 1); h = fbm(X1 * .7 + 4, Y1 * .7, 0, 3, 31)
            c = ramp(h, (.25, '2050ff'), (.42, '9030f0'), (.55, 'ff3c9c'), (.72, 'ffa050')); d = np.clip(n - .42, 0, 1) * 3.6; img += (c * (d ** 1.6 * (.15 + 2.1 * r ** 3))[..., None] + hexc('60e8ff') * (step(.8, .97, r) * d * .6)[..., None]) * w
        img += hexc('100828') * .6; o = expose(img, s, 1.15, .4, 1.15)
        for a, b, ph, c, br in st:
            z = 1 - (ph + t) % 1; X2, Y2 = a / (z + .06), b / (z + .06); X3 = 32 + X2 * 32; Y3 = 32 + Y2 * 32
            if 0 <= X3 < 64 and 0 <= Y3 < 64:
                v = br * min(1, (1 - z) * 4); near = max(0, 1 - z * 2.2); dot(o, X3, Y3, c, v * (.5 + near)); 
                if near > .35: [dot(o, X3 + p, Y3 + q, c, v * near * .35) for p, q in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        return np.clip(o, 0, 1)
    return frame

@scene('gas-giant', 'Gas giant', 'Storms race around a huge striped planet with a red spot.', 40, 13)
def giant():
    s = 4; X, Y = grid(s); cx, cy, R = 38, 36, 34; x, y = (X - cx) / R, (Y - cy) / R; q = .22; u, v = x * np.cos(q) + y * np.sin(q), -x * np.sin(q) + y * np.cos(q); rr = x * x + y * y; z = np.sqrt(np.clip(1 - rr, 0, 1)); lat = np.arcsin(np.clip(v, -1, 1)); lon = np.arctan2(u, z) / TAU; f = Field(77, 90, 2); light = np.clip(-x * .72 - y * .42 + z * .62, 0, 1); m = edge(np.hypot(X - cx, Y - cy) - R, s)
    def frame(t):
        out = 0
        # the belts drift at two speeds
        for turns, w in ((1, 1.),):
            a = np.mod(lon - turns * t, 1); spot = np.hypot(((np.mod(a - .3, 1) + .5) % 1 - .5) * TAU / .34, (lat - .36) / .17); sw = np.exp(-(spot / 1.5) ** 4); n0 = fbm(a * 9, lat * 6, 0, 4, 3, px=9) - .5; n1 = fbm(a * 20 + n0 * 2.2, lat * 26 + n0 * 3, 0, 4, 9, px=20) - .5; L = lat + .055 * n0 + .1 * n1 * np.abs(np.sin(lat * 7)) - .05 * sw * np.sign(lat - .36) * (spot > .8); b = .5 + .5 * np.sin(L * 15.5 + 1.1 * np.sin(L * 7)) 
            c = ramp(b + n1 * .95, (0, '8c3c24'), (.25, 'c8703c'), (.5, 'e8b078'), (.72, 'fbe8c4'), (1, 'fffaf0')); c = c * (1 - .25 * step(.8, 1.3, np.abs(lat)))[..., None]; c = c + (hexc('7c88a8') - c) * (step(.85, 1.35, np.abs(lat)) * .6)[..., None]; an = np.arctan2((lat - .36) * 2, (np.mod(a - .3 + .5, 1) - .5) * TAU); red = step(1.05, .75, spot); sp = .5 + .5 * np.sin(spot * 11 + an); c = c + (ramp(sp, (0, 'a82c1c'), (1, 'f0764c')) - c) * red[..., None]; c = c + (hexc('fff4e0') - c) * (np.exp(-((spot - 1.18) / .14) ** 2) * .75)[..., None]
        img = np.zeros(X.shape + (3,)); add(img, '1c0c30', fbm(X * .05, Y * .05, 0, 4, 2) ** 3); sh = (light ** .85 * .98 + .01); col = c * sh[..., None]; d = np.hypot(X - cx, Y - cy) - R; img = img * (1 - m)[..., None] + col * m[..., None]; add(img, 'ffb070', np.exp(-np.clip(d, 0, 99) / 1.5) * (d > 0) * step(-.1, .9, -x * .72 - y * .42) * .5)
        mm = m * 0; a = TAU * t; mx, my = 38 - 27 * np.cos(a * 1) , 15 + 5 * np.sin(a); 
        if np.sin(a) > -.99:
            front = np.sin(a) > 0; mm = edge(circle(X, Y, mx, my + (6 if front else -8) * abs(np.sin(a)), 2.3), s); k = np.clip(.85 - (X - mx) * .2, .1, 1); mm = mm if front else mm * (1 - m)
            if front: sx, sy = mx + 5, my + 6 * abs(np.sin(a)) + 3; img *= (1 - .8 * edge(circle(X, Y, sx, sy, 2.1), s) * m)[..., None]
            img = img * (1 - mm)[..., None] + hexc('fff0c0') * (k * mm)[..., None]
        o = np.clip(down(img, s), 0, 1); return f.draw(o, t, hide=down(np.maximum(m, mm), s)[..., 0])
    return frame

@scene('saturn', 'Saturn', 'The ringed planet with its shadow falling across thousands of icy rings.', 40, 13)
def saturn():
    s = 5; X, Y = grid(s); R = 14.5; q = -.38; flat = .33; x, y = X - 32, Y - 32; u, v = x * np.cos(q) - y * np.sin(q), x * np.sin(q) + y * np.cos(q); f = Field(18, 130, 3); r = np.hypot(u, v / .92) / R; z = np.sqrt(np.clip(1 - r * r, 0, 1)); pm = edge(np.hypot(u, v / .92) - R, s); e = np.hypot(u, v / flat) / R; th = np.arctan2(v / flat, u); sun = np.array([-.75, -.3, .58]); lat = v / .92 / R * np.sqrt(1 - flat ** 2) - z * flat
    prof = np.interp(e, [1.22, 1.26, 1.5, 1.53, 1.92, 1.95, 2.02, 2.05, 2.2, 2.215, 2.235, 2.25, 2.3, 2.33], [0, .22, .34, .85, 1, .1, .08, .72, .66, .15, .15, .6, .5, 0]); grain = .72 + .5 * noise(e * 46, 0, 0, 5) * (.5 + noise(e * 17, 0, 0, 6))
    def frame(t):
        w = np.mod(th / TAU - t, 1); ice = .82 + .36 * fbm(w * 30, e * 9, 0, 3, 8, px=30); spoke = 1 + .3 * (noise(w * 9, e * 1.2, 0, 14, px=9) - .5); den = prof * grain; c = ramp(e, (1.2, '6c5a50'), (1.5, 'b89c7c'), (1.7, 'f8e4bc'), (1.95, 'e8d0a4'), (2.3, 'b0a89c')) * (den * ice * spoke * 1.15)[..., None]
        px3, pz3 = u, v / flat; along = px3 * sun[0] * 1.0 + (pz3) * .28; side = np.abs(px3 * .28 - pz3 * sun[0]) / np.hypot(.28, sun[0]); shade = (along < 0) * step(R * 1.02, R * .9, side); shade = np.where(px3 > 0, shade, 0); c = c * (1 - .93 * shade)[..., None]; al = np.clip(den * 1.25, 0, 1)
        n = fbm(np.mod(np.arcsin(np.clip(u / R, -1, 1)) / TAU - t, 1) * 10, lat * 10, 0, 3, 4, px=10) - .5; b = .5 + .5 * np.sin(lat * 17 + n * .9); body = ramp(b, (0, 'c88c50'), (.5, 'ecc488'), (1, 'fff0c8')); body = body + (hexc('8c9cb0') - body) * (step(.7, 1, np.abs(lat)) * .4)[..., None]; li = np.clip(u / R * sun[0] + v / R * sun[1] + z * sun[2], 0, 1); ringshade = np.exp(-((lat + .13) / .075) ** 2) * .5; body = body * ((li ** .75 * 1.25 + .012) * (1 - ringshade))[..., None]
        img = np.zeros(X.shape + (3,)); add(img, '10204c', fbm(X * .05, Y * .05, 0, 4, 12) ** 3 * 1.2); front = v > 0; back = al * ~front; img = img * (1 - back)[..., None] + c * (back > 0)[..., None]; img = img * (1 - pm)[..., None] + body * pm[..., None]; fr = al * front; img = img * (1 - fr)[..., None] + c * (fr > 0)[..., None]; o = np.clip(down(img, s), 0, 1)
        for R2, ph, sp, b in ((2.75, .1, 1, .9), (3.2, .6, 1, .7)):
            a = TAU * (ph + t * sp); U, V = R2 * R * np.cos(a), R2 * R * flat * np.sin(a)
            if V > 0 or np.hypot(U, V) > R: dot(o, 32 + U * np.cos(q) + V * np.sin(q), 32 - U * np.sin(q) + V * np.cos(q), 'fff4e0', b)
        return f.draw(o, t, hide=down(np.maximum(pm, al), s)[..., 0])
    return frame
