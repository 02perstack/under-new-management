"""Everything around a review by a qualified person (epic #1488): `python -m harness review ...`.

page SUBJECT ...   writes one HTML page a lesson, with every text and a place for a correction beside each line
changes FILE       lists what a returned page proposes, beside the text as it is now; it changes nothing
status             says which lessons carry a review, and which review has lapsed because the lesson changed

A subject is `role_day/<id>`, `hazard/<id>` or `module/<id>`; `role_day`, `hazard` or `module` alone means all of them.
The records themselves are in game/data/reviews.json, and game/sim/review_register.gd reads them the same way."""
import datetime
import hashlib
import html
import json
import re
import unicodedata
from pathlib import Path
from .core import ROOT, read_json

REGISTER = 'game/data/reviews.json'
FORMAT = 'under-new-management-review'
VERDICTS = {'approved': 'Fit to teach as it stands', 'corrections': 'Fit only after the corrections', 'rejected': 'Not fit to teach'}
FIELDS = ('subject', 'verdict', 'reviewer', 'job', 'date', 'digest')  # of every record; a lesson with a place adds place and place_version
NOT_READ = ('review', 'basis', 'challenges', 'run', 'places')  # what a reviewer does not judge, so it does not end a review; `places` holds other versions
UNCHECKED = {'role_day': 'not checked by a person who does the job', 'hazard': 'not reviewed by a qualified person'}
MAX_BYTES = 2_000_000

# The parts of a role day that a player meets, in the order of the day. The rest of an entry is the scripted day behind RoleDay.run().
ROLE_PARTS = ('title', 'play_question', 'question', 'cast', 'labels', 'hidden', 'play_goals', 'moments', 'play', 'play_debrief', 'play_also',
              'play_tradeoffs', 'tradeoffs', 'play_reasons', 'play_harm', 'play_examples', 'research')
INSTEAD = {'question': 'play_question', 'tradeoffs': 'play_tradeoffs'}  # shown only when the other is missing
WORDS = {'play_question': 'The question of the day', 'question': 'The question of the day', 'cast': 'Who does what', 'labels': 'Figures the player sees',
         'hidden': 'What the player may not see, and why', 'play_goals': 'Goals', 'moments': 'Decision', 'options': 'Choice', 'after': 'What follows',
         'else': 'What follows when it is refused', 'also': 'Extra line', 'do': 'What the game does', 'play': 'What happens during the day', 'events': 'Event',
         'play_debrief': 'The explanation', 'play_also': 'The explanation, extra line', 'play_tradeoffs': 'Trade-offs', 'tradeoffs': 'Trade-offs',
         'play_reasons': 'What counts as sound reasoning', 'play_harm': 'Who was hurt', 'play_examples': 'Finished days to read', 'research': 'What the day rests on',
         'evidence_trail': 'Evidence', 'responses': 'Response', 'follow_up': 'Follow-up question', 'sources': 'Source', 'claim': 'What the source is used for',
         'sim': 'The model', 'outcome': 'What can follow', 'text': '', 'prompt': 'The situation'}


def slurp(path):
    return read_json(path) if path.is_file() else {}


def subjects(root=ROOT):
    """Every lesson of the game that a person can review: {subject: its entry}."""
    found = {f'role_day/{key}': role for key, role in slurp(root/'Training/roles/role-days.json').get('roles', {}).items() if 'moments' in role}
    for path in sorted((root/'Training/plant-hazards').glob('*.json')):
        found |= {f"hazard/{case['id']}": case for case in read_json(path)['cases']}
    for path in sorted((root/'Training/modules').glob('*.json')):
        module = read_json(path)
        if module.get('kind') == 'method_module': found[f"module/{module['id']}"] = module
    return found


def digest(entry):
    """Changes with anything in a lesson that a reviewer judges. The same in review_register.gd; both tests hold one fixed value."""
    parts = []

    def add(value):
        if isinstance(value, dict):
            for key in sorted(value): parts.append(key); add(value[key])
        elif isinstance(value, list):
            for part in value: add(part)
        elif isinstance(value, bool): parts.append('true' if value else 'false')
        elif isinstance(value, (int, float)): parts.append(f'{value:.4f}')
        else: parts.append(str(value or ''))
    add({key: value for key, value in entry.items() if key not in NOT_READ})
    return hashlib.sha256('\n'.join(parts).encode()).hexdigest()[:16]


