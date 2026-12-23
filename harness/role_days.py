"""Play every set of choices of the role days and say how each can be won: `python -m harness role-day [role ...]`.

Each Godot run plays one part of one day. GODOT_BIN may name a wrapper, for example one that waits for a free slot
on a shared PC."""
import json
import math
import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from .core import ROOT, godot_path, read_json, suite_env

BAND = (1, 25)  # percent of the sets of choices that should meet every goal; 1.6% is a sound day of five decisions, three with one right answer


def play(role, part, parts, root=ROOT):
    """Rows of harness/probes/role_day_sets.gd for one part of a day, and the seconds its days took to play."""
    runtime = root/'harness/runtime'
    runtime.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=runtime, prefix='role-day-', ignore_cleanup_errors=True) as profile:
        run = subprocess.run([godot_path(), '--headless', '--path', str(root), '--script',
                              'res://harness/probes/role_day_sets.gd', '--', role, str(part), str(parts)],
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
    if not wins: faults.append('no set of choices meets every goal')
    elif not BAND[0] <= share <= BAND[1]: faults.append(f'{share:.1f}% of the sets win; {BAND[0]} to {BAND[1]}% is sensible')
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
        right = sum(int(win[index]) == best[index] for win in wins)
        for option, entry in enumerate(moment['options']):
            played = sum(row['picks'][index] == option for row in rows)
            won = sum(int(win[index]) == option for win in wins)
            text += [f"  {option}: {won:3} of {len(wins)}  {entry['text']['en']}", f"       -> {entry['after']['en']}"]
            if won == played: faults.append(f'moment {index}, option {option} wins whatever else is picked')
            if wins and option != best[index] and won >= right: look.append(f"moment {index}, option {option} wins as often as option {best[index]} of play_best ({won} against {right}): {entry['text']['en']}")
            if wins and won == 0: look.append(f"moment {index}, option {option} never wins: {entry['text']['en']}")
            elif won > len(wins)/2: look.append(f"moment {index}, option {option} is in {won} of {len(wins)} winning sets: {entry['text']['en']}")
    text += ['', 'Winning sets: ' + ' '.join(wins)]
    return {'text': '\n'.join(text), 'faults': faults, 'look': look, 'sets': len(rows), 'wins': len(wins), 'share': share, 'goals': goal_shares}


def table(results):
    lines = ['| Role | Sets | Win | Share | Each goal is met by | Faults |', '| --- | --- | --- | --- | --- | --- |']
    for role, found in results.items():
        goals = ', '.join(f'{share}%' for share in found['goals'])
        faults = '<br>'.join(fault.replace('|', '/') for fault in found['faults']) or 'none'
        lines.append(f"| {role} | {found['sets']} | {found['wins']} | {found['share']:.0f}% | {goals} | {faults} |")
    return '\n'.join(lines)


def run(names=(), jobs=3, parts=0, root=ROOT):
    roles = {key: role for key, role in read_json(root/'Training/roles/role-days.json')['roles'].items() if 'moments' in role}
    unknown = [role for role in names if role not in roles]
    if unknown: raise ValueError(f"No playable day for {', '.join(unknown)}. Playable: " + ', '.join(sorted(roles)))
    results = {}
    with ThreadPoolExecutor(jobs) as pool:
        counts = {role: parts or parts_for(roles[role]) for role in names or roles}
        runs = {role: [pool.submit(play, role, part, count, root) for part in range(count)] for role, count in counts.items()}
        for role, played in runs.items():
            done = [part.result() for part in played]
            results[role] = found = summary(roles[role], [row for rows, _ in done for row in rows])
            print(f"## {role}\n\n{found['text']}\n\nSeconds for each part: " + ', '.join(f'{seconds:.0f}' for _, seconds in done))
            for line in found['look']: print('LOOK: ' + line)
            for line in found['faults']: print('FAULT: ' + line)
            print(flush=True)
    print(table(results))
    return int(any(found['faults'] for found in results.values()))
