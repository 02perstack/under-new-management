"""Play every set of choices of the role days and say how each can be won: `python -m harness role-day [role ...]`.

Each Godot run plays one part of one day. GODOT_BIN may name a wrapper, for example one that waits for a free slot
on a shared PC. What was measured is kept in harness/role-day-sets.json. Playing every set takes over an hour, so the
full check does not repeat it: harness/tests/test_role_days.py fails when a day changed after it was measured, and
tests/role_day_case.gd compares the dozen days it plays of each role with the record."""
import hashlib
import json
import math
import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from .core import ROOT, godot_path, read_json, suite_env

BAND = (1, 25)  # percent of the sets of choices that should meet every goal; 1.6% is a sound day of five decisions, three with one right answer
RECORD = 'harness/role-day-sets.json'
KINDS = 'harness/option-kinds.json'  # B bold, C cautious, O ordinary, S shortcut: one letter for each option of each moment (#1827)
VERSIONS = 12  # as RoleDay.VERSIONS: the numbered versions of a day whose facts may change (#1547); every one is measured


def play(role, part, parts, root=ROOT, version=0):
    """Rows of harness/probes/role_day_sets.gd for one part of one version of a day, and the seconds its days took to play."""
    runtime = root/'harness/runtime'
    runtime.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=runtime, prefix='role-day-', ignore_cleanup_errors=True) as profile:
        run = subprocess.run([godot_path(), '--headless', '--path', str(root), '--script',
                              'res://harness/probes/role_day_sets.gd', '--', role, str(part), str(parts), str(version)],
                             cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding='utf-8', errors='replace',
                             env=suite_env(os.environ, Path(profile), 'run'))
    lines = run.stdout.splitlines()
    errors = [line for line in lines if 'ERROR' in line or line.startswith('FAIL')]
    if errors or run.returncode: raise ValueError(f'{role}: ' + '\n'.join(errors[:5] or lines[-5:]))
    rows = [json.loads(line[4:]) for line in lines if line.startswith('SET ')]
    return rows, sum(row['ms'] for row in rows)/1000


def sets(role):
    return math.prod(len(moment['options']) for moment in role['moments'])


def parts_for(role):
    """Runs of about a minute each: one play takes about a millisecond for each minute of the day, and 100 more."""
    return math.ceil(sets(role)*(role['play']['length']+100)/60000)


def name(picks):
    return ''.join(map(str, picks))


def fingerprint(role):
    """Changes with everything that decides who wins a day, and not with its wording."""
    def heard(line): return isinstance(line, dict) and line.get('fact') == 'checked'  # #1618: what people say after good questions
    def rules(value):
        if isinstance(value, dict): return {key: rules([line for line in entry if not heard(line)] if key == 'also' else entry) for key, entry in value.items() if key not in ('en', 'es', 'later', 'asks', 'checks') and not (key == 'also' and all(map(heard, entry)))}
        return [rules(entry) for entry in value] if isinstance(value, list) else value
    day = rules({key: role.get(key) for key in ('play', 'moments', 'play_goals')})
    return hashlib.sha256(json.dumps(day, sort_keys=True).encode()).hexdigest()[:16]


def balance(role, wins):
    """Faults in who wins: too few or too many sets, or an option beside the best course that wins as often as it.

    `play_equal` in the day's data gives the reason why such an option may, as {"moment.option": "why"}."""
    faults, share = [], 100*len(wins)/sets(role)
    best, equal = name(role.get('play_best', [0]*len(role['moments']))), dict(role.get('play_equal', {}))
    if best not in wins: faults.append(f'play_best {best} does not meet every goal')
    if not wins: faults.append('no set of choices meets every goal')
    elif not BAND[0] <= share <= BAND[1]: faults.append(f'{share:.1f}% of the sets win; {BAND[0]} to {BAND[1]}% is sensible')
    for index, moment in enumerate(role['moments']):
        won = [sum(int(win[index]) == option for win in wins) for option in range(len(moment['options']))]
        for option, entry in enumerate(moment['options']):
            if won[option] == sets(role)//len(won): faults.append(f'moment {index}, option {option} wins whatever else is picked')
            right = won[int(best[index])]
            if wins and option != int(best[index]) and won[option] >= right and not equal.pop(f'{index}.{option}', ''):
                faults.append(f"moment {index}, option {option} wins as often as option {best[index]} of play_best ({won[option]} against {right}) and play_equal does not say why: {entry['text']['en']}")
    return faults+[f'play_equal {key} is no longer needed' for key in equal]


