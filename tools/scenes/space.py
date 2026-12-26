from kit import *
from cosmos import expose, Field
from PIL import Image, ImageDraw

LAND = [  # rough outlines of the continents, as longitude and latitude
    [(-168, 66), (-156, 71), (-128, 70), (-110, 68), (-95, 70), (-82, 68), (-80, 62), (-94, 59), (-88, 56), (-80, 52), (-78, 58), (-70, 61), (-60, 54), (-56, 51), (-66, 49), (-60, 46), (-70, 43), (-75, 38), (-76, 35), (-81, 31), (-80, 25), (-83, 29), (-90, 30), (-97, 27), (-97, 21), (-91, 18), (-87, 21), (-88, 16), (-83, 14), (-82, 9), (-78, 8), (-85, 10), (-95, 16), (-105, 20), (-109, 25), (-114, 31), (-112, 24), (-117, 32), (-124, 41), (-124, 48), (-135, 58), (-150, 60), (-162, 56), (-158, 60), (-166, 62)],
    [(-78, 8), (-72, 12), (-62, 10), (-51, 4), (-44, -2), (-35, -6), (-39, -15), (-42, -23), (-49, -27), (-57, -36), (-63, -41), (-66, -47), (-69, -54), (-75, -50), (-73, -38), (-71, -28), (-70, -18), (-77, -12), (-81, -5), (-79, 1)],
    [(-17, 15), (-16, 23), (-10, 31), (-5, 36), (10, 37), (11, 33), (20, 31), (32, 31), (37, 21), (43, 12), (51, 12), (47, 4), (40, -4), (40, -15), (35, -20), (32, -28), (27, -34), (18, -34), (12, -18), (13, -8), (9, 0), (9, 4), (2, 6), (-8, 4), (-14, 9)],
    [(-9, 37), (-9, 43), (-1, 44), (-2, 48), (4, 52), (9, 55), (12, 54), (21, 55), (28, 60), (22, 60), (24, 66), (17, 61), (13, 56), (8, 58), (6, 62), (15, 69), (27, 71), (42, 67), (60, 69), (73, 72), (88, 75), (105, 77), (115, 73), (140, 73), (160, 70), (179, 68), (178, 63), (163, 60), (160, 53), (155, 58), (142, 59), (140, 53), (132, 43), (128, 36), (126, 39), (121, 40), (122, 31), (117, 24), (109, 21), (108, 12), (104, 10), (101, 13), (103, 2), (98, 9), (97, 17), (90, 22), (85, 19), (80, 13), (77, 8), (73, 17), (70, 22), (60, 25), (52, 27), (56, 24), (52, 16), (44, 13), (38, 22), (35, 29), (36, 36), (27, 37), (24, 40), (22, 37), (19, 42), (13, 45), (18, 40), (12, 42), (8, 44), (3, 42), (-1, 37)],
    [(114, -22), (114, -34), (124, -33), (132, -32), (138, -35), (144, -38), (150, -37), (153, -28), (146, -19), (142, -11), (139, -17), (132, -12), (125, -14)],
    [(-52, 60), (-44, 60), (-22, 70), (-18, 77), (-30, 83), (-55, 82), (-70, 77), (-54, 70)], [(-5, 50), (1, 51), (-2, 57), (-6, 57)], [(131, 32), (140, 35), (142, 43), (144, 44), (139, 39), (133, 35)], [(44, -24), (47, -25), (50, -15), (47, -15)], [(96, 5), (105, -5), (114, -8), (106, -7), (100, 0)], [(109, 1), (117, 6), (118, 0), (114, -4)], [(131, -1), (141, -3), (150, -10), (141, -9)], [(119, 0), (125, 1), (121, -5)], [(120, 18), (125, 12), (125, 6), (121, 12)], [(173, -36), (178, -38), (170, -46), (167, -46)], [(-85, 22), (-75, 20), (-70, 18), (-78, 20)], [(-24, 65), (-14, 65), (-19, 63)],
    [(-180, -78), (-150, -76), (-100, -73), (-62, -65), (-58, -74), (-20, -73), (20, -70), (60, -67), (110, -66), (160, -70), (180, -78), (180, -90), (-180, -90)]]
