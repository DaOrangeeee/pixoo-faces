"""Draws every style of every live face against the stand-ins of faces_test.py. Usage: python tests/face_styles.py [start of a face's name] [--save]
A sheet of all pictures lands in build/faces-agent/styles.png. --save also stores the style pictures and the moving previews the faces ship with (needs Pillow)."""
import io, sys
import faces_test as ft
from faces_test import *
ft.BUILT = os.path.join(ROOT, 'build', 'faces-agent', 'style-faces')
def png(f): return open(f.out, 'rb').read()
def good(f, what):
    # a mistake in the drawing is caught by the script itself, so it would only show as a problem line
    assert f.lines and all(l == 'ok' for l in f.lines), '%s said %s' % (what, f.lines[-3:]); assert lit(f.out, 0, 0, 64, 64) > 150, what + ' is nearly empty'

# ---------------- what each face shows in its style pictures ----------------
REAL = {'nfl': ('KC', 'Kansas City Chiefs', 24, 'BUF', 'Buffalo Bills', 21, 4, '2:36'), 'nba': ('BOS', 'Boston Celtics', 98, 'LAL', 'Los Angeles Lakers', 95, 4, '1:12'), 'mlb': ('NYY', 'New York Yankees', 4, 'LAD', 'Los Angeles Dodgers', 3, 7, 'Bot 7th'), 'nhl': ('TOR', 'Toronto Maple Leafs', 2, 'BOS', 'Boston Bruins', 3, 3, '8:41'),
    'college-football': ('OSU', 'Ohio State Buckeyes', 21, 'MICH', 'Michigan Wolverines', 17, 3, '6:20'), 'college-basketball': ('DUKE', 'Duke Blue Devils', 71, 'UNC', 'North Carolina Tar Heels', 68, 2, '4:05'), 'womens-college-basketball': ('SC', 'South Carolina Gamecocks', 64, 'CONN', 'UConn Huskies', 66, 4, '3:17')}
def real(face):
    a, an, x, b, bn, y, period, clock = REAL[face]; ids = {t['label']: t['value'] for t in json.load(open(os.path.join(ROOT, 'faces', face, 'teams.json'), encoding='utf-8'))}; colors = json.load(open(os.path.join(ROOT, 'faces', face, 'colors.json')))
    for k, n in ((a, an), (b, bn)): c = colors[ids[n]].split(' ') + ['']; T[face + k] = (ids[n], n, c[0], c[1])
    g = game(1, -1, face + a, face + b, x, y, 'in', period, clock, detail=clock if face == 'mlb' else '')
    for c, k in zip(g['competitions'][0]['competitors'], (b, a)): c['team']['abbreviation'] = k
    return g
MORE = {'nfl': ('DAL PHI', 'SF SEA'), 'nba': ('NY PHI', 'DAL GS'), 'mlb': ('CHC STL', 'BOS TB'), 'nhl': ('NYR PIT', 'COL VGK'), 'college-football': ('TEX OU', 'UGA ALA'), 'college-basketball': ('KU UK', 'UCLA ARIZ'), 'womens-college-basketball': ('LSU IOWA', 'TEX UCLA')}
COLOR = dict(zip('DAL PHI SF SEA NY GS CHC STL BOS TB NYR PIT COL VGK TEX OU UGA ALA KU UK UCLA ARIZ LSU IOWA'.split(), '003594 004c54 aa0000 69be28 f58426 1d428a 0e3386 c41e3a bd3039 092c5c 0038a8 fcb514 6f263d b4975a bf5700 841617 ba0c2f 9e1b32 0051ba 0033a0 2774ae ab0520 461d7c ffcd00'.split()))
def more(face):
    r = []
    for n, pair in enumerate(MORE[face]):
        for k in pair.split(): T[face + k] = (str(900 + len(T)), k, COLOR[k], '')
        g = game(2 + n, 3 + 2 * n, *[face + k for k in pair.split()])
        for c, k in zip(g['competitions'][0]['competitors'], reversed(pair.split())): c['team']['abbreviation'] = k
        r.append(g)
    return r
