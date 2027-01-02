"""Draws the animated scenes of the gallery and writes them as GIFs. Needs numpy and Pillow.
Usage: python tools/make-scenes.py faces/art [names] [--look]      (--look draws only three pictures of each)
Every loop is seamless: t goes from 0 to 1 and everything that moves is back where it began."""
import importlib.util, json, os, sys; sys.dont_write_bytecode = True
from concurrent.futures import ProcessPoolExecutor
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'scenes'))
import numpy as np
from PIL import Image
import kit
for m in ('cosmos', 'space', 'night', 'cozy', 'arcade'):
    if os.path.exists(os.path.join(HERE, 'scenes', m + '.py')): importlib.import_module(m)
def write(path, frames, cs):
    """One color table for the whole loop, so colors never flicker. Written by hand to keep every frame complete."""
    spec = importlib.util.spec_from_file_location('art', os.path.join(HERE, 'make-art.py')); lzw = importlib.util.module_from_spec(spec); spec.loader.exec_module(lzw); import struct
    a = np.concatenate([(np.clip(f, 0, 1) * 255 + .5).astype(np.uint8) for f in frames]); p = Image.fromarray(a).quantize(256, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE); pal = (p.getpalette() + [0] * 768)[:768]; ix = np.asarray(p).reshape(len(frames), -1)
    o = b'GIF89a' + struct.pack('<HHBBB', 64, 64, 0xF7, 0, 0) + bytes(pal) + b'\x21\xFF\x0BNETSCAPE2.0\x03\x01\0\0\0'
    for f in ix:
        d = lzw.lzw(f.tolist(), 8); o += b'\x21\xF9\x04\x04' + struct.pack('<H', cs) + b'\0\0\x2C' + struct.pack('<HHHHB', 0, 0, 64, 64, 0) + b'\x08' + b''.join(bytes([len(d[i:i + 255])]) + d[i:i + 255] for i in range(0, len(d), 255)) + b'\0'
    open(path, 'wb').write(o + b'\x3B'); return len(o)
# how strongly the last step brings out small and large detail
HOW = {**{n: (0, 0, 1, 0) for n in ('falling-blocks', 'snake-game', 'maze-chase', 'brick-breaker', 'pipes', 'bouncing-smile', 'neon-ribbons', 'code-rain')}, 'campfire': (.4, .15, 1.12), 'firefly-forest': (.35, .1, 1.12), 'night-train': (.35, .1, 1.1), 'lighthouse': (.4, .12, 1.12), 'window-cat': (.3, .08, 1.08), 'snowy-cabin': (.35, .1, 1.08), 'night-drive': (.35, .1, 1.15), 'noodle-bar': (.35, .1, 1.12), 'earth': (.9, .3, 1.15), 'aurora': (.7, .4, 1.2), 'gas-giant': (.8, .25, 1.2), 'rocket': (.35, .12, 1.12), 'astronaut': (.35, .12, 1.12), 'mars-base': (.35, .15, 1.1), 'warp-speed': (.3, .1, 1.2), 'solar-system': (.45, .15, 1.15), 'moonrise': (.6, .2, 1.1)}
def some(job):
    """Draws a few frames of one scene."""
    name, which, n = job; draw = next(a for a in kit.ALL if a[0] == name)[5](); return [kit.crisp(np.clip(draw(f / n), 0, 1), *HOW.get(name, (.55, .25))).astype(np.float32) for f in which]
def finish(job):
    to, name, fr, cs = job; size = write(os.path.join(to, name + '.gif'), fr, cs); steps = [np.abs(fr[i] - fr[i - 1]).mean() for i in range(len(fr))]
    return '%-16s %d frames %4d KB  %s' % (name, len(fr), size // 1024, 'LOOP JUMPS' if steps[0] > 1.6 * max(steps[1:]) else 'loop ok')
if __name__ == '__main__':
    look = '--look' in sys.argv; args = [a for a in sys.argv[1:] if a[0] != '-']; to = args[0]; os.makedirs(to, exist_ok=True); want = [a for a in kit.ALL if not args[1:] or a[0] in args[1:]]
    with ProcessPoolExecutor(int(os.environ.get("JOBS", 12))) as ex:
        parts = {}; wait = {}
        for a in want:
            fs = [0, int(a[3] * .27), int(a[3] * .6)] if look else list(range(a[3])); size = 3 if look else 10; parts[a[0]] = [ex.submit(some, (a[0], fs[i:i + size], a[3])) for i in range(0, len(fs), size)]
        for a in want: wait[a[0]] = ex.submit(finish, (to, a[0], [f for p in parts[a[0]] for f in p.result()], a[4])); not look and print(wait[a[0]].result(), flush=True)
        [w.result() for w in wait.values()]
    j = os.path.join(to, 'art.json')
    if os.path.exists(j) and not look:
        d = json.load(open(j, encoding='utf-8')); d.update({a[0]: {'name': a[1], 'description': a[2]} for a in want}); open(j, 'w', encoding='utf-8', newline='\n').write(json.dumps(dict(sorted(d.items())), indent=2, ensure_ascii=False) + '\n')
