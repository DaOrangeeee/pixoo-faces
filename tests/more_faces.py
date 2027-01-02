"""Draws the useful faces (countdown, music, calendar and so on) against stand-ins on this PC. Usage: python tests/more_faces.py [start of a face's name] [--save]
A sheet of all pictures lands in build/faces-agent/more-<face>.png. --save also stores the style pictures and the previews the faces ship with (needs Pillow)."""
import base64, io, sys
import faces_test as ft
from faces_test import *
ft.BUILT = os.path.join(ROOT, 'build', 'faces-agent', 'more-faces' + str(os.getpid())); T0 = time.time()
NOW = '2026-12-28T18:42'
def draw(face, answer=None, now=NOW, wait=1.0, says='ok', pops=None, web=True, before=None, **sets):
    """The picture after the script has settled. says is what its last line must hold."""
    w = (Plain if getattr(answer, 'raw', False) or getattr(answer, '__qualname__', '').startswith('games.') else Web)(answer or (lambda p, q: {})); answer and setattr(answer, 'url', w.url) if hasattr(answer, '__dict__') else None; e = w.env() if web else {}
    if now: e['PIXOO_FACE_NOW'] = now
    if 'CAL' in sets: k = sets.pop('CAL'); e['CALENDAR_LINK'] = ics(*k) if isinstance(k, tuple) else k
    if 'BEGAN' in sets: e['PIXOO_FACE_BEGAN'] = sets.pop('BEGAN')
    for k in [k for k in sets if k.startswith('KEY_')]: e[k[4:]] = sets.pop(k)
    if before: e['_before'] = before
    f = Face(face, e, **sets)
    try:
        until('%s says %s, not %s' % (face, says, f.lines[-1:]), lambda: says in f.last(), 22); time.sleep(wait)
        if says == 'ok': assert all(l == 'ok' for l in f.lines), f.lines[-3:]
        assert len(set(__import__('PIL.Image').Image.open(io.BytesIO(open(f.out, 'rb').read())).convert('RGB').getdata())) > 2, 'nearly empty'
        if pops is not None: got = f.pops(); assert len(got) == pops, '%d pop-ups, not %d' % (len(got), pops); return open(got[0], 'rb').read() if got else open(f.out, 'rb').read()
        for _ in range(20):
            b = open(f.out, 'rb').read()
            if b[-8:-4] == b'IEND' or b[:3] == b'GIF' and b[-1:] == b';': return b
            time.sleep(.05)
        return b
    except Exception: print('  lines of', face, f.lines[-4:], flush=True); raise
    finally: f.end()

# ---------------- stand-ins ----------------
class Plain:
    """Like Web, for answers that are text or a picture."""
    def __init__(s, answer):
        class H(http.server.BaseHTTPRequestHandler):
            def log_message(h, *a): pass
            def do_GET(h): r = answer(urllib.parse.urlsplit(h.path).path, {}); b = base64.b64decode(cover()) if r == (200, 'PIC') else r.encode() if isinstance(r, str) else json.dumps(r).encode(); h.send_response(200); h.send_header('Content-Length', str(len(b))); h.end_headers(); h.wfile.write(b)
        s.h = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); s.h.daemon_threads = True; s.url = 'http://127.0.0.1:%d' % s.h.server_port; threading.Thread(target=s.h.serve_forever, daemon=True).start()
    def env(s): return {'PIXOO_FACE_TEST': s.url}
PLACES = {'Denver': (39.7, -105, -25200, '07:20', '16:43'), 'London': (51.5, -.1, 0, '08:06', '15:58'), 'Tokyo': (35.7, 139.7, 32400, '06:50', '16:34'), 'Sydney': (-33.9, 151.2, 39600, '05:46', '20:08'), 'Port Alder': (45, -120, -28800, '07:45', '16:30'), 'Llanfairpwllgwyngyll': (53.2, -4.2, 0, '08:27', '16:04')}
def cities(p, q):
    if 'search' in p: n = q['name'].split(',')[0]; return {'results': [{'name': n, 'latitude': PLACES[n][0], 'longitude': PLACES[n][1], 'country_code': 'US' if n in ('Denver', 'Port Alder') else 'XX'}]} if n in PLACES else {}
    v = min(PLACES.values(), key=lambda v: abs(v[0] - float(q['latitude'])) + abs(v[1] - float(q['longitude']))); return {'utc_offset_seconds': v[2], 'current': {'is_day': 1}, 'daily': {'sunrise': ['2026-12-28T' + v[3]], 'sunset': ['2026-12-28T' + v[4]]}}