def near_misses(role, rows):
    """The sets that miss one goal alone, by goal, with what they reached: where a second good answer may be blocked (#1819)."""
    lines = []
    for index, goal in enumerate(role['play_goals']):
        close = [row for row in rows if not row['met'][index] and sum(row['met']) == len(row['met'])-1]
        if close: lines.append(f"  {goal['text']['en']} (needs {goal['at_least']}): " + ', '.join(f"{name(row['picks'])} had {row['had'][index]}" for row in close))
    return ['', 'One goal short:']+lines if lines else []


def version_faults(role, versions):
    """Faults in the numbered versions of a day, from the winning sets of each: none may be impossible or almost always won."""
    wanted = [str(number) for number in range(1, VERSIONS+1)] if 'vary' in role['play'] else []
    faults = [] if sorted(versions, key=int) == wanted else [f'versions {wanted} should be measured, not {sorted(versions, key=int)}']
    for number, wins in versions.items():
        share = 100*len(wins)/sets(role)
        if not BAND[0] <= share <= BAND[1]: faults.append(f'version {number}: {share:.1f}% of the sets win; {BAND[0]} to {BAND[1]}% is sensible')
    return faults


def summary(role, rows):
    """What the author of one role entry needs to know, from the rows of every set of choices.

    `faults` are wrong in any day; `look` are for the author to judge against the debrief."""
    moments, goals = role['moments'], role['play_goals']
    if len(rows) != sets(role):
        raise ValueError(f'Incomplete: {len(rows)} sets of choices were played')
    wins = sorted(name(row['picks']) for row in rows if all(row['met']))
    share = 100*len(wins)/len(rows)
    faults, look = [], []
    told = {}
    for row in rows:
        if not row['valid']: told.setdefault('invalid state', []).append(name(row['picks']))
        for line in row['bare']: told.setdefault(f'refusal told in engine words: "{line}"', []).append(name(row['picks']))
        for line in row['holes']: told.setdefault(f'text with an unfilled figure: "{line}"', []).append(name(row['picks']))
    faults += [f'{what} ({len(sets)} sets, first {sets[0]})' for what, sets in told.items()]
    best = [int(pick) for pick in role.get('play_best', [0]*len(moments))]
    missed = [goal['text']['en'] for goal, met in zip(goals, next(row['met'] for row in rows if row['picks'] == best)) if not met]
    if missed: faults.append(f'play_best {name(best)} misses: ' + '; '.join(missed))
    faults += balance(role, wins)
    if len(wins) == 1: look.append('only one set of choices wins')
    text = [f'{len(wins)} of {len(rows)} sets of choices meet every goal ({share:.0f}%). play_best {name(best)}.', '']
    goal_shares = []
    for index, goal in enumerate(goals):
        met = sum(row['met'][index] for row in rows)
        goal_shares.append(round(100*met/len(rows)))
        text.append(f"{100*met/len(rows):4.0f}% meet: {goal['text']['en']}")
        if met in (0, len(rows)): faults.append(f"{'every' if met else 'no'} set meets the goal: {goal['text']['en']}")
    for index, moment in enumerate(moments):
        text += ['', f"Moment {index}, minute {moment['at']}: how many winning sets hold each option"]
        for option, entry in enumerate(moment['options']):
            won = sum(int(win[index]) == option for win in wins)
            text += [f"  {option}: {won:3} of {len(wins)}  {entry['text']['en']}", f"       -> {entry['after']['en']}"]
            if wins and won == 0: look.append(f"moment {index}, option {option} never wins: {entry['text']['en']}")
            elif won > len(wins)/2: look.append(f"moment {index}, option {option} is in {won} of {len(wins)} winning sets: {entry['text']['en']}")
    text += ['', 'Winning sets: ' + ' '.join(wins)] + near_misses(role, rows)
    return {'text': '\n'.join(text), 'faults': faults, 'look': look, 'sets': len(rows), 'wins': wins, 'share': share, 'goals': goal_shares}


def table(results):
    lines = ['| Role | Sets | Win | Share | Each goal is met by | Faults |', '| --- | --- | --- | --- | --- | --- |']
    for role, found in results.items():
        goals = ', '.join(f'{share}%' for share in found['goals'])
        faults = '<br>'.join(fault.replace('|', '/') for fault in found['faults']) or 'none'
        lines.append(f"| {role} | {found['sets']} | {len(found['wins'])} | {found['share']:.0f}% | {goals} | {faults} |")
    return '\n'.join(lines)


