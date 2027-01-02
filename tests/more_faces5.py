# the buttons under the preview, pressed the way the app does it. Read by more_faces.py
def pressed(face, *steps, sets=None, env=None, keep=None):
    """Each step is (press or {setting: value}, check). check gets the lines of a memory file (or None) and returns whether it is right. The picture must change every time."""
    d = tempfile.mkdtemp(); out, live = os.path.join(d, 'face.png'), os.path.join(d, 'live.json'); now = dict(sets or {}); told = []
    e = dict(os.environ, FACE_OUTPUT=out, FACE_LIVE=live, PIXOO_FACE_NOW=NOW, PIXOO_FACE_TEST='http://127.0.0.1:9', **{'FACE_SET_' + a: b for a, b in now.items()}); e.update(env or {})
    p = subprocess.Popen(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', os.path.join(ft.BUILT, face, face + '.ps1')], env=e, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True); said = []; threading.Thread(target=lambda: [said.append(l.strip()) for l in p.stdout], daemon=True).start()
    def read():
        try: return open(out, 'rb').read()
        except OSError: return b''
    try:
        until(face + ' starts', lambda: 'ok' in said and len(read()) > 100, 22); time.sleep(.5)
        for press, check in steps:
            was = read(); oks = said.count('ok'); t = time.time()
            if isinstance(press, dict): now.update(press)
            else: told.append({'n': len(told) + 1, 'name': press})
            with open(live + '.new', 'w') as f: json.dump({'settings': now, 'presses': told}, f)
            until('the press arrives', lambda: os.replace(live + '.new', live) or True if os.path.exists(live + '.new') else True, 3); until('%s answers %s, %s' % (face, press, said[-2:]), lambda: said.count('ok') > oks and read() != was, 12); took.append((face, time.time() - t))
            if check: l = open(os.path.join(d, keep)).read().split('\n') if keep else None; assert check([x.strip() for x in l] if l else None), (press, l)
        assert not [l for l in said if l != 'ok'], said[-3:]; return read()
    finally: p.kill(); p.wait(); print('  press to picture, %s: %s' % (face, ', '.join('%.1f s' % t for f, t in took if f == face)), flush=True)
took = []
HARD += [('scoreboard', dict(run=lambda: pressed('scoreboard', ({'POINTS1': '1'}, None), ({'POINTS2': '3'}, None), ({'POINTS1': '0', 'POINTS2': '0'}, None), ({'POINTS1': '12', 'NAME3': 'Ana', 'POINTS3': '4'}, None), sets=dict(NAME1='Mia', NAME2='Leo')))),
    ('to-do-list', dict(run=lambda: pressed('to-do-list', ({'DONE1': '1'}, None), ({'DONE2': '1'}, None), ({'DONE1': '0'}, None), sets=dict(TASK1='Call mom', TASK2='Buy milk')))),
    ('drink-water', dict(run=lambda: pressed('drink-water', ('DRANK', lambda l: l[0] == '2026-12-28 8'), ('LESS', lambda l: l[0] == '2026-12-28 7'), ('LESS', lambda l: l[0] == '2026-12-28 6'), keep='water.txt'))),
    ('drink-water', dict(run=lambda: pressed('drink-water', ('LESS', lambda l: l[0] == '2026-12-28 0'), ('DRANK', None), env={'PIXOO_FACE_NOW': '2026-12-28T08:30'}, sets=dict(STYLE='drops'), keep='water.txt'))),
    ('pixel-pet', dict(run=lambda: pressed('pixel-pet', ('FEED', None), ('PLAY', None), ('CUDDLE', None), sets=dict(NAME='Miso', BORN='2026-11-20'), env={'PIXOO_FACE_NOW': '2026-12-28T23:10'}))),
    ('year-in-pixels', dict(run=lambda: pressed('year-in-pixels', ('GREAT', lambda l: '2026-12-28 great' in l), ('LOW', lambda l: '2026-12-28 low' in l), ('NONE', lambda l: not any('2026' in x for x in l)), ('GOOD', None), keep='year.txt'))),
    ('focus-timer', dict(run=lambda: pressed('focus-timer', ('PAUSE', None), ('PAUSE', None), ('SKIP', None), ('SKIP', None), ('AGAIN', None), env={'PIXOO_FACE_BEGAN': '2026-12-28T18:31'}))),
    ('on-this-day', dict(run=lambda: (lambda w: pressed('on-this-day', ('NEXT', None), ('NEXT', None), env=w.env()))(Web(history))))]