@scene('earth', 'Earth', 'Our planet turning in the sunlight, with clouds and city lights at night.', 40, 13)
def earth():
    s = 4; X, Y = grid(s); m = Image.new('L', (1440, 720)); d = ImageDraw.Draw(m); [d.polygon([((a + 180) * 4, (90 - b) * 4) for a, b in p], fill=255) for p in LAND]; land = np.asarray(m) / 255
    cx, cy, R = 32, 32, 27.5; x, y = (X - cx) / R, (Y - cy) / R; rr = x * x + y * y; on = rr < 1; z = np.sqrt(np.clip(1 - rr, 0, 1)); q = .38; u = x * np.cos(q) + y * np.sin(q); v = -x * np.sin(q) + y * np.cos(q)
    lat = np.arcsin(np.clip(-v, -1, 1)); lon0 = np.arctan2(u, z); sun = np.array([-.62, -.42, .66]); light = x * sun[0] + y * sun[1] + z * sun[2]; stars = Stars(3, 60); far = np.hypot(X - cx, Y - cy) - R
    def frame(t):
        lon = lon0 - TAU * t - 1.6; a, b = np.mod(lon / TAU, 1), .5 - lat / np.pi; L = land[np.clip((b * 720).astype(int), 0, 719), (a * 1440).astype(int) % 1440]; n = step(.2, .8, fbm(a * 40, b * 20, 0, 3, 5, px=40)); deg = np.abs(np.degrees(lat))
        sea = ramp(n, (.2, '06286e'), (.55, '0c4fb0'), (.8, '1f7fd8')); dry = np.clip(np.exp(-((deg - 24) / 9) ** 2) * 1.5 * (n + .35), 0, 1); g = ramp(n, (.25, '1c6b2c'), (.55, '3f9a3a'), (.8, '86b04a')); g = g + (hexc('dcb46a') - g) * dry[..., None]; g += (hexc('8c9a72') - g) * step(48, 62, deg)[..., None] * .7; c = np.where(L[..., None] > .5, g, sea)
        ice = step(68, 74, deg + n * 7) * np.where((L > .5) | (deg > 79), 1, .35); c = c + (hexc('f4faff') - c) * ice[..., None]
        k = fbm(a * 16 + 1.6 * noise(a * 8, b * 8, 0, 31, px=8), b * 17 + 1.5 * noise(a * 7, b * 7, 0, 32, px=7), 0, 5, 77, px=16); cloud = step(.52, .64, k) * (.55 + .45 * step(.4, .6, fbm(a * 5, b * 5, 0, 2, 78, px=5))); c = c + (1 - c) * cloud[..., None] * .9
        day = step(-.12, .35, light); shine = np.clip(light, 0, 1) ** 26 * (L < .5) * (1 - cloud) * .55; img = c * (.03 + 1.06 * day * (.45 + .6 * np.clip(light, 0, 1)))[..., None]; add(img, 'fff0c8', shine)
        town = step(.63, .74, noise(a * 110, b * 55, 0, 8, px=110)) * step(.42, .6, noise(a * 26, b * 13, 0, 9, px=26)) * (L > .5) * (deg < 62) * (1 - day) * (1 - cloud * .8); add(img, 'ffc460', town * 1.5)
        rim = np.clip(rr, 0, 1) ** 5; add(img, '4aa0ff', rim * step(-.35, .5, light) * .75); img = img * edge(far, s)[..., None]
        halo = np.exp(-np.clip(far, 0, 99) / 1.7) * (far > 0) * step(-.75, .5, x * sun[0] + y * sun[1] + .1); add(img, '3c8cff', halo * .75); out = down(img, s); stars.draw(out, t, hide=down(edge(far - 1, s), s)[..., 0]); return out
    return frame

