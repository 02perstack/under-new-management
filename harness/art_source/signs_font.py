"""Art/Fonts/WorkshopSigns.ttf: the arrows, ticks and other signs that Nunito lacks, cut out of STIX General.

Godot gives every line the height of its tallest font, fallbacks included, so the small font has the line height of Nunito.
The licence of STIX reserves its name, so the cut has a name of its own. Needs fontTools: python harness/art_source/signs_font.py
"""
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

FONTS = Path(__file__).resolve().parents[2] / 'Art/Fonts'
SIGNS = '←↑→↓σ█░■▲▶►▼◀◄●★☆✓'
NAME = 'Workshop Signs'


def build():
    font = TTFont(FONTS / 'STIXGeneral.ttf', recalcTimestamp=False)
    missing = [sign for sign in SIGNS if ord(sign) not in font.getBestCmap()]
    if missing:
        raise SystemExit(f'not in the source font: {missing}')
    options = subset.Options(name_IDs=[0, 1, 2, 3, 4, 5, 6, 13, 14], hinting=False, notdef_outline=True)
    cutter = subset.Subsetter(options)
    cutter.populate(text=SIGNS)
    cutter.subset(font)
    body = TTFont(FONTS / 'Nunito-Variable.ttf')['hhea']
    font['hhea'].ascent, font['hhea'].descent, font['hhea'].lineGap = body.ascent, body.descent, 0
    table = font['OS/2']
    table.sTypoAscender, table.sTypoDescender, table.sTypoLineGap = body.ascent, body.descent, 0
    table.usWinAscent, table.usWinDescent = body.ascent, -body.descent
    for entry in font['name'].names:
        changed = {1: NAME, 2: 'Regular', 3: f'{NAME} 1.000', 4: NAME, 5: 'Version 1.000', 6: 'WorkshopSigns-Regular'}.get(entry.nameID)
        if changed:
            entry.string = changed
    font.save(FONTS / 'WorkshopSigns.ttf')


if __name__ == '__main__':
    build()