def version(entry, place):
    """The lesson as one place has it (version_for in game/sim/safety_basis.gd): a review is of that version alone."""
    return entry | entry.get('places', {}).get(place, {})


def lines(kind, entry):
    """Every text of a lesson as (path in the data, English, Spanish or '', when it is shown). A path never depends on another text."""
    def walk(value, path, spanish=None):
        if isinstance(value, dict):
            if isinstance(value.get('en'), str) and isinstance(value.get('es'), str): yield path, value['en'], value['es'], condition(value)
            other = value['es'] if isinstance(value.get('es'), dict) else spanish if isinstance(spanish, dict) else {}
            for key, part in value.items():
                if key == 'es' or key == 'en' and isinstance(part, str): continue
                for found, en, es, when in walk(part, f'{path}.{key}', other.get(key)): yield found, en, es, when or (judged(value) if found == f'{path}.label' else '')
        elif isinstance(value, list):
            names = [part.get('id') if isinstance(part, dict) else None for part in value]
            named = all(isinstance(name, str) for name in names) and len(set(names)) == len(names)
            for index, part in enumerate(value):
                yield from walk(part, f'{path}.{names[index] if named else index}', spanish[index] if isinstance(spanish, list) and index < len(spanish) else None)
        elif isinstance(value, str):
            if isinstance(spanish, str): yield path, value, spanish, ''
            elif re.search(r'(^sources\..*\.(claim|cite)|^research\.(?!sources).*\.text)$', path): yield path, value, '', ''  # a note for reviewers, in English
    parts = [key for key in (ROLE_PARTS if kind == 'role_day' else entry) if key in entry and key not in ('es', 'places') and INSTEAD.get(key) not in entry]
    if kind == 'role_day' and 'view' in entry.get('play', {}): parts = [key for key in parts if key not in ('labels', 'hidden')]
    for key in parts: yield from walk(entry[key], key, entry['es'].get(key) if isinstance(entry.get('es'), dict) else None)


def judged(answer):
    """What the game holds to be right about this answer or figure, for the reviewer to agree or disagree with."""
    if 'defensible' in answer: return 'The game calls this '+('a defensible response' if answer['defensible'] else 'right for today, but not as the answer' if answer.get('today') else 'not a defensible response')
    if 'value' in (answer.get('expect') or {}): return f"The game expects {answer['expect']['value']}"
    return f"The game marks this answer {answer['level']} (0 is the lowest)" if 'level' in answer else ''


def condition(line):
    if 'fact' not in line: return ''
    low, high, fact = line.get('at_least'), line.get('at_most'), line['fact'].replace('_', ' ')
    return f'Shown only when "{fact}" is ' + ' and '.join([f'at least {low}']*(low is not None)+[f'at most {high}']*(high is not None))


def readable(text):
    """{sent} and {sent|order has|orders have} as a reader can take them; the game fills the figure in."""
    return re.sub(r'\{(\w+)\}', lambda found: f"[{found[1].replace('_', ' ')}]", re.sub(r'\{\w+\|([^|}]*)\|([^}]*)\}', r'\1/\2', text))


def heading(path):
    """moments.1.options.2.after -> Decision 2 · Choice 3 · What follows."""
    out = []
    for part in path.split('.'):
        if part.isdigit() and out: out[-1] += f' {int(part)+1}'
        elif WORDS.get(part, part): out.append(WORDS.get(part, part.replace('_', ' ').replace('-', ' ').capitalize()))
    return ' · '.join(out)


