"""Draws the animated starter faces and writes them as GIFs. Usage: python tools/make-art.py faces/art
Every loop is seamless: whatever moves returns to its start after the last frame."""
import math, os, random, struct, sys
N = 64
def lerp(a, b, t): t = max(0, min(1, t)); return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))
def ramp(stops, t):
    t = max(0, min(.9999, t)) * (len(stops) - 1); i = int(t); return lerp(stops[i], stops[i + 1], t - i)
class Pic:
    def __init__(s, bg=(0, 0, 0)): s.p = [[bg] * N for _ in range(N)]
    def set(s, x, y, c, a=1):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < N and 0 <= y < N: s.p[y][x] = c if a >= 1 else lerp(s.p[y][x], c, a)
    def box(s, x, y, w, h, c, a=1): [s.set(i, j, c, a) for j in range(y, y + h) for i in range(x, x + w)]
    def art(s, x, y, rows, pal, flip=False):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r[::-1] if flip else r):
                if ch in pal: s.set(x + i, y + j, pal[ch])
def lzw(px, bits):
    clear, end = 1 << bits, (1 << bits) + 1; out = bytearray(); acc = n = 0; size = bits + 1; table = {bytes([i]): i for i in range(clear)}; nxt = end + 1; w = b''
    def put(code):
        nonlocal acc, n
        acc |= code << n; n += size
        while n >= 8: out.append(acc & 255); acc >>= 8; n -= 8
    put(clear)
    for v in px:
        k = w + bytes([v])
        if k in table: w = k; continue
        put(table[w])
        if nxt < 4096: table[k] = nxt; nxt += 1; size += nxt - 1 == 1 << size and size < 12
        else: put(clear); table = {bytes([i]): i for i in range(clear)}; nxt = end + 1; size = bits + 1
        w = bytes([v])
    put(table[w]); put(end)
    if n: out.append(acc & 255)
    return bytes(out)
def save(path, frames, cs):
    """One color table for the whole animation, so colors never flicker between frames."""
    from collections import Counter
    q = lambda c, s: tuple(min(255, (v >> s << s) + (1 << s >> 1) * (s > 0)) for v in c); s = 0
    while len({q(c, s) for f in frames for r in f.p for c in r}) > 256: s += 1
    cols = [c for c, _ in Counter(q(c, s) for f in frames for r in f.p for c in r).most_common()]; idx = {c: i for i, c in enumerate(cols)}; cols += [(0, 0, 0)] * (256 - len(cols))
    o = b'GIF89a' + struct.pack('<HHBBB', N, N, 0xF7, 0, 0) + bytes(v for c in cols for v in c) + b'\x21\xFF\x0BNETSCAPE2.0\x03\x01\0\0\0'
    for f in frames:
        d = lzw([idx[q(c, s)] for r in f.p for c in r], 8); o += b'\x21\xF9\x04\x04' + struct.pack('<H', cs) + b'\0\0\x2C' + struct.pack('<HHHHB', 0, 0, N, N, 0) + b'\x08'
        for i in range(0, len(d), 255): o += bytes([len(d[i:i + 255])]) + d[i:i + 255]
        o += b'\0'
    open(path, 'wb').write(o + b'\x3B'); print(os.path.basename(path), len(frames), 'frames', len(o), 'bytes, colors reduced by', s, 'bits')

