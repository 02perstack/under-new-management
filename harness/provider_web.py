"""Make one browser edition per client organisation (#152): a copy of the Web export with the provider's name and logo built in.

    python -m harness.provider_web --web ../unm-web --out ../sites acme.json globex.json

Each brand pack (made in the game: Create > Brand pack) becomes a folder named after its file. Serve each folder on its own
address, so that a browser keeps the organisations' saves apart (docs/SELF_HOSTING.md).
"""
import argparse
import json
import shutil
from pathlib import Path

EMPTY = "window.unmBrand = '';"
MAX_BYTES = 360448  # MAX_FILE_BYTES in game/ui/brand_pack.gd, which checks the pack again and in full


def brand_text(path):
    text = Path(path).read_text(encoding='utf-8-sig')
    if len(text.encode()) > MAX_BYTES: raise ValueError(f'{path}: the brand pack is too large')
    try: pack = json.loads(text)
    except ValueError: raise ValueError(f'{path}: not valid JSON') from None
    if not isinstance(pack, dict) or pack.get('format') != 'work-in-motion-brand' or not pack.get('name') or not pack.get('logo'):
        raise ValueError(f'{path}: not a brand pack from Create > Brand pack')
    return text


def make(web, out, brand):
    """Copy the export to out/<brand file name> and write the pack into the page. Never overwrites a folder."""
    text, target = brand_text(brand), Path(out) / Path(brand).stem
    page = (Path(web) / 'index.html').read_text(encoding='utf-8')
    if page.count(EMPTY) != 1: raise ValueError('index.html has no single place for the brand')
    shutil.copytree(web, target)
    # "<" is written as an escape, so that nothing in the pack can end the script.
    value = json.dumps(text).replace('<', '\\u003c')
    (target / 'index.html').write_text(page.replace(EMPTY, f'window.unmBrand = {value};'), encoding='utf-8', newline='\n')
    return target


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--web', type=Path, required=True, help='folder of the Web export')
    ap.add_argument('--out', type=Path, required=True, help='folder that receives one folder per organisation')
    ap.add_argument('brands', type=Path, nargs='+', help='brand pack files')
    a = ap.parse_args(argv)
    try:
        for brand in a.brands: print(make(a.web, a.out, brand))
    except (OSError, ValueError) as e:
        print('FAILED:', e)
        return 1
    return 0


if __name__ == '__main__': raise SystemExit(main())