def page(subject, entry, root=ROOT, place=''):
    """One self-contained page: no game, no network, no account. With `place`, the version of that place."""
    entry = version(entry, place)
    kind, key = subject.split('/', 1)
    title = entry['title']['en'] if isinstance(entry['title'], dict) else entry['title']
    wins = slurp(root/'harness/role-day-sets.json').get(key, {}).get('wins', []) if kind == 'role_day' else []
    shown, section, data = [], '', []
    for path, en, es, when in lines(kind, entry):
        first = '.'.join(path.split('.')[:2]) if path.split('.')[0] in ('moments', 'responses', 'scenarios') else path.split('.')[0]
        if first != section:
            section = first
            shown.append(f'<h2>{html.escape(heading(first))}' + (f" <small>minute {entry['moments'][int(first.split('.')[1])]['at']} of the day</small>" if first.startswith('moments.') else '') + '</h2>')
            if first == 'moments.0' and wins: shown.append(f'<p class="note">The game accepts {len(wins)} complete courses through the day. Beside each choice stands in how many of them it is. If somebody good at this job would choose otherwise, that is the most useful thing you can write here.</p>')
        extra = when
        found = re.fullmatch(r'moments\.(\d+)\.options\.(\d+)\.text', path)
        if found and wins: extra = f"In {sum(win[int(found[1])] == found[2] for win in wins)} of the {len(wins)} courses that the game accepts"
        shown.append(f'<div class="line" id="{html.escape(path)}"><p class="id">{html.escape(heading(path))} <code>{html.escape(subject)}.{html.escape(path)}</code></p>' +
                     (f'<p class="note">{html.escape(extra)}</p>' if extra else '') +
                     f'<div class="two"><p lang="en">{html.escape(readable(en))}</p>' + (f'<p lang="es">{html.escape(readable(es))}</p>' if es else '') +
                     f'</div><label>Correction · Corrección<textarea data-line="{html.escape(path)}" rows="2"></textarea></label></div>')
        data.append({'id': path, 'en': en, 'es': es})
    links = [(source.get('title') or source.get('cite') or '', source.get('url', '')) for source in entry.get('sources', entry.get('research', {}).get('sources', []))]
    meta = {'format': FORMAT, 'version': 1, 'subject': subject, 'digest': digest(entry), 'lines': data}
    if 'basis' in entry: meta['basis_version'] = entry['basis']['version']
    fill = {'TITLE': html.escape(title), 'SUBJECT': html.escape(subject), 'COUNT': str(len(data)), 'LINES': '\n'.join(shown),
            'SOURCES': '\n'.join(f'<li>{html.escape(name)}: <a href="{html.escape(url)}">{html.escape(url)}</a></li>' for name, url in links if url.startswith('https://')) or '<li>No source is recorded.</li>',
            'PLACE': '' if 'place' not in entry else '<label>The place whose law you judge it for<select id="place">' + ''.join(f'<option value="{value}"{" selected" if value == place else ""}>{text}</option>' for value, text in [('', 'Choose')]+list(PLACES.items())) + '</select></label>',
            'VERDICTS': ''.join(f'<option value="{value}">{text}</option>' for value, text in VERDICTS.items()),
            'DATA': json.dumps(meta, ensure_ascii=False).replace('<', '\\u003c')}
    return re.sub(r'@(\w+)@', lambda found: fill[found[1]], TEMPLATE)


# As PROFILES in game/sim/safety_basis.gd: the only places a lesson can be signed for. tests/review_register_tests.gd compares them.
PLACES = {'generic': 'No country: the general exercise', 'nsw': 'New South Wales, Australia', 'osha_federal': 'United States, federal OSHA, general industry',
          'us_federal': 'United States, other federal law'}

