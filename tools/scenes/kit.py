"""Drawing tools for the animated scenes. Colors are numbers from 0 to 1, places are in Pixoo pixels, and t runs from 0 to 1 over one loop."""
import numpy as np
N = 64; TAU = 2 * np.pi; ALL = []
def scene(name, title, about, frames=40, cs=9):
    """Registers a scene. The function prepares what stays the same and returns another that draws the picture at t."""
    def keep(fn): ALL.append((name, title, about, frames, cs, fn)); return fn
    return keep
def grid(s=3): c = (np.arange(N * s) + .5) / s; return np.meshgrid(c, c)
def down(a, s=3): return a.reshape(N, s, N, s, -1).mean((1, 3))
def hexc(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255 if isinstance(h, str) else np.asarray(h, float)
def step(a, b, x): v = np.clip((x - a) / (b - a), 0, 1); return v * v * (3 - 2 * v)
def ramp(v, *stops):
    """Color along (place, color) stops."""
    v = np.asarray(v, float); at = [p for p, _ in stops]; cs = np.array([hexc(c) for _, c in stops]); return np.stack([np.interp(v, at, cs[:, k]) for k in range(3)], -1)
def sky(s, *stops): return ramp(grid(s)[1] / N, *stops)
def over(img, c, m): m = np.clip(m, 0, 1)[..., None]; img += (hexc(c) - img) * m; return img
def add(img, c, m): img += hexc(c) * np.asarray(m)[..., None]; return img
def edge(d, s=3): return np.clip(.5 - d * s, 0, 1)      # how much of a small pixel is inside a shape, d is the distance to its border
def circle(X, Y, x, y, r): return np.hypot(X - x, Y - y) - r
def oval(X, Y, x, y, a, b): return (np.hypot((X - x) / a, (Y - y) / b) - 1) * min(a, b)
def rect(X, Y, x, y, w, h, r=0): qx = np.abs(X - x - w / 2) - w / 2 + r; qy = np.abs(Y - y - h / 2) - h / 2 + r; return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def bone(X, Y, x0, y0, x1, y1, r0, r1=None):
    """A thick line with round ends."""
    r1 = r0 if r1 is None else r1; dx, dy = x1 - x0, y1 - y0; h = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1); return np.hypot(X - x0 - h * dx, Y - y0 - h * dy) - (r0 + (r1 - r0) * h)
def shape(X, Y, pts):
    """The distance to a shape with straight sides."""
    d = np.full(X.shape, 1e9); inside = np.zeros(X.shape, bool)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        dx, dy = x1 - x0, y1 - y0; h = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1); d = np.minimum(d, np.hypot(X - x0 - h * dx, Y - y0 - h * dy))
        if y0 != y1: inside ^= ((y0 > Y) != (y1 > Y)) & (X < (x1 - x0) * (Y - y0) / (y1 - y0) + x0)
    return np.where(inside, -d, d)
