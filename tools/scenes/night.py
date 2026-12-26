"""Night skies over the land."""
from kit import *
from cosmos import expose, Field, blur

def crest(x, base, amp, f, seed): return base - amp * fbm(x * f, 0, 0, 5, seed)
def forest(img, X, Y, s, h, c, seed, gap=2.6, size=(6, 11)):
    r = np.random.default_rng(seed); x = -2.
    while x < 66: b = np.interp(x, X[0], h); pine(img, X, Y, x, b + 1.5, r.uniform(*size), c, s); x += r.uniform(.6, 1.4) * gap

@scene('milky-way', 'Milky Way', 'The Milky Way over a quiet mountain lake, with a shooting star now and then.', 40, 14)
def milky():
    s = 4; X, Y = grid(s); f = Field(6, 260, 0, [(9.5, 11.5, 'b8d0ff', .8), (52.5, 27.5, 'ffe0c0', .7), (58.5, 7.5, 'c0d4ff', .55)]); q = -1.02; W = 44
    def heavens(X, Y):
        along = (X - 32) * np.cos(q) + (Y - 22) * np.sin(q); side = -(X - 32) * np.sin(q) + (Y - 22) * np.cos(q); w = fbm(along * .07 + 5, side * .07, 0, 4, 2) - .5; d = side + w * 9; n = fbm(along * .11, side * .15 + 3, 0, 5, 4); fine = fbm(along * .3, side * .35, 0, 4, 8); band = np.exp(-(d / 9.5) ** 2); dust = np.exp(-((d - 1 + 5 * (n - .5)) / (2.6 + 3 * fine)) ** 2) * step(.36, .62, fbm(along * .13 + 8, side * .2, 0, 4, 14)); img = ramp(Y / W, (0, '070a24'), (.55, '0e1c4c'), (.85, '1c4a78'), (1, '3c7c94')) * .55
        core = np.exp(-((along + 11) / 21) ** 2); img = img + (ramp(np.clip(np.abs(d) / 12, 0, 1), (0, 'ffd8b0'), (.4, 'd09cd0'), (1, '5068d8')) * (band * (.32 + 1.6 * n ** 1.6) * (.45 + core))[..., None]) * 1.5; add(img, 'ff5c90', np.exp(-(d / 7) ** 2) * step(.62, .8, fine) * .4); return img * np.exp(-(dust * 2.3)[..., None] * (1 - hexc('c08060') * .35)), band
    img0, band = heavens(X, Y); rnd = np.random.default_rng(3); pts = [(rnd.uniform(0, 64), rnd.uniform(0, W)) for _ in range(900)]; b2 = down(band, s)[..., 0]; pts = [(x, y, rnd.random() ** 3 * .55, rnd.random()) for x, y in pts if rnd.random() < b2[int(y), int(x)] ** 1.3]
    far = crest(X[0], 45, 14, .05, 11); near = crest(X[0], 47.5, 8, .08, 21)
    def frame(t):
        img = img0.copy(); o = expose(img, s, 1.25, .25, 1.15)
        for x, y, b, ph in pts: dot(o, x, y, 'e8ecff', b * (.8 + .2 * np.sin(TAU * (t + ph))))
        f.draw(o, t); k = (t - .12) / .2
        if 0 < k < 1:
            for j in range(16): u = k * 34 - j * .8; u > 0 and dot(o, 14 + u, 5 + u * .42, 'ffffff', (1 - j / 16) * np.sin(np.pi * k) * 1.1)
        land = np.zeros(X.shape + (3,)); m = edge(far[None] - Y, s); over(land, '14284c', m); snow = step(.0, 5, far[None] + 5.5 - Y) * step(.45, .6, fbm(X * .22, Y * .3, 0, 3, 5)); over(land, '6c8cc0', snow * m * .75); m2 = edge(near[None] - Y, s); over(land, '081428', m2); forest(land, X, Y, s, near, '040a16', 7, 2.4, (4, 8)); cover = np.maximum(np.maximum(m, m2), (land.max(-1) > 0) * 1.); L = down(land, s); C = down(cover, s)
        o = np.clip(o, 0, 1) * (1 - C) + L; shore = 47; out = o.copy()
        for y in range(shore, 64):
            d = y - shore; src = max(0, int(shore - 1 - d * 1.75)); sh = np.sin(d * 1.1 - TAU * t * 2) * (.3 + d * .07) + np.sin(d * .55 + TAU * t) * .5; xs = np.clip(np.arange(64) + sh, 0, 63); i = xs.astype(int); fr = (xs - i)[:, None]; row = o[src, i] * (1 - fr) + o[src, np.minimum(i + 1, 63)] * fr; out[y] = row * (.74 - d * .012) * hexc('b8d8ff') + hexc('02060f')
        out[shore] += hexc('5c90b8') * .25; c = down(edge(rect(X, Y, 45, 43.2, 4.6, 3.6), s)[..., None], s); out = out * (1 - c) + hexc('0a0a12') * c; c = down(edge(shape(X, Y, [(43.6, 43.4), (47.3, 40), (51, 43.4)]), s)[..., None], s); out = out * (1 - c) + hexc('10121c') * c; g = .85 + .15 * np.sin(TAU * t * 3); out[44, 47:49] = hexc('ffc860') * g; out[45, 47:49] = hexc('ff9c38') * g; dot(out, 48, 45, 'ff9030', .5 * g)
        for d in range(1, 8): dot(out, 48 + .6 * np.sin(d * 2 + TAU * t * 2), shore + 1 + d, 'ff9c40', .55 * (1 - d / 8) * g)
        return np.clip(out, 0, 1)
    return frame