def fireplace(n=24):
    r = random.Random(7); sparks = [(r.uniform(20, 44), r.random(), r.uniform(-4, 4), r.choice([1, 1, 2])) for _ in range(12)]; waves = [(r.uniform(.25, .9), r.randint(1, 3), r.uniform(0, 6.28), r.uniform(.6, 1)) for _ in range(7)]
    fire = [(60, 8, 4), (150, 24, 6), (226, 70, 10), (255, 140, 24), (255, 208, 70), (255, 246, 190)]; out = []
    for f in range(n):
        t = f / n; p = Pic((44, 22, 20)); flick = .85 + .15 * math.sin(6.283 * t * 3) * math.sin(6.283 * t * 2 + 1)
        for y in range(N):                                              # brick wall
            row = y // 6; off = 6 if row % 2 else 0
            for x in range(N):
                mortar = y % 6 == 5 or (x + off) % 12 == 11; b = ((x + off) // 12 * 7 + row * 13) % 5; d = math.hypot(x - 32, y - 46) / 46
                c = (52, 30, 28) if mortar else lerp((112, 50, 40), (136, 66, 50), b / 4); p.p[y][x] = lerp(c, (20, 10, 14), min(1, d * .95 - .12 * flick))
        p.box(3, 11, 58, 5, (104, 64, 36)); p.box(3, 11, 58, 1, (150, 98, 56)); p.box(3, 16, 58, 1, (40, 22, 14))      # mantel
        p.box(10, 5, 3, 6, (236, 230, 214)); p.set(11, 4, (255, 210, 90)); p.set(11, 3 - (f // 3) % 2 + 0, (255, 150, 40)); p.box(50, 6, 5, 5, (70, 120, 110)); p.box(51, 3, 1, 3, (90, 170, 90)); p.box(53, 2, 1, 4, (90, 170, 90)); p.set(52, 4, (240, 110, 120)); p.set(54, 2, (240, 110, 120))
        for y in range(20, 60):
            for x in range(12, 52):
                if (x - 31.5) ** 2 / 400 + max(0, 40 - y) ** 2 / 400 <= 1: p.p[y][x] = lerp((26, 9, 8), (70, 22, 10), (y - 20) / 44 * flick)
        for y in range(22, 57):
            for x in range(14, 50):
                h = sum(a * math.sin(k * (x * .22) + ph + 6.283 * t * s) for (a, s, ph, _), k in zip(waves, (1, 2, 3, 1, 2, 3, 4))) * 2.6; body = 1 - abs(x - 31.5) / 17.5
                top = 57 - (30 * max(0, body) ** .8 * flick + h * max(0, body)); 
                if y > top and body > 0: v = (y - top) / max(8, 57 - top); p.p[y][x] = ramp(fire, min(1, v * 1.15) * (.45 + .55 * body) + .08)
        for x0, ph, drift, sp in sparks:
            q = (ph + t * sp) % 1; p.set(x0 + drift * math.sin(q * 5), 52 - q * 30, lerp((255, 220, 120), (120, 30, 10), q), 1 - q * .6)
        for lx, ly, lw in ((17, 54, 30), (21, 51, 23)): p.box(lx, ly, lw, 4, (84, 46, 26)); p.box(lx, ly, lw, 1, (150, 82, 40)); p.box(lx, ly + 3, lw, 1, (46, 22, 14)); p.box(lx + lw - 2, ly, 2, 4, (190, 134, 80))
        p.box(0, 58, 64, 6, (62, 52, 54)); p.box(0, 58, 64, 1, (110, 94, 90)); [p.set(x, 59 + (x * 7) % 5, (84, 72, 72)) for x in range(0, 64, 3)]
        for x in range(12, 52): p.set(x, 58, (255, 150, 60), .5 * flick * (1 - abs(x - 31.5) / 21))
        out.append(p)
    return out
def aquarium(n=32):
    r = random.Random(3); fishA = ['..oooo...', '.oooooo.o', 'oewoooooo', 'oooowoooo', '.oooooo.o', '..oooo...']; fishB = ['..bbb..', '.bybyb.b', 'bebybybb', '.bybyb.b', '..bbb..']
    PA = {'o': (255, 132, 30), 'w': (255, 255, 255), 'e': (20, 20, 30)}; PB = {'b': (70, 110, 255), 'y': (255, 220, 60), 'e': (10, 10, 20)}; PC = {'b': (240, 80, 150), 'y': (255, 190, 220), 'e': (20, 10, 20)}
    bub = [(r.randint(6, 58), r.random(), r.choice([1, 1, 2])) for _ in range(12)]; out = []
    for f in range(n):
        t = f / n; p = Pic()
        for y in range(N):
            for x in range(N):
                ray = max(0, math.sin((x + y * .55) * .19 + math.sin(6.283 * t) * .9)) ** 4 * (1 - y / 64); p.p[y][x] = lerp(lerp((22, 128, 190), (6, 28, 84), y / 60), (150, 230, 245), ray * .42)
        for x in range(N):
            h = 56 + int(1.6 * math.sin(x * .23)) + (x % 17 == 3)
            for y in range(h, N): p.p[y][x] = lerp((224, 192, 124), (150, 112, 66), (y - h) / 8) if (x * 5 + y * 3) % 11 else (246, 222, 160)
        for bx, hh, c in ((7, 26, (40, 170, 90)), (12, 18, (70, 200, 100)), (52, 30, (34, 150, 96)), (57, 20, (80, 205, 110)), (47, 13, (60, 185, 90))):
            for k in range(hh): sx = bx + math.sin(k * .32 + 6.283 * t) * (k / hh) * 2.6; p.set(sx, 57 - k, lerp(c, (180, 240, 140), k / hh * .5)); p.set(sx + 1, 57 - k, lerp(c, (0, 60, 50), .35)); k % 4 == 1 and p.set(sx + (2 if k % 8 < 4 else -1), 57 - k, c)
        p.box(24, 49, 14, 9, (96, 84, 108)); p.box(22, 53, 18, 5, (82, 70, 96)); p.box(26, 47, 9, 3, (122, 108, 132)); p.box(28, 52, 6, 6, (16, 20, 44)); p.set(36, 48, (255, 110, 130)); p.set(37, 47, (255, 110, 130)); p.set(35, 47, (255, 110, 130)); p.set(36, 46, (255, 150, 160))
        for art, pal, y0, ph, d, w in ((fishA, PA, 16, .1, -1, 9), (fishB, PB, 30, .55, 1, 8), (fishB, PC, 38, .85, -1, 8), (fishA, PA, 7, .62, 1, 9)):
            span = N + w + 4; pos = ((t + ph) % 1) * span - w - 2; x = pos if d > 0 else N - pos - w; p.art(int(round(x)), int(round(y0 + 1.6 * math.sin(6.283 * (t * 2 + ph)))), art, pal, flip=d > 0)
        for x0, ph, sp in bub:
            q = (ph + t * sp) % 1; p.set(x0 + math.sin(q * 9) * 1.3, 56 - q * 58, (200, 244, 255), .85)
        out.append(p)
    return out
def space(n=32):
    r = random.Random(12); stars = [(r.randint(0, 63), r.randint(0, 63), r.choice([1, 1, 1, 2, 3]), r.uniform(.4, 1), r.choice([(255, 255, 255), (190, 215, 255), (255, 226, 190)])) for _ in range(70)]; crat = [(-6, -5, 3), (5, 2, 4), (-3, 7, 3), (8, -7, 2), (-10, 3, 2)]; out = []
    for f in range(n):
        t = f / n; p = Pic()
        for y in range(N):
            for x in range(N): v = .5 + .5 * math.sin(x * .07 + y * .11 + 1.3 * math.sin(y * .06)); w = .5 + .5 * math.sin(x * .1 - y * .05 + 2); p.p[y][x] = lerp(lerp((5, 5, 18), (44, 16, 74), v * v * .8), (10, 60, 96), w ** 3 * .45)
        for x, y, sp, b, c in stars: q = b * (.65 + .35 * math.sin(6.283 * (t * 2 + x * .13))); p.set((x - t * 64 * (sp - 1)) % 64 if sp > 1 else x, y, c, q)
        cx, cy, R = 38, 36, 17
        for y in range(cy - R - 1, cy + R + 2):
            for x in range(cx - R - 1, cx + R + 2):
                dx, dy = x - cx, y - cy; d = math.hypot(dx, dy)
                if d <= R + .3:
                    band = .5 + .5 * math.sin(dy * .62 + .8 * math.sin((dx * .16) + 6.283 * t)); c = lerp((246, 170, 92), (196, 84, 84), band); light = (-dx * .62 - dy * .62) / R; p.set(x, y, lerp(lerp(c, (255, 236, 190), max(0, light) * .55), (36, 10, 50), max(0, -light) * .95))
        for a in range(0, 720):
            th = a * math.pi / 360
            for rr, c in ((24, (228, 206, 170)), (25.5, (180, 146, 140)), (27, (240, 224, 196))):
                x, y = cx + rr * math.cos(th), cy + rr * .27 * math.sin(th) - (rr * math.cos(th)) * .22
                if math.sin(th) > 0 or math.hypot(x - cx, y - cy) > R + .4: p.set(x, y, c, .75)
        a = 6.283 * t; mx, my = 14 + 3 * math.cos(a), 14 + 2 * math.sin(a)
        for y in range(-4, 5):
            for x in range(-4, 5):
                if x * x + y * y <= 17: p.set(mx + x, my + y, lerp((214, 220, 236), (90, 96, 128), (x + y + 5) / 10))
        p.set(mx - 1, my + 1, (150, 156, 180)); p.set(mx + 1, my - 1, (150, 156, 180))
        q = (t * 2) % 1
        if t < .5:
            for k in range(9): p.set(4 + q * 58 - k, 50 + q * 12 - k * .22, (255, 255, 255), max(0, (1 - k / 9) * math.sin(q * 3.14)))
        out.append(p)
    return out
def rainy(n=24):
    r = random.Random(5); far = [(x, r.randint(20, 34)) for x in range(0, 64, 7)]; near = [(0, 12, 26), (13, 10, 34), (24, 14, 22), (39, 11, 31), (51, 13, 25)]; rain = [(r.randint(0, 79), r.randint(0, 63), r.choice([2, 3]), r.choice([.3, .5])) for _ in range(46)]; lit = {(i, a, b): r.random() for i in range(5) for a in range(4) for b in range(9)}; out = []
    for f in range(n):
        t = f / n; p = Pic()
        for y in range(N): p.box(0, y, 64, 1, ramp([(14, 14, 40), (44, 28, 84), (120, 54, 110), (220, 112, 104)], y / 50))
        for x, h in far: p.box(x, 50 - h, 7, h, (38, 30, 74)); [p.set(x + 1 + i * 2, 52 - h + j * 4, (110, 90, 130)) for i in range(3) for j in range(h // 5) if (x + i * 3 + j * 5) % 4 == 0]
        for i, (x, w, h) in enumerate(near):
            top = 52 - h; p.box(x, top, w, h, (18, 16, 42)); p.box(x, top, w, 1, (60, 48, 96))
            for a in range((w - 2) // 3):
                for b in range((h - 3) // 4):
                    v = lit[(i, a % 4, b % 9)]; on = v < .5 or (v > .92 and math.sin(6.283 * (t + v * 9)) > 0); p.box(x + 2 + a * 3, top + 3 + b * 4, 2, 2, ((255, 204, 100) if v < .3 else (120, 214, 255) if v < .4 else (255, 150, 110)) if on else (34, 30, 66))
        p.box(17, 14, 1, 4, (70, 60, 100)); p.set(17, 13, (255, 60, 60) if f % 12 < 6 else (90, 20, 40)); glow = .75 + .25 * math.sin(6.283 * t * 2)
        p.box(41, 25, 7, 5, (40, 10, 40)); p.box(41, 25, 7, 1, lerp((90, 20, 70), (255, 70, 180), glow)); p.box(41, 29, 7, 1, lerp((90, 20, 70), (255, 70, 180), glow)); p.box(43, 27, 3, 1, lerp((20, 70, 90), (90, 240, 255), glow))
        for y in range(52, N):
            for x in range(N): m = p.p[max(0, 103 - y - (y - 52))][(x + int(round(math.sin(y * 1.7 + 6.283 * t)))) % 64]; p.p[y][x] = lerp(m, (14, 12, 36), .5)
        p.box(0, 52, 64, 1, (70, 58, 104))
        x = int(round(((t + .2) % 1) * 84 - 12)); p.art(x, 53, ['...rrrr....', '..rwwrwwr..', 'rrrrrrrrrry', 'rrkrrrrrkrr', '..k.....k..'], {'r': (226, 60, 70), 'w': (170, 220, 255), 'k': (10, 10, 16), 'y': (255, 240, 170)}); [p.set(x + 11 + k, 55 + k // 4, (255, 240, 170), .5 - k * .055) for k in range(8)]
        for x0, y0, sp, a in rain: y = (y0 + t * 64 * sp) % 64; xx = (x0 - y * .25) % 80; [p.set(xx + k * .25, y - k, (170, 200, 240), a * (1 - k * .22)) for k in range(4)]
        out.append(p)
    return out
if __name__ == '__main__':
    d = sys.argv[1]; os.makedirs(d, exist_ok=True)
    for name, fn, cs in (('fireplace', fireplace, 9), ('aquarium', aquarium, 11), ('deep-space', space, 11), ('rainy-city', rainy, 9)): save(os.path.join(d, name + '.gif'), fn(), cs)