def by_kind(roles, record, marks):
    """How often each kind of option is in a winning set, against an even choice among the options of its moment (#1827).

    Every day counts the same, however many of its sets win. 1.0 is neither favoured nor punished."""
    found = {kind: dict(options=0, best=0, won=0.0, even=0.0) for kind in 'BCOS'}
    without_bold = []
    for key, role in roles.items():
        best, wins = name(role.get('play_best', [0]*len(role['moments']))), record[key]['wins']
        for index, letters in enumerate(marks[key]):
            found[letters[int(best[index])]]['best'] += 1
            for option, kind in enumerate(letters):
                found[kind]['options'] += 1
                found[kind]['won'] += sum(int(win[index]) == option for win in wins)/len(wins)
                found[kind]['even'] += 1/len(letters)
        if all(letters[int(pick)] != 'B' for letters, pick in zip(marks[key], best)): without_bold.append(key)
    return {kind: dict(options=row['options'], best=row['best'], ratio=round(row['won']/row['even'], 2) if row['even'] else None)
            for kind, row in found.items()}, without_bold


def print_kinds(root=ROOT):
    roles = {key: role for key, role in read_json(root/'Training/roles/role-days.json')['roles'].items() if 'moments' in role}
    found, without_bold = by_kind(roles, read_json(root/RECORD), read_json(root/KINDS))
    print('| Kind | Options | In the best course | In winning sets, against chance |\n| --- | --- | --- | --- |')
    for kind, word in dict(B='Bold', C='Cautious', O='Ordinary', S='Shortcut').items():
        print(f"| {word} | {found[kind]['options']} | {found[kind]['best']} | {found[kind]['ratio']} |")
    print(f'\n{len(without_bold)} of {len(roles)} days have a best course without anything bold: ' + ', '.join(without_bold))
    return 0


def run(names=(), jobs=3, parts=0, root=ROOT):
    roles = {key: role for key, role in read_json(root/'Training/roles/role-days.json')['roles'].items() if 'moments' in role}
    unknown = [role for role in names if role not in roles]
    if unknown: raise ValueError(f"No playable day for {', '.join(unknown)}. Playable: " + ', '.join(sorted(roles)))
    results = {}
    with ThreadPoolExecutor(jobs) as pool:
        counts = {role: parts or parts_for(roles[role]) for role in names or roles}
        runs = {role: [pool.submit(play, role, part, count, root) for part in range(count)] for role, count in counts.items()}
        numbered = {role: {str(number): [pool.submit(play, role, part, count, root, number) for part in range(count)] for number in range(1, VERSIONS+1)}
                    if 'vary' in roles[role]['play'] else {} for role, count in counts.items()}
        for role, played in runs.items():
            done = [part.result() for part in played]
            results[role] = found = summary(roles[role], [row for rows, _ in done for row in rows])
            versions = {}
            for number, parts_played in numbered[role].items():
                rows = [row for part in parts_played for row in part.result()[0]]
                if len(rows) != sets(roles[role]): raise ValueError(f'Incomplete: {len(rows)} sets of version {number} were played')
                versions[number] = sorted(name(row['picks']) for row in rows if all(row['met']))
                found['text'] += f'\nVersion {number}: ' + ' '.join(versions[number])
                found['faults'] += [f'version {number}, {name(row["picks"])}: invalid state or unfilled text' for row in rows if not row['valid'] or row['holes'] or row['bare']]
            found['faults'] += version_faults(roles[role], versions)
            print(f"## {role}\n\n{found['text']}\n\nSeconds for each part: " + ', '.join(f'{seconds:.0f}' for _, seconds in done))
            for line in found['look']: print('LOOK: ' + line)
            for line in found['faults']: print('FAULT: ' + line)
            print(flush=True)
            record = read_json(root/RECORD) if (root/RECORD).exists() else {}
            record[role] = {'fingerprint': fingerprint(roles[role]), 'goals': found['goals'], 'wins': found['wins']} | ({'versions': versions} if versions else {})
            lines = [f'  "{key}": {json.dumps(record[key])}' for key in roles if key in record]
            (root/RECORD).write_text('{\n'+',\n'.join(lines)+'\n}\n', encoding='utf-8', newline='\n')
    print(table(results))
    return int(any(found['faults'] for found in results.values()))