def cover(kind=0):
    from PIL import Image, ImageDraw
    m = Image.new('RGB', (300, 300 if kind < 2 else 169)); d = ImageDraw.Draw(m)
    for y in range(m.height): t = y / m.height; d.line((0, y, 300, y), fill=((int(250 - 120 * t), int(120 - 80 * t), int(70 + 90 * t)) if kind != 1 else (int(20 + 30 * t), int(140 + 60 * t), int(150 - 20 * t))))
    d.ellipse((90, 50, 210, 170), fill=(255, 220, 120) if kind != 1 else (240, 250, 255)); [d.rectangle((0, 180 + i * 22, 300, 188 + i * 22), fill=(60, 20, 80)) for i in range(6)]; b = io.BytesIO(); m.save(b, 'PNG'); return base64.b64encode(b.getvalue()).decode()
def playing(title, artist, kind=0, on=True, part=.4): c = cover(kind) if kind is not None else None; return lambda p, q: {'title': title, 'artist': artist, 'on': on, 'part': part, 'cover': c}
class Pc:
    def __init__(s, seed=3, high=False): s.n = 0; s.r = random.Random(seed); s.high = high
    def __call__(s, p, q): s.n += 1; t = s.n; return {'cpu': 97 if s.high else 38 + 24 * math.sin(t / 5) + s.r.random() * 14, 'ram': 61 + t % 5, 'gpu': None if s.high else 48 + 30 * math.sin(t / 9 + 1) + s.r.random() * 8, 'net': 2.4e8 if s.high else abs(math.sin(t / 7)) * 4.2e6 + s.r.random() * 1e6}

# ---------------- what is drawn: (face, name of the style or '', how) ----------------
SHOW = [('countdown', 'newyear', dict(LOOK='newyear')), ('countdown', 'birthday', dict(LOOK='birthday', DATE='March 9', NAME='Mia')), ('countdown', 'trip', dict(LOOK='trip', DATE='2027-01-15', NAME='Beach week')), ('countdown', 'holiday', dict(LOOK='holiday', now='2026-12-03T10:20')), ('countdown', 'plain', dict(LOOK='plain', DATE='2027-06-14', NAME='Graduation')),
    ('now-playing', 'cover', dict(answer=playing('Paper Lanterns', 'The Night Ferry'))), ('now-playing', 'record', dict(answer=playing('Paper Lanterns', 'The Night Ferry'))), ('now-playing', 'words', dict(answer=playing('Paper Lanterns', 'The Night Ferry', 1))),
    ('pc-monitor', 'graphs', dict(answer=lambda: Pc(), wait=16)), ('pc-monitor', 'dials', dict(answer=lambda: Pc(5), wait=4)),
    ('pc-monitor', 'bars', dict(answer=lambda: Pc(8), wait=4))] + [('world-clock', s, dict(answer=cities, CITY1='Denver', CITY2='London', CITY3='Tokyo', **({'CITY4': 'Sydney'} if s != 'sky' else {}))) for s in ('sky', 'dials', 'board')] + [('reminders', s, dict(TEXT1='Take out the trash', DAYS1='1', TIME1='8:00 PM', TEXT2='Water the plants', DAYS2='3', TIME2='9:00 AM', TEXT3='Pay the rent', DAYS3='first', TIME3='12:00 PM')) for s in ('card', 'note', 'list')]
HARD = [('countdown', dict(now='2026-12-31T21:14')), ('countdown', dict(now='2026-12-31T23:51:20')), ('countdown', dict(now='2026-12-31T23:59:22')), ('countdown', dict(now='2027-01-01T00:20')), ('countdown', dict(LOOK='birthday', DATE='12/28', NAME='Grandma Josephine')), ('countdown', dict(LOOK='holiday', now='2026-12-25T09:00')), ('countdown', dict(LOOK='trip', DATE='2026-12-20', NAME='Trip')), ('countdown', dict(LOOK='plain', DATE='2031-01-01', NAME='An extraordinarily long name')), ('countdown', dict(LOOK='trip', DATE='soonish', says='not understood')), ('countdown', dict(LOOK='trip', says='Type the date')), ('countdown', dict(LOOK='birthday', DATE='Dec 29 7 PM', NAME='Bo')),
    ('now-playing', dict(answer=lambda p, q: {})), ('now-playing', dict(answer=playing('An unusually long song title that never seems to end (Live at the Harbor, 2019)', 'Somebody & The Others feat. A Whole Orchestra', 2))), ('now-playing', dict(answer=playing('夜に駆ける', '音楽の人', 1), STYLE='words')), ('now-playing', dict(answer=playing('No picture', '', None, False), STYLE='record')), ('now-playing', dict(answer=playing('No picture', 'Nobody', None))), ('now-playing', dict(answer=playing('An unusually long song title that never seems to end (Live at the Harbor, 2019)', 'Somebody & The Others feat. A Whole Orchestra', 1), STYLE='words')),
    ('pc-monitor', dict(answer=lambda: Pc(1, True), wait=3)), ('pc-monitor', dict(answer=lambda: Pc(1, True), wait=2, STYLE='dials')),
    ('pc-monitor', dict(answer=lambda: Pc(1, True), wait=2, STYLE='bars')), ('world-clock', dict(answer=cities, CITY1='Denver', STYLE='dials')), ('world-clock', dict(answer=cities, CITY1='Denver', CITY2='Tokyo', STYLE='dials')), ('world-clock', dict(answer=cities, CITY1='Llanfairpwllgwyngyll', STYLE='board')), ('reminders', dict(TEXT1='Pay the rent for the apartment downtown', DAYS1='every', TIME1='6:30 PM', STYLE='note')),
    ('world-clock', dict(answer=cities, CITY1='Denver')), ('world-clock', dict(answer=cities, CITY1='Tokyo', CITY2='Llanfairpwllgwyngyll')), ('world-clock', dict(answer=cities, CITY1='Denver', CITY2='London', CITY3='Tokyo', CITY4='Sydney')), ('world-clock', dict(answer=cities, CITY1='Nowhere at all', says='No city named')), ('world-clock', dict(says='Type one')),
    ('reminders', dict(TEXT1='Water the plants', DAYS1='3', TIME1='9:00 AM', TEXT2='Take your pills', DAYS2='every', TIME2='6:30 PM')), ('reminders', dict(TEXT1='Pay the rent for the apartment downtown', DAYS1='first', TIME1='12:00 PM')), ('reminders', dict(TEXT1='Call mom', DAYS1='every', TIME1='6:43 PM', now='2026-12-28T18:42:57', wait=5, pops=1)), ('reminders', dict(TEXT1='Gym', DAYS1='weekends', TIME1='late', says='not understood')), ('reminders', dict(TEXT1='Walk the dog', DAYS1='weekdays', TIME1='7:15 AM')), ('reminders', dict(says='Type your first')), ('reminders', dict(TEXT1='Movie night', DAYS1='5', TIME1='20'))]
