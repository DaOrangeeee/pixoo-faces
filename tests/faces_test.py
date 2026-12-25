"""Puts the faces together with tools/build-faces.ps1 and runs them against stand-in servers on this PC. Usage: python tests/faces_test.py [start of a test's name]
Everything is made up. No real server is contacted. tests/face_styles.py makes the pictures the faces ship with. Pictures land in build/faces-agent/shots."""
import atexit, base64, collections, hashlib, http.server, json, math, os, random, re, shutil, socket, struct, subprocess, sys, tempfile, threading, time, urllib.parse, zlib
from datetime import datetime, timedelta, timezone
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); TOKEN = 'made-up-token-for-tests'
def snow(ago=0, n=0): return str((int((time.time() - ago) * 1000) - 1420070400000 << 22) + n)
FACES = []; atexit.register(lambda: [f.end() for f in FACES])      # a failed test must not leave scripts running
class Face:
    def __init__(s, script, env, **sets):
        """script is a path, or the name of a built face. sets become its settings"""
        if '.' not in script: script = os.path.join(BUILT, script, script + '.ps1')
        env = dict(env, **{'FACE_SET_' + k: v for k, v in sets.items()})
        FACES.append(s); s.dir = tempfile.mkdtemp(prefix='pixoo face '); s.out = os.path.join(s.dir, 'face.png'); s.alerts = os.path.join(s.dir, 'Alerts'); os.mkdir(s.alerts); s.lines = []
        if '_before' in env: env.pop('_before')(s.dir)
        e = dict(os.environ, FACE_OUTPUT=s.out, FACE_ALERTS=s.alerts, **env)
        s.p = subprocess.Popen(['powershell', '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', script], env=e, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        threading.Thread(target=lambda: [s.lines.append(l.strip()) for l in s.p.stdout], daemon=True).start()
    def last(s): return s.lines[-1] if s.lines else ''
    def pops(s): return sorted((os.path.join(s.alerts, f) for f in os.listdir(s.alerts)), key=os.path.getmtime)
    def take(s, name, *where):
        f = until('pop-up for ' + name, lambda: s.pops())[0]; time.sleep(.05); shutil.copy(f, shot(name))
        for box in where or ((18, 2, 45, 8), (0, 20, 64, 34)): assert lit(f, *box) > 20, 'nothing drawn at %s in %s' % (box, name)      # sender, message
        os.remove(f)
    def keep(s, name, *boxes):
        # once the picture has the wanted parts and has not changed for a moment
        for b in boxes: until('something drawn at %s for %s' % (b, name), lambda: os.path.exists(s.out) and lit(s.out, *b) > 15)
        until('a picture for ' + name, lambda: os.path.exists(s.out) and time.time() - os.path.getmtime(s.out) > .5); time.sleep(.1); shutil.copy(s.out, shot(name))
    def end(s): s.p.kill(); s.p.wait(); shutil.rmtree(s.dir, ignore_errors=True)
def lit(png, x, y, w, h):
    """How many pixels in this part differ from its most common colour. 0 means nothing is drawn there."""
    b = open(png, 'rb').read(); assert struct.unpack('>II', b[16:24]) == (64, 64); n = {2: 3, 6: 4}[b[25]]; d = b''; i = 8
    while i < len(b): l = struct.unpack('>I', b[i:i + 4])[0]; d += b[i + 8:i + 8 + l] if b[i + 4:i + 8] == b'IDAT' else b''; i += l + 12
    d = zlib.decompress(d); rows = []; prev = bytearray(64 * n)
    for r in range(64):
        t = d[r * (64 * n + 1)]; c = bytearray(d[r * (64 * n + 1) + 1:(r + 1) * (64 * n + 1)])
        for k in range(64 * n):
            a = c[k - n] if k >= n else 0; u = prev[k]; ul = prev[k - n] if k >= n else 0; p = a + u - ul
            c[k] = c[k] + [0, a, u, (a + u) // 2, min((abs(p - a), 0, a), (abs(p - u), 1, u), (abs(p - ul), 2, ul))[2]][t] & 255
        rows.append(c); prev = c
    px = [bytes(rows[j][i * n:i * n + 3]) for j in range(y, y + h) for i in range(x, x + w)]
    return len(px) - collections.Counter(px).most_common(1)[0][1]
SHOTS = os.path.join(ROOT, 'build', 'faces-agent', 'shots'); BUILT = os.path.join(ROOT, 'build', 'faces-agent', 'test-faces')
def shot(name): d = SHOTS; os.makedirs(d, exist_ok=True); return os.path.join(d, name + '.png')
def same(png, other): return open(png, 'rb').read() == open(other, 'rb').read()
def until(what, f, sec=45):
    t = time.time()
    while time.time() - t < sec:
        r = f()
        if r: return r
        time.sleep(.03)
    raise Exception('never happened: ' + what)
def ok(what): print('PASS', what, flush=True)

class Discord:
    """HTTP and gateway on one port, strict about what the real one is strict about."""
    def __init__(s):
        s.l = socket.create_server(('127.0.0.1', 0)); s.port = s.l.getsockname()[1]; s.ws = None; s.seq = 0; s.got = []; s.beats = 0; s.refuse = None; s.guilds = 1; s.history = []; s.lock = threading.Lock(); s.ack = True; s.log = []
        threading.Thread(target=s.run, daemon=True).start()
    def run(s):
        while True:
            c, _ = s.l.accept(); threading.Thread(target=s.serve, args=(c,), daemon=True).start()
    def serve(s, c):
        try:
            d = b''
            while b'\r\n\r\n' not in d: d += c.recv(4096)
            head = d.decode(); path = head.split(' ')[1]; h = {k.lower(): v for k, v in (l.split(': ', 1) for l in head.split('\r\n')[1:] if ': ' in l)}
            if h.get('upgrade', '').lower() == 'websocket': return s.gateway(c, h, path)
            s.got.append(path); code, body = 200, {}
            if h.get('authorization') != 'Bot ' + TOKEN or not h.get('user-agent', '').startswith('DiscordBot ('): code = 401
            elif path == '/gateway/bot': body = {'url': 'ws://127.0.0.1:%d' % s.port}
            elif path.startswith('/channels/11/messages'): body = s.history
            else: code = 403
            b = json.dumps(body).encode(); c.sendall(b'HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n' % (code, len(b)) + b); c.close()
        except OSError: pass
    def send(s, o, c=None):
        b = json.dumps(o).encode(); n = len(b); f = b'\x81' + (bytes([n]) if n < 126 else b'\x7e' + struct.pack('>H', n) if n < 65536 else b'\x7f' + struct.pack('>Q', n))
        with s.lock: (c or s.ws).sendall(f + b)
    def event(s, t, d):
        s.seq += 1; s.log.append({'op': 0, 't': t, 's': s.seq, 'd': d})
        try: s.send(s.log[-1])
        except OSError: pass        # sent again after the resume
    def gateway(s, c, h, path):
        a = base64.b64encode(hashlib.sha1((h['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest()).decode()
        c.sendall(('HTTP/1.1 101 X\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n' % a).encode())
        assert 'v=10' in path; s.ws = c; s.send({'op': 10, 'd': {'heartbeat_interval': 1500}}); r = c.makefile('rb')
        while True:
            x = r.read(2)
            if len(x) < 2 or x[0] & 15 == 8: return
            n = x[1] & 127; n = struct.unpack('>H', r.read(2))[0] if n == 126 else n; k = r.read(4); m = json.loads(bytes(b ^ k[i % 4] for i, b in enumerate(r.read(n))))
            if m['op'] == 1:
                s.beats += 1
                if s.ack: s.send({'op': 11})
            if m['op'] == 2:
                s.got.append('identify'); assert m['d']['token'] == TOKEN and m['d']['intents'] == 33281
                if s.refuse:
                    with s.lock: c.sendall(b'\x88\x02' + struct.pack('>H', s.refuse))
                    return
                s.event('READY', {'session_id': 'abc', 'resume_gateway_url': 'ws://127.0.0.1:%d' % s.port, 'guilds': [{'id': '1', 'unavailable': True}] * s.guilds})
                if s.guilds: s.event('GUILD_CREATE', {'id': '1', 'name': 'Test', 'channels': [{'id': '10', 'name': 'staff', 'type': 0, 'last_message_id': snow(5)}, {'id': '11', 'name': 'general', 'type': 0, 'last_message_id': snow(60)}, {'id': '12', 'name': 'Voice', 'type': 2}], 'threads': [], 'padding': 'x' * 90000})
            if m['op'] == 6: s.got.append('resume'); assert m['d']['session_id'] == 'abc'; [s.send(e) for e in list(s.log) if e['s'] > m['d']['seq'] and e['t'] != 'RESUMED']; s.event('RESUMED', {})
    def drop(s): s.ws.shutdown(socket.SHUT_RDWR); s.ws.close()
U = 0
def msg(name, text, **k):
    global U; U += 1; ago = k.pop('ago', 0); a = {'id': str(100 + sum(map(ord, name))), 'username': name.lower(), 'global_name': name, 'avatar': None}; a.update(k.pop('author', {}))
    return dict({'id': snow(ago, U), 'type': 0, 'channel_id': '11', 'content': text, 'author': a, 'mentions': [], 'attachments': [], 'embeds': []}, **k)
def start(d, token=TOKEN, **kv): return Face('discord', {'DISCORD_TOKEN': token, 'PIXOO_DISCORD_TEST': 'http://127.0.0.1:%d' % d.port}, **dict({'GAP': '1'}, **kv))

def discord_main():
    d = Discord(); d.history = [msg('Mia', 'anyone up for the depths tonight?', ago=900), msg('Joinbot', '', type=7, ago=800), msg('Bot', 'hidden', author={'bot': True}, ago=700), msg('Kay', 'yes! give me 10 min', ago=600)]
    f = start(d)
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('discord-1-history', (0, 0, 64, 8), (1, 10, 60, 17), (1, 28, 60, 17)); assert not f.pops(); ok('connects, reads history, does not pop old messages up')
        t = time.time(); d.event('MESSAGE_CREATE', msg('Robin', 'Movie night is on! Who brings snacks?')); until('pop-up', f.pops); print('   message to pop-up: %d ms' % ((time.time() - t) * 1000)); f.take('discord-2-pop'); time.sleep(1.2)
        d.event('MESSAGE_CREATE', msg('Bot', 'spam', author={'bot': True})); d.event('MESSAGE_CREATE', msg('Mia', '', type=7)); time.sleep(1); assert not f.pops(); ok('bots and join notices stay quiet')
        d.event('MESSAGE_CREATE', msg('Mia', 'one')); f.take('x'); [d.event('MESSAGE_CREATE', msg('Kay', 'number %d' % i)) for i in range(3)]; f.take('discord-3-more'); time.sleep(1.3); assert not f.pops(); ok('a burst becomes one pop-up')
        d.event('MESSAGE_CREATE', msg('\u7530\u4e2d', '\u3053\u3093\u306b\u3061\u306f\u3001\u5143\u6c17\u3067\u3059\u304b')); f.take('discord-4-japanese'); time.sleep(1)
        long = msg('Extraordinarily Long Name', 'Hey <@55> look at <#10> **now** https://www.example.com/a/b?c=1 <:pick:123> this message is really very long and should be cut off politely with two dots at the end, we think so', mentions=[{'id': '55', 'username': 'sam', 'global_name': 'Sam $1'}])
        d.event('MESSAGE_CREATE', long); f.take('discord-5-long'); time.sleep(1)
        d.event('MESSAGE_CREATE', msg('Ren', '', attachments=[{'content_type': 'image/png'}])); f.take('discord-6-picture'); time.sleep(1); d.event('MESSAGE_CREATE', msg('Ren', '\U0001f600\U0001f525')); f.take('discord-7-emoji'); f.keep('discord-8-latest'); ok('names, links, pictures, emoji and other alphabets')
        n = d.got.count('resume') + d.got.count('identify'); d.event('MESSAGE_CREATE', msg('Bad\uffff', 'odd \uffff\ufdd0 letters')); f.take('discord-10-odd'); time.sleep(1.3); assert d.got.count('resume') + d.got.count('identify') == n; ok('characters that are no text do no harm')
        before = open(f.out, 'rb').read(); m = msg('Oops', 'secret slip'); d.event('MESSAGE_CREATE', m); f.take('x'); time.sleep(.8); assert open(f.out, 'rb').read() != before; d.event('MESSAGE_DELETE', {'id': m['id'], 'channel_id': '11'}); time.sleep(.8); f.keep('discord-9-deleted'); ok('deleted messages disappear')
        until('heartbeats', lambda: d.beats > 2); d.drop(); until('resume', lambda: 'resume' in d.got); until('ok again', lambda: f.last() == 'ok'); d.event('MESSAGE_CREATE', msg('Mia', 'still here?')); f.take('x'); ok('a dropped connection resumes')
        n = d.got.count('resume'); d.ack = False; until('quiet connection replaced', lambda: d.got.count('resume') > n); d.ack = True; ok('notices when Discord goes quiet')
        time.sleep(1); d.event('MESSAGE_CREATE', msg('Mia', 'from an hour ago', ago=3600)); time.sleep(1); assert not f.pops(); ok('messages missed during a long break do not pop up late'); assert not any('Mia' in l or TOKEN in l for l in f.lines), f.lines
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def discord_wrong():
    d = Discord(); f = start(d, 'wrong'); until('wrong token', lambda: 'token is wrong' in f.last()); time.sleep(2); assert d.got.count('/gateway/bot') == 1; f.end(); ok('wrong token: says so, asks once')
def discord_intent():
    d = Discord(); d.refuse = 4014; f = start(d); until('intent', lambda: 'Message Content Intent' in f.last()); f.end(); ok('missing intent is explained')
def discord_no_server():
    d = Discord(); d.guilds = 0; f = start(d); until('no server', lambda: "isn't on a Discord server" in f.last()); f.end(); ok('bot without a server is explained')
def discord_filters():
    d = Discord(); f = start(d, CHANNELS='staff', POPUPS='mentions', MYNAME='sam'); until('ok', lambda: f.last() == 'ok')
    d.event('MESSAGE_CREATE', msg('Mia', 'hi', mentions=[{'id': '5', 'username': 'sam'}])); d.event('MESSAGE_CREATE', msg('Mia', 'nobody', channel_id='10')); time.sleep(1.5); assert not f.pops()
    d.event('MESSAGE_CREATE', msg('Mia', 'hey you', channel_id='10', mentions=[{'id': '5', 'username': 'sam'}])); f.take('x'); f.end(); ok('channel and mention settings')
    d = Discord(); f = start(d, CHANNELS='nope'); until('no such channel', lambda: 'no channel named nope' in f.last()); f.end(); ok('a wrong channel name is explained')
    f = start(d, ''); until('no token', lambda: 'free Discord bot' in f.last()); f.keep('discord-set-up'); f.end(); ok('no token yet: set-up picture')

class Mine:
    def __init__(s): s.on = 7; s.max = 50; s.icon = None; s.l = socket.create_server(('127.0.0.1', 0)); s.port = s.l.getsockname()[1]; s.up = True; threading.Thread(target=s.run, daemon=True).start()
    def run(s):
        while True:
            c, _ = s.l.accept()
            try:
                if s.up:
                    c.settimeout(3); d = c.recv(600); assert d[-2:] == b'\x01\x00'; j = json.dumps({'players': {'online': s.on, 'max': s.max}, **({'favicon': s.icon} if s.icon else {}), 'version': {'name': 'Paper'}, 'description': 'x' * 300}).encode()
                    v = lambda n: bytes([n]) if n < 128 else bytes([n & 127 | 128]) + v(n >> 7); b = b'\x00' + v(len(j)) + j; c.sendall(v(len(b)) + b)
            except Exception as e: print('mine', e)
            c.close()
class Web:
    """A small web server. answer(path, query) gives an object, or (code, object). down means 503 for everything."""
    def __init__(s, answer):
        s.got = []; s.down = False; s.answer = answer
        class H(http.server.BaseHTTPRequestHandler):
            def log_message(h, *a): pass
            def do_GET(h):
                u = urllib.parse.urlsplit(h.path); q = dict(urllib.parse.parse_qsl(u.query)); s.got.append((u.path, q)); r = (503, {}) if s.down else s.answer(u.path, q)
                code, body = r if isinstance(r, tuple) else (200, r); b = json.dumps(body).encode()
                try: h.send_response(code); h.send_header('Content-Length', str(len(b))); h.end_headers(); h.wfile.write(b)
                except OSError: pass
        s.h = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); s.h.daemon_threads = True; s.h.handle_error = lambda *a: None; s.url = 'http://127.0.0.1:%d' % s.h.server_port; threading.Thread(target=s.h.serve_forever, daemon=True).start()
    def env(s, **k): return dict({'PIXOO_FACE_TEST': s.url}, **k)
def down_and_back(f, w, words):
    w.down = True; until('says it is down', lambda: words in f.last()); before = open(f.out, 'rb').read(); time.sleep(1.5); assert open(f.out, 'rb').read() == before; w.down = False; until('ok again', lambda: f.last() == 'ok')

# ---------------- sports ----------------
def utc(hours=0): return datetime.now(timezone.utc) + timedelta(hours=hours)
T = {n: (str(i + 1), *v) for i, (n, v) in enumerate({'RVR': ('Rivers', '1d428a', 'f58426'), 'OAK': ('Oaks', '204e32', 'ffb612'), 'SUN': ('Suns', 'ffc72c', '000000'), 'FOX': ('Foxes', 'e64100', '0b1c3a'), 'BLK': ('Ravens', '000000', ''), 'WAVE': ('Wave State', '007a7a', 'ffffff'),
     'MTNW': ('Mountain Westerners', '5e0a2f', ''), 'ICE': ('Ice', None, None), 'OWL': ('Night Owls', '582c83', ''), 'BAY': ('Bay City', 'c8102e', '')}.items())}
def side(n, score, home, rank=99, objects=False):
    i, name, c, c2 = T[n]; team = {'id': i, 'abbreviation': n, 'shortDisplayName': name, 'displayName': name}
    if c and not objects: team.update(color=c, alternateColor=c2)
    return {'id': i, 'homeAway': 'home' if home else 'away', 'team': team, 'curatedRank': {'current': rank}, **({} if score is None else {'score': {'value': float(score), 'displayValue': str(score)} if objects else str(score)})}
def game(i, hours, away, home, a=None, b=None, state=None, period=0, clock='0:00', detail='', name=None, ranks=(99, 99), objects=False, tba=False, neutral=False):
    state = state or ('post' if a is not None and hours < 0 else 'pre'); name = name or {'pre': 'STATUS_SCHEDULED', 'in': 'STATUS_IN_PROGRESS', 'post': 'STATUS_FINAL'}[state]
    st = {'period': period, 'displayClock': clock, 'type': {'name': name, 'state': state, 'completed': name == 'STATUS_FINAL', 'shortDetail': 'TBD' if tba else detail or {'pre': 'x', 'in': 'x', 'post': 'Final'}[state]}}
    return {'id': str(i), 'date': utc(hours).strftime('%Y-%m-%dT%H:%MZ'), 'timeValid': not tba, 'status': st, 'competitions': [{'neutralSite': neutral, 'status': st, 'competitors': [side(home, b, True, ranks[1], objects), side(away, a, False, ranks[0], objects)]}]}
class Espn(Web):
    def __init__(s, team='RVR', record='12-3'):
        s.today = []; s.later = []; s.schedule = []; s.old = {}; s.ranks = []; s.team = team; s.record = record; s.year = 2027; super().__init__(s.reply)
    def reply(s, p, q):
        if p.endswith('/scoreboard'): assert q['limit'] == '400' and ('college' not in p or q['groups'] == ('80' if 'football' in p else '50')), q; return {'events': s.today if 'dates' in q else s.later}
        if '/scoreboard/' in p: return next(g for g in s.today if g['id'] == p.split('/')[-1])
        if p.endswith('/rankings'): return {'rankings': [{'type': 'usa', 'ranks': []}, {'type': 'ap', 'ranks': [{'current': n, 'team': {'id': T[t][0]}} for n, t in s.ranks]}]} if 'college' in p else (404, {})
        if '/teams/%s/schedule' % T[s.team][0] in p: return {'season': {'year': s.year}, 'team': {'id': T[s.team][0], 'abbreviation': s.team, 'displayName': T[s.team][1], 'color': T[s.team][2], 'recordSummary': s.record}, 'events': s.old.get(q['seasontype'], []) if 'season' in q else s.schedule}
        return 400, {'code': 400, 'message': 'Bad request for team with value: ' + p.split('/')[-2]}
def sports(face, w, **k): return Face(face, w.env(), **dict({'TEAM': 'all'}, **k))
HEAD, ROWS, NEXT, REST = (0, 0, 64, 9), (0, 11, 42, 18), (0, 32, 64, 16), (0, 51, 64, 13)
def drawn(f, *boxes):
    for b in boxes: assert lit(f.out, *b) > 15, 'nothing drawn at %s' % (b,)
POPROWS = (0, 0, 64, 11), (5, 14, 58, 18), (5, 35, 58, 18)
def sports_team():
    w = Espn(); w.ranks = [(4, 'RVR'), (22, 'WAVE'), (11, 'OWL')]; past = [game(i, -24 * (10 - i), 'RVR', 'FOX', 70 + i, 80, objects=True) for i in range(5)] + [game(9, -72, 'WAVE', 'RVR', 66, 91, objects=True)]
    ahead = [game(20, 50, 'RVR', 'WAVE'), game(21, 98, 'MTNW', 'RVR'), game(22, 145, 'RVR', 'OWL', tba=True), game(23, 200, 'BAY', 'RVR')]; w.schedule = past + [game(10, .001, 'RVR', 'OWL')] + ahead
    w.today = [game(10, .001, 'RVR', 'OWL')]; f = sports('college-basketball', w, TEAM=T['RVR'][0], POPUPS='scores')
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('sports-team-1-normal'); drawn(f, HEAD, ROWS, NEXT, REST); assert not f.pops(); ok('a team: record, last game, next games')
        w.today = [game(10, -.2, 'RVR', 'OWL', 3, 2, 'in', 1, '17:20')]; f.take('sports-team-2-score', *POPROWS); until('live', lambda: any('/scoreboard/10' in p for p, _ in w.got)); f.keep('sports-team-3-live'); drawn(f, HEAD, ROWS, (43, 11, 21, 18), NEXT)
        w.today = [game(10, -1, 'RVR', 'OWL', 38, 41, 'in', 1, '0:00', name='STATUS_HALFTIME')]; time.sleep(3.5); [os.remove(p) for p in f.pops()]; f.keep('sports-team-4-half')
        w.today = [game(10, -2, 'RVR', 'OWL', 88, 79, period=2)]; w.schedule = past + [game(10, -2, 'RVR', 'OWL', 88, 79, objects=True)] + ahead; f.take('sports-team-5-win', (0, 0, 64, 11), POPROWS[1], POPROWS[2]); time.sleep(3); f.keep('sports-team-6-after'); assert not f.pops(); ok('a live game, a score, half time and the final')
        down_and_back(f, w, "Can't get the scores"); assert not f.pops(); ok('scores: feed down, picture stays, comes back')
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def many():
    return [game(1, -3, 'RVR', 'OAK', 24, 17), game(2, -1, 'SUN', 'FOX', 10, 13, 'in', 2, '8:25'), game(3, 2, 'BLK', 'BAY'), game(4, 5.5, 'ICE', 'OWL'), game(5, -4, 'MTNW', 'WAVE', 31, 31, period=5), game(6, -2, 'FOX', 'ICE', 0, 0, 'post', name='STATUS_POSTPONED'), game(7, -1, 'OAK', 'BAY', 3, 0, 'in', 2, '0:00', name='STATUS_HALFTIME')]
def sports_all():
    w = Espn(); w.today = many(); f = sports('nfl', w)
    try:
        until('ok', lambda: f.last() == 'ok'); seen = {}; t = time.time()
        while time.time() - t < 9: b = open(f.out, 'rb').read(); seen.setdefault(b, 0); time.sleep(.15)
        good = [b for b in seen if len(b) > 100 and b[-8:] == b'IEND\xaeB`\x82']; assert len(good) == 3, len(good)
        for i, b in enumerate(good): open(shot('sports-all-%d' % (i + 1)), 'wb').write(b); assert lit(shot('sports-all-%d' % (i + 1)), 0, 10, 64, 17) > 40
        assert not f.pops(); ok('all games: pages through seven games')
        g = many(); g[1] = game(2, -2, 'SUN', 'FOX', 10, 16, 'in', 3, '2:00'); w.today = g; time.sleep(2.5); assert not f.pops(); g = many(); g[1] = game(2, -3, 'SUN', 'FOX', 10, 20, period=4); w.today = g; f.take('sports-all-final', *POPROWS); time.sleep(2); assert not f.pops(); ok('only final scores pop up by default')
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def sports_quiet():
    w = Espn(); w.today = [game(1, -1, 'RVR', 'OAK', 1, 0, 'in', 2, '5:00')]; f = sports('nhl', w, POPUPS='none'); until('ok', lambda: f.last() == 'ok'); w.today = [game(1, -3, 'RVR', 'OAK', 1, 2, period=5, detail='Final/SO')]; time.sleep(3); f.keep('sports-hockey-shootout'); assert not f.pops(); f.end(); ok('no pop-ups when they are off')
def sports_no_games():
    w = Espn(); w.later = [game(1, -30, 'RVR', 'OAK', 1, 2), game(2, 60, 'SUN', 'FOX'), game(3, 61, 'BLK', 'BAY'), game(4, 90, 'ICE', 'OWL')]; f = sports('nba', w); until('ok', lambda: f.last() == 'ok'); f.keep('sports-next-day'); drawn(f, (0, 10, 64, 17), (0, 28, 64, 17)); assert lit(f.out, 0, 46, 64, 18) == 0
    w.later = []; time.sleep(3); f.keep('sports-no-games'); drawn(f, (0, 25, 64, 24)); assert f.last() == 'ok'; f.end(); ok('no games today: the next day that has some, or says so')
def sports_not_found():
    w = Espn(); f = sports('college-football', w, TEAM='99999'); until('not found', lambda: 'team was not found' in f.last()); f.keep('sports-not-found'); f.end(); ok('an unknown team is explained')
    w.down = True; f = sports('nfl', w); until('no answer', lambda: "Can't get the scores" in f.last()); f.keep('sports-no-answer'); w.down = False; w.today = many(); until('ok', lambda: f.last() == 'ok'); time.sleep(.5); assert not same(f.out, shot('sports-no-answer')); f.end(); ok('no answer at the start, then scores')
def sports_off_season():
    w = Espn('BLK', '82-80'); w.year = 2026; w.schedule = [game(30, 2000, 'BLK', 'SUN'), game(31, 2024, 'BLK', 'SUN'), game(32, 2048, 'FOX', 'BLK')]; w.old = {'2': [game(1, -2500, 'BLK', 'SUN', 4, 2, objects=True)]}
    f = sports('mlb', w, TEAM=T['BLK'][0]); until('ok', lambda: f.last() == 'ok'); f.keep('sports-off-season'); drawn(f, HEAD, ROWS, NEXT, REST); assert lit(f.out, 49, 11, 9, 9) > 15; f.end()
    w.schedule = []; w.old = {}; w.record = ''; f = sports('mlb', w, TEAM=T['BLK'][0]); until('ok', lambda: f.last() == 'ok'); f.keep('sports-empty-season'); f.end(); ok('between seasons: last result and first games, or a plain message')
def sports_baseball():
    w = Espn(); w.today = [game(1, -1, 'RVR', 'OAK', 3, 12, 'in', 5, detail='Top 5th'), game(2, -1, 'SUN', 'FOX', 0, 1, 'in', 11, detail='Bot 11th'), game(3, -2, 'BLK', 'BAY', 2, 2, 'in', 4, detail='Rain Delay', name='STATUS_RAIN_DELAY')]; f = sports('mlb', w, POPUPS='scores'); until('ok', lambda: f.last() == 'ok'); f.keep('sports-baseball')
    w.today[0] = game(1, -1, 'RVR', 'OAK', 7, 12, 'in', 5, detail='Top 5th'); f.take('sports-baseball-score', *POPROWS); f.end(); ok('innings, rain and a run')
def sports_crowded():
    w = Espn('MTNW', '14-18-5'); w.ranks = [(25, 'MTNW'), (24, 'WAVE')]; at = 24 - datetime.now().hour + 22.5 - datetime.now().minute / 60; w.schedule = [game(1, -2900, 'WAVE', 'MTNW', 118, 121, objects=True), game(2, at, 'MTNW', 'WAVE'), game(3, at + 24, 'MTNW', 'WAVE'), game(4, at + 24 * 9, 'MTNW', 'WAVE')]
    f = sports('womens-college-basketball', w, TEAM=T['MTNW'][0]); until('ok', lambda: f.last() == 'ok'); f.keep('sports-crowded-team'); drawn(f, HEAD, ROWS, NEXT, REST); f.end()
    w.today = [game(1, -1, 'MTNW', 'WAVE', 101, 99, 'in', 6, '12:45', ranks=(25, 24)), game(2, at - 24, 'WAVE', 'MTNW', ranks=(24, 25)), game(3, -3, 'WAVE', 'RVR', 100, 121, ranks=(24, 1), period=6)]; f = sports('womens-college-basketball', w); until('ok', lambda: f.last() == 'ok'); f.keep('sports-crowded-all')
    w.today[0] = game(1, -1, 'MTNW', 'WAVE', 101, 108, period=6, ranks=(25, 24)); f.take('sports-crowded-final', *POPROWS); f.end(); ok('long names, ranks and three-digit scores fit')

# ---------------- Twitch ----------------
class Twitch:
    def __init__(s): s.l = socket.create_server(('127.0.0.1', 0)); s.env = {'PIXOO_FACE_TEST': 'http://127.0.0.1:%d' % s.l.getsockname()[1]}; s.c = None; s.joins = 0; s.pongs = 0; s.pings = 0; s.mute = False; s.known = True; threading.Thread(target=s.run, daemon=True).start()
    def run(s):
        while True:
            c, _ = s.l.accept(); threading.Thread(target=s.serve, args=(c,), daemon=True).start()
    def serve(s, c):
        try:
            for l in c.makefile('r', encoding='utf-8'):
                if l.startswith('NICK '): assert re.fullmatch(r'NICK justinfan\d+\r?\n', l), l
                if l.startswith('JOIN '):
                    assert l.strip() == 'JOIN #mossytrail', l; s.c = c; s.joins += 1; s.send(':justinfan1.tmi.twitch.tv 001 justinfan1 :Welcome, GLHF!')
                    if s.known: s.send('@emote-only=0;room-id=1 :tmi.twitch.tv ROOMSTATE #mossytrail')
                if l.startswith('PONG'): s.pongs += 1
                if l.startswith('PING'):
                    s.pings += 1
                    if not s.mute: s.send(':tmi.twitch.tv PONG tmi.twitch.tv :pixoo')
        except OSError: pass
    def send(s, *lines): s.c.sendall(''.join(l + '\r\n' for l in lines).encode())
    def say(s, name, text, color='', id='x', user=None): s.send(s.line(name, text, color, id, user))
    def line(s, name, text, color='', id='x', user=None): return '@badges=;color=%s;display-name=%s;emotes=;id=%s;user-id=%s :%s!u@u.tmi.twitch.tv PRIVMSG #mossytrail :%s' % (color, name, id, user or sum(map(ord, name)), name.lower() if name.isascii() else 'jp1', text)
def twitch_main():
    d = Twitch(); f = Face('twitch', d.env, CHANNEL='https://www.twitch.tv/MossyTrail', POPUPS='mentions', WORD='Robin')
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('twitch-1-waiting'); d.say('PixelPia', 'hello from the couch!', '#1E90FF'); d.say('Tomo', 'that jump was so close', '#0000FF'); d.say('greenleaf', 'one more try, you got this', ''); f.keep('twitch-2-chat', (0, 0, 64, 8), (1, 10, 60, 17), (1, 28, 60, 17), (1, 46, 60, 17)); assert not f.pops(); ok('Twitch: chat with names and colours')
        d.say('Tomo', 'robin: look behind you, there is a chest', '#FF7F50'); f.take('twitch-3-mention'); d.say('Tomo', 'robinson is not robin2'); time.sleep(1); assert not f.pops(); ok('only messages with the word pop up')
        before = open(f.out, 'rb').read(); d.say('Rude', 'bad words', id='gone'); time.sleep(1.5); assert open(f.out, 'rb').read() != before; d.send('@login=rude;target-msg-id=gone :tmi.twitch.tv CLEARMSG #mossytrail :bad words'); time.sleep(1.5); shown = open(f.out, 'rb').read()
        d.say('Rude', 'again', user='66'); time.sleep(1.5); d.send('@target-user-id=66 :tmi.twitch.tv CLEARCHAT #mossytrail :rude'); time.sleep(1.5); assert lit(f.out, 1, 46, 60, 17) == 0 or open(f.out, 'rb').read() == shown; d.send('@room-id=1 :tmi.twitch.tv CLEARCHAT #mossytrail'); time.sleep(1.5); drawn(f, (0, 25, 64, 20)); ok('deleted messages and cleared chat disappear')
        d.say('\u7530\u4e2d', '\u3053\u3093\u306b\u3061\u306f'); d.say('Bo', '\x01ACTION waves at everyone\x01'); d.say('Ann', '\U0001f600\U0001f600 https://example.com/very/long/link?x=1'); time.sleep(1.5); f.keep('twitch-4-other'); d.send('PING :tmi.twitch.tv'); until('pong', lambda: d.pongs); ok('other alphabets, actions, links, PING')
        n = d.joins; d.c.shutdown(socket.SHUT_RDWR); until('joins again', lambda: d.joins > n); n = d.joins; d.send(':tmi.twitch.tv RECONNECT'); until('joins again', lambda: d.joins > n); n = d.joins; until('asks', lambda: d.pings > 0); assert d.joins == n; d.mute = True; until('quiet line replaced', lambda: d.joins > n); ok('Twitch: reconnects, also when the line goes quiet'); until('ok', lambda: f.last() == 'ok')
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def twitch_busy():
    d = Twitch(); f = Face('twitch', d.env, CHANNEL='mossytrail', POPUPS='all')
    try:
        until('ok', lambda: f.last() == 'ok'); t = time.time(); n = 0; writes = set()
        while time.time() - t < 6: d.send(*[d.line('Fan%d' % ((n + i) % 40), 'message number %d' % (n + i), '#%06x' % random.randrange(1 << 24)) for i in range(20)]); n += 20; writes.add(os.path.getmtime(f.out)); time.sleep(.1)
        d.say('Last', 'the very last one'); t = time.time(); time.sleep(2.5); f.keep('twitch-5-busy'); assert len(writes) <= 9, len(writes); p = f.pops(); assert 2 <= len(p) <= 11, len(p); shutil.copy(p[-1], shot('twitch-6-busy-pop')); drawn(f, (1, 46, 60, 17)); print('   %d messages, %d pictures, %d pop-ups' % (n, len(writes), len(p))); before = open(f.out, 'rb').read(); time.sleep(1.5); assert open(f.out, 'rb').read() == before; ok('a very busy chat is drawn about once a second and keeps up')
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def twitch_wrong():
    d = Twitch(); d.known = False; f = Face('twitch', d.env, CHANNEL='mossytrail'); until('no channel', lambda: 'no channel named mossytrail' in f.last()); f.keep('twitch-no-channel'); f.end(); f = Face('twitch', d.env, CHANNEL=''); until('set up', lambda: 'Type the name of a Twitch channel' in f.last()); f.keep('twitch-set-up'); f.end(); ok('Twitch: wrong or missing channel is explained')

# ---------------- YouTube ----------------
class Tube(Web):
    def __init__(s): s.live = True; s.quota = False; s.chat = []; s.n = 0; s.ended = False; super().__init__(s.reply)
    def error(s, code, reason, words=''): return code, {'error': {'code': code, 'message': words, 'errors': [{'reason': reason}], 'details': [{'reason': words}]}}
    def say(s, name, text, ago=0, **k): s.n += 1; s.chat.append({'id': 'm%d' % s.n, 'snippet': dict({'type': 'textMessageEvent', 'publishedAt': utc(-ago / 3600).strftime('%Y-%m-%dT%H:%M:%S.%fZ'), 'displayMessage': text}, **k), 'authorDetails': {'channelId': 'UC' + name, 'displayName': '@' + name, 'profileImageUrl': 'http://127.0.0.1:1/x.png'}})
    def reply(s, p, q):
        assert 'search' not in p
        if q.get('key') != 'made-up-key': return s.error(400, 'badRequest', 'API_KEY_INVALID')
        if s.quota: return s.error(403, 'quotaExceeded', 'The request cannot be completed because you have exceeded your quota.')
        if p == '/channels': return {'items': [{'snippet': {'title': 'Harbor Lights Radio'}, 'contentDetails': {'relatedPlaylists': {'uploads': 'UU1'}}}]} if q.get('forHandle') == '@harborlights' else {}
        if p == '/playlistItems': assert q['playlistId'] == 'UU1'; return {'items': [{'contentDetails': {'videoId': 'old00000001'}}, {'contentDetails': {'videoId': 'live0000001'}}]}
        if p == '/videos': return {'items': [{'id': i, 'snippet': {'channelTitle': 'Harbor Lights Radio', 'liveBroadcastContent': 'live' if s.live and i[0] == 'l' else 'none'}, 'liveStreamingDetails': {'activeLiveChatId': 'chat1'} if s.live and i[0] == 'l' else {}} for i in q['id'].split(',')]}
        if p == '/liveChat/messages':
            if s.ended: return s.error(403, 'liveChatEnded')
            at = int(q.get('pageToken', '0')); return {'items': s.chat[at:], 'nextPageToken': str(len(s.chat)) if s.chat else '0', 'pollingIntervalMillis': 1200}
        return 404, {}
def tube(w, key='made-up-key', **k): return Face('youtube', w.env(YOUTUBE_KEY=key), **dict({'CHANNEL': 'https://www.youtube.com/@harborlights/live'}, **k))
def youtube_main():
    w = Tube(); w.live = False; f = tube(w, POPUPS='all')
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('youtube-1-not-live'); w.say('Sal', 'hello from Norway!', 600); w.say('MapleMoth', 'good morning from the lake', 30); w.say('Juno', 'what is this song called?', 10); w.live = True; until('chat', lambda: any(p == '/liveChat/messages' for p, _ in w.got)); f.keep('youtube-2-chat', (0, 0, 64, 8), (1, 10, 60, 17), (1, 28, 60, 17), (1, 46, 60, 17)); assert not f.pops(); ok('YouTube: finds the live chat, shows it, nothing old pops up')
        w.say('Kestrel', 'Slow Tide, it is on their new record'); f.take('youtube-3-pop'); w.say('Oops', 'secret slip'); f.take('x-yt'); f.keep('x-yt2'); w.chat.append({'id': 'd1', 'snippet': {'type': 'messageDeletedEvent', 'publishedAt': utc().strftime('%Y-%m-%dT%H:%M:%SZ'), 'messageDeletedDetails': {'deletedMessageId': 'm%d' % w.n}}}); time.sleep(3); assert not same(f.out, shot('x-yt2')); ok('YouTube: pop-ups and deleted messages')
        n = [p for p, _ in w.got].count('/liveChat/messages'); time.sleep(4); n = [p for p, _ in w.got].count('/liveChat/messages') - n; assert 2 <= n <= 4, n; ok("keeps to YouTube's own pace")
        w.quota = True; until('quota', lambda: 'allowance is used up' in f.last()); f.keep('youtube-4-quota'); w.quota = False; until('ok', lambda: f.last() == 'ok'); w.say('Juno', 'thanks!'); f.take('x-yt'); down_and_back(f, w, "Can't reach YouTube"); w.ended = True; w.live = False; time.sleep(3); assert same(f.out, shot('youtube-1-not-live')) and f.last() == 'ok'; ok('YouTube: quota, no answer and the end of the stream')
        [os.remove(shot(x)) for x in ('x-yt', 'x-yt2')]
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def youtube_wrong():
    w = Tube(); f = tube(w, 'nope'); until('wrong key', lambda: 'key is wrong' in f.last()); f.keep('youtube-help'); time.sleep(1.5); assert len(w.got) == 1; f.end(); f = tube(w, ''); until('no key', lambda: 'free Google API key' in f.last()); f.keep('youtube-set-up'); f.end(); f = tube(w, CHANNEL='@nobody'); until('no channel', lambda: "no channel '@nobody'" in f.last()); f.end(); assert not any('nope' in l or 'made-up' in l for l in f.lines); ok('YouTube: wrong key, no key, wrong channel')
def youtube_link():
    w = Tube(); w.say('Juno', 'hi', 5); f = tube(w, CHANNEL='https://youtu.be/live0000001?t=3', POPUPS='mentions', WORD='Robin'); until('ok', lambda: f.last() == 'ok'); w.say('Juno', 'nothing here'); time.sleep(2.5); assert not f.pops() and not any(p == '/channels' for p, _ in w.got); w.say('Juno', 'hey @robin!'); f.take('youtube-5-word'); f.end(); ok('a link to one video, and a word')

# ---------------- clock and weather ----------------
def clock_looks():
    for name, now, k in (('clock-1', '2026-06-13T10:09', {}), ('clock-2', '2026-09-30T00:00', {'THEME': 'ocean', 'HOURS': '24'}), ('clock-3', '2026-09-30T12:48', {'THEME': 'forest'}), ('clock-4', '2026-05-01T20:08', {'THEME': 'candy', 'HOURS': '24', 'DATE': '0'}), ('clock-5', '2026-05-01T23:11', {'THEME': 'night', 'DATE': '0'}), ('clock-6', '2026-11-28T07:36', {'THEME': 'white'})):
        f = Face('clock', {'PIXOO_FACE_NOW': now}, **dict({'HOURS': '12', 'THEME': 'sunset', 'DATE': '1'}, **k)); f.p.wait(45); assert f.last() == 'ok', f.lines; f.keep(name); drawn(f, (2, 16, 60, 28)); f.end()
    ok('clock in every colour, 12 and 24 hours')
def clock_minute():
    f = Face('clock', {}); until('ok', lambda: f.last() == 'ok'); first = os.path.getmtime(f.out); until('the next minute', lambda: os.path.getmtime(f.out) != first, 65); late = os.path.getmtime(f.out) % 60; time.sleep(2); assert late < 1.5 and f.lines == ['ok', 'ok'], (late, f.lines); f.end(); ok('the clock changes right on the minute (%d ms late), once' % (late * 1000))
class Sky(Web):
    def __init__(s): s.code = 2; s.day = 1; s.now = 71.6; s.codes = [2, 61, 0, 95]; s.hi = [78.2, 66.0, 71.5, 80.4]; s.lo = [58.9, 55.1, 49.5, 61.0]; super().__init__(s.reply)
    def reply(s, p, q):
        if p == '/v1/search': return {'results': [{'name': 'Port Alder', 'latitude': 44.5, 'longitude': -68.25}]} if q['name'] in ('Port Alder', 'Port Alder, Maine') else {'results': [{'name': 'Port Alder Meadows', 'latitude': 1, 'longitude': 1}]} if q['name'] == 'Port Alder ME' else {'generationtime_ms': 1}
        assert q['latitude'] == '44.5' and q['longitude'] == '-68.25' and q['temperature_unit'] in ('celsius', 'fahrenheit'); d = datetime(2026, 6, 13)
        if 'hourly' in q: assert q['hourly'] == 'temperature_2m,precipitation_probability' and q['forecast_hours'] == '13'
        n = 13 if 'hourly' in q else 0; hours = {'time': [(d + timedelta(hours=10 + i)).strftime('%Y-%m-%dT%H:%M') for i in range(n)], 'temperature_2m': [round(s.now + 7 * math.sin(i / 3.2) - i / 3, 1) for i in range(n)], 'precipitation_probability': [None if i == 12 else max(0, int(80 * math.sin((i - 5) / 2.4))) if i > 4 else 0 for i in range(n)]}
        return {'current': {'temperature_2m': s.now, 'weather_code': s.code, 'is_day': s.day}, 'daily': {'time': [(d + timedelta(i)).strftime('%Y-%m-%d') for i in range(4)], 'weather_code': s.codes, 'temperature_2m_max': s.hi, 'temperature_2m_min': s.lo}, 'hourly': hours}
def weather():
    w = Sky(); f = Face('weather', w.env(), CITY='Port Alder ME', UNITS='f')
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('weather-1'); drawn(f, (0, 0, 64, 8), (1, 11, 22, 18), (26, 11, 38, 14), (0, 35, 21, 29), (42, 35, 21, 29)); w.code, w.day, w.now, w.codes, w.hi, w.lo = 73, 0, -22.4, [73, 71, 45, 66], [-12, -3, 0.4, 101.6], [-25, -18, -10.5, 84]; time.sleep(3); f.keep('weather-2-cold')
        w.code, w.now, w.codes = 0, 104, [3, 3, 2, 96]; time.sleep(3); f.keep('weather-3-night'); down_and_back(f, w, "Can't get the weather"); ok('weather: warm, freezing, night, no answer and back')
    except Exception: print('last lines:', f.lines[-5:]); raise
    finally: f.end()
def weather_wrong():
    w = Sky(); f = Face('weather', w.env(), CITY='Nowhereville'); until('not found', lambda: "No city named 'Nowhereville'" in f.last()); f.keep('weather-not-found'); f.end(); f = Face('weather', w.env()); until('set up', lambda: 'Type your city' in f.last()); f.keep('weather-set-up'); f.end(); ok('weather: wrong or missing city is explained')

# ---------------- Minecraft ----------------
def png64():
    """a made-up server picture: a little island"""
    rows = b''.join(b'\0' + b''.join(bytes((40, 120, 60) if 30 < y < 38 and 8 < x < 56 else (120, 80, 50) if 37 < y < 38 + (24 - abs(x - 32)) * .8 else (255, 210, 90) if (x - 48) ** 2 + (y - 14) ** 2 < 50 else (90, 160, 230)) for x in range(64)) for y in range(64))
    c = lambda k, d: struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d)); return b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>IIBBBBB', 64, 64, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress(rows)) + c(b'IEND', b'')
NEWS = (25, 3, 38, 7), (4, 30, 56, 7), (4, 42, 56, 5)      # name, headline, detail
def mine(m, **k): return Face('minecraft-server', {'PIXOO_FACE_TEST': '1'}, SERVER='127.0.0.1:%d' % m.port, **k)
MNEWS = (4, 30, 56, 8), (4, 42, 56, 6)
def minecraft_main():
    m = Mine(); m.icon = 'data:image/png;base64,' + base64.b64encode(png64()).decode(); f = mine(m, TITLE='Skyhollow Isles')
    try:
        until('ok', lambda: f.last() == 'ok'); f.keep('minecraft-1', (24, 1, 40, 20), (0, 25, 64, 15)); slot = int(time.time() // 720); h = os.path.join(f.dir, 'history.json'); m.on = 0; time.sleep(2.5); f.keep('minecraft-2-empty'); m.on = 128; time.sleep(2.5); assert not f.pops(); m.up = False; f.take('minecraft-3-down', *MNEWS); until('says so', lambda: 'does not answer' in f.last()); f.keep('minecraft-4-offline'); m.up = True; f.take('minecraft-5-back', *MNEWS); until('ok', lambda: f.last() == 'ok'); ok('Minecraft server: icon, players, down once, back once')
        f.p.kill(); f.p.wait(); own = json.load(open(h)); assert '128' in own['seen'], own; r = random.Random(4); own['seen'] = ';'.join('%d %d' % (slot - i, max(0, int(20 + 17 * math.sin(i / 8) + r.random() * 5))) for i in range(58, 0, -1)); json.dump(own, open(h, 'w')); m.on = 24
        f.p = subprocess.Popen(['powershell', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', os.path.join(BUILT, 'minecraft-server', 'minecraft-server.ps1')], env=dict(os.environ, FACE_OUTPUT=f.out, FACE_ALERTS=f.alerts, PIXOO_FACE_TEST='1', FACE_SET_SERVER='127.0.0.1:%d' % m.port, FACE_SET_TITLE='Skyhollow Isles'), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL); time.sleep(6); f.keep('minecraft-6-history'); assert lit(f.out, 2, 42, 58, 15) > 150; ok('Minecraft server: remembers the last 12 hours')
    except Exception: print('last lines:', f.lines[-6:]); raise
    finally: f.end()
def minecraft_other():
    m = Mine(); m.on = 28133; m.max = 200000; f = mine(m, POPUPS='0'); until('ok', lambda: f.last() == 'ok'); f.keep('minecraft-7-big', (0, 25, 64, 15)); m.up = False; until('says so', lambda: 'does not answer' in f.last()); time.sleep(1); assert not f.pops(); f.end(); f = mine(m, TITLE='X'); until('never up', lambda: 'Check the address' in f.last()); assert not f.pops(); f.end()
    f = Face('minecraft-server', {}); until('set up', lambda: 'Type the address' in f.last()); f.keep('minecraft-set-up'); f.end(); ok('Minecraft server: huge, pop-ups off, wrong and missing address')

def face_files():
    for d in os.listdir(BUILT):
        p = os.path.join(BUILT, d); j = json.load(open(os.path.join(p, 'face.json'), encoding='utf-8')); assert j['category'] in ('Sports', 'Chat and social', 'Time and weather', 'Games') and j['name'] and j['description'] and len(j['settings']) <= 12, d
        assert '_shared' not in open(os.path.join(p, j['script']), encoding='utf-8').read(); assert all(os.path.exists(os.path.join(p, j[k])) for k in ('preview', 'guide') if k in j), d
        for s in j['settings']:
            assert set(s) <= {'name', 'label', 'type', 'default', 'options', 'help', 'required'} and s['type'] in ('text', 'choice', 'number', 'switch') and re.fullmatch('[A-Z]+', s['name']), s
            if s['type'] == 'choice': o = json.load(open(os.path.join(p, s['options']), encoding='utf-8')) if isinstance(s['options'], str) else s['options']; v = [x['value'] for x in o]; assert s['default'] in v and len(set(v)) == len(v) and all(set(x) - {'picture'} == {'value', 'label'} and x['label'] and os.path.exists(os.path.join(p, x.get('picture', ''))) for x in o), s
    ok('every face.json follows the rules')

bad = 0; room = threading.Semaphore(14)      # more at once only makes them wait for each other
def run(t):
    global bad
    with room:
        try: t()
        except Exception as e: bad += 1; print('FAIL', t.__name__, type(e).__name__, e)
def build(to=BUILT):
    shutil.rmtree(to, ignore_errors=True)
    b = subprocess.run(['powershell', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', os.path.join(ROOT, 'tools', 'build-faces.ps1'), '-To', to], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if b.returncode: sys.exit(b.stdout + b.stderr)
def main():
    want = next((a for a in sys.argv[1:] if a[0] != '-'), ''); build()
    ts = [threading.Thread(target=run, args=(t,)) for t in (clock_minute, youtube_main, sports_team, twitch_main, discord_main, discord_wrong, discord_intent, discord_no_server, discord_filters, sports_all, sports_quiet, sports_no_games, sports_not_found, sports_off_season, sports_baseball, sports_crowded,
        twitch_busy, twitch_wrong, youtube_wrong, youtube_link, clock_looks, weather, weather_wrong, minecraft_main, minecraft_other, face_files) if t.__name__.startswith(want)]
    [(t.start(), time.sleep(.2)) for t in ts]; [t.join() for t in ts]
    print('ALL PASSED' if not bad else '%d FAILED' % bad); sys.exit(bad)
if __name__ == '__main__': main()
