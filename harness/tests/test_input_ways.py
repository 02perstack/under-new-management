"""#2182: every use of a right click, a wheel, a resting or dragged pointer or a held key is in the list of what still needs a mouse."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MOUSE_ONLY = re.compile(r'MOUSE_BUTTON_(MASK_)?(RIGHT|MIDDLE)|MOUSE_BUTTON_WHEEL|\.mouse_entered|\bis_hovered\(|get_(local|global)_mouse_position|'
                        r'InputEventMouseMotion|\bInput\.is_(physical_)?key_pressed|\bevent\.(shift|ctrl|alt)_pressed')


def mouse_only(text):
    return any(MOUSE_ONLY.search(line) for line in text.splitlines())


class InputWaysTests(unittest.TestCase):
    def test_every_file_that_needs_a_mouse_is_in_the_list(self):
        page = (ROOT / 'docs/ACCESSIBILITY.md').read_text(encoding='utf-8').split('## What still needs a mouse or a keyboard')[1].split('\n## ')[0]
        named = set(re.findall(r'`(game/[\w/]+\.gd)`', page))
        used = {path.relative_to(ROOT).as_posix() for path in (ROOT / 'game').rglob('*.gd') if mouse_only(path.read_text(encoding='utf-8'))}
        self.assertEqual(sorted(used - named), [], 'say in docs/ACCESSIBILITY.md how a finger and a controller do the same')
        self.assertEqual(sorted(named - used), [], 'the list names a file that no longer needs a mouse')

    def test_the_search_finds_what_it_should(self):
        for line in ('if event.button_index==MOUSE_BUTTON_RIGHT:', 'button.mouse_entered.connect(show)', 'if tile.is_hovered():',
                     'if Input.is_key_pressed(KEY_ALT):', 'if event is InputEventMouseMotion:', 'if event.pressed and event.shift_pressed and event.keycode==KEY_F8:'):
            self.assertTrue(mouse_only(line), line)
        self.assertFalse(mouse_only('if event.button_index==MOUSE_BUTTON_LEFT:'))

    def test_a_prompt_on_the_floor_goes_through_device_words(self):
        raw = re.compile(r'L\.[tf]\("[^"]*(Ctrl\+|[Cc]lick |Escape |Press R\b)[^"]*"')
        for name in ('placement_tool', 'floor_hud', 'floor_camera'):
            for line in (ROOT / f'game/ui/{name}.gd').read_text(encoding='utf-8').splitlines():
                if 'set_accessible(' not in line:  # a hint, which a finger and a controller never see
                    self.assertIsNone(raw.search(line), f'{name}: {line.strip()}')


if __name__ == '__main__':
    unittest.main()