for more in ('more_faces2.py', 'more_faces3.py', 'more_faces4.py', 'more_faces5.py'): exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), more), encoding='utf-8').read())

def main():
    want = next((a for a in sys.argv[1:] if a[0] != '-'), ''); ft.BUILT = os.environ.get('MORE_BUILT') or ft.BUILT; os.environ.get('MORE_BUILT') or build(ft.BUILT); jobs = [(f, dict(k, **({('LOOK' if f == 'countdown' else 'STYLE'): s} if s else {}))) for f, s, k in SHOW] + list(HARD); names = [(f, s) for f, s, _ in SHOW] + [(f, None) for f, _ in HARD]; pick = [i for i in range(len(jobs)) if jobs[i][0].startswith(want)]; out = {}; limit = threading.Semaphore(int(os.environ.get('JOBS', 10))); bad = []
    def one(i):
        with limit:
            f, k = jobs[i]; k = dict(k); a = k.pop('answer', None)
            if a is not None and a.__name__ == '<lambda>' and a.__code__.co_argcount == 0: a = a()
            try: out[i] = k['run']() if 'run' in k else draw(f, a, **k)
            except Exception as e: bad.append(i); print('FAIL', f, {x: y for x, y in k.items()}, type(e).__name__, e, flush=True)
    ts = [threading.Thread(target=one, args=(i,)) for i in pick]; [t.start() for t in ts]; [t.join() for t in ts]
    try: from PIL import Image
    except ImportError: Image = None
    if Image and pick:
        c = 8; s = Image.new('RGB', (c * 200, -(-len(pick) // c) * 200), (70, 70, 75))
        for n, i in enumerate(pick):
            if i in out: s.paste(Image.open(io.BytesIO(out[i])).convert('RGB').resize((192, 192), 0), (n % c * 200 + 4, n // c * 200 + 4))
        s.save(os.path.join(ROOT, 'build', 'faces-agent', 'more%s.png' % ('-' + want if want else '')))
    if '--save' in sys.argv and not bad:
        for face in {names[i][0] for i in pick if i < len(SHOW)}:
            mine = [i for i in pick if i < len(SHOW) and names[i][0] == face]; d = os.path.join(ROOT, 'faces', face); pics = [Image.open(io.BytesIO(out[i])).convert('RGB').quantize(255, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) for i in mine]
            for i in mine:
                if names[i][1]: os.makedirs(d + '/styles', exist_ok=True); Image.open(io.BytesIO(out[i])).convert('RGB').save('%s/styles/%s.png' % (d, names[i][1]))
            pics[0].save(d + '/preview.gif', save_all=True, append_images=pics[1:], duration=2200, loop=0, disposal=1)
        print('saved')
    print('PASS', len(out), 'pictures of', len(pick), 'in %d s' % (time.time() - T0)); print('ALL PASSED' if not bad else '%d FAILED' % len(bad), flush=True); os.environ.get('MORE_BUILT') or shutil.rmtree(ft.BUILT, ignore_errors=True); os._exit(len(bad))
if __name__ == '__main__': main()