@scene('black-hole', 'Black hole', 'Glowing gas races around a black hole that bends the light behind it.', 40, 7)
def black_hole():
    s = 4; X, Y = grid(s); shp = X.shape; a = .16; px = (X.ravel() - 32) / 64 * 17.2; py = (32 - Y.ravel()) / 64 * 17.2; tilt = -.3; px, py = px * np.cos(tilt) - py * np.sin(tilt), px * np.sin(tilt) + py * np.cos(tilt); D = 26.
    # light is followed backwards from the eye, the way gravity bends it
    e = np.array([0, np.sin(a), -np.cos(a)]); up = np.array([0, np.cos(a), np.sin(a)]); rt = np.array([1., 0, 0]); P = e * D + px[:, None] * rt + py[:, None] * up; V = np.tile(-e, (P.shape[0], 1)); h2 = (np.cross(P, V) ** 2).sum(1); hits = []; gone = np.zeros(P.shape[0], bool); ids = np.arange(P.shape[0])
    for _ in range(420):
        r2 = (P * P).sum(1); r = np.sqrt(r2); fell = r < 1.02; gone[ids[fell]] = True; keep = ~fell & ~((r > 28) & ((P * V).sum(1) > 0)); P, V, r, h2, ids = P[keep], V[keep], r[keep], h2[keep], ids[keep]
        if not len(ids): break
        dt = np.clip(r * .07, .03, .7)[:, None]; V = V - 1.5 * h2[:, None] * P / r[:, None] ** 5 * dt; Q = P + V * dt; f = P[:, 1] / (P[:, 1] - Q[:, 1] + 1e-12); H = P + (Q - P) * f[:, None]; hr = np.hypot(H[:, 0], H[:, 2]); ok = (P[:, 1] * Q[:, 1] < 0) & (hr > 2.7) & (hr < 10.5)
        if ok.any(): hits.append((ids[ok], hr[ok], np.arctan2(H[ok, 2], H[ok, 0]), V[ok, 0] * H[ok, 2] - V[ok, 2] * H[ok, 0]))
        P = Q
    hole = gone.reshape(shp).astype(float); stars = Field(21, 150, 3); clear = 1 - down(hole, s)[..., 0]
    def frame(t):
        col = np.zeros((X.size, 3)); left = np.ones(X.size)
        for i, r, ph, turn in hits:
            fast = noise(np.mod(ph / TAU - 2 * t, 1) * 14, r * 1.9, 0, 4, px=14) * .5 + noise(np.mod(ph / TAU - 2 * t, 1) * 26, r * 7, 0, 5, px=26) * .5; slow = noise(np.mod(ph / TAU - t, 1) * 12, r * 1.6, 0, 6, px=12) * .5 + noise(np.mod(ph / TAU - t, 1) * 24, r * 6, 0, 7, px=24) * .5; w = step(4, 7, r); n = fast * (1 - w) + slow * w
            v = (step(2.7, 3.3, r) * (1 - step(6.5, 10.5, r))) * (.12 + 2.1 * step(.25, .8, n) ** 1.3) * (3.6 / np.maximum(r, 2)) ** .9; dop = 1 + .36 * np.clip(turn / 3.2, -1, 1); v = v * dop ** 1.6; c = ramp(np.clip(v, 0, 1.6), (0, '1a0402'), (.25, '8a2206'), (.55, 'f07818'), (.95, 'ffd27a'), (1.4, 'fffaf0')); al = np.clip(v * 1.9, 0, 1); col[i] += c * (al * left[i])[:, None]; left[i] *= 1 - al * .85
        img = col.reshape(shp + (3,)); glow(img, X, Y, 32, 32, 24, 'c2410c', .05); img[hole > 0] = np.where((left.reshape(shp)[hole > 0] < .98)[:, None], img[hole > 0], 0); o = expose(img * 1.9, s, 1.4, .4, 1.1) * (1 - .9 * (1 - clear) * (1 - np.clip(down(img, s).max(-1) * 4, 0, 1)))[..., None]; return stars.draw(o, t, hide=np.clip(1 - clear + o.max(-1) * 2, 0, 1))
    return frame