TEMPLATE = '''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Review: @TITLE@</title>
<style>
body{font:17px/1.5 system-ui,sans-serif;max-width:60rem;margin:0 auto;padding:1rem;color:#222;background:#fff}
.line{border-top:1px solid #bbb;padding:.6rem 0;break-inside:avoid}.two{display:grid;grid-template-columns:1fr 1fr;gap:1.5rem}.two p{margin:.2rem 0;white-space:pre-wrap}
.id,.note,small{color:#555;font-size:.85rem;margin:.2rem 0;font-weight:400}code{overflow-wrap:anywhere}label{display:block;font-size:.85rem;margin:.4rem 0}
textarea,input,select{display:block;width:100%;box-sizing:border-box;font:inherit;padding:.3rem;border:1px solid #777}
button{font:inherit;padding:.6rem 1rem}.draft{border:2px solid #222;padding:.6rem}@media(max-width:40rem){.two{grid-template-columns:1fr}}@media print{button{display:none}}
</style></head><body>
<h1>@TITLE@</h1>
<p class="draft"><strong>Draft. Not reviewed.</strong> No qualified person has checked this text yet. You read it to say what is wrong.<br>
<span lang="es"><strong>Borrador. Sin revisar.</strong> Ninguna persona cualificada ha comprobado este texto todavía. Lo lees para decir qué está mal.</span></p>
<ol><li>Read the @COUNT@ lines below. Write a correction only where something is wrong; leave the rest empty.</li>
<li>Fill in your name, your job and your verdict at the end. Your name, job, date and verdict become public if they are recorded. Leave out employers, clients and real incidents.</li>
<li>Press "Save my review" and send the file back to the person who asked you, or attach it to the public issue. The page sends nothing by itself.</li></ol>
<p lang="es">Escribe una corrección solo donde algo esté mal. Al final pon tu nombre, tu trabajo y tu veredicto, guarda el archivo y devuélvelo. Tu nombre se hará público si se registra la revisión. La página no envía nada.</p>
<p class="note">Words in [square brackets] are figures that the game fills in during play. What you type stays in this browser until you save it.</p>
@LINES@
<h2>Sources</h2><ul>@SOURCES@</ul>
<h2>Your verdict · Tu veredicto</h2>
<label>Your name · Tu nombre<input id="reviewer" autocomplete="off"></label>
<label>Your job, and what qualifies you to judge this · Tu trabajo<input id="job" autocomplete="off"></label>
<label>Date · Fecha<input id="date" type="date"></label>
@PLACE@
<label>Verdict · Veredicto<select id="verdict"><option value="">Choose · Elige</option>@VERDICTS@</select></label>
<label>What matters most · Lo más importante<textarea id="said" rows="4"></textarea></label>
<p><button id="save">Save my review · Guardar mi revisión</button> <span id="told" role="status"></span></p>
<script id="data" type="application/json">@DATA@</script>
<script>
const data=JSON.parse(document.getElementById('data').textContent), key='unm-review '+data.subject+' '+data.digest;
const fields=[...document.querySelectorAll('textarea,input,select')], name=f=>f.dataset.line||'#'+f.id;
try{const kept=JSON.parse(localStorage.getItem(key)||'{}');for(const f of fields)if(kept[name(f)])f.value=kept[name(f)];}catch(e){}
document.addEventListener('input',()=>{try{localStorage.setItem(key,JSON.stringify(Object.fromEntries(fields.map(f=>[name(f),f.value]))));}catch(e){}});
document.getElementById('save').onclick=()=>{
 const said=Object.fromEntries(fields.filter(f=>!f.dataset.line).map(f=>[f.id,f.value.trim()]));
 const texts=Object.fromEntries(fields.filter(f=>f.dataset.line).map(f=>[f.dataset.line,f.value.trim()]));
 const out={...data,...said,lines:data.lines.map(line=>({...line,correction:texts[line.id]}))};
 const link=document.createElement('a');link.href=URL.createObjectURL(new Blob([JSON.stringify(out,null,1)],{type:'application/json'}));
 link.download='review-'+data.subject.replace('/','-')+'.json';link.click();
 const missing=['reviewer','job','date','verdict','place'].filter(id=>id in said&&!said[id]);
 document.getElementById('told').textContent=missing.length?'Saved. Without a '+missing.join(', ')+' it counts as notes, not as a verdict.':'Saved.';
};
</script></body></html>
'''


def one_line(value):
    """Text from a returned file, safe to print in a terminal."""
    return ' '.join(''.join(' ' if unicodedata.category(letter)[0] == 'C' else letter for letter in str(value)).split())


