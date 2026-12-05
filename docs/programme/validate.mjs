// Read-only structural integrity check for the pinned programme reconciliation snapshots.
// Run: node docs/programme/validate.mjs
import {readFileSync} from 'node:fs';
const files={
  "audit": "audit-reconciliation-2026-12-05.json",
  "baseline": "baseline-2026-12-05.json",
  "drift": "research-scope-drift-2026-12-05.json",
  "shared": "shared-system-review.json",
  "cairn": "cairn-coverage-2026-12-05.json",
  "methods": "methodology-registry.json"
};
function validate(d){
 const errors=[];const check=(ok,msg)=>{if(!ok)errors.push(msg)};const unique=(rows,key)=>new Set(rows.map(x=>x[key])).size===rows.length;const rev=d.baseline.main_revision;
 check([d.audit.baseline_revision,d.drift.source_revision,d.shared.revision,d.cairn.revision,d.methods.revision].every(x=>x===rev),"baseline revision mismatch");
 check(d.audit.items.length===316&&unique(d.audit.items,"id")&&d.audit.items.every((x,i)=>x.id===i+1),"audit IDs missing, duplicate or out of order");
 check(d.baseline.open_issue_inventory.length===d.baseline.open_issue_count&&unique(d.baseline.open_issue_inventory,"number"),"baseline open issue count or duplicate ID");
 const open=new Set(d.baseline.open_issue_inventory.map(x=>x.number));
 check(d.cairn.epics.length===d.baseline.labels.epic&&unique(d.cairn.epics,"epic")&&d.cairn.epics.every(x=>open.has(x.epic)),"epic coverage mismatch");
 for(const state of ["current","missing","stale"])check(d.cairn.epics.filter(x=>x.status===state).length===d.cairn.counts[state],"epic status count mismatch: "+state);
 check(d.cairn.epics.every(x=>x.status==="current"?!!x.architecture_comment&&!x.uncovered.length&&!x.renamed.length:x.status==="missing"?!x.architecture_comment:x.status==="stale"&&!!x.architecture_comment),"epic status inconsistent");
 check(d.cairn.feature_task_relationships.every(x=>open.has(x.feature)&&x.children.length===x.native_count&&unique(x.children,"id")),"native task links incomplete");
 const issues=new Set([...d.drift.issue_drift.map(x=>x.current?.issue),...d.drift.new_open_issues.map(x=>x.issue)].filter(Boolean));
 check(d.drift.issue_drift.length===d.drift.counts.old_snapshot&&d.drift.new_open_issues.length===d.drift.counts.new_open,"snapshot drift count mismatch");
 check(d.drift.dependency_edge_status.length===d.drift.counts.old_edges&&d.drift.dependency_edge_status.every(x=>issues.has(x.from)&&issues.has(x.to)),"historical dependency endpoint missing");
 const drafts=d.drift.scope_review.drafts,candidates=d.drift.scope_review.candidate_owners,decisions=d.drift.scope_review.planning_decisions;
 check(drafts.length===112&&unique(drafts,"id")&&drafts.every(x=>open.has(x.parent)),"draft ID or parent mismatch");
 check(candidates.length===301&&unique(candidates,"candidate")&&candidates.every(x=>x.owner_exists===true),"candidate ID or unresolved owner");
 check(decisions.length===8&&unique(decisions,"qualified_id"),"planning decision namespace mismatch");
 const draftIDs=new Set(drafts.map(x=>x.id)),decisionIDs=new Set(decisions.map(x=>x.qualified_id));
 check(candidates.every(x=>x.owner_type==="existing_issue"?/^#\d+$/.test(x.owner):x.owner_type==="draft_feature"?draftIDs.has(x.owner):x.owner_type==="planning_decision"&&decisionIDs.has(x.qualified_owner)),"invalid candidate owner reference");
 check(d.shared.groups.length===28&&unique(d.shared.groups,"id")&&d.shared.groups.every(g=>g.issues.every(x=>Number.isInteger(x.issue)&&!!x.title)&&g.issues.some(x=>x.issue===g.candidate_coordination_lead)),"shared group incomplete");
 check(d.methods.methods.length===17&&unique(d.methods.methods,"issue")&&d.methods.methods.every(x=>open.has(x.issue))&&d.methods.methods.filter(x=>x.scope==="owner_approved_named_method").length===15&&d.methods.methods.filter(x=>x.scope==="additional_owner_approved_teaching_mechanism").length===2,"methodology scope mismatch");
 return {passed:errors.length===0,errors,revision:rev,audit_dispositions:d.audit.items.reduce((a,x)=>(a[x.disposition]=(a[x.disposition]||0)+1,a),{}),notice:"Structural snapshot integrity only; not live freshness, architecture approval, Godot verification or release evidence."};
}
function validateReleaseScope(d){
 const errors=[];const check=(ok,msg)=>{if(!ok)errors.push(msg)};const unique=(r,k)=>new Set(r.map(x=>x[k])).size===r.length;
 const rev=d.baseline.main_revision;check([d.scope.revision,d.decisions.revision,d.packets.revision].every(x=>x===rev),"release-scope overlay revision mismatch");
 const issues=new Set(d.baseline.open_issue_inventory.map(x=>x.number));const rows=d.scope.issue_scope,req=d.scope.requirement_issue_crosswalk;
 check(rows.length===issues.size&&unique(rows,"issue")&&rows.every(r=>issues.has(r.issue)),"release issue scope coverage mismatch");
 check(req.length===d.baseline.source_counts.requirement_rows&&unique(req,"id"),"requirement crosswalk coverage mismatch");
 check(req.filter(r=>r.implementation_status==="open").length===d.scope.counts.open_requirements,"open requirement count mismatch");
 check(req.filter(r=>r.implementation_status==="open"&&r.open_issue_refs.length).length===d.scope.counts.open_requirements_with_direct_open_refs,"open requirement linkage mismatch");
 const reqIDs=new Set(req.map(r=>r.id));
 check(rows.every(r=>[...r.requirement_refs_direct,...r.requirement_refs_inherited].every(id=>reqIDs.has(id))),"unknown requirement reference");
 check(req.every(r=>r.open_issue_refs.every(n=>issues.has(n))),"open requirement linked to non-open issue");
 const impacts=d.scope.scope_selector_impact;const keys=x=>new Set(x.flatMap(r=>r.matched_targets.map(t=>JSON.stringify(t)))).size;
 check(keys(impacts.filter(x=>x.kind==="exclude"))===d.scope.counts.distinct_excluded_targets,"exclusion distinct count mismatch");
 check(keys(impacts.filter(x=>x.effective_state==="product_restored_v1_allocation_unresolved"))===d.scope.counts.restored_product_targets_distinct,"restored scope count mismatch");
 const decisions=[...d.decisions.research_decisions,...d.decisions.recorded_bounded_decisions];
 check(d.decisions.research_decisions.length===8&&unique(decisions,"id")&&decisions.every(r=>r.sources.length>0),"decision index incomplete");
 const decisionIDs=new Set(decisions.map(r=>r.id));check(d.packets.packets.length===9&&unique(d.packets.packets,"issue")&&d.packets.packets.every(p=>issues.has(p.issue)&&p.decision_refs.every(id=>decisionIDs.has(id))&&p.first_read_paths.every(x=>x.exists)&&p.write_set.startsWith("not approved")),"context packet incomplete or write set unapproved condition missing");
 return {passed:errors.length===0,errors};
}
Object.assign(files,{scope:"release-scope-crosswalk.json",decisions:"decision-reconciliation.json",packets:"priority-context-packets.json"});
try {
 const d=Object.fromEntries(Object.entries(files).map(([k,p])=>[k,JSON.parse(readFileSync(new URL(p,import.meta.url),'utf8'))]));
 const result=validate(d);const releaseScope=validateReleaseScope(d);result.release_scope=releaseScope;result.passed=result.passed&&releaseScope.passed;console.log(JSON.stringify(result,null,2));if(!result.passed)process.exitCode=1;
} catch(e){console.error(e.message);process.exitCode=2;}
