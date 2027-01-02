# stand-ins for the fourth group of faces, read by more_faces.py
def outside(code=1, cover=30, temp=61):
    def answer(p, q):
        if 'search' in p: return cities(p, q)
        r = cities(p, q); r['current'] = {'temperature_2m': temp, 'weather_code': code, 'cloud_cover': cover}; return r
    return answer
def warm(p, q):
    if 'search' in p: return cities(p, q)
    a, b = (datetime(2026, 1, 1), datetime(2026, 12, 25)) if 'archive' in p else (datetime(2026, 12, 21), datetime(2026, 12, 28)); n = (b - a).days + 1; d = [datetime.fromordinal(a.toordinal() + i) for i in range(n)]; r = random.Random(6)
    return {'daily': {'time': [x.strftime('%Y-%m-%d') for x in d], 'temperature_2m_mean': [round(10 - 15 * math.cos((x.timetuple().tm_yday - 20) / 58.1) + r.uniform(-5, 5), 1) for x in d]}}
THINGS = {'light.kitchen': ('Kitchen', 'on', {}), 'light.bedroom': ('Bedroom', 'off', {}), 'binary_sensor.front': ('Front', 'on', {'device_class': 'door'}), 'sensor.office': ('Office', '21.4', {'unit_of_measurement': '\u00b0C', 'device_class': 'temperature'}), 'lock.garage': ('Garage', 'locked', {}), 'sensor.power': ('Power', '412.7', {'unit_of_measurement': 'W'}), 'climate.hall': ('Hall', 'heat', {'current_temperature': 70}), 'sensor.gone': ('Gone', 'unavailable', {})}
def rooms(p, q): k = p.split('/')[-1]; return {'state': THINGS[k][1], 'attributes': dict(THINGS[k][2], friendly_name=THINGS[k][0])} if k in THINGS else (404, {})
SIX = {'THING%d' % i: k for i, k in enumerate(list(THINGS)[:6], 1)}; HA = dict(ADDRESS='homeassistant.local', KEY_HOME_ACCESS='test')
def moods(*days):
    """Writes earlier days before the face starts."""
    return lambda f: open(os.path.join(os.path.dirname(f), 'year.txt'), 'w').write('\n'.join(days))
def year_of_moods(): r = random.Random(2); return ['%s %s' % (datetime.fromordinal(datetime(2026, 1, 1).toordinal() + i).strftime('%Y-%m-%d'), r.choices(['great', 'good', 'okay', 'low', 'bad'], [3, 6, 4, 2, 1])[0]) for i in range(361)]
def club(posts=1, code=200):
    from PIL import Image
    a = []; src = Image.open(os.path.join(ROOT, 'faces', 'art', 'night-train.gif')); b = open(src.filename, 'rb').read()
    class H(http.server.BaseHTTPRequestHandler):
        def log_message(h, *a): pass
        def say(h, c, b, t='application/json'): h.send_response(c); h.send_header('Content-Type', t); h.send_header('Content-Length', str(len(b))); h.end_headers(); h.wfile.write(b)
        def do_POST(h): q = json.loads(h.rfile.read(int(h.headers['Content-Length']))); assert h.headers['Authorization'] == 'Bearer test' and q['request_type'] == 'query_posts'; h.say(code, json.dumps({'success': True, 'posts': [{'width': 64, 'height': 64, 'storage_shard': 'aa/bb', 'storage_key': 'pic-1', 'owner_handle': 'mosslight', 'frame_count': 40}] * posts}).encode())
        def do_GET(h): h.say(200 if h.path == '/aa/bb/pic-1.gif' else 404, b, 'image/gif')
    s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); s.daemon_threads = True; threading.Thread(target=s.serve_forever, daemon=True).start(); return 'http://127.0.0.1:%d' % s.server_port