def record_problems(record, known, today=None):
    """Why a record is not a review by a named person; [] when it is one."""
    if not isinstance(record, dict): return ['a record is not an object']
    name, bad = str(record.get('subject', '')), []
    for field in FIELDS:
        if not isinstance(record.get(field), str) or not record[field].strip(): bad.append(f'{name}: {field} is missing')
    if name not in known: bad.append(f'{name}: no such lesson')
    if record.get('verdict') not in VERDICTS: bad.append(f'{name}: verdict must be one of {", ".join(VERDICTS)}')
    try:
        day = datetime.date.fromisoformat(str(record.get('date')))
        if day > (today or datetime.date.today()) + datetime.timedelta(1): bad.append(f'{name}: the date lies in the future')  # a day ahead is possible elsewhere
    except ValueError: bad.append(f'{name}: the date is not a day such as 2027-01-31')
    if 'place' in known.get(name, {}) and (record.get('place') not in PLACES or not isinstance(record.get('place_version'), int)):
        bad.append(f'{name}: a lesson that rests on law is signed for one place, with the version of its profile')
    return bad


def signed(register, subject, entry):
    """The newest record of each place ('' for a lesson without places), when it approves the lesson as it is now."""
    newest = {}
    for record in register.get('reviews', []):
        if record.get('subject') == subject: newest[record.get('place', '')] = record
    return {place: record for place, record in newest.items() if record.get('verdict') == 'approved' and record.get('digest') == digest(version(entry, place))
            and (not place or record.get('place_version') == place_version(place))}


def decision_problems(entry):
    """`challenges` keeps what was decided about a doubted answer: a day, the public issue and the reason, never a person (#1780)."""
    out = []
    for one in entry.get('challenges', []):
        if not isinstance(one, dict) or set(one) != {'date', 'issue', 'decision'}: out.append('a decision has a date, an issue and a decision, and nothing else'); continue
        try: datetime.date.fromisoformat(str(one['date']))
        except ValueError: out.append('a decision needs a day such as 2027-01-31')
        if not isinstance(one['issue'], int) or one['issue'] < 1: out.append('a decision names its issue by number')
        if not isinstance(one['decision'], dict) or not all(str(one['decision'].get(lang, '')).strip() for lang in ('en', 'es')): out.append('a decision is written in English and Spanish')
    return out


def problems(root=ROOT):
    """Faults that would let the game or a file say "reviewed" without a named person. `trace` runs this."""
    if not (root/REGISTER).is_file(): return []
    register, known = read_json(root/REGISTER), subjects(root)
    bad = [f'review register: {problem}' for record in register['reviews'] for problem in record_problems(record, known)]
    for subject, entry in known.items():
        bad += [f'{subject}: {problem}' for problem in decision_problems(entry)]
        review, kind = entry.get('review', {}), subject.split('/')[0]
        if kind == 'module':
            if review.get('state') == 'draft': continue
            if not any(record['reviewer'] == review.get('reviewer') and record['date'] == review.get('date') for record in signed(register, subject, entry).values()):
                bad.append(f'{subject}: says "{review.get("state")}", but {REGISTER} holds no approval by that person of the lesson as it is now')
        elif review.get('status') != UNCHECKED[kind]: bad.append(f'{subject}: a review is recorded in {REGISTER}, never in the lesson file')
    return bad


def changes(returned, root=ROOT):
    """What a returned page proposes, as text. Nothing is written."""
    if not isinstance(returned, dict) or returned.get('format') != FORMAT or not isinstance(returned.get('lines'), list): raise ValueError('This is not a file that a review page saved.')
    subject, known = str(returned.get('subject')), subjects(root)
    if subject not in known: raise ValueError(f'No such lesson: {one_line(subject)}')
    entry = version(known[subject], str(returned.get('place', '')))
    now = {path: (en, es) for path, en, es, _ in lines(subject.split('/')[0], entry)}
    out, count = [], 0
    for line in returned['lines']:
        if not isinstance(line, dict) or not str(line.get('correction') or '').strip(): continue
        count += 1
        path = str(line.get('id'))
        out += ['', f'{subject}.{one_line(path)}  ({one_line(heading(path))})']
        if path not in now: out.append('  STALE: this line is no longer in the lesson.')
        elif (line.get('en'), line.get('es')) != now[path]: out.append(f"  STALE: the text changed after the page was made. The reviewer read: {one_line(line.get('en'))}" + (f" | {one_line(line.get('es'))}" if line.get('es') else ''))
        if path in now: out += [f'  now, English: {one_line(now[path][0])}'] + ([f'  now, Spanish: {one_line(now[path][1])}'] if now[path][1] else [])
        out.append(f"  proposed:     {one_line(line['correction'])}")
    record = {field: one_line(returned.get(field, '')) for field in FIELDS} | {'said': one_line(returned.get('said', ''))}
    if 'place' in entry:
        record |= {'place': str(returned.get('place', '')), 'place_version': place_version(str(returned.get('place', '')), root), 'version': returned.get('basis_version')}
    why = record_problems(record, known)
    head = [f'{count} proposed change{"" if count == 1 else "s"} to {subject}. Nothing has been changed.']
    if record['said']: head.append(f"The reviewer says: {record['said']}")
    if why: foot = ['No verdict can be recorded from this file:'] + [f'  {reason}' for reason in why]
    else:
        foot = [f'If you know that this person sent it, add this record to "reviews" in {REGISTER} (docs/REVIEW_POLICY.md):', json.dumps(record, ensure_ascii=False)]
        if record['digest'] != digest(entry): foot.append('The lesson has changed since it was read, so the game keeps saying "not reviewed" whatever the verdict was.')
    return '\n'.join(head+out+['']+foot)