@scene('aurora', 'Northern lights', 'Green and violet lights dance over snowy mountains and a frozen lake.', 40, 11)
def aurora():
    s = 4; X, Y = grid(s); f = Field(12, 110, 0, [(8.5, 7.5, 'c0d8ff', .7), (56.5, 12.5, 'ffe8d0', .6)]); far = crest(X[0], 47, 7, .05, 33) - 11 * np.maximum.reduce([np.clip(1 - np.abs(X[0] - c) / w, 0, 1) * h for c, w, h in ((14, 17, .8), (37, 21, 1.15), (57, 14, .7))]) + 2.2 * (fbm(X[0] * .4, 0, 0, 3, 6) - .5); near = crest(X[0], 49, 6, .09, 9)
    def frame(t):
        img = ramp(Y / 48, (0, '03071c'), (.6, '08203c'), (1, '104850')).copy() * .8; c, d = np.cos(TAU * t), np.sin(TAU * t); x = X[0]
        for k, (base, amp, hi, a, col) in enumerate(((22, 4, 11, .45, 1), (33, 3.4, 20, 1.05, 0))):
            low = base + amp * np.sin(x * .085 + k * 2 + .7 * c) + 3 * np.sin(x * .19 + d + k); fold = np.gradient(low, x); str_ = .35 + 1.2 * noise(x * .09 + .5 * c + k * 7, .5 * d, 0, 3 + k) ** 1.4 + .55 * np.exp(-(fold / .28) ** 2); ray = .55 + .9 * noise(x * .75 + .8 * d + 3 * k, 1.2 * c, 0, 13 + k); up = low[None] - Y; tall = hi * (.65 + .7 * noise(x * .3 + c, d + k, 0, 23))[None]; v = np.clip(up / tall, 0, 9); body = np.exp(-v * 1.9) * step(-9, 2.5, up) * (str_ * ray)[None] * a
            img += ramp(v, (0, '7cffb0'), (.18, '24f07c'), (.55, '18b89c'), (1., '6a48e8'), (1.7, 'd040c0')) * (body * 2)[..., None]
        add(img, '10a878', np.exp(-((Y - 46) / 11) ** 2) * .22); o = expose(img, s, 1.05, .45, 1.15); f.draw(o, t, hide=o.max(-1) * .9); land = np.zeros(X.shape + (3,)); m = edge(far[None] - Y, s); over(land, '12304a', m); slope = np.convolve(np.pad(np.gradient(far, X[0]), 5, mode='edge'), np.ones(11) / 11, 'valid'); lit = step(-.6, .5, -slope)[None]; sn = step(.42, .56, fbm(X * .24 + Y * .12, Y * .2, 0, 4, 3) + .22 - (Y - far[None]) * .022); over(land, hexc('3c7c94'), sn * m * .9); over(land, 'b8f0e4', sn * m * lit * .8); m2 = edge(near[None] - Y, s); over(land, '0a1c2c', m2); forest(land, X, Y, s, near, '030c14', 17, 2.2, (4, 9)); cover = np.maximum(np.maximum(m, m2), (land.max(-1) > 0) * 1.); C = down(cover, s); o = np.clip(o, 0, 1) * (1 - C) + down(land, s); shore = 50; out = o.copy()
        for y in range(shore, 64):
            e = y - shore; src = max(0, int(shore - 1 - e * 2.6)); r = o[max(0, src - 2):src + 3].mean(0); k = np.array([.12, .2, .36, .2, .12]); r = np.stack([np.convolve(np.pad(r[:, q], 2, mode='edge'), k, 'valid') for q in range(3)], -1); out[y] = r * .85 + hexc('08182a') * .55
        cr = np.abs(fbm(X * .12, Y * .3, 0, 3, 44) - .5) < .012; out += down((cr * (Y > shore + 1) * .3)[..., None], s) * hexc('a0f0e0'); out[shore] = out[shore] * .4 + hexc('a8dcd8') * .35; return np.clip(out, 0, 1)
    return frame

