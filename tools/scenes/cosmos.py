"""Deep sky scenes. They are worked out as amounts of light, like a camera would collect them, and only then turned into colors."""
from kit import *

def blur(a, r):
    k = np.arange(-int(3 * r) - 1, int(3 * r) + 2); w = np.exp(-(k / r) ** 2 / 2); w /= w.sum(); p = len(k) // 2
    for ax in (0, 1): b = np.pad(a, [(p, p) if i == ax else (0, 0) for i in range(a.ndim)], mode='edge'); a = sum(w[i] * np.take(b, np.arange(i, i + a.shape[ax]), axis=ax) for i in range(len(k)))
    return a
def expose(a, s, k=1., bloom=.3, sat=1.12):
    """Light to picture: bright parts bleed a little into their surroundings and never burn out to flat white."""
    a = down(a, s) * k; a = a + blur(a, 5.) * bloom * .3; l = a.max(-1, keepdims=True); m = 1 - np.exp(-l); o = a / (l + 1e-9) * m; o = o + (1 - o) * np.clip((l - 1.6) / 6, 0, .85); g = o.mean(-1, keepdims=True); return np.clip(g + (o - g) * sat, 0, 1)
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
