"""Derive current acceptance from explicit reviewed findings and immutable proof.

Historical inventories are inputs; this module never rewrites them. Verification is
scoped to a target and its referenced source files, so unrelated changes do not erase
valid observations. Cooperative review records are not a hostile-writer boundary.

Supersession is transitive: a record is retired when a valid record supersedes it directly or
through a chain of records for the same target, even when the intermediate records are now stale
themselves (build 9 re-reviews of build 8 re-reviews of original closures). An invalid record
never starts a chain. Owner-approved scope decisions (harness/scope-decisions.json) mark
checklist targets Excluded, a status that is never counted as Verified.
"""
from pathlib import Path
import argparse
import collections
from .core import ROOT, digest, encoded, locate, read_json, write_json
from . import scope as scope_decisions
from . import symbols

KEYS=('release','scope_type','scope','variant','review_perspective')


def key(target):
    return tuple(str(target.get(name,'')) for name in KEYS)


def target_id(target):
    return digest(encoded(key(target)))[:20]


def validate_record(record, target, root=ROOT):
    if key(record.get('target',{})) != key(target): raise ValueError('Target key mismatch')
    if record.get('verdict') not in ('verified','partial'): raise ValueError('Unsupported verdict')
    if not record.get('perspective') or not record.get('finding'): raise ValueError('Specific reviewer and finding required')
    if record['perspective']=='Assign applicable perspective': raise ValueError('Unassigned perspective')
    if not isinstance(record.get('limitations'),list): raise ValueError('Explicit limitations required')
    for field in ('sources','proofs'):
        refs=record.get(field,[])
        if not refs: raise ValueError('Missing '+field)
        for ref in refs:
            path=locate(root,ref['path'])
            if field=='proofs' and ref.get('symbol'): raise ValueError('Proofs bind whole files')
            # File refs: whole-file SHA-256 as before. Symbol refs (HAR-011): the bound declaration.
            if not symbols.ref_matches(root,ref):
                raise ValueError('Changed or missing '+field+': '+symbols.label(ref))
            if field=='proofs' and not path.is_relative_to((root/'harness/evidence').resolve()):
                raise ValueError('Proof must be retained in evidence')
    if not record.get('command'): raise ValueError('Execution command required')
    return True


def evaluate(root=ROOT, review_paths=None):
    inventory=read_json(root/'harness/review-targets.json')['targets']
    by_key={key(t):t for t in inventory}
    if len(by_key)!=len(inventory): raise ValueError('Duplicate inventory target')
    observations=collections.defaultdict(list)
    errors=[]
    if review_paths is None:
        review_paths=sorted((root/'harness/evidence').glob('subitem-*-review/reviewed-closures.json'))
    edges={}   # (review_path, index, target) -> records it names as superseded, for the SAME target
    valid=[]
    for path in review_paths:
        data=read_json(path)
        relative=Path(path).resolve().relative_to(Path(root).resolve()).as_posix()
        for index,record in enumerate(data.get('records',[])):
            identity=key(record.get('target',{}) if isinstance(record,dict) else {})
            node=(relative,index,identity)
            try:
                refs=record.get('supersedes',[]) if isinstance(record,dict) else []
                edges[node]={(str(ref.get('review_file','')),int(ref.get('index',-1)),identity) for ref in refs if isinstance(ref,dict)}
            except (ValueError,TypeError): edges[node]=set()
            try:
                if identity not in by_key: raise ValueError('Unknown target')
                validate_record(record,by_key[identity],root)
                observations[identity].append(dict(record,review_file=relative))
                valid.append(node)
            except (ValueError,KeyError,OSError,TypeError,AttributeError) as exc:
                errors.append(dict(target=identity,error=str(exc),review_file=str(path),review_path=relative,record_index=index))
    # A current, valid re-review retires every record it supersedes directly or through a chain.
    superseded=set()
    pending=[ref for node in valid for ref in edges.get(node,())]
    while pending:
        ref=pending.pop()
        if ref in superseded: continue
        superseded.add(ref)
        pending.extend(edges.get(ref,()))
    retired=[e for e in errors if (e.get('review_path'),e.get('record_index'),e['target']) in superseded]
    errors=[e for e in errors if e not in retired]
    decisions=scope_decisions.load(root)
    scope_errors=scope_decisions.validate(decisions,inventory,root)
    assigned=scope_decisions.assign(decisions,inventory) if not scope_errors else {}
    rows=[]
    for position,target in enumerate(inventory):
        records=observations[key(target)]
        complete=[r for r in records if r['verdict']=='verified']
        status='Verified' if complete else target['coverage']
        row=dict(target_id=target_id(target),target=target,status=status,
                 current_findings=records,has_partial_support=bool(records) and not complete)
        notes=[]
        for decision,selector in assigned.get(position,[]):
            if decision['kind']=='exclude':
                row['status']='Excluded'   # never Verified, whatever records exist
                notes.append('Excluded by owner decision %s (%s): %s' % (decision['id'],decision['date'],decision['reason']))
            elif decision['kind']=='defer':
                notes.append('Deferred to %s by owner decision %s (%s); stays %s here.' % (decision['deferred_to'],decision['id'],decision['date'],status))
            else:
                notes.append('In scope by owner decision %s (%s); proof: %s' % (decision['id'],decision['date'],selector.get('proof','')))
        if notes: row['scope_decision']=notes
        rows.append(row)
    counts=dict(collections.Counter(row['status'] for row in rows))
    return dict(schema=1,total=len(rows),counts=counts,invalid_reviews=errors,superseded_reviews=retired,
                verified_from_original_open=sum(row['status']=='Verified' and row['target']['coverage']=='Open' for row in rows),
                excluded_from_original_open=sum(row['status']=='Excluded' and row['target']['coverage']=='Open' for row in rows),
                remaining_original_open=sum(row['status'] not in ('Verified','Excluded') and row['target']['coverage']=='Open' for row in rows),
                scope_errors=scope_errors,scope_decisions=scope_decisions.counts(decisions,inventory) if not scope_errors else [],
                targets=rows)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=ROOT/'harness/evidence/current-acceptance.json')
    args=parser.parse_args()
    result=evaluate();write_json(args.output,result)
    print({k:(len(v) if k=='superseded_reviews' else v) for k,v in result.items() if k!='targets'})
    return int(bool(result['invalid_reviews'] or result['scope_errors']))


if __name__=='__main__': raise SystemExit(main())
