"""Browser smoke test of an exported Web build (#46). Never certifies product acceptance.

Usage: python -m harness.web_smoke --web EXPORT_DIR --evidence OUT_DIR
Needs `pip install playwright` and an installed Chrome. The export is served unchanged from a local
/under-new-management/ subpath and driven by keyboard, as a player would, with no hook inside the game.
"""
from pathlib import Path
import argparse
import base64
import functools
import http.server
import json
import shutil
import struct
import tempfile
import threading
import time
import zlib

from .artifacts import files
from .core import ROOT, now, write_json
from .release import mark_preview

SUBPATH = '/under-new-management/'  # models the GitHub Pages repository path
SLOW = {'kbit_s': 400, 'latency_ms': 400}  # the "slow 3G" that Chrome's developer tools offer
GPU_FLAGS = ['--use-angle=swiftshader', '--enable-unsafe-swiftshader']  # WebGL 2 on a machine with no GPU
USERFS_JS = """() => new Promise((done, fail) => {
  const open = indexedDB.open('/userfs');
  open.onerror = () => fail(open.error);
  open.onsuccess = () => {
    const out = {};
    open.result.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor().onsuccess = e => {
      const c = e.target.result;
      if (!c) { open.result.close(); done(out); return; }
      if (c.value.contents) out[c.key] = new TextDecoder().decode(c.value.contents);
      c.continue();
    };
  };
})"""
SAVED_JS = """([name, bytes, text]) => new Promise(done => {
  const open = indexedDB.open('/userfs');
  open.onsuccess = () => {
    let found = false;
    open.result.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor().onsuccess = e => {
      const c = e.target.result;
      if (!c) { open.result.close(); done(found); return; }
      const data = c.value.contents;
      if (data && c.key.includes(name) && data.length >= bytes) found = !text || new TextDecoder().decode(data).includes(text);
      c.continue();
    };
  };
})"""
DENY_STORAGE_JS = "IDBFactory.prototype.open = function () { throw new DOMException('denied', 'SecurityError'); };"
NO_WEBGL_JS = 'HTMLCanvasElement.prototype.getContext = () => null;'
NO_WASM_JS = 'delete window.WebAssembly;'
COMMIT = 'abc1234'  # the made-up commit of the marked copy
# Notes when the engine, and not the page's own script, reads the preview mark.
MARK_READ_JS = """Object.defineProperty(window, 'unmPreview', {
  set(value) { this.mark = value; },
  get() { if (new Error().stack.includes('index.js')) this.gameReadMark = true; return this.mark; }});"""
PROGRESS_JS = """() => { const bar = document.querySelector('progress');
  return bar && bar.value > 0 && bar.value < 1 && /\\d+% \\/ \\d+ MB/.test(document.body.innerText); }"""
# The sides of a screenshot that are pure black. The engine paints its bars black; no picture of the game has such a side.
BLACK_SIDES_JS = """async png => {
  const image = new Image();
  image.src = 'data:image/png;base64,' + png;
  await image.decode();
  const w = image.width, h = image.height, ink = new OffscreenCanvas(w, h).getContext('2d');
  ink.drawImage(image, 0, 0);
  const black = box => ink.getImageData(...box).data.every((value, i) => i % 4 === 3 || value === 0);
  return Object.entries({left: [4, 0, 1, h], right: [w - 5, 0, 1, h], top: [0, 4, w, 1], bottom: [0, h - 5, w, 1]})
    .filter(([side, box]) => black(box)).map(([side]) => side);
}"""
SHAPES = ((1440, 900), (1920, 950), (1366, 650), (2560, 950), (1024, 700), (960, 950))  # browser windows, bars and tabs taken off


