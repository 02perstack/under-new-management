import argparse
import json
import sys
from . import reviews, role_days
from .core import ROOT, Ledger, doctor, trace_errors, verify, run_suites, merge_evidence, record_seconds, validate_evidence, plan, run_task, recover, release_status


def main():
    parser = argparse.ArgumentParser(description='Under New Management evidence harness')
    sub = parser.add_subparsers(dest='command', required=True)
    for name in ('doctor','trace','status'): sub.add_parser(name)
    release = sub.add_parser('release-check')
    release.add_argument('--release', choices=('v1','v2','v3'), default='v1',
                         help='check eligibility for the selected release; does not approve or publish it')
    v = sub.add_parser('verify')
    v.add_argument('--jobs', type=int, default=None,
                   help='concurrent Godot suites (default: config "jobs" or min(6, cpu_count//2); 1 = serial)')
    v.add_argument('--shard', default=None, help='K/N: run only shard K of N; join the shards with merge-evidence')
    q = sub.add_parser('suite', help='run one or more Godot test suites, such as change_rule, and say why one failed')
    q.add_argument('name', nargs='+')
    k = sub.add_parser('quick', help='many suites in a few shared Godot runs, for quick answers while you work; never evidence')
    k.add_argument('name', nargs='*'); k.add_argument('--changed', action='store_true', help='also the suites that name a file changed since main')
    k.add_argument('--jobs', type=int, default=2, help='Godot runs side by side')
    m = sub.add_parser('merge-evidence', help='join shard reports into one verified run')
    m.add_argument('reports', nargs='+')
    s = sub.add_parser('record-seconds', help='rewrite suite-seconds.json, which balances the shards, from verify reports')
    s.add_argument('reports', nargs='+')
    d = sub.add_parser('role-day', help='play every set of choices of role days (all when none is named) and say how each can be won')
    d.add_argument('role', nargs='*'); d.add_argument('--jobs', type=int, default=3, help='Godot runs side by side')
    d.add_argument('--kinds', action='store_true', help='play nothing: say how often bold and cautious options win, from the record')
    d.add_argument('--parts', type=int, default=0, help='runs that share one day (default: as many as make each take about a minute)')
    e = sub.add_parser('review', help='pages for a qualified reviewer, what a returned page proposes, and which lessons carry a review')
    e = e.add_subparsers(dest='action', required=True)
    a = e.add_parser('page'); a.add_argument('subject', nargs='+'); a.add_argument('--out', default='harness/runtime/review')
    a = e.add_parser('changes'); a.add_argument('file')
    e.add_parser('status')
    p = sub.add_parser('plan')
    p.add_argument('task'); p.add_argument('requirements', nargs='+')
    p.add_argument('--max-attempts', type=int, default=2)
    p.add_argument('--budget-seconds', type=int, default=1800)
    for name in ('run','recover'):
        p=sub.add_parser(name); p.add_argument('task')
    args = parser.parse_args()
    try:
        if args.command == 'doctor': result = doctor()
        elif args.command == 'trace':
            errors=trace_errors(); result=dict(passed=not errors, errors=errors)
            print(json.dumps(result,indent=2)); return int(bool(errors))
        elif args.command == 'verify':
            shard=tuple(int(x) for x in args.shard.split('/')) if args.shard else None
            path=verify(jobs=args.jobs, shard=shard); print(path)
            if shard: return int(not read_report(path)['passed'])
            validate_evidence(path); return 0
        elif args.command == 'quick':
            from .quick import changed_suites, quick
            names = args.name + (changed_suites() if args.changed else [])
            if not names: raise ValueError('Name a suite, or use --changed after a change that a suite names')
            return int(not quick(names, args.jobs))
        elif args.command == 'suite': return int(not run_suites(args.name))
        elif args.command == 'merge-evidence':
            path=merge_evidence(args.reports); print(path); validate_evidence(path); return 0
        elif args.command == 'record-seconds':
            print(record_seconds(args.reports)); return 0
        elif args.command == 'role-day': return role_days.print_kinds() if args.kinds else role_days.run(args.role, args.jobs, args.parts)
        elif args.command == 'review': return reviews.run(args)
        elif args.command == 'release-check':
            result=release_status(release=args.release)
            print(json.dumps(result,indent=2)); return int(not result['release_verified'])
        else:
            ledger=Ledger(ROOT/'harness/state/ledger.sqlite3')
            if args.command == 'status': result=ledger.events()
            elif args.command == 'plan':
                plan(ledger,args.task,args.requirements,max_attempts=args.max_attempts,budget_seconds=args.budget_seconds)
                result=ledger.task(args.task)
            elif args.command == 'run':
                result=run_task(ledger,args.task)
                print(json.dumps(result,indent=2)); return int(result['state']!='verified')
            else: recover(ledger,args.task); result=ledger.task(args.task)
        print(json.dumps(result,indent=2)); return 0
    except (ValueError,OSError,KeyError) as exc:
        print('BLOCKED: '+str(exc),file=sys.stderr); return 1


def read_report(path):
    return json.loads(open(path, encoding='utf-8').read())


if __name__ == '__main__': sys.exit(main())
