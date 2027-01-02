"""Parts list of a release (SPDX 2.3 JSON): what third-party material the packages hold, with versions, licences and hashes.

Built from the licence files and package manifest that a release already has; anything not known there says NOASSERTION.
"""
import fnmatch
import hashlib
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

UNKNOWN = 'NOASSERTION'
REPO = 'https://github.com/02perstack/under-new-management'
# Family, version (THIRD_PARTY_NOTICES.md), licence and files. test_sbom.py keeps this equal to Art/Fonts.
FONTS = (('Baloo 2', '1.700', 'OFL-1.1', ('Baloo2-Variable.ttf',)),
         ('Nunito', '3.602', 'OFL-1.1', ('Nunito-Variable.ttf',)),
         ('STIX General', '1.0.0', 'LicenseRef-STIX-Font-License',
          ('STIXGeneral.ttf', 'STIXGeneralBol.ttf', 'STIXGeneralItalic.ttf')),
         ('Workshop Signs', '1.000', 'LicenseRef-STIX-Font-License', ('WorkshopSigns.ttf',)))


def engine_parts(text):
    """(name, copyright, licence as Godot writes it) for each part named in GODOT-COPYRIGHT.txt."""
    parts = {}
    for block in re.split(r'\n\s*\n', text):
        fields = {m[1]: ' '.join(m[2].split()) for m in re.finditer(r'^(\w+): ?(.*(?:\n[ \t].*)*)', block, re.M)}
        if 'Files' in fields and 'Comment' in fields:
            seen = parts.setdefault(fields['Comment'], ([], []))
            for value, known in zip((fields.get('Copyright', UNKNOWN), fields.get('License', UNKNOWN)), seen):
                if value not in known: known.append(value)
    return [(name, '; '.join(c), '; '.join(l)) for name, (c, l) in parts.items()]


def assets(root):
    """(path, licence, source, open item) of each picture and sound row in docs/THIRD_PARTY_ASSETS.md; fonts have their own parts."""
    page = Path(root) / 'docs/THIRD_PARTY_ASSETS.md'
    for line in page.read_text(encoding='utf-8').splitlines() if page.is_file() else ():
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if line.startswith('|') and len(cells) == 5 and re.fullmatch(r'`[^`]+`', cells[0]) and cells[1] != 'font':
            yield cells[0].strip('`'), cells[2], cells[3], cells[4]


def tools(root, template_version):
    """(name, version, where from) of what builds the game and is not shipped."""
    root = Path(root)
    pins = root / 'harness/requirements-tools.txt'
    for name, number in re.findall(r'^([\w.-]+)==([\w.]+)', pins.read_text(encoding='utf-8'), re.M):
        yield name, number, f'https://pypi.org/project/{name}/{number}/'
    actions = {}
    for flow in sorted((root / '.github/workflows').glob('*.yml')):
        for name, digest, tag in re.findall(r'uses: ([\w./-]+)@([0-9a-f]{40}) # (\S+)', flow.read_text(encoding='utf-8')):
            actions[name, digest] = tag
    for (name, digest), tag in sorted(actions.items()):
        yield f'{name} {tag}', digest, f'https://github.com/{name}/tree/{digest}'
    yield 'Godot Engine editor', template_version, 'https://github.com/godotengine/godot-builds/releases'
    # Made the pictures in Art/Real; nobody wrote down which version.
    yield 'Blender', UNKNOWN, 'https://www.blender.org/'


def package(name, version, licence, **more):
    ref = 'SPDXRef-' + re.sub(r'[^A-Za-z0-9.]+', '-', name).strip('-')
    return {'SPDXID': ref, 'name': name, 'versionInfo': version, 'downloadLocation': UNKNOWN, 'filesAnalyzed': False,
            'licenseConcluded': UNKNOWN, 'licenseDeclared': licence, 'copyrightText': UNKNOWN, **more}