def serve(web):
    """Serve `web` under SUBPATH only, so a build that assumes the site root fails. `cut` names a file to break off early;
    `gone` answers nothing at all, as after a power cut at the provider."""
    class Handler(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *args): pass

        def handle(self):
            if not server.gone: super().handle()

        def send_head(self):
            if not self.path.startswith(SUBPATH):
                self.send_error(404)
                return None
            self.path = '/' + self.path[len(SUBPATH):]
            return super().send_head()

        def copyfile(self, source, outputfile):
            if self.path == server.cut: outputfile.write(source.read(1000))
            else: super().copyfile(source, outputfile)

    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Handler, directory=str(web)))
    server.cut, server.gone = None, False
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def check(condition, message):
    if not condition: raise AssertionError(message)


class Player:
    """Keys, downloads and file choices on one page. Every wait is Playwright's, so its events keep flowing."""
    def __init__(self, page, url, out):
        self.page, self.url, self.out = page, url, Path(out)

    def wait(self, ms=700): self.page.wait_for_timeout(ms)

    def keys(self, *names):
        for name in names:
            self.page.keyboard.press(name, delay=80)
            self.wait()

    def open(self, url):
        """Go to the page. A browser that has not agreed to this download is asked first (#1685), a reloaded one is not."""
        self.page.goto(url)
        self.page.wait_for_selector('#play:visible', timeout=30000)
        self.page.click('#play')

    def boot(self, reload=False):
        self.page.reload() if reload else self.open(self.url)
        self.started()

    def started(self):
        self.page.wait_for_selector('#status', state='detached', timeout=180000)
        self.wait(5000)

    def export(self, name):
        """Pause, Save game, Export portable save; returns the downloaded save."""
        self.keys('Escape', 'Tab', 'Enter', 'Tab', 'Tab', 'Tab')
        with self.page.expect_download(timeout=30000) as download:
            self.page.keyboard.press('Enter', delay=80)
        path = self.out / name
        download.value.save_as(path)
        self.wait()
        return path

    def close_panel(self): self.keys('Tab', 'Tab', 'Enter')  # from Export: Import, then Back to floor

    def choose_file(self, path):
        self.page.set_input_files('input[type=file]', str(path), timeout=30000)
        self.page.wait_for_selector('dialog', state='detached', timeout=30000)
        self.wait(1500)


def journey(player):
    page = player.page
    player.boot()
    check(page.evaluate('document.activeElement.tagName') == 'CANVAS', 'the canvas does not have focus after boot')
    yield 'boot at the subpath with the canvas focused'

    asked = []
    page.on('request', lambda request: asked.append(request.url) if request.url.startswith('http') else None)
    page.context.set_offline(True)
    player.keys('Enter', 'Tab', 'Tab', 'Tab', 'Enter', 'Tab', 'Tab', 'Tab', 'Tab', 'Enter')  # Enter workshop; first-shift button, small floor, Learn, Play; Sandbox practice (#1699: fewer cards at a first launch)
    player.wait(2000)
    first_path = player.export('export-start.json')
    first = json.loads(first_path.read_text(encoding='utf-8'))['current']
    player.close_panel()
    player.keys('Space')
    player.wait(4000)
    player.keys('Space', 'Escape', 'Tab', 'Enter', 'Tab', 'Tab', 'Enter')  # run, pause, save to slot 1
    saved = json.loads(player.export('export-saved.json').read_text(encoding='utf-8'))['current']
    check(saved['minute'] > first['minute'], 'the shift did not run: minute %s' % saved['minute'])
    check(not asked, f'the running game asked the network for something: {asked}')
    page.context.set_offline(False)
    yield 'without a connection: start Sandbox practice, run, save and export a portable save'

    player.close_panel()
    player.wait(3000)  # the browser writes user:// to IndexedDB after the frame
    player.boot(reload=True)
    player.keys('Enter')  # Continue
    player.wait(2000)
    resumed = json.loads(player.export('export-resumed.json').read_text(encoding='utf-8'))['current']
    check(resumed == saved, 'Continue after reload did not restore the saved shift')
    yield 'reload the same address and Continue'

    player.keys('Tab', 'Enter')  # Import portable save
    player.choose_file(first_path)
    player.keys('Enter')  # Open imported shift
    player.wait(2000)
    imported = json.loads(player.export('export-imported.json').read_text(encoding='utf-8'))['current']
    check(imported == first, 'the imported portable save is not the shift in play')
    yield 'import a portable save'

    scenario = json.loads((ROOT / 'Training/rush-order.json').read_text(encoding='utf-8'))
    pack = player.out / 'smoke-pack.json'
    write_json(pack, {'format': 'work-in-motion-content-pack', 'version': 1, 'id': 'smoke-pack', 'name': 'Smoke pack',
                      'scenarios': [{'id': 'rush', 'name': 'Smoke rush', 'scenario': scenario}]})
    player.boot(reload=True)
    # Train others, past Run your first session to Workshop scenarios, then past the search, the three filters and the list to Import scenario pack.
    player.keys('Tab', 'Tab', 'Tab', 'Enter', 'Tab', 'Enter', 'Tab', 'Tab', 'Tab', 'Tab', 'Tab', 'Tab', 'Enter')
    player.choose_file(pack)
    player.keys('Enter')  # Install
    player.wait(3000)
    stored = [text for key, text in page.evaluate(USERFS_JS).items() if key.endswith('/content-packs.json')]
    check(stored and 'smoke-pack' in stored[0], 'the imported scenario pack is not in browser storage')
    yield 'import a scenario pack'

    # The same browser at another address, as docs/SELF_HOSTING.md gives each client organisation one (#152).
    player.open(player.marked)
    player.started()
    player.wait(3000)
    shared = [key for key, text in page.evaluate(USERFS_JS).items() if 'smoke-pack' in text or 'Smoke rush' in text]
    check(not shared, f'a second address sees what was stored at the first: {shared}')
    yield 'a second address in the same browser sees nothing of the first'


