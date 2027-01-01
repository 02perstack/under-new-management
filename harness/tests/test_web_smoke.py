"""The browser smoke test runs one page at a time (fake browser; no Chrome or Playwright needed)."""
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

from harness import web_smoke


class FakeBrowser:
    version = '1'

    def __init__(self): self.made, self.most = [], 0

    @property
    def contexts(self): return [c for c in self.made if not c.close.called]

    def new_context(self, **_):
        self.made.append(MagicMock())
        self.most = max(self.most, len(self.contexts))
        return self.made[-1]

    def close(self): pass


class WebSmokeTests(unittest.TestCase):
    def smoke(self, notice=None):
        browser, api = FakeBrowser(), MagicMock()
        api.sync_playwright.return_value.__enter__.return_value.chromium.launch.return_value = browser
        with tempfile.TemporaryDirectory() as temp, patch.dict(sys.modules, {'playwright': MagicMock(), 'playwright.sync_api': api}), \
             patch.object(web_smoke, 'journey', lambda player: iter(['journey'])), \
             patch.object(web_smoke, 'PAGES', [(name, MagicMock(side_effect=notice, return_value=name), {}) for name in 'abc']):
            (Path(temp)/'web').mkdir()
            (Path(temp)/'web/index.html').write_text("window.unmPreview = '';")
            return browser, web_smoke.run(Path(temp)/'web', Path(temp)/'out')

    def test_a_finished_page_is_closed_before_the_next_check_and_every_check_runs(self):
        browser, report = self.smoke()
        self.assertTrue(report['passed'])
        self.assertEqual(4, len(report['checks']))
        self.assertEqual((4, 1), (len(browser.made), browser.most))

    def test_a_failing_check_still_fails_and_pictures_its_own_page(self):
        browser, report = self.smoke(notice=AssertionError('no notice'))
        self.assertFalse(report['passed'])
        self.assertEqual(['journey'], report['checks'])
        browser.made[-1].new_page.return_value.screenshot.assert_called_once()
        browser.made[-1].close.assert_not_called()

    def traced(self, *leaks):
        """Runs the drawing check on a fake page that sends `leaks` while the drawing is opened, and then the one request of the check itself."""
        player, heard = MagicMock(), {}
        player.page.context.on.side_effect = lambda event, hear: heard.update({event: hear})
        player.choose_file.side_effect = lambda path: [heard['request'](MagicMock(url=url)) for url in leaks]
        def evaluate(script, arg=None):
            if 'fetch(' in script: heard['request'](MagicMock(url='http://127.0.0.1/index.html?seen'))
            return bool(arg) and 'too-large' not in arg[0]
        player.page.evaluate.side_effect = evaluate
        with tempfile.TemporaryDirectory() as temp:
            player.out = Path(temp)
            return web_smoke.traced_drawing(player)

    def test_a_drawing_that_is_sent_somewhere_fails_the_check(self):
        self.assertIn('no request leaves', self.traced('blob:http://127.0.0.1/1'))
        with self.assertRaisesRegex(AssertionError, 'example.org'): self.traced('https://example.org/upload')


if __name__ == '__main__': unittest.main()