def place_version(place, root=ROOT):
    """The version of a profile in game/sim/safety_basis.gd, None for an unknown place."""
    found = re.search(rf'^\t"{re.escape(place)}":\{{.*?"version":(\d+)', (root/'game/sim/safety_basis.gd').read_text(encoding='utf-8'), re.M) if place in PLACES else None
    return int(found[1]) if found else None


def run(args, root=ROOT):
    known = subjects(root)
    if args.action == 'page':
        wanted = [name for want in args.subject for name in known if name == want or name.startswith(want+'/')]
        unknown = [want for want in args.subject if not any(name == want or name.startswith(want+'/') for name in known)]
        if unknown or not wanted: raise ValueError(f"No lesson {', '.join(unknown)}. A subject looks like role_day/estimator, hazard/hot-work or module/fi4-break-even; role_day alone means all of them.")
        folder = Path(args.out); folder.mkdir(parents=True, exist_ok=True)
        pages = [(name, place) for name in wanted for place in ['', *known[name].get('places', {})]]
        file_name = lambda name, place: '-'.join([*name.split('/')]+[place]*bool(place))+'.html'
        for name, place in pages: (folder/file_name(name, place)).write_text(page(name, known[name], root, place), encoding='utf-8', newline='\n')
        rows = ''.join(f'<li><a href="{file_name(name, place)}">{html.escape(name)}{" for "+PLACES[place] if place else ""}</a></li>' for name, place in pages)
        (folder/'index.html').write_text('<!DOCTYPE html><html lang="en"><meta charset="utf-8"><title>Lessons to review</title><h1>Lessons to review</h1>'
                                         f'<p>Drafts. Not reviewed by a qualified person. Open one, write your corrections and save the file.</p><ul>{rows}</ul></html>\n', encoding='utf-8', newline='\n')
        print(f'{len(pages)} pages in {folder}. Send one to a reviewer, or open index.html.')
    elif args.action == 'changes':
        path = Path(args.file)
        if path.stat().st_size > MAX_BYTES: raise ValueError('The file is too large for a returned page.')
        print(changes(json.loads(path.read_text(encoding='utf-8')), root))
    else:
        register = read_json(root/REGISTER)
        for kind in ('role_day', 'hazard', 'module'):
            mine = {name: entry for name, entry in known.items() if name.startswith(kind+'/')}
            done = {name: found for name, entry in mine.items() if (found := signed(register, name, entry))}
            print(f'{kind}: {len(done)} of {len(mine)} carry a review that still holds.')
            for name, found in done.items():
                for record in found.values(): print(f"  {name}: {record['reviewer']}, {record['date']}" + (f", {record['place']}" if 'place' in record else ''))
        for record in register['reviews']:
            entry = known.get(record.get('subject'))
            if entry and record.get('digest') != digest(version(entry, record.get('place', ''))): print(f"  Lapsed, the lesson has changed: {record['subject']} ({record['reviewer']}, {record['date']})")
    return 0