def failure_notice(player, text):
    player.page.wait_for_function('t => document.body.innerText.includes(t)', arg=text, timeout=120000)


def big_files(page):
    """The engine and pack requests of a page from now on."""
    asked = []
    page.on('request', lambda request: asked.append(request.url) if request.url.endswith(('.wasm', '.pck')) else None)
    return asked


def progress(player):
    held = []
    player.page.route('**/index.pck', lambda route: held.append(route))  # left waiting, so the bar stops part of the way
    player.open(player.url)
    player.page.wait_for_function(PROGRESS_JS, timeout=120000)
    check('preview' not in player.page.inner_text('body').lower(), 'an ordinary build calls itself a preview')
    held[0].abort()
    return 'loading shows how much of the download is done, and an ordinary build has no preview mark'


def missing_file(name, player):
    player.page.route('**/' + name, lambda route: route.fulfill(status=404, body='missing'))
    player.open(player.url)
    failure_notice(player, 'A game file did not load')
    failure_notice(player, f"Failed loading file '{name}'")
    return f'a missing {name} is explained on the page'


def lost_connection(player):
    player.server.cut = '/index.wasm'
    try:
        player.open(player.url)
        failure_notice(player, 'A game file did not load')
    finally: player.server.cut = None
    return 'a download that breaks off is explained on the page'


def unsupported(script, notice, player):
    player.page.add_init_script(script)
    asked = big_files(player.page)
    player.page.goto(player.url)
    failure_notice(player, notice)
    check(not asked, f'a browser that cannot run the game downloaded it: {asked}')
    return f'explained without a download: {notice}'


def storage_denied(player):
    player.page.add_init_script(DENY_STORAGE_JS)
    player.boot()
    failure_notice(player, 'This browser is blocking storage')
    return 'denied storage is explained on the page'


def phone(player):
    asked = big_files(player.page)
    player.page.goto(player.url)
    failure_notice(player, 'made for a computer with a keyboard and mouse')
    player.wait(2000)
    player.page.screenshot(path=player.out / 'phone.png')
    check(not asked, f'a phone downloaded the game before the player agreed: {asked}')
    with player.page.expect_request('**/index.pck', timeout=30000): player.page.tap('#play')
    return 'a phone is told what to expect before the download starts'


