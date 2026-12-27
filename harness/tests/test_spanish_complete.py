"""#1004 criterion 3: a text the player can read has a Spanish entry. Reads the source, so it also covers pages no test opens."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STRING = r'"((?:[^"\\]|\\.)+)"'
SHOWN = re.compile(r'(?:\bL\.[tf]\(\s*(?:\[\s*)?|\badd_action\(\s*|\.(?:text|tooltip_text|placeholder_text|title|dialog_text|ok_button_text|accessibility_name)\s*=\s*)' + STRING)
ERROR = re.compile(r'"error":\s*' + STRING)
STATUS = re.compile(r'\bset_status\((.*)')
# The statistics and the catalogue file check their callers; a player never sees those errors. The shortage is a pattern of its own.
NOT_SHOWN = {'stats.gd', 'workplace_catalogue.gd'}
PATTERN = {'Packaging shortage: %s needs %d %s, %d on hand.'}
TABLES = ['localization.gd', 'localization_es.gd', 'learning_es.gd']


def spanish():
    text = '\n'.join((ROOT / 'game/ui' / name).read_text(encoding='utf-8') for name in TABLES)
    return set(re.findall(r'"((?:[^"\\]|\\.)*)"\s*:\s*"', text))


def shown(source):
    """(line, text) for every literal a page, a button or the status line shows. A status line is a sentence of its own."""
    for number, line in enumerate(source.splitlines(), 1):
        found = SHOWN.findall(line)
        for call in STATUS.findall(line): found += [text for text in re.findall(STRING, call) if text.endswith('.') and ' ' in text]
        found += [text for text in ERROR.findall(line) if text.endswith('.') and ' ' in text and text not in PATTERN]
        for text in found:
            if re.search(r'[A-Za-z]{3}', re.sub(r'%[-+0-9.]*[a-z]', '', text)): yield number, text


class SpanishCompleteTest(unittest.TestCase):
    maxDiff = None

    def test_every_shown_text_has_spanish(self):
        known = spanish()
        missing = [f'{path.relative_to(ROOT).as_posix()}:{number}: {text}' for path in sorted((ROOT / 'game').rglob('*.gd')) if path.name not in TABLES and path.name not in NOT_SHOWN
                   for number, text in shown(path.read_text(encoding='utf-8')) if text not in known]
        self.assertEqual([], missing, 'add these to game/ui/localization_es.gd')

    def test_the_scan_sees_a_missing_text(self):
        source = 'button.text="Not in the table"\nx=L.f("Nor is %s",y)\ngame.set_status("Nor this." if on else "Or this.")\nkey="internal"\nreturn {"error":"Nor that."}\n'
        self.assertEqual(['Not in the table', 'Nor is %s', 'Nor this.', 'Or this.', 'Nor that.'], [text for _, text in shown(source)])


if __name__ == '__main__': unittest.main()
