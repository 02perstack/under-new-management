"""Put beside the browser game what it does not hold itself: the phone lesson, the script that opens both without a connection, and
a zip of the realistic floor pictures, which is fetched only when somebody chooses them.

usage: python -m harness.real_pack SITE_FOLDER   (after Godot has imported the project)
The game looks for the name made here: game/render/real_download.gd.
"""
import hashlib, re, shutil, sys, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BESIDE = {'lesson.html': 'Training/Phone-Lesson.html', 'offline.js': 'game/web/offline.js'}


def pack_all(site, root=ROOT):
    for name, source in BESIDE.items(): shutil.copyfile(Path(root) / source, Path(site) / name)
    return pack(site, root)


def pack(site, root=ROOT):
    """Picture settings and imported pictures under the paths the game loads them from."""
    root, pictures = Path(root), Path(root) / 'Art/Real'
    target = Path(site) / f"real-floor-{hashlib.md5((pictures / 'pictures.json').read_bytes()).hexdigest()[:12]}.zip"
    with zipfile.ZipFile(target, 'w', zipfile.ZIP_STORED) as z:  # WebP inside: nothing left to squeeze
        for settings in sorted(pictures.glob('*.webp.import')):
            text = settings.read_text(encoding='utf-8')
            z.writestr(settings.relative_to(root).as_posix(), text)
            imported = re.search(r'^path="res://(.*)"', text, re.M)[1]
            z.write(root / imported, imported)
    return target


if __name__ == '__main__': print(pack_all(sys.argv[1]))
