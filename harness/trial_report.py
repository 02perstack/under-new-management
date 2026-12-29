"""Check a trial report before it is published: every heading of the template, and nothing that points to a person.

usage: python -m harness.trial_report REPORT.md
It cannot recognise a name; the template asks for a second reader.
"""
import re, sys
from pathlib import Path

TEMPLATE = Path(__file__).resolve().parents[1] / 'docs/trial/report.md'
PERSONAL = {
    'e-mail address': r'[\w.+-]+@[\w-]+(\.[\w-]+)+',
    'telephone number': r'(?<![\w/.-])(?!\d{4}-\d{2}-\d{2}(?!\d))(\+|\(?0)?\d[\d ()./-]{7,}\d(?![\w/-])',
    'participant code': r'\bP\d{2,3}\b',
}


def headings(text):
    return re.findall(r'^## (.+?)\s*$', text, re.M)


def problems(text):
    """What has to change first, as (line number, reason); line 0 is the whole page."""
    found = [(0, f'heading missing: {h}') for h in headings(TEMPLATE.read_text(encoding='utf-8')) if h not in headings(text)]
    for number, line in enumerate(text.splitlines(), 1):
        found += [(number, name) for name, pattern in PERSONAL.items() if re.search(pattern, line)]
    return found


if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit(__doc__)
    result = problems(Path(sys.argv[1]).read_text(encoding='utf-8'))
    for number, reason in result: print(f'line {number}: {reason}' if number else reason)
    if not result: print('Nothing found. Names cannot be recognised: let a second person read it.')
    sys.exit(bool(result))