def stored(player, name, size, text='', seconds=20):
    """Waits until the browser's storage holds a file with this in its name, this many bytes at least and this text."""
    for _ in range(seconds):  # wait_for_function takes a promise for a yes, evaluate waits for its answer
        if player.page.evaluate(SAVED_JS, [name, size, text]): return
        player.wait(1000)
    check(False, f'not in browser storage after {seconds} seconds: {name} {text}')


# From the first screen of a first launch: Show everything (the last button, which goes on to Create), Create, Design a site, the group Drawings, Plan underlay, Load PNG or JPEG.
# tests/trace_drawing_tests.gd presses the same keys in the desktop game. The designer opens on Try it now, with Cancel behind it as on Windows.
TO_DRAWING = 'Enter Shift+Tab Enter Enter Enter Tab Tab Shift+Tab Tab Tab Tab Tab Tab Tab Tab Enter Tab Tab Tab Enter Shift+Tab Shift+Tab'


def plain_png(width, height):
    """A grey PNG, so that the test needs no picture library."""
    def part(kind, data): return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    rows = (b'\0' + b'\x80' * width) * height
    return b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 0, 0, 0, 0)) + part(b'IDAT', zlib.compress(rows)) + part(b'IEND', b'')


def traced_drawing(player):
    """#1953: a drawing is opened in the page, one that is too large is refused, and nothing is sent anywhere."""
    page, sent = player.page, []
    good, heavy = player.out / 'smoke-drawing.png', player.out / 'smoke-too-large.png'
    good.write_bytes(plain_png(600, 400))
    heavy.write_bytes(plain_png(600, 400) + b'\0' * 8 * 1024 * 1024)
    page.context.on('request', lambda request: None if request.url.startswith(('blob:', 'data:')) else sent.append(request.url))
    def connected(socket):
        sent.append(socket.url)
        socket.on('framesent', lambda _: sent.append(f'a message over {socket.url}'))
    page.on('websocket', connected)
    player.boot()
    sent.clear()  # the game itself; a socket opened until now is still listened to
    player.keys(*TO_DRAWING.split(), 'Enter')
    player.choose_file(heavy)
    player.keys('Enter')  # refused: the window is still open on the same button
    player.choose_file(good)
    stored(player, '/underlays/smoke-drawing.png', good.stat().st_size)
    check(not page.evaluate(SAVED_JS, ['/underlays/smoke-too-large.png', 0, '']), 'a drawing over the limit was stored')
    page.screenshot(path=player.out / 'traced-drawing.png')
    player.wait(8000)  # an upload may begin after the file is stored
    check(not sent, f'something was sent while a drawing was opened: {sent}')
    page.evaluate("fetch('index.html?seen').then(() => true)")
    page.evaluate("new WebSocket(location.href.replace('http', 'ws')) && true")
    player.wait()
    check(len(sent) == 2, f'this check does not see requests or sockets: {sent}')
    return 'a drawing is opened under the plan, one over the limit is refused, and no request leaves the page'


# From the first screen of a first launch: Show everything on the Play page, Container terminal, Start the shift, then the button that waits for the next event.
# tests/terminal_keys_tests.gd presses the same keys in the desktop game.
TO_TERMINAL = 'Enter Tab Tab Tab Enter Shift+Tab Shift+Tab Enter Tab Tab Tab Tab Enter Enter Shift+Tab Shift+Tab'


def terminal(player):
    """#2225: a shift of the container terminal starts in the browser and goes on."""
    player.boot()
    player.keys(*TO_TERMINAL.split())
    before = player.page.screenshot()
    player.keys('Enter')
    after = player.page.screenshot(path=player.out / 'terminal.png')
    check(before != after, 'the terminal does not go on')
    stored(player, 'view_settings.cfg', 0, 'last_shift')  # only the page of a shift writes this, when its time goes on
    return 'a shift of the container terminal starts and goes on'