def glow(img, X, Y, x, y, r, c, a=1): return add(img, c, a * np.exp(-((X - x) ** 2 + (Y - y) ** 2) / (r * r)))
def noise(x, y, z=0., seed=0, px=0, py=0, pz=0):
    """Smooth random hills from 0 to 1. With a period (px, py, pz) they repeat, so a loop closes."""
    T = np.random.default_rng(seed + 99).random(8192); x, y, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float)); i = [np.floor(v).astype(np.int64) for v in (x, y, z)]; f = [v - k for v, k in zip((x, y, z), i)]; f = [v * v * (3 - 2 * v) for v in f]
    def at(a, b, c):
        k = [i[0] + a, i[1] + b, i[2] + c]; k = [np.mod(v, p) if p else v for v, p in zip(k, (px, py, pz))]; return T[(k[0] * 73856093 ^ k[1] * 19349663 ^ k[2] * 83492791) & 8191]
    r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): r = r + at(a, b, c) * (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
    return r
def fbm(x, y, z=0., octaves=4, seed=0, px=0, py=0, pz=0):
    r = total = 0; a = 1.
    for o in range(octaves): k = 2 ** o; r = r + a * noise(np.asarray(x) * k, np.asarray(y) * k, z, seed + o, px * k, py * k, pz); total += a; a *= .5
    return r / total
def art(img, x, y, rows, pal, flip=False, a=1.):
    """Pixel art from letters, onto the finished 64 x 64 picture."""
    x, y = int(round(x)), int(round(y))
    for j, r in enumerate(rows):
        for i, ch in enumerate(r[::-1] if flip else r):
            if ch in pal and 0 <= x + i < N and 0 <= y + j < N: img[y + j, x + i] += (hexc(pal[ch]) - img[y + j, x + i]) * a
def dot(img, x, y, c, a=1.):
    """One soft point of light between the pixels."""
    x, y = x - .5, y - .5; i, j = int(np.floor(x)), int(np.floor(y)); fx, fy = x - i, y - j
    for dx, wx in ((0, 1 - fx), (1, fx)):
        for dy, wy in ((0, 1 - fy), (1, fy)):
            if 0 <= i + dx < N and 0 <= j + dy < N: img[j + dy, i + dx] += hexc(c) * a * wx * wy
class Stars:
    """Stars that twinkle in their own time. A few big ones get small rays."""
    def __init__(s, seed, n, bottom=64, big=3):
        r = np.random.default_rng(seed); tint = ['ffffff', 'cfe0ff', 'ffe9cf', 'bcd2ff']; s.all = [(int(r.integers(0, 64)), int(r.integers(0, bottom)), hexc(tint[r.integers(0, 4)]), .18 + .75 * r.random() ** 2.2, r.random(), int(r.integers(1, 4)), k < big) for k in range(n)]
    def draw(s, img, t, a=1., hide=None):
        for x, y, c, b, ph, sp, big in s.all:
            v = a * (1 if hide is None else 1 - hide[y, x])
            if v <= 0: continue
            q = v * (max(b, .8) if big else b) * (.68 + .32 * np.sin(TAU * (t * sp + ph))); img[y, x] += c * q
            if big:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < N and 0 <= y + dy < N: img[y + dy, x + dx] += c * q * .28
def pine(img, X, Y, x, base, h, c, s=3, light=None, side=-1):
    """A fir tree with branches in steps."""
    m = np.zeros(X.shape); steps = max(3, int(h / 3.2)); w = h * .3
    for k in range(steps):
        top = base - h + k * h * .86 / steps; bot = top + h * 1.25 / steps + .6; half = w * (k + 1.35) / steps; v = np.clip((Y - top) / (bot - top), 0, 1); m = np.maximum(m, edge(np.maximum(np.abs(X - x) - half * v, np.maximum(top - Y, Y - bot)), s))
    m = np.maximum(m, edge(rect(X, Y, x - .5, base - h * .16, 1, h * .16), s)); over(img, c, m)
    if light is not None: over(img, light, m * step(0, w * .5, (X - x) * side) * .55)
    return m
def wrap(v, n): return np.mod(v, n)
def soften(a, r):
    k = np.arange(-int(3 * r) - 1, int(3 * r) + 2); w = np.exp(-(k / r) ** 2 / 2); w /= w.sum(); p = len(k) // 2
    for ax in (0, 1): b = np.pad(a, [(p, p) if i == ax else (0, 0) for i in range(a.ndim)], mode='edge'); a = sum(w[i] * np.take(b, np.arange(i, i + a.shape[ax]), axis=ax) for i in range(len(k)))
    return a
def crisp(o, fine=.55, wide=.25, sat=1.15, floor=.03):
    """The last step for every scene: with only 64 x 64 dots, neighbors have to differ clearly or the picture looks blurry."""
    l = o.max(-1, keepdims=True); d = fine * (l - soften(l, .8)) + wide * (l - soften(l, 3.2)); o = o * np.clip(1 + d / (l + .06), .15, 2.2); o = np.clip((o - floor) / (1 - floor), 0, None); g = o.mean(-1, keepdims=True); return np.clip(g + (o - g) * sat, 0, 1)
