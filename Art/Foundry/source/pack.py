"""python Art/Foundry/source/pack.py: packs models/*.glb into models.zip, the one file the game reads and ships."""
import zipfile
from pathlib import Path

FOUNDRY = Path(__file__).resolve().parents[1]

with zipfile.ZipFile(FOUNDRY / 'models.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as pack:
    for model in sorted((FOUNDRY / 'models').glob('*.glb')):
        entry = zipfile.ZipInfo(model.name)  # fixed date, so the same models give the same file
        entry.compress_type = zipfile.ZIP_DEFLATED
        pack.writestr(entry, model.read_bytes())