def art_club(says='ok', wait=1.5, posts=1, code=200, key='test', **sets):
    f = Face('pixel-art-club', dict({'PIXOO_FACE_TEST': club(posts, code)}, **({'MAKAPIX_ACCESS': key} if key else {})), **sets)
    try:
        until('the club says %s, not %s' % (says, f.lines[-1:]), lambda: says in f.last(), 22); time.sleep(wait); b = open(f.out, 'rb').read(); assert says != 'ok' or not posts or b[:3] == b'GIF' or wait < 1.5, 'no moving picture'; return b
    finally: f.end()
def mooded(days, **k):
    """Starts the face twice, so it has to remember the first time."""
    d = tempfile.mkdtemp(); out = os.path.join(d, 'face.png'); moods(*days)(out); e = dict(os.environ, FACE_OUTPUT=out, PIXOO_FACE_NOW=NOW, PIXOO_FACE_TEST='http://127.0.0.1:9', **{'FACE_SET_' + a: b for a, b in k.items()})
    for _ in range(2):
        os.path.exists(out) and os.remove(out); p = subprocess.Popen(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', os.path.join(ft.BUILT, 'year-in-pixels', 'year-in-pixels.ps1')], env=e, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL); until('the year is drawn', lambda: os.path.exists(out) and os.path.getsize(out) > 100, 22); time.sleep(.4); p.kill(); p.wait()
    l = open(os.path.join(d, 'year.txt')).read().split('\n'); want = k.get('WANT'); assert not want or want in [x.strip() for x in l], l[-4:]; return open(out, 'rb').read()
import tempfile, subprocess
W = dict(wait=3.5, CITY='Denver')
SHOW += [('tiny-world', 'town', dict(answer=outside(2, 40), now='2026-12-28T18:10', **W)), ('tiny-world', 'beach', dict(answer=outside(1, 30, 84), now='2026-12-28T12:30', **W)), ('tiny-world', 'mountain', dict(answer=outside(73, 70, 27), now='2026-12-28T15:30', **W))]
SHOW += [('pixel-pet', 'cat', dict(NAME='Miso', BORN='2026-11-20', now='2026-12-28T10:02', wait=2)), ('pixel-pet', 'dog', dict(NAME='Waffle', BORN='2026-09-20', now='2026-12-28T13:10', wait=2)), ('pixel-pet', 'dragon', dict(NAME='Ember', BORN='2026-10-20', now='2026-12-28T20:07', wait=2))]
SHOW += [('scoreboard', 'stadium', dict(NAME1='Blue', POINTS1='21', NAME2='Red', POINTS2='17')), ('scoreboard', 'chalk', dict(GAME='Darts', NAME1='Mia', POINTS1='140', NAME2='Leo', POINTS2='95', NAME3='Ana', POINTS3='180')), ('scoreboard', 'split', dict(NAME1='Mia', POINTS1='8', NAME2='Leo', POINTS2='12', NAME3='Ana', POINTS3='5', NAME4='Sam', POINTS4='9'))]
DO = dict(TASK1='Call mom', DONE1='1', TASK2='Buy milk', TASK3='Fix the bike', TASK4='Read a book', DONE4='1', TASK5='Water plants'); SHOW += [('to-do-list', s, DO) for s in ('paper', 'night', 'cards')]
SHOW += [('year-in-pixels', 'mood', dict(run=lambda: mooded(year_of_moods(), MOOD='great', DAY='28', WANT='2026-12-28 great'))), ('year-in-pixels', 'warmth', dict(answer=warm, CITY='Denver'))]
SHOW += [('smart-home', s, dict(answer=rooms, now='2026-12-28T20:15', **HA, **SIX)) for s in ('house', 'tiles', 'list')] + [('pixel-art-club', '', dict(run=lambda: art_club(CREDIT='0')))]
HARD += [('tiny-world', dict(answer=outside(c, v, t), now='2026-12-28T' + n, STYLE=s, **W)) for c, v, t, n, s in ((0, 0, 50, '07:15', 'town'), (95, 100, 66, '13:00', 'town'), (75, 90, 20, '23:50', 'town'), (45, 60, 40, '10:00', 'beach'), (63, 90, 70, '21:00', 'beach'), (0, 5, 101, '16:40', 'mountain'), (3, 100, -12, '02:30', 'mountain'))] + [('tiny-world', dict(answer=cities, CITY='Atlantis', says='No city named')), ('tiny-world', dict(says='Type your city'))]
HARD += [('pixel-pet', dict(now='2026-12-28T' + n, BORN=b, STYLE=s, NAME=m, wait=2)) for n, b, s, m in (('23:30', '2026-12-28', 'cat', ''), ('03:00', '2026-01-01', 'dragon', 'Ember'), ('12:30', '2026-12-20', 'dog', 'Waffle'), ('10:07', '2026-12-28', 'dragon', ''), ('10:12', '2025-01-01', 'cat', 'Extraordinarily'), ('10:17', '2026-12-25', 'dog', 'Bo'))] + [('pixel-pet', dict(wait=2)), ('pixel-pet', dict(BORN='soonish', says='not understood'))]
HARD += [('scoreboard', dict()), ('scoreboard', dict(NAME1='Extraordinary', POINTS1='10250', NAME2='Bo', POINTS2='-15')), ('scoreboard', dict(STYLE='split', NAME1='Mia', POINTS1='1024', NAME2='Leo', POINTS2='1024')), ('scoreboard', dict(STYLE='chalk', NAME1='Mia', POINTS1='7', NAME2='Leo', POINTS2='9')), ('scoreboard', dict(STYLE='stadium', NAME1='Mia', POINTS1='7', NAME2='Leo', POINTS2='9', NAME3='Ana', POINTS3='12345')), ('scoreboard', dict(STYLE='chalk', GAME='Game night', NAME1='Mia', POINTS1='7', NAME2='Leo', POINTS2='9', NAME3='Ana', POINTS3='3', NAME4='Extraordinary', POINTS4='99999'))]
HARD += [('to-do-list', dict(says='what you want to do')), ('to-do-list', dict(TASK1='Call mom', DONE1='1')), ('to-do-list', dict(TASK1='Finish the extraordinarily long report', STYLE='cards')), ('to-do-list', dict(TASK2='Only the second one', STYLE='night'))]
HARD += [('year-in-pixels', dict()), ('year-in-pixels', dict(MOOD='good', says='day of the month')), ('year-in-pixels', dict(run=lambda: mooded(['2026-12-27 bad', 'last bad/27'], MOOD='okay', DAY='30', WANT='2026-11-30 okay'))), ('year-in-pixels', dict(run=lambda: mooded(['2026-12-27 bad', 'last bad/27'], MOOD='low', DAY='28', WANT='2026-12-27 bad'))), ('year-in-pixels', dict(STYLE='warmth', says='Type your city')), ('year-in-pixels', dict(STYLE='warmth', CITY='Denver', answer=lambda p, q: cities(p, q) if 'search' in p else {}, says="Can't look up"))]
HARD += [('smart-home', dict(says='Type the address')), ('smart-home', dict(ADDRESS='x.local', says='Paste a long-lived')), ('smart-home', dict(THING1='kitchen light', says='not the name', **HA)), ('smart-home', dict(answer=lambda p, q: (401, {}), THING1='light.kitchen', says='did not accept', **HA)), ('smart-home', dict(answer=rooms, THING1='light.kitchen', THING2='light.nowhere', THING3='climate.hall', **HA)), ('smart-home', dict(answer=rooms, THING1='sensor.gone', THING2='sensor.power', THING3='climate.hall', STYLE='tiles', **HA)), ('smart-home', dict(answer=rooms, THING1='light.kitchen', STYLE='house', now='2026-12-28T11:00', **HA))]
HARD += [('pixel-art-club', dict(run=lambda: art_club(wait=-0, says='problem', key=''))), ('pixel-art-club', dict(run=lambda: art_club(says='did not accept', code=401))), ('pixel-art-club', dict(run=lambda: art_club(posts=0))), ('pixel-art-club', dict(run=lambda: art_club(says='hashtag or the artist', FEED='hashtag')))]