@scene('rocket', 'Rocket', 'A rocket on its way up, out of the clouds and into the stars.', 36, 7)
def rocket():
    s = 4; X, Y = grid(s); rnd = np.random.default_rng(5); st = [(rnd.uniform(0, 64), rnd.uniform(0, 64), int(rnd.choice([1, 1, 2, 3])), rnd.uniform(.4, 1)) for _ in range(46)]
    def frame(t):
        img = sky(s, (0, '05061c'), (.45, '10144a'), (.8, '3a2f86'), (1, '7a4aa0')).copy(); n = fbm(X * .06, Y * .08 - t * 5, 0, 4, 3, py=5); add(img, '5a3cb0', step(.5, .8, n) * .28)
        # the moon passes far away
        d = circle(X, Y, 52, 13, 7.5); m = edge(d, s); sh = np.clip(((X - 52) * -.6 + (Y - 13) * -.6) / 7.5 * .6 + .62, .1, 1); c = hexc('dfe4f4') * sh[..., None]; [over(c, hexc('9aa2c0') * .9, edge(circle(X, Y, a, b, r), s) * .55 * (sh > .3)) for a, b, r in ((50, 11, 1.7), (54.5, 14.5, 2.1), (49.5, 16.5, 1.1), (55, 9.5, 1))]; glow(img, X, Y, 52, 13, 12, '8c9cff', .22); img = img * (1 - m[..., None]) + c * m[..., None]
        wx = 27 + .9 * np.sin(TAU * t); wy = 25 + 1.2 * np.sin(TAU * t * 2 + 1); q = .13 + .02 * np.sin(TAU * t + 2); x = (X - wx) * np.cos(q) + (Y - wy) * np.sin(q); y = -(X - wx) * np.sin(q) + (Y - wy) * np.cos(q)
        # smoke, then flame
        for k in range(26):
            a = (k / 26 + t * 2) % 1; jj = np.sin(k * 2.4) * (1 + a * 6); r = 1.6 + a * 6.5; dd = circle(x, y, jj, 21 + a * 34, r); m = np.clip(.5 - dd / 2.2, 0, 1) * (1 - a) ** .6 * .5; over(img, ramp(np.array(a), (0, 'ffb060'), (.25, 'd77a8c'), (.6, '7a62b4'), (1, '4a4690')), m)
        flick = 1 + .13 * np.sin(TAU * t * 9) + .08 * np.sin(TAU * t * 6 + 2); v = (y - 15) / (17 * flick); w = 3.6 * np.sqrt(np.clip(v * 5, 0, 1)) * np.clip(1 - v, 0, 1) ** .8 + .001; wob = .9 * (noise(y * .35 - t * 24, 0, 0, 7, px=0) - .5) * np.clip(v, 0, 1) * 2; f = np.abs(x + wob) / w; m = np.clip((1.15 - f) * 2.2, 0, 1) * (v > 0) * (v < 1)
        glow(img, x, y, 0, 21, 11, 'ff7a20', .5); over(img, ramp(np.clip(f * .55 + v * .75, 0, 1), (0, 'ffffff'), (.25, 'fff2a0'), (.55, 'ffa020'), (1, 'e02a10')), m)
        # fins, body, window
        for sgn in (-1, 1): d = shape(x * sgn, y, [(3.5, 5), (8.6, 12), (8.6, 17.5), (3.5, 14)]); over(img, ramp(np.clip((x + 9) / 18, 0, 1), (0, 'ff6a5a'), (.5, 'd4283a'), (1, '7a1230')), edge(d, s))
        half = 5.4 * np.sqrt(np.clip(1 - ((y - 3) / 19.5) ** 2, 0, 1)); d = np.maximum(np.abs(x) - half, np.abs(y - -1) - 15.5); body = edge(d, s); u = np.clip(x / (half + .01), -1, 1); c = ramp((u + 1) / 2, (0, 'b9c4e4'), (.28, 'ffffff'), (.6, 'cdd6ee'), (1, '5c6796')); nose = y < -8.5; c = np.where(nose[..., None], ramp((u + 1) / 2, (0, 'f0584c'), (.28, 'ff9a86'), (.6, 'dc3444'), (1, '7a1230')), c); c = np.where(((y > 8.2) & (y < 10))[..., None], ramp((u + 1) / 2, (0, 'f0584c'), (.28, 'ff8c78'), (1, '7a1230')), c); c = np.where((y > 13)[..., None], hexc('49507a') * (1 - .5 * np.abs(u))[..., None], c); img = img * (1 - body[..., None]) + c * body[..., None]
        over(img, '3c4470', edge(circle(x, y, 0, -2.2, 3.3), s)); d = circle(x, y, 0, -2.2, 2.3); over(img, ramp((y + 5) / 5.5, (0, 'c8f6ff'), (1, '1c86d8')), edge(d, s)); over(img, 'ffffff', edge(circle(x, y, -.9, -3.1, .7), s)); over(img, 'c23048', edge(bone(x, y, 0, 9, 0, 16, .75), s)); o = down(img, s); hide = np.clip(down(np.maximum(body, edge(circle(X, Y, 52, 13, 7.5), s)), s)[..., 0] + down(m, s)[..., 0], 0, 1)
        for a, b, sp, br in st:
            yy = (b + t * 64 * sp) % 64
            for k in range(sp + 1):
                j, i = int(yy - k) % 64, int(a); o[j, i] += br * (1 - hide[j, i]) * (1 - k / (sp + 1)) * (1 - .55 * j / 64)
        return o
    return frame