def realistic_floor(player):
    page, asked = player.page, []
    page.on('request', lambda request: asked.append(request.url) if 'real-floor-' in request.url else None)
    to_floor_pictures = ['Tab'] * 5 + ['Enter', 'Enter'] + ['Tab'] * 7  # Small floor, Learn, Play, Train others, Settings (#1699: the rest waits at a first launch); Display and accessibility
    saved = functools.partial(stored, player)
    player.boot()
    check(not asked, 'the realistic pictures were downloaded before anybody chose them')
    player.keys('Enter', *to_floor_pictures, 'Enter', 'ArrowDown', 'ArrowDown', 'Enter')  # Enter workshop; Realistic
    saved('view_settings.cfg', 0, 'real_floor=true', 240)  # set when all of it has arrived
    saved('real-floor-', 80_000_000, '')
    page.screenshot(path=player.out / 'realistic-chosen.png')
    check(len(asked) == 1, f'one download was expected: {asked}')
    player.boot(reload=True)
    player.keys(*to_floor_pictures, 'Enter', 'ArrowUp', 'Enter')  # Drawn; without the pictures these keys would lead to 3D
    saved('view_settings.cfg', 0, 'real_floor=false')
    player.keys('Enter', 'ArrowDown', 'Enter')  # Realistic again
    saved('view_settings.cfg', 0, 'real_floor=true')
    page.screenshot(path=player.out / 'realistic-after-reload.png')
    check(len(asked) == 1, f'the pictures were downloaded again after a reload: {asked}')
    return 'the realistic pictures are downloaded once, when they are chosen, and are still there after a reload'


def window_shapes(player, name):
    for width, height in SHAPES:
        player.page.set_viewport_size({'width': width, 'height': height})
        player.wait(2500)
        png = player.page.screenshot(path=player.out / f'{name}-{width}x{height}.png')
        sides = player.page.evaluate(BLACK_SIDES_JS, base64.b64encode(png).decode())
        check(not sides, f'black bars at {width}x{height} on the {name}: {sides}')


def preview(player):
    page = player.page
    page.add_init_script(MARK_READ_JS)
    page.goto(player.marked)
    failure_notice(player, 'Development preview ' + COMMIT)
    page.click('#play')
    player.started()
    check('development preview' in page.title(), f'the browser tab does not name the preview: {page.title()}')
    check(page.evaluate('window.gameReadMark === true'), 'the game did not read the preview mark')
    page.screenshot(path=player.out / 'preview-first-screen.png')
    player.keys('Enter')  # Enter workshop
    window_shapes(player, 'preview-title')
    player.keys('Tab', 'Tab', 'Tab', 'Enter', 'Tab', 'Tab', 'Tab', 'Tab', 'Enter')  # Play, Sandbox practice
    player.wait(2000)
    window_shapes(player, 'preview-floor')
    return 'the preview is marked on the page and in the game, and no common window shape has black bars'


def first_visit(player):
    """#1685: on a slow line the words and the size come first, a lesson can be read next, and nothing big is asked for."""
    page, asked = player.page, big_files(player.page)
    line = page.context.new_cdp_session(page)
    line.send('Network.enable')
    line.send('Network.emulateNetworkConditions', {'offline': False, 'latency': SLOW['latency_ms'],
              'downloadThroughput': SLOW['kbit_s'] * 125, 'uploadThroughput': SLOW['kbit_s'] * 125})
    began = time.monotonic()
    page.goto(player.url, wait_until='commit')
    page.wait_for_function("document.body && /download of up to \\d+ MB/.test(document.body.innerText)", timeout=60000)
    words = time.monotonic() - began
    check(page.evaluate("typeof Engine === 'undefined'"), 'the words waited for the engine script')
    page.wait_for_selector('#play:visible', timeout=60000)
    button = time.monotonic() - began
    began = time.monotonic()
    page.goto(page.evaluate("document.getElementById('lesson').href"), wait_until='commit')  # a new tab would not be slowed down
    page.wait_for_selector('#next:visible', timeout=60000)
    reading = time.monotonic() - began
    player.wait(1000)
    check(not asked, f'the game was downloaded before the player agreed: {asked}')
    sizes = {name: (player.web / name).stat().st_size for name in ('index.wasm', 'index.pck')}
    game = sum(sizes.values()) * 8 / 1000 / SLOW['kbit_s']
    player.report['slow_connection'] = {**SLOW, 'words_s': round(words, 1), 'play_button_s': round(button, 1), 'lesson_s': round(reading, 1),
        'game_files_bytes': sizes, 'game_minutes_calculated': round(game / 60, 1)}
    check(words < 5 and reading < 10, f'too slow at {SLOW}: words after {words:.1f} s, lesson after {reading:.1f} s')
    return f'on a slow line the words come after {words:.1f} s and the lesson after {reading:.1f} s, before anything big'


