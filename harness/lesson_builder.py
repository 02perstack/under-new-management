"""Write a method module from a short Python script, so that no one types the JSON of a lesson by hand.

The script imports these helpers, calls `module(...)` once and is run from the repository folder:
`python my_lesson.py`. The file lands in Training/modules/; docs/METHOD_MODULES.md explains every part of it.
Numbers in the Spanish text are written the Spanish way for you: $8,000.50 becomes 8.000,50 $."""
import json
import re
from .core import ROOT

LEVELS = {0: ('Not yet', 'Aún no'), 1: ('Partly', 'Parcial'), 2: ('Secure', 'Seguro')}  # SCALE in game/sim/rubric_engine.gd


def T(en, es, **more):
    return {'en': en, 'es': es, **more}


def slip(en, es, misconception):
    """The text of a wrong answer that shows a misconception."""
    return T(en, es, misconception=misconception)


def source(cite, url, jurisdiction, checked, kind='university', **more):
    """`checked` is the day on which you opened and read the page, so it has no default."""
    return {'cite': cite, 'status': 'confirmed', 'type': kind, 'url': url, 'jurisdiction': jurisdiction, 'checked': checked, **more}


def level(number, descriptor, when=None):
    """`when` lists what must all hold: [('s1:ok.mtbf', 'eq', True), ...]."""
    entry = {'level': number, 'name': T(*LEVELS[number]), 'descriptor': descriptor}
    if when: entry['when'] = {'all': [{'metric': metric, test: value} for metric, test, value in when]}
    return entry


def ok(scenario, ids):
    """Conditions for `level`: these answers of one scenario are right."""
    return [(f'{scenario}:ok.{id}', 'eq', True) for id in ids]


def misconception(id, title, explain, exposed_by, *picks):
    """Named when an error or slip carries its id, or, with `picks`, when the player chose them: ('pick.saw.plan', 'none')."""
    detect = [{'metric': metric, 'eq': value} for metric, value in picks or [('misconception.'+id, True)]]
    return {'id': id, 'title': title, 'explain': explain, 'exposed_by': exposed_by, 'detect': {'any': detect}}


def number(id, label, width=110, low=0, high=99999):
    return {'id': id, 'kind': 'number', 'min': low, 'max': high, 'width': width, 'label': label}


def choice(id, label, options, width=200):
    return {'id': id, 'kind': 'choice', 'width': width, 'label': label, 'choices': [{'id': key, 'label': text} for key, text in options]}


def weighted(id, label, of, weights, width=110):
    return {'id': id, 'kind': 'computed', 'op': 'weighted_sum', 'of': of, 'weights': weights, 'width': width, 'label': label}


def register(id, title, columns, rows, cells=None, **more):
    table = {'id': id, 'title': title, 'columns': columns, 'rows': [{'id': key, 'label': label} for key, label in rows], **more}
    if cells: table['answer'] = {**table.get('answer', {}), 'cells': cells}
    return table


def cell(accept, why, errors=None):
    """`errors`: {the exact wrong entry: text or slip}."""
    entry = {'accept': accept if isinstance(accept, list) else [accept], 'why': why}
    if errors: entry['errors'] = {str(key): text for key, text in errors.items()}
    return entry


def item(id, label, expect, why, tolerance=0, errors=()):
    """One figure to work out. `expect` is a number or {'stat': ..., 'args': [...]}; `errors` lists (near, tolerance, misconception or '', why)."""
    entry = {'id': id, 'label': label, 'expect': expect if isinstance(expect, dict) else {'value': expect}, 'tolerance': tolerance, 'why': why}
    if errors:
        entry['errors'] = [{'near': near, 'tolerance': within, **({'misconception': named} if named else {}), 'why': text}
                           for near, within, named, text in errors]
    return entry


def scenario(id, difficulty, title, brief, sheet, imperfect, task, follow_up=False, data=None):
    return {'id': id, 'difficulty': difficulty, 'follow_up': follow_up, 'title': title, 'brief': brief, 'sheet': sheet,
            'data': data or {}, 'imperfect': imperfect, 'task': task}


def spanish_numbers(text):
    """1,500 -> 1.500, 2.5 -> 2,5 and $8,000 -> 8.000 $ with a space that does not break, as game/ui/localization.gd writes money."""
    figure = r'\d+(?:[.,]\d+)*'
    text = re.sub(figure, lambda found: found[0].translate({44: 46, 46: 44})
                  if re.fullmatch(r'\d{1,3}(,\d{3})+(\.\d+)?|\d+\.\d+', found[0]) else found[0], text)
    return re.sub(rf'\$({figure}(?: / {figure})*)', '\\1\u00a0$', text)


def _spanish(value):
    if isinstance(value, dict): return {key: spanish_numbers(entry) if key == 'es' and isinstance(entry, str) else _spanish(entry) for key, entry in value.items()}
    return [_spanish(entry) for entry in value] if isinstance(value, (list, tuple)) else value


def module(id, method_id, tier, wave, title, prior_knowledge, outcomes, sources, disagreements, scope, scenarios,
           follow_up_case, registers, rubric, misconceptions, instructor, root=ROOT):
    """Writes Training/modules/<id>.json, always as an unreviewed draft, and returns what it wrote.

    `outcomes` lists (id, bloom, text). Every source also becomes the reading list of the instructor pack."""
    lesson = _spanish({
        'id': id, 'kind': 'method_module', 'method_id': method_id, 'tier': tier, 'wave': wave, 'title': title,
        'review': {'state': 'draft', 'reviewer': '', 'date': ''}, 'prior_knowledge': prior_knowledge,
        'outcomes': [{'id': key, 'bloom': bloom, 'text': text} for key, bloom, text in outcomes],
        'sources': sources, 'disagreements': disagreements, 'scope': scope, 'scenarios': scenarios, 'follow_up_case': follow_up_case,
        'registers': registers, 'rubric': rubric, 'misconceptions': misconceptions,
        'instructor': {**instructor, 'reading': [{'cite': entry['cite'], 'status': entry['status']} for entry in sources]}})
    (root/'Training/modules'/f'{id}.json').write_text(json.dumps(lesson, ensure_ascii=False, indent='\t')+'\n', encoding='utf-8', newline='\n')
    return lesson