@scene('astronaut', 'Astronaut', 'An astronaut floating high above the Earth.', 40, 11)
def astronaut():
    s = 4; X, Y = grid(s); stars = Stars(9, 75, 50, 4); R = 78; cx, cy = 20, 122; far = np.hypot(X - cx, Y - cy) - R; ang = np.arctan2(X - cx, cy - Y); up = -far
    def frame(t):
        img = sky(s, (0, '02030e'), (.6, '070c2a'), (1, '0a1a4a')).copy(); add(img, '3a1c70', fbm(X * .05, Y * .05, 0, 4, 6) ** 3 * .8)
        g = edge(far, s); n = fbm(ang * 9 + 3 * noise(ang * 5, up * .1, 0, 2), up * .16, 0, 5, 3); cl = step(.5, .68, n + .05 * np.sin(TAU * t) * noise(ang * 8, up * .2, 0, 4)); c = ramp(up / 26, (0, '5ab4ff'), (.12, '2a80e0'), (.5, '1450b0'), (1, '0a2c74')); land = step(.55, .6, fbm(ang * 6 + 5, up * .09, 0, 3, 13)); c = c + (hexc('3c8c50') - c) * land[..., None] * .75; c = c + (hexc('ffffff') - c) * cl[..., None] * .85; img = img * (1 - g[..., None]) + c * g[..., None]; add(img, '58b0ff', np.exp(-np.abs(far) / 1.6) * .55 + np.exp(-np.clip(far, 0, 99) / 5) * (far > 0) * .3)
        bx, by = 33 + 1.3 * np.sin(TAU * t), 25 + 2 * np.sin(TAU * t + 1.3); q = -.3 + .1 * np.sin(TAU * t + .6); x = (X - bx) * np.cos(q) + (Y - by) * np.sin(q); y = -(X - bx) * np.sin(q) + (Y - by) * np.cos(q); sw = np.sin(TAU * t); mask = np.zeros(X.shape)
        # the line that holds him
        for k in range(60): u = k / 59; tx = bx + 5 + (66 - bx - 5) * u; ty = by + 4 + 9 * np.sin(u * 4 + TAU * t) * u * (1 - u) * 2 + (6 - by) * u; over(img, 'd8b060', edge(circle(X, Y, tx, ty, .55), s))
        def part(d, light, dark, soft=3.2):
            nonlocal img; m = edge(d, s); over(img, '141a38', edge(d - .75, s) * .85); k = np.clip(.5 + (-(x) * .055 - y * .035) + np.clip(-d / soft, 0, 1) * .42, 0, 1); img = img * (1 - m[..., None]) + ramp(k, (.1, dark), (.95, light)) * m[..., None]; mask[:] = np.maximum(mask, edge(d - .75, s))
        W, D = 'ffffff', '6470a0'
        part(rect(x, y, -8, -3.5, 16, 13.5, 2.5), 'aeb8d4', '3c4670'); part(np.minimum(bone(x, y, -3, 10, -5.5 - sw * .8, 16.5, 2.9, 2.6), bone(x, y, -5.5 - sw * .8, 16.5, -4 - sw, 21.5, 2.5)), W, D); part(np.minimum(bone(x, y, 3, 10, 6 + sw * .5, 15.5, 2.9, 2.6), bone(x, y, 6 + sw * .5, 15.5, 8.5 + sw, 20, 2.5)), W, D)
        part(bone(x, y, -3.4 - sw, 22.2, -5.6 - sw, 22.4, 1.9), 'c8d0e8', '4a5480'); part(bone(x, y, 8.8 + sw, 20.8, 10.6 + sw, 20.2, 1.9), 'c8d0e8', '4a5480'); part(rect(x, y, -6, -3, 12, 14, 4), W, D)
        part(np.minimum(bone(x, y, -5.5, 0, -10.5, 3.5 + sw, 2.4), bone(x, y, -10.5, 3.5 + sw, -14, -.5 + sw * 1.6, 2.1)), W, D); part(circle(x, y, -14.6, -1.8 + sw * 1.6, 2.2), 'ff9c4a', '9c3c14'); part(np.minimum(bone(x, y, 5.5, 0, 10.5, 4, 2.4), bone(x, y, 10.5, 4, 13.5, 8 - sw, 2.1)), W, D); part(circle(x, y, 14.2, 9 - sw, 2.2), 'ff9c4a', '9c3c14')
        over(img, '39427a', edge(rect(x, y, -3.2, 3, 6.4, 4, .6), s)); over(img, 'ff5a5a', edge(circle(x, y, -1.6, 4.4, .7), s)); over(img, '5affa0' if np.sin(TAU * t * 4) > 0 else '1c6040', edge(circle(x, y, .4, 4.4, .7), s)); over(img, '6cc8ff', edge(rect(x, y, -2.2, 5.6, 4.2, .7), s)); over(img, 'ff9c4a', edge(np.maximum(rect(x, y, -6, 9, 12, 1.1), rect(x, y, -6, -3, 12, 14, 4)), s))
        part(oval(x, y, 0, -8.2, 8, 7.4), W, D, 5); v = oval(x, y, .3, -7.8, 6, 5.1); over(img, '2a3056', edge(v - .7, s)); m = edge(v, s); c = ramp((y + 13) / 10.5, (0, '2a1650'), (.45, 'b0581c'), (.7, 'ffc050'), (.78, '3c9cff'), (1, '103c90')); img = img * (1 - m[..., None]) + c * m[..., None]; over(img, 'ffffff', edge(bone(x, y, -3.6, -9.4, -1.6, -11.2, .7), s) * .95); over(img, 'fff4d0', edge(circle(x, y, 3.4, -6.2, .55), s) * .8)
        o = down(img, s); stars.draw(o, t, hide=np.clip(down(np.maximum(mask, g), s)[..., 0], 0, 1)); return o
    return frame