# The small screens of cheap phones, in CSS pixels, and one with twice the text. No real phone is behind them.
SMALL = ((320, 480), (360, 640), (412, 732))
FITS_JS = """() => { const wide = document.documentElement.scrollWidth - innerWidth;
  const small = [...document.querySelectorAll('button')].filter(b => b.offsetParent && (b.offsetHeight < 48 || b.offsetWidth < 48));
  return wide > 0 ? `${wide} pixels too wide` : small.length ? `a small button: ${small[0].textContent}` : ''; }"""


def read_lesson(player, page, best):
    """Every page of the phone lesson by touch, with the `best` answer or the first one; returns the pages read."""
    read = []
    while True:
        read.append(page.inner_text('#step') + page.inner_text('#page'))
        check(not page.evaluate(FITS_JS), f'{page.viewport_size}: {page.evaluate(FITS_JS)} on {read[-1][:40]}')
        if page.locator('#page button').count():
            check(page.is_disabled('#next'), 'a question can be passed without an answer')
            answers = page.evaluate("JSON.parse(document.getElementById('lesson').textContent).steps.map(s => (s.options || []).findIndex(o => o.best))")
            page.locator('#page button').nth(answers[len(read) - 1] if best else 0).tap()
            check(page.is_visible('#why'), 'an answer gets no explanation')
        if not page.is_visible('#next'): return read
        page.tap('#next')


def phone_lesson(player):
    """#1682: the whole lesson by touch on small screens, and a page that is still there after the tab was closed."""
    page, address = player.page, player.url.replace('index.html', 'lesson.html')
    for width, height in SMALL:
        page.set_viewport_size({'width': width, 'height': height})
        page.goto(address)
        read = read_lesson(player, page, best=True)
        check('4 of 4' in read[-1], f'the best answers are not counted: {read[-1]}')
        page.tap('#language')
        check('Página' in page.inner_text('#step') and not page.evaluate(FITS_JS), 'the Spanish page does not fit')
        page.tap('#language')
        page.tap('#again')
    page.screenshot(path=player.out / 'phone-lesson.png')
    check('0 of 4' not in page.inner_text('#page') and page.inner_text('#step').startswith('Page 1 '), 'the lesson does not start again')
    for _ in range(5): page.tap('#next')
    page.locator('#page button').nth(0).tap()
    page.screenshot(path=player.out / 'phone-lesson-answer.png')
    here = page.inner_text('#page')
    page.close()
    again = player.page = player.context.new_page()
    again.goto(address)
    check(again.inner_text('#page') == here and 'where you stopped' in again.inner_text('#note'), 'a closed lesson does not open at its place')
    again.evaluate("document.body.style.fontSize = '38px'")
    check(again.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'the lesson does not fit with text twice as large')
    return f'the phone lesson is read by touch on {len(SMALL)} small screens and opens again at the same page'


def without_connection(player):
    """#1689: after one visit the lesson, the page and the game open again with the line cut."""
    page, lesson = player.page, player.url.replace('index.html', 'lesson.html')
    player.boot()
    page.goto(lesson)
    for _ in range(3): page.click('#next')
    here = page.inner_text('#page')
    player.wait(3000)  # the copy of the game is written behind the page
    player.server.gone = True
    try:
        page.reload()
        check(page.inner_text('#page') == here, 'the lesson does not open at its place without a connection')
        page.goto(player.url)
        player.started()
        page.screenshot(path=player.out / 'without-connection.png')
    finally: player.server.gone = False
    return 'without a connection the lesson opens at the same page, and the game starts again'