def build(root, version, commit, archives, template_version):
    """archives: {file name: sha256} of the finished zips. The list inside a package has None: a zip cannot hold its own checksum."""
    root = Path(root)
    licence_text = (root / 'licenses/GODOT-COPYRIGHT.txt').read_text(encoding='utf-8')
    packages, links = [], []

    def link(a, how, b): links.append({'spdxElementId': a, 'relationshipType': how, 'relatedSpdxElement': b})

    def add(item, *holders):
        if any(p['SPDXID'] == item['SPDXID'] for p in packages): raise ValueError('Two parts share the id ' + item['SPDXID'])
        packages.append(item)
        for holder in holders: link(holder, 'CONTAINS', item['SPDXID'])
        return item['SPDXID']

    ships = {name: add(package(name, version, UNKNOWN, packageFileName=name,
                               comment=f'Built from commit {commit}. The licence of the game itself is in LICENSE.',
                               **({'checksums': [{'algorithm': 'SHA256', 'checksumValue': digest}]} if digest else {}))) for name, digest in archives.items()}
    for ref in ships.values(): link('SPDXRef-DOCUMENT', 'DESCRIBES', ref)
    engine = add(package('Godot Engine runtime', template_version, 'MIT', downloadLocation='https://godotengine.org/',
                         comment='The export templates. The Source package holds only the licence texts, not the runtime.'),
                 *(ref for name, ref in ships.items() if '-Source-' not in name))
    for name, holders, licence in engine_parts(licence_text):
        if name == 'Godot Engine': continue
        add(package(f'Godot part: {name}', UNKNOWN, UNKNOWN, copyrightText=holders,
                    comment=f'Licence as named by Godot: {licence}. Godot lists its whole source tree, so a part may be absent from the runtime.'), engine)
    for family, number, licence, files in FONTS:
        for file in files:
            digest = hashlib.sha256((root / 'Art/Fonts' / file).read_bytes()).hexdigest()
            add(package(f'Font {file}', number, licence, packageFileName='Art/Fonts/' + file, comment=f'{family}. The exact upstream commit is not recorded.',
                        checksums=[{'algorithm': 'SHA256', 'checksumValue': digest}]), *ships.values())
    for path, licence, source, open_item in assets(root):
        more = {'packageFileName': path, 'comment': f'Source: {source}. Licence: {licence}. Not known: {open_item}.'}
        if (root / path).is_file(): more['checksums'] = [{'algorithm': 'SHA256', 'checksumValue': hashlib.sha256((root / path).read_bytes()).hexdigest()}]
        add(package(f'Assets {path}', UNKNOWN, UNKNOWN, **more), *ships.values())
    for path in ('index.png', 'index.icon.png', 'index.apple-touch-icon.png'):
        add(package(f'Web page picture {path}', UNKNOWN, UNKNOWN, packageFileName=path,
                    comment='Written by the engine\'s Web export; see "Web loading screen" in THIRD_PARTY_NOTICES.md.'),
            *(ref for name, ref in ships.items() if '-Web-' in name))
    # Tools used to make and test the game; no package holds them.
    for name, number, origin in tools(root, template_version):
        tool = add(package(f'Tool {name}', number, UNKNOWN, downloadLocation=origin))
        for ref in ships.values(): link(tool, 'DEV_TOOL_OF', ref)
    return {'spdxVersion': 'SPDX-2.3', 'dataLicense': 'CC0-1.0', 'SPDXID': 'SPDXRef-DOCUMENT',
            'name': f'Under New Management {version}', 'documentNamespace': f'{REPO}/spdx/{version}/{commit}',
            'creationInfo': {'created': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
                             'creators': ['Tool: under-new-management harness/sbom.py']},
            'hasExtractedLicensingInfos': [{'licenseId': 'LicenseRef-STIX-Font-License', 'name': 'STIX Font License',
                                            'extractedText': (root / 'Art/Fonts/STIX-OFL.txt').read_text(encoding='utf-8')}],
            'packages': packages, 'relationships': links}


def compare(doc, manifest, packed=()):
    """Differences between a parts list and the packages its manifest describes. packed: names inside the .pck files."""
    from .release import ASSETS, FONTS as FONT_TYPES  # it imports this module
    parts = {p['name']: p for p in doc['packages']}
    files = {p['packageFileName']: p for p in doc['packages'] if 'packageFileName' in p}
    hashes = lambda part: [c['checksumValue'] for c in part.get('checksums', [])]

    def listed(path):
        if path.lower().endswith(FONT_TYPES): return path in files  # a font is named itself
        return any(path.startswith(held) if held.endswith('/') else fnmatch.fnmatchcase(path, held) for held in files)

    problems, seen = [], set(packed)
    for name, package in manifest['packages'].items():
        if '-Evidence-' in name: continue
        if hashes(parts.get(name, {})) != [package['sha256']]: problems.append(f'{name}: the parts list has another checksum, or none')
        for member, digest in package['files'].items():
            path = member.split('/', 1)[1] if '-Source-' in name else member
            if path.startswith(('Training/', 'fixtures/', 'tests/')): continue
            seen.add(path)
            if path in files and hashes(files[path]) not in ([], [digest]): problems.append(f'{name}: {path} differs from the parts list')
    problems += [f'{path}: in a package, not in the parts list' for path in sorted(seen) if path.lower().endswith(ASSETS) and not listed(path)]
    problems += [f'{path}: in the parts list, in no package' for path in files if path.startswith('Art/Fonts/') and path not in seen]
    return problems


def write(path, *args):
    with open(path, 'x', encoding='utf-8', newline='') as f: json.dump(build(*args), f, indent=1, ensure_ascii=False)


def main(folder):
    """python -m harness.sbom FOLDER: compare the parts list and the manifest of each candidate, and count what is unknown."""
    end, wrong = '-SBOM.spdx.json', 0
    lists = sorted(Path(folder).glob('*' + end))
    if not lists: print('No parts list in this folder.')
    for path in lists:
        build_name = path.name.removesuffix(end)
        doc, manifest = (json.loads(path.with_name(build_name + e).read_text(encoding='utf-8')) for e in (end, '-MANIFEST.json'))
        problems = compare(doc, manifest)
        for line in problems: print(line)
        print(f"{build_name}: {len(doc['packages'])} parts; {sum(p['versionInfo'] == UNKNOWN for p in doc['packages'])} without a known version; "
              f"{len(problems)} differences. Files inside a .pck are not compared here.")
        wrong += len(problems)
    return 1 if wrong or not lists else 0


if __name__ == '__main__': raise SystemExit(main(sys.argv[1]))