@scene('mars-base', 'Mars base', 'Evening at a small base on Mars, with a rover on patrol.', 40, 12)
def mars():
    s = 3; X, Y = grid(s); stars = Stars(31, 45, 30, 2)
    def hill(base, amp, f, seed): return base - amp * fbm(X[0] * f, 0, 0, 4, seed)[None, :]
    rover = ['....l.......', '....p..kk...', '....pwwwww..', '.sssswggwwh.', '.wwwwwwwwwh.', '..k.kk..kk..', '.kgkkgkkgkk.', '.kkk.kk.kkk.']
    def frame(t):
        img = sky(s, (0, '140a2e'), (.25, '4a1c50'), (.45, 'a83c48'), (.62, 'f08a50'), (.7, 'ffc47a')).copy(); glow(img, X, Y, 14, 38, 9, 'dff0ff', .55); over(img, 'f4fbff', edge(circle(X, Y, 14, 38, 2.6), s))
        for x, y, r in ((49, 9, 3.4), (30, 17, 1.6)): m = edge(circle(X, Y, x, y, r), s); over(img, 'ecc8b8', m); over(img, '8c4a5c', edge(circle(X, Y, x + r * .5, y + r * .25, r * .95), s) * m * .8)
        for base, amp, f, seed, a, b in ((46, 17, .045, 2, 'b8505a', '8c3450'), (50, 13, .07, 5, '9c3a3c', '6c2238')): h = hill(base, amp, f, seed); m = edge(h - Y, s)[..., None]; img = img * (1 - m) + ramp((Y - h) / 14, (0, a), (1, b)) * m
        h = 47 + 1.4 * np.sin(X * .12 + 1); m = edge(h - Y, s)[..., None]; n = fbm(X * .16, Y * .55, 0, 3, 9); g = ramp((Y - 46) / 18 + (n - .5) * .5, (0, 'dc6a3c'), (.5, 'a8402c'), (1, '5a1c28')); img = img * (1 - m) + g * m
        for a, b, w in ((8, 60, 3.2), (57, 58, 2.4), (33, 61.5, 1.6)): over(img, '4a1626', edge(oval(X, Y, a + .4, b + .4, w, w * .4), s)); over(img, 'c85a3c', edge(oval(X, Y, a, b + w * .3, w, w * .2), s) * .7)
        pulse = .85 + .15 * np.sin(TAU * t * 2)
        for x, r, lit in ((43, 9.5, 'ffd27a'), (27.5, 5.5, '8cf0c0')):
            d = np.maximum(circle(X, Y, x, 49, r), Y - 49); m = edge(d, s); u = (X - x) / r; v = (49 - Y) / r; glow(img, X, Y, x, 47, r * 1.35, lit, .22 * pulse); c = ramp(np.clip(.5 + u * .5, 0, 1), (0, 'e8f0ff'), (.35, 'a8b4d8'), (1, '48507c')); img = img * (1 - m[..., None]) + c * m[..., None]; win = edge(np.maximum(circle(X, Y, x, 49, r - 1.6), Y - 47.2), s); c = hexc(lit) * (pulse * (.55 + .6 * np.clip(1 - v, 0, 1)))[..., None]; img = img * (1 - win[..., None]) + c * win[..., None]; rib = np.minimum(np.abs(np.abs(u) - .42 * np.sqrt(np.clip(1 - v * v, 0, 1))), np.abs(u)) * r; over(img, '6a749c', np.clip(.9 - rib * 1.6, 0, 1) * win); over(img, 'ffffff', edge(np.abs(circle(X, Y, x, 49, r - .9)) - .4, s) * (u < -.25) * (v > .3) * .8); over(img, '3c446c', edge(rect(X, Y, x - r - .5, 48.6, r * 2 + 1, 1.3), s))
        for k, x in enumerate((25, 27, 29.5, 31)): over(img, '1c6a3c', edge(oval(X, Y, x, 46.4, .9, 1.7), s))
        over(img, '7c86ac', edge(rect(X, Y, 32, 46, 3, 2.6, .4), s)); over(img, '3c446c', edge(rect(X, Y, 40.5, 44, 4, 5, .8), s)); over(img, 'fff0c0', edge(rect(X, Y, 41.3, 44.9, 2.4, 2, .3), s)); over(img, '8c96bc', edge(bone(X, Y, 56, 49, 56, 32, .5), s)); [over(img, '8c96bc', edge(bone(X, Y, 56, 36 + k * 4, 56 + sg * (1 + k), 49, .25), s) * .6) for k in range(1) for sg in (-1, 1)]; over(img, 'c8d2ee', edge(np.maximum(circle(X, Y, 58.2, 35, 3), -(circle(X, Y, 60.4, 33.4, 3.4))), s)); o = down(img, s)
        if (t * 3) % 1 < .5: o[31, 55:57] = hexc('ff4040'); dot(o, 56, 31.5, 'ff3030', .8)
        x = ((t + .35) % 1) * 84 - 14; y = 51 + (np.sin(x * .5) > .4)
        for k in range(14):
            i = int(x + 12 + k)
            for w in range(-1 - k // 4, 2 + k // 4):
                if 0 <= i < 64: o[int(min(63, y + 4 + w)), i] += hexc('ffe8a8') * .42 * (1 - k / 14)
        art(o, x, y, rover, {'w': 'eef2ff', 's': '3c64c8', 'g': '8c96b4', 'k': '1c1828', 'h': 'fff4c0', 'l': 'ff5050', 'p': 'a0a8c4'})
        for k in range(5): i = x - k * 2 - 1; dot(o, i, y + 7 - ((k * 3 + int(t * 40)) % 3), 'e08a60', .4 * (1 - k / 5))
        stars.draw(o, t, .75, hide=np.clip((np.arange(64)[:, None] - 12) / 18 + np.zeros((64, 64)), 0, 1)); return o
    return frame

@scene('warp-speed', 'Warp speed', 'Stars rush past at the speed of light.', 36, 6)
def warp():
    s = 3; X, Y = grid(s); rnd = np.random.default_rng(2); st = []
    for _ in range(190): st.append((rnd.uniform(0, TAU), rnd.uniform(1.5, 11), rnd.random(), int(rnd.integers(1, 3)), hexc(['ffffff', 'a8d0ff', '6aa8ff', 'c0a0ff', 'ffe0c0'][rnd.choice(5, p=[.35, .28, .2, .11, .06])]), rnd.uniform(.5, 1)))
    r = np.hypot(X - 32, Y - 32); th = np.arctan2(Y - 32, X - 32)
    def frame(t):
        img = np.zeros((64, 64, 3)); tun = down(((fbm(np.mod(th / TAU, 1) * 16, 14 / (r + 5) + t * 3 - 0, 0, 3, 5, px=16, py=3)) ** 2.2 * step(3, 34, r) * .5)[..., None], s); img += tun * hexc('2a48c8') + down((np.exp(-(r / 9) ** 2) * .55)[..., None], s) * hexc('4a7cff') + down((np.exp(-(r / 3.2) ** 2))[..., None], s) * hexc('e8f4ff') + down((np.exp(-(r / 26) ** 2) * .2)[..., None], s) * hexc('3a1c8c')
        for a, w, ph, sp, c, b in st:
            z = 1 - (ph + t * sp) % 1; z0 = z * .97 + .035; z1 = z0 + .05 + .1 * (1 - z); r0, r1 = w / z0 * 1.15, w / z1 * 1.15; fade = np.clip((1 - z) * 3, 0, 1) * b
            if r1 > 48: continue
            n = int(np.clip((r0 - r1) * 1.4, 1, 60)); 
            for k in range(n + 1): q = k / max(1, n); rr = r1 + (r0 - r1) * q; dot(img, 32 + rr * np.cos(a), 32 + rr * np.sin(a), c, fade * (.12 + .88 * q ** 1.6) * (1.15 if n < 3 else .85))
        return img
    return frame

@scene('solar-system', 'Solar system', 'The planets on their way around the sun.', 40, 11)
def solar():
    s = 4; X, Y = grid(s); stars = Stars(17, 60); q = -.2; flat = .52
    P = [(9.5, 4, .1, 1.4, 'c8b4a0', '5a4a48'), (13.5, 3, .55, 2, 'ffdc96', 'a0641e'), (17.5, 2, .3, 2.3, '6ab8ff', '103c90'), (21.5, 2, .82, 1.8, 'ff8a5a', '7a2414'), (26, 1, .15, 3.6, 'f0c896', '7c4a2c'), (31, 1, .63, 2.5, 'ffe4a8', '8c6a34')]
    def frame(t):
        img = np.zeros(X.shape + (3,)) + hexc('03030f'); add(img, '24104e', fbm(X * .05, Y * .06, 0, 4, 9) ** 2.6); x = (X - 32) * np.cos(q) - (Y - 32) * np.sin(q); y = (X - 32) * np.sin(q) + (Y - 32) * np.cos(q); e = np.hypot(x, y / flat)
        for R, *_ in P: add(img, '5a78d8', np.exp(-((e - R) / (.42 + .5 * np.abs(y) / R)) ** 2) * .34)
        out = []
        for R, n, ph, rad, a, b in P: A = TAU * (ph + n * t); u, v = R * np.cos(A), R * np.sin(A) * flat; out.append((v, 32 + u * np.cos(q) + v * np.sin(q), 32 - u * np.sin(q) + v * np.cos(q), rad * (1 + .16 * np.sin(A)), a, b, R))
        def sun():
            nonlocal img; glow(img, X, Y, 32, 32, 13, 'ff7a18', .42); glow(img, X, Y, 32, 32, 7.4, 'ffb030', .55); n = fbm(X * .45 + 2 * np.sin(TAU * t), Y * .45 + 2 * np.cos(TAU * t), 0, 3, 3); d = circle(X, Y, 32, 32, 5.6); m = edge(d, s)[..., None]; img = img * (1 - m) + ramp(n + np.clip(-d / 11, 0, .5), (.3, 'ff8a18'), (.6, 'ffce40'), (.95, 'fffbe0')) * m
        done = False
        for v, a, b, r, c1, c2, R in sorted(out):
            if v > 0 and not done: sun(); done = True
            if R > 30: over(img, 'c8a878', edge(np.abs(np.hypot((X - a) * np.cos(q - .2) - (Y - b) * np.sin(q - .2), ((X - a) * np.sin(q - .2) + (Y - b) * np.cos(q - .2)) / .34) - r * 1.95) - .75, s) * .9)
            d = circle(X, Y, a, b, r); m = edge(d, s); dx, dy = 32 - a, 32 - b; L = np.hypot(dx, dy) + .1; k = np.clip(.52 + ((X - a) * dx + (Y - b) * dy) / L / r * .55, 0, 1); c = ramp(k, (.05, hexc(c2) * .45), (.5, c2), (1, c1))
            if R in (26, 31): c = c * (1 - .22 * (np.sin((Y - b) * 3.4) > .2))[..., None]
            img = img * (1 - m[..., None]) + c * m[..., None]
            if R > 30: yy = (X - a) * np.sin(q - .2) + (Y - b) * np.cos(q - .2); over(img, 'f0d8a8', edge(np.abs(np.hypot((X - a) * np.cos(q - .2) - (Y - b) * np.sin(q - .2), yy / .34) - r * 1.95) - .75, s) * (yy > 0))
        o = down(img, s); stars.draw(o, t, .8, hide=np.clip(o.max(-1) * 1.8 - .1, 0, 1)); return o
    return frame