PHONE = dict(viewport={'width': 844, 'height': 390}, is_mobile=True, has_touch=True)
PAGES = (  # name, check of one fresh page, browser options; each check returns what it showed
    ('progress', progress, {}),
    ('index.wasm', functools.partial(missing_file, 'index.wasm'), {}),
    ('index.pck', functools.partial(missing_file, 'index.pck'), {}),
    ('lost-connection', lost_connection, {}),
    ('no-webgl', functools.partial(unsupported, NO_WEBGL_JS, 'WebGL 2 is missing or switched off'), {}),
    ('no-wasm-spanish', functools.partial(unsupported, NO_WASM_JS, 'no tiene WebAssembly'), {'locale': 'es-ES'}),
    ('storage-denied', storage_denied, {}),
    ('phone', phone, PHONE),
    ('first-visit', first_visit, {}),
    ('phone-lesson', phone_lesson, dict(PHONE, viewport={'width': 360, 'height': 640})),
    ('without-connection', without_connection, {'service_workers': 'allow'}),
    ('traced-drawing', traced_drawing, {}),
    ('terminal', terminal, {}),
    ('realistic-floor', realistic_floor, {}),
    ('preview', preview, {}),
)


def run(web, evidence):
    from playwright.sync_api import sync_playwright
    web, evidence = Path(web).resolve(), Path(evidence).resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    report = dict(at=now(), scope='local-browser-smoke', subpath=SUBPATH, release_verified=False,
                  web_files=files(web), checks=[], passed=False,
                  limitations=['Served locally; the hosted GitHub Pages address is not tested.',
                               'Headless Chrome with software rendering: no frame rate, sound, real phone or other browser.',
                               'Keyboard driven; mouse use and appearance are not checked.'])
    log = []
    temp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
    marked = Path(temp.name) / 'marked'
    shutil.copytree(web, marked)
    mark_preview(marked, COMMIT)
    servers = [serve(web), serve(marked)]
    url, marked_url = [f'http://127.0.0.1:{server.server_port}{SUBPATH}index.html' for server in servers]

    def passed(what):
        report['checks'].append(what)
        print('PASS:', what, flush=True)

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(channel='chrome', args=GPU_FLAGS)
            report['browser'] = 'Chrome ' + browser.version

            def player(name, **options):
                for done in browser.contexts: done.close()  # a finished page keeps running the game and slows the next check
                page = browser.new_context(**{'viewport': {'width': 1440, 'height': 900}, 'accept_downloads': True, 'service_workers': 'block', **options}).new_page()
                page.on('console', lambda m: log.append(f'{name} console {m.type}: {m.text}'))
                page.on('pageerror', lambda e: log.append(f'{name} pageerror: {e}'))
                made = Player(page, url, evidence)
                made.server, made.marked, made.web, made.report, made.context = servers[0], marked_url, web, report, page.context
                return made

            main = player('journey')
            try:
                for what in journey(main): passed(what)
                for name, look, options in PAGES:
                    main = player(name, **options)
                    passed(look(main))
                report['passed'] = True
            except Exception as error:
                report['error'] = f'{type(error).__name__}: {error}'
                main.page.screenshot(path=evidence / 'failure.png')
                print('FAIL:', report['error'])
            browser.close()
    finally:
        for server in servers: server.shutdown()
        temp.cleanup()
        (evidence / 'browser.log').write_text('\n'.join(log) + '\n', encoding='utf-8')
        write_json(evidence / 'report.json', report)
    return report


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--web', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    args = parser.parse_args(argv)
    return int(not run(args.web, args.evidence)['passed'])


if __name__ == '__main__': raise SystemExit(main())