def sport(face, style, games, **k):
    w = Espn(); w.today = games; f = sports(face, w, STYLE=style, POPUPS='none', **k)
    try: until(face + ' ' + style, lambda: f.lines); good(f, face + ' ' + style); return png(f)
    finally: f.end()
CHAT = [('PixelPia', 'hello from the couch!', '#1E90FF'), ('Tomo', 'that jump was so close', '#FF7F50'), ('greenleaf', 'one more try, you got this', '#3CD070')]
def twitch(style, lines, wait=2.6):
    d = Twitch(); f = Face('twitch', d.env, CHANNEL='mossytrail', STYLE=style)
    try: until('twitch ' + style, lambda: f.last() == 'ok'); d.send(*[d.line(*m) for m in lines]); time.sleep(wait); good(f, 'twitch ' + style); return png(f)
    finally: f.end()
def discord(style):
    d = Discord(); f = start(d, STYLE=style, POPUPS='none')
    try:
        until('discord ' + style, lambda: f.last() == 'ok')
        for m in (('Mia', 'anyone up for the depths tonight?'), ('Kay', 'yes! give me 10 min'), ('Robin', 'Movie night is on! Who brings snacks?')): d.event('MESSAGE_CREATE', msg(*m))
        time.sleep(2.5); good(f, 'discord ' + style); return png(f)
    finally: f.end()
def youtube(style):
    w = Tube(); w.say('Sal', 'hello from Norway!', 600); w.say('MapleMoth', 'good morning from the lake', 30); w.say('Juno', 'what is this song called?', 10); f = tube(w, STYLE=style, POPUPS='none')
    try: until('youtube ' + style, lambda: f.last() == 'ok'); time.sleep(2); good(f, 'youtube ' + style); return png(f)
    finally: f.end()
def clock(style, now='2026-06-13T10:09', **k):
    f = Face('clock', {'PIXOO_FACE_NOW': now}, **dict({'STYLE': style, 'HOURS': '12', 'DATE': '1'}, **k)); f.p.wait(45); until('clock ' + style, lambda: f.lines, 3); good(f, 'clock %s %s' % (style, now)); b = png(f); f.end(); return b
def sky(style, code=2, day=1, now=71.6, units='f', **k):
    w = Sky(); w.code, w.day, w.now = code, day, now; w.hi[0] = now + 6; w.lo[0] = now - 9; f = Face('weather', w.env(), **dict({'CITY': 'Port Alder', 'UNITS': units, 'STYLE': style}, **k))
    try: until('weather ' + style, lambda: f.lines); good(f, 'weather %s %s' % (style, code)); return png(f)
    finally: f.end()