@scene('moonrise', 'Moon over the sea', 'A huge moon behind drifting clouds, with its light on the waves.', 40, 12)
def moonrise():
    s = 4; X, Y = grid(s); f = Field(41, 90, 2); cx, cy, R = 32, 23, 16.5; x, y = (X - cx) / R, (Y - cy) / R; seas = [(-.38, -.42, .33, .27), (.18, -.42, .22, .2), (.38, -.12, .24, .2), (.62, .12, .16, .24), (.44, .3, .16, .14), (.7, -.36, .12, .14), (-.62, .02, .27, .48), (-.22, .32, .24, .2), (-.52, .46, .13, .11), (.02, -.74, .5, .07)]; w = (fbm(X * .2, Y * .2, 0, 4, 5) - .5) * .5; dark = np.zeros(X.shape)
    for a, b, p, q in seas: dark = np.maximum(dark, step(1.25, .75, np.hypot((x - a + w * .4) / p, (y - b + w * .3) / q)))
    tex = fbm(X * .32, Y * .32, 0, 4, 15); base = ramp(tex, (.25, 'd8ccb8'), (.7, 'fffaf0')) * (1 - dark * (.36 + .2 * tex))[..., None]
    for a, b, r, k in ((-.12, .68, .085, 1), (-.3, -.08, .07, 1), (-.62, -.1, .05, .8), (.3, .62, .05, .6), (.05, .45, .06, .5)):
        h = np.hypot(x - a, y - b); th = np.arctan2(y - b, x - a); base = base + (hexc('fffdf4') - base) * (np.clip(np.exp(-(h / r) ** 2) + .4 * k * np.exp(-h / (r * 3.5)) * (.5 + .5 * np.cos(th * 9 + a * 9)), 0, 1) * k)[..., None]
    rr = np.hypot(x, y); base = base * (1 - .3 * np.clip(rr, 0, 1) ** 4)[..., None]; m = edge((rr - 1) * R, s); hor = 45
    def frame(t):
        img = ramp(Y / hor, (0, '050a24'), (.6, '12285c'), (1, '3c5c94')).copy() * .8; far = np.hypot(X - cx, Y - cy) - R; add(img, 'a8c0ff', np.exp(-np.clip(far, 0, 99) / 7) * .42 + np.exp(-np.clip(far, 0, 99) / 2) * .22); st = down(img, s); hide = down(np.maximum(m, (Y > hor - 1) * 1.), s)[..., 0]; img = img * (1 - m)[..., None] + base * m[..., None]
        for k, (y0, th, sp, sd, per) in enumerate(((17, 5, 1, 3, 4), (31, 5.5, 1, 9, 4), (39, 4, 2, 19, 8))):
            puff = lambda up: sum(a * fbm(np.mod(X / 64 - t * .5 + h, 1) * per, (Y - up) * .16 + k * 9, 0, 5, sd, px=per) for a, h in ((1 - t, 0), (t, .5))); n = puff(0); c = step(.5, .74, n * (1.15 - ((Y - y0) / (th * 2)) ** 2 * .5) ) * np.exp(-((Y - y0) / th) ** 2); li = np.exp(-np.clip(far + 4, 0, 99) / 11); n2 = puff(1.2); col = hexc('1c2c5c') + (hexc('e8ecff') - hexc('1c2c5c')) * (li * (.35 + 2.4 * np.clip(n - n2 + .12, 0, 1)))[..., None]; img = img * (1 - c * .82)[..., None] + col * (c * .82)[..., None]
        sea = Y > hor; d = np.clip(Y - hor, .01, 99); w1 = np.sin(d * 3.2 / (1 + d * .06) + 2.2 * fbm(X * .09, d * .25, 0, 2, 5) * 4 - TAU * t * 2); w2 = noise(X * .32 / (1 + d * .05) + np.sin(TAU * t) * .8, d * 1.15 + np.cos(TAU * t) * .8, 0, 27); path = np.exp(-((X - 32) / (4.5 + d * .62)) ** 2); glint = step(.42, .82, .5 * w2 + .27 * (w1 + 1)) * path; c = ramp(d / 19, (0, '2c4c88'), (.3, '14306c'), (1, '050c28')) + (w1 * .5 + .5)[..., None] * hexc('1c3c80') * .22; c = c + hexc('fff0d0') * (glint * 1.05 + path * .16)[..., None]; img = np.where(sea[..., None], c, img); o = np.clip(down(img, s), 0, 1); f.draw(o, t, hide=np.clip(hide + down(((np.abs(Y - 31) < 12) * .7), s)[..., 0], 0, 1)); o[hor] = o[hor] * .7 + hexc('a8c0f0') * .2
        bx = 47 + .0 * t; by = hor + .8 + .35 * np.sin(TAU * t * 2); a = .05 * np.sin(TAU * t * 2 + 1); bm = np.zeros(X.shape + (3,)); al = np.zeros(X.shape); u = (X - bx) * np.cos(a) + (Y - by) * np.sin(a); v = -(X - bx) * np.sin(a) + (Y - by) * np.cos(a)
        for pts, col in (([(-4.4, -1.4), (4.8, -1.4), (3.4, 1), (-3.4, 1)], '0a0e20'), ([(.3, -10.5), (.3, -2.2), (5, -2.2)], '182040'), ([(-.4, -9.5), (-.4, -2.2), (-3.8, -2.2)], '202c54')): e = edge(shape(u, v, pts), s); over(bm, col, e); al = np.maximum(al, e)
        A = down(al, s); o = o * (1 - A) + down(bm * al[..., None], s); dot(o, bx - 2.2, by - 2, 'ffb040', .9); return np.clip(o, 0, 1)
    return frame
