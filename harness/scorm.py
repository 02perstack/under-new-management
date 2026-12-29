"""#145: wraps an exported web build and one case into a SCORM 1.2 package for a learning platform.

The package reports practice: completion and the score, without pass or fail (#1548). A learner can change what a browser sends.

    godot --headless --path . --export-release Web <web>/index.html
    python -m harness.scorm Training/rush-order.json --web <web> --out rush-order-scorm.zip
"""
import argparse
import json
import sys
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape, quoteattr

from .core import ROOT
from .release import NOTICES

WARNING = ('A learner can change the result that a browser sends, so a pass from this package proves nothing. '
           'For an assessed result, watch the learner and score the run yourself (docs/PASS_MARKS.md). '
           'To send pass or fail anyway, add --i-accept-that-learners-can-change-it')
BRIDGE = Path(__file__).with_name('scorm_bridge.js')
# #1016: per-case pass marks (draft, docs/PASS_MARKS.md); the platform's own mastery score replaces them.
MARKS = Path(ROOT) / 'game/data/pass_marks.json'


def case_mark(case, marks=MARKS):
    """The case's on-time pass mark, the type default if the case is not listed, or None when the outcome cannot tell a pass."""
    outcome = json.loads(Path(marks).read_text(encoding='utf-8'))['case_outcome']
    entry = outcome['cases'].get(Path(case).stem)
    return outcome['default'] if entry is None else entry['mark']


def manifest(title, identifier, pass_mark, files):
    # No mastery score where the case has no pass mark, so the platform does not turn "completed" into pass or fail.
    mastery = '' if pass_mark is None else f'        <adlcp:masteryscore>{pass_mark}</adlcp:masteryscore>\n'
    listed = '\n'.join(f'      <file href={quoteattr(name)}/>' for name in files)
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<manifest identifier={quoteattr(identifier)} version="1.0"
    xmlns="http://www.imsproject.org/xsd/imscp_rootv1p1p2"
    xmlns:adlcp="http://www.adlnet.org/xsd/adlcp_rootv1p2">
  <metadata><schema>ADL SCORM</schema><schemaversion>1.2</schemaversion></metadata>
  <organizations default="org">
    <organization identifier="org">
      <title>{escape(title)}</title>
      <item identifier="case" identifierref="game">
        <title>{escape(title)}</title>
{mastery}      </item>
    </organization>
  </organizations>
  <resources>
    <resource identifier="game" type="webcontent" adlcp:scormtype="sco" href="index.html">
{listed}
    </resource>
  </resources>
</manifest>
'''


LESSON = 'hazard:'


def hazard_title(lesson, root=ROOT):
    for path in sorted((Path(root) / 'Training/plant-hazards').glob('*.json')):
        for entry in json.loads(path.read_text(encoding='utf-8'))['cases']:
            if entry['id'] == lesson: return entry['title']
    raise ValueError(f'No hazard lesson has the id {lesson}')


def package(case, web, out, mark=None, root=ROOT, accepted=False):
    """case: a case file, or hazard:<lesson id>. A hazard lesson reports completion only, so it takes no mark.
    mark: None for no pass or fail, 'case' for the case's own mark from MARKS, or a whole number 0..100.
    accepted: the person who builds the package has read WARNING; without that no mark goes in."""
    lesson = str(case).removeprefix(LESSON) if str(case).startswith(LESSON) else None
    if lesson is not None and mark not in ('case', None): raise ValueError('A hazard lesson has no score, so it takes no pass mark')
    if mark is not None and not accepted: raise ValueError(WARNING)
    case, web, out = Path(case), Path(web), Path(out)
    pass_mark = None if lesson is not None else case_mark(case) if mark == 'case' else mark
    if pass_mark is not None and not (isinstance(pass_mark, int) and 0 <= pass_mark <= 100): raise ValueError('The pass mark is a whole number from 0 to 100')
    if lesson is None:
        text = case.read_text(encoding='utf-8')
        data = json.loads(text)
        name = data.get('name') if isinstance(data, dict) else None
    else:
        text, name = json.dumps({'hazard_lesson': lesson}), hazard_title(lesson, root)
    # The game validates the whole case when it opens it; try the package before giving it to learners.
    if lesson is None and (not isinstance(name, str) or not data.get('orders')):
        raise ValueError(f'Not a case with a name and orders: {case}')
    files = {p.relative_to(web).as_posix(): p for p in sorted(web.rglob('*')) if p.is_file() and p.name != '.nojekyll'}
    for needed in ('index.html', 'index.js', 'index.pck', 'index.wasm'):
        if needed not in files: raise ValueError(f'Not a web export, {needed} is missing: {web}')
    files.update({name: Path(root) / name for name in NOTICES})
    page = files.pop('index.html').read_text(encoding='utf-8')
    if '</head>' not in page: raise ValueError('index.html has no </head> to load the bridge from')
    added = {
        'index.html': page.replace('</head>', '<script src="unm_case.js"></script><script src="unm_scorm.js"></script></head>', 1),
        'unm_case.js': 'window.unmCase = %s;\n' % json.dumps({'text': text, 'passMark': pass_mark}),
        'unm_scorm.js': BRIDGE.read_text(encoding='utf-8'),
    }
    xml = manifest(f'{name} (practice)', 'unm-' + (lesson or case.stem), pass_mark, sorted([*files, *added]))
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('imsmanifest.xml', xml)
        for name, content in added.items(): z.writestr(name, content)
        for name, path in files.items(): z.write(path, name)
    return out


def main(argv=None):
    parser = argparse.ArgumentParser(description='Package a case for a SCORM 1.2 learning platform')
    parser.add_argument('case', help='case file, for example Training/rush-order.json, or hazard:<lesson id>, for example hazard:machine-guarding')
    parser.add_argument('--web', required=True, help='folder holding the exported Web build')
    parser.add_argument('--out', required=True, help='zip file to write')
    parser.add_argument('--pass-mark', type=lambda text: text if text == 'case' else int(text),
                        help="send pass or fail: the on-time percentage that passes, or 'case' for the case's own mark in game/data/pass_marks.json (default: completion and score only)")
    parser.add_argument('--i-accept-that-learners-can-change-it', dest='accepted', action='store_true', help='needed with --pass-mark: a result from a browser is not proof')
    args = parser.parse_args(argv)
    try:
        print(package(args.case, args.web, args.out, args.pass_mark, accepted=args.accepted))
    except (ValueError, OSError) as exc:
        print('BLOCKED: ' + str(exc), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__': sys.exit(main())