def blocks(style, on=24, most=50, up=True, title='Skyhollow Isles', history=True):
    m = Mine(); m.on, m.max = on, most; m.icon = 'data:image/png;base64,' + base64.b64encode(png64()).decode(); slot = int(time.time() // 720); r = random.Random(4)
    seen = ';'.join('%d %d' % (slot - i, max(0, int(20 + 17 * math.sin(i / 8) + r.random() * 5))) for i in range(58, 0, -1)) if history else ''
    f = Face('minecraft-server', {'PIXOO_FACE_TEST': '1', '_before': lambda d: json.dump({'server': '127.0.0.1:%d' % m.port, 'seen': seen}, open(os.path.join(d, 'history.json'), 'w'))}, SERVER='127.0.0.1:%d' % m.port, STYLE=style, TITLE=title)
    try:
        until('minecraft ' + style, lambda: f.last() == 'ok'); good(f, 'minecraft ' + style)
        if not up: m.up = False; until('down', lambda: 'does not answer' in f.last()); time.sleep(1.2); assert lit(f.out, 4, 10, 56, 20) > 60
        return png(f)
    finally: f.end()

# ---------------- hard cases: long names, big numbers, odd states ----------------
WIDE = [game(1, -1, 'MTNW', 'WAVE', 101, 128, 'in', 6, '12:45', ranks=(25, 24))]
HARD = [('nfl', s, lambda s=s, g=g, face=face: sport(face, s, g)) for s in ('colors', 'stadium', 'field') for face, g in (('college-basketball', WIDE), ('college-basketball', [game(1, 30, 'MTNW', 'OWL', ranks=(25, 4))]), ('nba', [game(1, 200, 'ICE', 'BLK', tba=True)]), ('mlb', [game(1, -2, 'BLK', 'BAY', 2, 2, 'in', 4, detail='Rain Delay', name='STATUS_RAIN_DELAY')]), ('nhl', [game(1, -30, 'RVR', 'OAK', 1, 2, period=5, detail='Final/SO')]), ('nfl', [game(6, -2, 'FOX', 'ICE', 0, 0, 'post', name='STATUS_POSTPONED')]), ('nfl', []))]
LONG = [CHAT[0], ('Extraordinarily_Long_Name', 'this message is really very long and should be cut off politely with two dots at the end, we think so because it never ends', '#FFD700')]
OTHER = CHAT[:2] + [('\u7530\u4e2d', '\u3053\u3093\u306b\u3061\u306f\u3001\u5143\u6c17\u3067\u3059\u304b', '#FF69B4')]
HARD += [('twitch', s, lambda s=s, m=m: twitch(s, m)) for s in ('bubbles', 'big', 'terminal') for m in (LONG, OTHER, [('Bo', 'gg', '#000000')], [('A' * 25, 'W' * 300, '#0000FF')] * 9)]
HARD += [('clock', s, lambda s=s, t=t, k=k: clock(s, t, **k)) for s in ('stacked', 'flip', 'round', 'landscape', 'words') for t, k in (('2026-09-30T00:00', {'HOURS': '24', 'THEME': 'ocean'}), ('2026-11-28T12:58', {'DATE': '0', 'THEME': 'night'}), ('2026-05-01T23:33', {'HOURS': '24', 'DATE': '0', 'THEME': 'white'}), ('2026-09-30T05:36', {'THEME': 'forest'}))]
HARD += [('weather', 'scene', lambda c=c, d=d, n=n: sky('scene', c, d, n)) for c, d, n in ((0, 0, 61), (2, 0, 48), (3, 1, 55), (3, 0, 104), (61, 1, 52), (61, 0, 0.4), (73, 1, 24), (73, 0, -22.4), (95, 1, 71), (45, 1, 44), (45, 0, -0.3), (66, 1, 31))] + [('weather', s, lambda s=s, n=n, u=u: sky(s, 61, 1, n, u)) for s in ('hours', 'simple') for n, u in ((104, 'f'), (-22.4, 'f'), (-31, 'c'), (0, 'c'))]
HARD += [('minecraft-server', s, lambda s=s, k=k: blocks(s, **k)) for s in ('world', 'hearts') for k in ({'on': 0}, {'on': 28133, 'most': 200000, 'title': 'Big'}, {'on': 3, 'most': 0, 'title': ''}, {'up': False}, {'on': 128, 'title': 'An extraordinarily long server name'})]

def style_pages():
    """One game at a time: pages through the games, and one team shows its last and next games."""
    w = Espn(); w.today = many(); f = sports('nfl', w, STYLE='colors', POPUPS='none'); until('ok', lambda: f.last() == 'ok'); seen = set(); t = time.time()
    while time.time() - t < 16 and len(seen) < 7: b = png(f); seen |= {b} if b[-8:] == b'IEND\xaeB`\x82' else set(); time.sleep(.1)
    assert len(seen) == 7, len(seen); good(f, 'pages'); w.today = many()[:1]; time.sleep(4); good(f, 'fewer games than before'); f.end()
    w = Espn(); w.schedule = [game(9, -72, 'WAVE', 'RVR', 66, 91, objects=True), game(20, 50, 'RVR', 'WAVE'), game(21, 98, 'MTNW', 'RVR')]; f = sports('nba', w, TEAM=T['RVR'][0], STYLE='field', POPUPS='none'); until('ok', lambda: f.last() == 'ok'); seen = set(); t = time.time()
    while time.time() - t < 12 and len(seen) < 3: b = png(f); seen |= {b} if b[-8:] == b'IEND\xaeB`\x82' else set(); time.sleep(.1)
    assert len(seen) == 3, len(seen); good(f, 'team pages'); w.schedule = []; time.sleep(4); good(f, 'team without games'); f.end(); ok('one game at a time: turns the pages, also for one team')

def shown():
    r = []
    for face in ('clock', 'weather', 'minecraft-server', 'twitch', 'youtube', 'discord') + tuple(REAL):
        for o in next(s for s in json.load(open(os.path.join(ROOT, 'faces', face, 'face.json'), encoding='utf-8'))['settings'] if s['name'] == 'STYLE')['options']:
            v = o['value']; draw = {'clock': lambda v=v: clock(v, '2026-06-13T18:42' if v == 'landscape' else '2026-06-13T10:09'), 'weather': lambda v=v: sky(v), 'minecraft-server': lambda v=v: blocks(v), 'twitch': lambda v=v: twitch(v, CHAT), 'youtube': lambda v=v: youtube(v), 'discord': lambda v=v: discord(v)}.get(face)
            if not draw: draw = (lambda f=face, v=v: sport(f, v, [real(f)] + (more(f) if v == 'list' else [])))
            r.append((face, v, draw))
    return r
def styles_main():
    want = next((a for a in sys.argv[1:] if a[0] != '-'), ''); build(ft.BUILT); jobs = [j for j in shown() + HARD if j[0].startswith(want)]; n = sum(1 for j in shown() if j[0].startswith(want)); out = [None] * len(jobs); limit = threading.Semaphore(8)
    def one(i):
        with limit:
            try: out[i] = jobs[i][2]()
            except Exception as e: ft.bad += 1; print('FAIL', *jobs[i][:2], type(e).__name__, e, flush=True)
    ts = [threading.Thread(target=one, args=(i,)) for i in range(len(jobs))]; [t.start() for t in ts]; [t.join() for t in ts]
    if 'nfl'.startswith(want): run(style_pages)
    print('PASS', sum(1 for b in out if b), 'pictures of', len(jobs))
    try: from PIL import Image
    except ImportError: Image = None
    if Image:
        c = 12; k = 2; s = Image.new('RGB', (c * (64 * k + 6), -(-len(out) // c) * (64 * k + 6)), (70, 70, 75))
        for i, b in enumerate(out):
            if b: s.paste(Image.open(io.BytesIO(b)).convert('RGB').resize((64 * k, 64 * k), 0), (i % c * (64 * k + 6) + 3, i // c * (64 * k + 6) + 3))
        s.save(os.path.join(ROOT, 'build', 'faces-agent', 'styles.png'))
    if '--save' in sys.argv and not ft.bad:
        for face in {j[0] for j in jobs[:n]}:
            d = os.path.join(ROOT, 'faces', face, 'styles'); os.makedirs(d, exist_ok=True); pics = [Image.open(io.BytesIO(out[i])).convert('RGB') for i in range(n) if jobs[i][0] == face]
            for i in range(n):
                if jobs[i][0] == face: open(os.path.join(d, jobs[i][1] + '.png'), 'wb').write(out[i])
            pics = [p.quantize(255, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) for p in pics]; pics[0].save(os.path.join(ROOT, 'faces', face, 'preview.gif'), save_all=True, append_images=pics[1:], duration=2200, loop=0, disposal=1)
        print('saved')
    print('ALL PASSED' if not ft.bad else '%d FAILED' % ft.bad); sys.exit(ft.bad)
if __name__ == '__main__': styles_main()
