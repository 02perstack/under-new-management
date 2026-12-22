"""Browser smoke test of an exported Web build (#46). Never certifies product acceptance.

Usage: python -m harness.web_smoke --web EXPORT_DIR --evidence OUT_DIR
Needs `pip install playwright` and an installed Chrome. The export is served unchanged from a local
/under-new-management/ subpath and driven by keyboard, as a player would, with no hook inside the game.
"""
from pathlib import Path
import argparse
import functools
import http.server
import json
import threading

from .artifacts import files
from .core import ROOT, now, write_json

SUBPATH = '/under-new-management/'  # models the GitHub Pages repository path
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
DENY_STORAGE_JS = "IDBFactory.prototype.open = function () { throw new DOMException('denied', 'SecurityError'); };"


def serve(web):
    """Serve `web` under SUBPATH only, so a build that assumes the site root fails."""
    class Handler(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *args): pass

        def send_head(self):
            if not self.path.startswith(SUBPATH):
                self.send_error(404)
                return None
            self.path = '/' + self.path[len(SUBPATH):]
            return super().send_head()

    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Handler, directory=str(web)))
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

    def boot(self, reload=False):
        self.page.reload() if reload else self.page.goto(self.url)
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

    player.keys('Enter', 'Tab', 'Tab', 'Enter', 'Tab', 'Tab', 'Tab', 'Tab', 'Enter')  # Enter workshop; first-shift button, Learn, Play; Sandbox practice
    player.wait(2000)
    first_path = player.export('export-start.json')
    first = json.loads(first_path.read_text(encoding='utf-8'))['current']
    player.close_panel()
    player.keys('Space')
    player.wait(4000)
    player.keys('Space', 'Escape', 'Tab', 'Enter', 'Tab', 'Tab', 'Enter')  # run, pause, save to slot 1
    saved = json.loads(player.export('export-saved.json').read_text(encoding='utf-8'))['current']
    check(saved['minute'] > first['minute'], 'the shift did not run: minute %s' % saved['minute'])
    yield 'start Sandbox practice, run, save and export a portable save'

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
    # Train others, Workshop scenarios, then Import scenario pack.
    player.keys('Tab', 'Tab', 'Tab', 'Enter', 'Enter', 'Tab', 'Tab', 'Tab', 'Tab', 'Tab', 'Enter')
    player.choose_file(pack)
    player.keys('Enter')  # Install
    player.wait(3000)
    stored = [text for key, text in page.evaluate(USERFS_JS).items() if key.endswith('/content-packs.json')]
    check(stored and 'smoke-pack' in stored[0], 'the imported scenario pack is not in browser storage')
    yield 'import a scenario pack'


def failure_notice(player, text):
    player.page.wait_for_function('t => document.body.innerText.includes(t)', arg=text, timeout=120000)


def run(web, evidence):
    from playwright.sync_api import sync_playwright
    web, evidence = Path(web).resolve(), Path(evidence).resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    report = dict(at=now(), scope='local-browser-smoke', subpath=SUBPATH, release_verified=False,
                  web_files=files(web), checks=[], passed=False,
                  limitations=['Served locally; the hosted GitHub Pages address is not tested.',
                               'Headless Chrome with software rendering: no frame rate, sound, touch or other browser.',
                               'Keyboard driven; mouse use and appearance are not checked.'])
    log = []
    server = serve(web)
    url = f'http://127.0.0.1:{server.server_port}{SUBPATH}index.html'
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(channel='chrome', args=GPU_FLAGS)
            report['browser'] = 'Chrome ' + browser.version

            def player(name):
                for done in browser.contexts: done.close()  # a finished page keeps running the game and slows the next check
                page = browser.new_context(viewport={'width': 1440, 'height': 900}, accept_downloads=True).new_page()
                page.on('console', lambda m: log.append(f'{name} console {m.type}: {m.text}'))
                page.on('pageerror', lambda e: log.append(f'{name} pageerror: {e}'))
                return Player(page, url, evidence)

            main = player('journey')
            try:
                for passed in journey(main):
                    report['checks'].append(passed)
                    print('PASS:', passed, flush=True)
                # Godot's own page reports a missing pack; a missing engine escapes it, so export_presets.cfg reports that.
                for missing, notice in (('index.wasm', 'A game file did not load'), ('index.pck', "Failed loading file 'index.pck'")):
                    main = player(missing)
                    main.page.route('**/' + missing, lambda route: route.fulfill(status=404, body='missing'))
                    main.page.goto(url)
                    failure_notice(main, notice)
                    report['checks'].append('a missing %s is explained on the page' % missing)
                    print('PASS:', report['checks'][-1], flush=True)
                main = player('storage-denied')
                main.page.add_init_script(DENY_STORAGE_JS)
                main.boot()
                failure_notice(main, 'This browser is blocking storage')
                report['checks'].append('denied storage is explained on the page')
                print('PASS:', report['checks'][-1], flush=True)
                report['passed'] = True
            except Exception as error:
                report['error'] = f'{type(error).__name__}: {error}'
                main.page.screenshot(path=evidence / 'failure.png')
                print('FAIL:', report['error'])
            browser.close()
    finally:
        server.shutdown()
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
