"""Parts list of a release (SPDX 2.3 JSON): what third-party material the packages hold, with versions, licences and hashes.

Built from the licence files and package manifest that a release already has; anything not known there says NOASSERTION.
"""
import hashlib
import json
import re
from datetime import datetime, timezone
from pathlib import Path

UNKNOWN = 'NOASSERTION'
REPO = 'https://github.com/02perstack/under-new-management'
# Family, version (THIRD_PARTY_NOTICES.md), licence and files. test_sbom.py keeps this equal to Art/Fonts.
FONTS = (('Baloo 2', '1.700', 'OFL-1.1', ('Baloo2-Variable.ttf',)),
         ('Nunito', '3.602', 'OFL-1.1', ('Nunito-Variable.ttf',)),
         ('STIX General', '1.0.0', 'LicenseRef-STIX-Font-License',
          ('STIXGeneral.ttf', 'STIXGeneralBol.ttf', 'STIXGeneralItalic.ttf')))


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
    # Tools used to make pictures and to test the web build; no package holds them.
    for name, number in re.findall(r'^([\w.-]+)==([\w.]+)', (root / 'harness/requirements-tools.txt').read_text(encoding='utf-8'), re.M):
        tool = add(package(f'Tool {name}', number, UNKNOWN, downloadLocation=f'https://pypi.org/project/{name}/{number}/'))
        for ref in ships.values(): link(tool, 'DEV_TOOL_OF', ref)
    return {'spdxVersion': 'SPDX-2.3', 'dataLicense': 'CC0-1.0', 'SPDXID': 'SPDXRef-DOCUMENT',
            'name': f'Under New Management {version}', 'documentNamespace': f'{REPO}/spdx/{version}/{commit}',
            'creationInfo': {'created': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
                             'creators': ['Tool: under-new-management harness/sbom.py']},
            'hasExtractedLicensingInfos': [{'licenseId': 'LicenseRef-STIX-Font-License', 'name': 'STIX Font License',
                                            'extractedText': (root / 'Art/Fonts/STIX-OFL.txt').read_text(encoding='utf-8')}],
            'packages': packages, 'relationships': links}


def write(path, *args):
    with open(path, 'x', encoding='utf-8', newline='') as f: json.dump(build(*args), f, indent=1, ensure_ascii=False)
