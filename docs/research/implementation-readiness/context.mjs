import {spawnSync} from "node:child_process";
import {isAbsolute} from "node:path";
const REPO = "02perstack/under-new-management";
const DIR = "docs/research/implementation-readiness";
const FILES = ["feature-packets.jsonl","issue-context-index.json","live-context-snapshot.json","symbol-index.json","fixture-catalog.json","source-fixtures.json","cairn-audit.json","current-delta.json"];
function loadData(raw){const get=n=>JSON.parse(raw[n]);return {packets:raw["feature-packets.jsonl"].trim().split("\n").map(JSON.parse),index:get("issue-context-index.json"),live:get("live-context-snapshot.json"),symbols:get("symbol-index.json"),catalog:get("fixture-catalog.json"),original:get("source-fixtures.json"),cairn:get("cairn-audit.json"),delta:get("current-delta.json")}}
function fixtureList(d){return [...d.original.fixtures.map(x=>({id:x.id,issue:x.issue,source:[x.source],dataset:x.data,kind:"verbatim"})),...d.catalog.normalized_fixtures.map(x=>({id:x.fixture_id,issue:x.issue,source:x.sources,dataset:x,kind:"normalized"}))]}
function fixtureReferences(d,id){
 if(!Number.isSafeInteger(id)||id<1)throw Error("Specify a positive issue number.");
 const rows=fixtureList(d);
 if(new Set(rows.map(x=>x.id)).size!==rows.length)throw Error("Duplicate fixture identity.");
 return {issue:id,fixtures:rows.filter(x=>x.issue===id||x.dataset.related_issues?.includes(id)).map(x=>({id:x.id,issue:x.issue,match:x.issue===id?"direct":"related",version:x.dataset.version,source:x.source})),notice:"Committed reference catalogue only; explicit issue links, not exhaustive dependency coverage or live acceptance. Read native Cairn records first; an empty list does not establish absence of research."};
}
function buildContext(d,n){const t=d.live.issues.find(x=>x.issue===n);if(!t)throw Error("Issue not in open snapshot: "+n);const f=t.kind==="feature"?t:t.kind==="task"?d.live.issues.find(x=>x.issue===t.parent&&x.kind==="feature"):null;const p=d.packets.find(x=>x.issue===f?.issue),x=d.index.issues.find(x=>x.issue===n),epic=d.live.issues.find(y=>y.issue===(f?.parent??(t.kind==="epic"?t.issue:null))),arch=d.cairn.architecture.find(y=>y.epic===epic?.issue);
const fixtureRows=fixtureList(d);let direct=fixtureRows.filter(a=>a.issue===n||a.dataset.related_issues?.includes(n)),inherited=p?[...new Set([...p.fixture_selection.direct,...p.fixture_selection.cross_system])].filter(i=>!direct.some(r=>r.id===i)):[];const refs=new Set([n,f?.issue]);const anchors=d.symbols.modules.flatMap(m=>m.anchors.filter(a=>refs.has(a.issue)).map(a=>({path:m.path,blob:m.blob,symbol:a.symbol,line:a.line,end:a.end})));const unique=a=>[...new Set(a.filter(Boolean))];const decisionMap={D01:[78,141,145,129,135,151,152],D02:[169,135,117,121,122,137,138,139,140],D03:[118,120,121,126,129,130,162],D04:[145],D05:[143,144],D06:[151,152,153],D07:[141,151,152,153],D08:[154]};let decisions=Object.entries(decisionMap).filter(([k,ids])=>ids.includes(n)||((t.kind==="feature")&&ids.includes(f?.issue))).map(([k])=>k);
const owner=(epic?.owner_answers??[]).map(a=>({source:a.url,text:a.text}));let out={issue:n,kind:t.kind,title:t.title,baseline:d.live.source_commit,issue_url:t.url,feature:f?.issue??null,epic:epic?.issue??null,acceptance:f?.acceptance??t.acceptance??null,technical_notes:t.kind==="task"?(t.technical_notes??t.body):undefined,task_body:t.kind==="task"?t.body.split(/^## Technical notes\s*$/im)[0].trim():undefined,feature_focus:p?.focus??null,scope:p?.scope_note??"Review existing issue and approved scope.",requirements:unique([...(x?.requirement_ids??[]),...(p?.requirements??[])]),architecture:{status:arch?.status??"not_applicable",url:arch?.architecture_url??arch?.draft_architecture_urls?.at(-1)??null,owner_answers:owner,gate:p?.gate??"Check live task/epic and existing native decomposition."},decision_register_ids:decisions,proposed_prerequisites:p?.proposed_prerequisites??[],native_task_order:p?.native_decomposition?.order??[],shared_contracts:p?.coordination_contracts??[],source_entry_points:unique([...(t.kind==="task"?(x?.existing_source_leads??[]):[]),...(p?.source_entry_points??x?.existing_source_leads??[])]),symbol_anchors:anchors,regression_leads:unique([...(t.kind==="task"?(x?.existing_test_leads??[]):[]),...(p?.registered_regression_leads??x?.existing_test_leads??[])]),fixtures:{direct:direct.map(a=>({id:a.id,source:a.source})),related:inherited,protocols:d.catalog.protocol_references.filter(r=>(t.comments??[]).some(c=>c.url===r.source))},research_comment_links:unique(t.comments.map(c=>c.url)),validation:"Run registered focused checks with isolated profiles and existing completion rules; full harness verify required for automated-source evidence. Reference data is not runtime proof.",freshness:"Snapshot only until local and live checks pass. GitHub decisions and current source supersede this brief."};const closed=new Set(d.delta.closed_known_tasks);const liveArch=d.delta.architectures.find(a=>a.epic===epic?.issue);out.state=closed.has(n)?"closed":t.state;out.current_delta={source_commit:d.delta.source_commit,notice:"Historical source anchors and issue timestamps are retained; live checks still required.",closed_prerequisites:out.proposed_prerequisites.filter(v=>closed.has(v)),completed_native_tasks:out.native_task_order.filter(v=>closed.has(v)),retired_slices:d.delta.retired_regression_slices.filter(v=>refs.has(v.issue)),active_prs:d.delta.active_production_prs.filter(v=>v.issues.some(k=>refs.has(k))),changed_issue_metadata:d.delta.changed_issues.filter(v=>[n,f?.issue,epic?.issue].includes(v))};out.native_task_order=out.native_task_order.filter(v=>!closed.has(v));out.proposed_prerequisites=out.proposed_prerequisites.filter(v=>!closed.has(v));if(liveArch){out.architecture.status=liveArch.status;out.architecture.url=liveArch.url;if(out.architecture.gate.startsWith("Register parent architecture"))out.architecture.gate="Parent architecture registered at delta; review its open questions and current Cairn state before task breakdown.";}out.supplemental_research=[{issues:[13],file:"acceptance-PX019.md",scope:"Parent acceptance reconciliation"},{issues:[18,21,25,169],file:"regression-delta-001.md",scope:"Shipment ownership, return capacity, split credits"},{issues:[31,119],file:"regression-delta-002.md",scope:"Ordinary Ghost horizons and workforce plan replay"},{issues:[135,167,168,169,170,171,172],file:"accounting-implementation-delta.md",scope:"Accrual posting and migration"}].filter(a=>a.issues.some(i=>refs.has(i))).map(a=>({path:DIR+"/"+a.file,scope:a.scope}));if(decisions.includes("D02")||n===98||n===99||n===101){out.resolved_decisions={D02:{status:"resolved",rule:d.delta.decisions.D02.rule,source:d.delta.decisions.D02.owner_url}};if(n===169){out.task_body=d.delta.decisions.D02.current_task_body.split("## Technical notes")[0].trim();out.technical_notes=d.delta.decisions.D02.current_task_body.split("## Technical notes")[1].trim();}}return out}
function compareLive(snapshot,actual,comments){let a=(snapshot.comments??[]).map(c=>[String(c.id),c.updated_at]).sort((a,b)=>a[0].localeCompare(b[0]));let b=comments.map(c=>[String(c.id),c.updated_at]).sort((a,b)=>a[0].localeCompare(b[0]));return {issue:snapshot.issue,changed:snapshot.title!==actual.title||snapshot.state!==actual.state||snapshot.body!==(actual.body??"")||JSON.stringify(a)!==JSON.stringify(b),metadata_updated:snapshot.updated_at!==actual.updated_at,comment_count:comments.length}}
function compareChildren(d,n,actual){const expected=d.live.issues.filter(x=>x.parent===n&&!d.delta.closed_known_tasks.includes(x.issue)).map(x=>[x.issue,x.title]).sort((a,b)=>a[0]-b[0]);const open=actual.filter(x=>x.state==="open").map(x=>[x.number,x.title]).sort((a,b)=>a[0]-b[0]);const order=d.cairn.task_breakdown.find(x=>x.feature===n)?.native_order;return {changed:JSON.stringify(expected)!==JSON.stringify(open)||(!!order?.length&&JSON.stringify(order)!==JSON.stringify(actual.map(x=>x.number))),expected_open:expected.length,actual_open:open.length,order_checked:!!order?.length};}
function selfCheck(d){const issues=d.live.issues,fi=fixtureList(d),unique=new Set(fi.map(x=>x.id)),contexts=issues.filter(x=>["feature","task"].includes(x.kind)).map(x=>buildContext(d,x.issue));const checks={issues:issues.length===154,features:contexts.filter(x=>x.kind==="feature").length===112,tasks:contexts.filter(x=>x.kind==="task").length===22,acceptance:contexts.filter(x=>x.kind==="feature").every(x=>!!x.acceptance),task_notes:contexts.filter(x=>x.kind==="task").every(x=>!!x.technical_notes),fixtures:fi.length===63&&unique.size===63&&contexts.every(x=>[...x.fixtures.direct.map(y=>y.id),...x.fixtures.related].every(id=>unique.has(id))),fixture_new_issue:fixtureReferences(d,245).fixtures.some(x=>x.id==="WIM-HOSHIN-CASE-001"&&x.match==="direct"),fixture_related_issue:fixtureReferences(d,232).fixtures.some(x=>x.id==="WIM-IMPROVE-REF-003"&&x.match==="related"),fixture_verbatim:fixtureReferences(d,116).fixtures.some(x=>x.id==="WIM-SMED-REF-001"),fixture_empty:fixtureReferences(d,999999).fixtures.length===0,source_baseline:d.live.source_commit===d.symbols.source_commit,owner_answer_169:contexts.find(x=>x.issue===169).decision_register_ids.includes("D02"),native_task_162:contexts.find(x=>x.issue===162).feature===129,registered_architecture:contexts.find(x=>x.issue===153).architecture.status==="current",closed_tasks:contexts.filter(x=>x.state==="closed").length===4&&contexts.find(x=>x.issue===13).native_task_order.length===0,live_compare_equal:!compareLive(issues[0],issues[0],issues[0].comments).changed,live_compare_edited:compareLive(issues[0],{...issues[0],body:issues[0].body+"changed"},issues[0].comments).changed,live_compare_comment:compareLive(issues[0],issues[0],[...issues[0].comments,{id:999,updated_at:"now"}]).changed,child_match:!compareChildren(d,100,issues.filter(x=>x.parent===100).map(x=>({number:x.issue,title:x.title,state:x.state}))).changed,child_added:compareChildren(d,100,[...issues.filter(x=>x.parent===100).map(x=>({number:x.issue,title:x.title,state:x.state})),{number:999,title:"new",state:"open"}]).changed,protocol_selection:contexts.find(x=>x.issue===153).fixtures.protocols.length>0};let sizes=contexts.map(x=>JSON.stringify(x).length).sort((a,b)=>a-b);return {checks,passed:Object.values(checks).every(Boolean),contexts:contexts.length,brief_characters:{min:sizes[0],median:sizes[Math.floor(sizes.length/2)],max:sizes.at(-1)}}}
function command(bin,args){const r=spawnSync(bin,args,{encoding:"utf8",maxBuffer:16*1024*1024,timeout:30000,windowsHide:true});if(r.error||r.status!==0)throw Error(bin+" failed ("+(r.error?.code??r.status)+"); verify checkout/authentication and rerun.");return r.stdout;}
function providerResult(r){
  if(r.error||![0,1].includes(r.status))throw Error("Cairn provider failed ("+(r.error?.code??r.status)+"); run the installed Cairn setup checks.");
  let result;
  try{result=JSON.parse(r.stdout)}catch{throw Error("Cairn provider did not return valid JSON.")}
  if(r.status===1&&result?.ok===false&&typeof result.message==="string"&&typeof result.fix==="string")
    throw Error(result.message+"\n"+result.fix);
  if(r.status!==0||result?.ok!==true)throw Error("Unexpected Cairn provider response.");
  return result;
}
function currentContext(id, readItem) {
  const records=[], seen=new Set();
  let next=String(id);
  while(next!==null){
    if(!/^[1-9]\d*$/.test(next)||seen.has(next)||records.length>=8)throw Error("Invalid or cyclic Cairn ancestry.");
    seen.add(next);
    const result=readItem(next), item=result?.item;
    if(result?.ok!==true||result.provider!=="github"||String(item?.id)!==next||
      item?.url!==`https://github.com/${REPO}/issues/${next}`||
      !["open","closed"].includes(item.state)||typeof item.body!=="string"||
      !Array.isArray(result.comments)||!Array.isArray(result.children)||!Array.isArray(result.changes)||
      !(item.parent===null||typeof item.parent==="string"))
      throw Error("Incomplete or unexpected Cairn item #"+next+".");
    if(records.length&&!result.children.some(child=>String(child.id)===records.at(-1).item.id))
      throw Error("Native parent/child mismatch for #"+records.at(-1).item.id+".");
    records.push({item,comments:result.comments,children:result.children,changes:result.changes});
    next=item.parent;
  }
  return {issue:Number(id),source:"live_cairn_provider",state:records[0].item.state,records,
    notice:"Live records only; read applicable decisions and run Cairn structure/architecture checks. No source, dependency, acceptance or coding approval is implied. Historical fixtures remain available separately."};
}
function currentSelfCheck(){
  const make=(id,parent,children=[])=>({ok:true,provider:"github",item:{id:String(id),url:`https://github.com/${REPO}/issues/${id}`,title:"Item "+id,state:"open",body:"Live body",parent:parent===null?null:String(parent)},comments:[{id:"99",body:"Latest decision",url:"https://example.invalid/comment"}],children:children.map(n=>({id:String(n)})),changes:[]});
  const a=make(169,135),b=make(135,101,[169]),c=make(101,null,[135]);
  const rows={"169":a,"135":b,"101":c,"195":make(195,null)};
  const calls=[],read=n=>{calls.push(n);return rows[n]};
  const out=currentContext(169,read);
  const rejects=(id,reader)=>{try{currentContext(id,reader);return false}catch{return true}};
  const failure={"ok":false,"code":"NOT_LOGGED_IN","message":"gh is not logged in to github.com.","fix":"Run gh auth login in your host shell, then ask again."};
  const providerError=r=>{try{providerResult(r);return null}catch(e){return e.message}};
  const checks={
    provider_success:providerResult({status:0,stdout:'{"ok":true}'}).ok===true,
    provider_contract_failure:providerError({status:1,stdout:JSON.stringify(failure)})===failure.message+"\n"+failure.fix,
    provider_malformed:providerError({status:0,stdout:"not JSON"})==="Cairn provider did not return valid JSON.",
    provider_unexpected_success:providerError({status:1,stdout:'{"ok":true}'})==="Unexpected Cairn provider response.",
    provider_unexpected_failure:providerError({status:0,stdout:JSON.stringify(failure)})==="Unexpected Cairn provider response.",
    provider_timeout:providerError({status:null,error:{code:"ETIMEDOUT"},stdout:JSON.stringify(failure)}).includes("ETIMEDOUT"),
    provider_incomplete_failure:providerError({status:1,stdout:'{"ok":false}'})==="Unexpected Cairn provider response.",
    ancestry:calls.join(",")==="169,135,101"&&out.records.length===3,
    live_comment:out.records[0].comments[0].body==="Latest decision",
    native_children:out.records[1].children[0].id==="169",
    new_epic:currentContext(195,n=>rows[n]).records.length===1,
    closed:currentContext(169,n=>n==="169"?{...a,item:{...a.item,state:"closed"}}:rows[n]).state==="closed",
    wrong_repo:rejects(169,()=>({...a,item:{...a.item,url:"https://github.com/elsewhere/repo/issues/169"}})),
    failed_provider:rejects(169,()=>({ok:false})),
    malformed:rejects(169,()=>({...a,comments:null})),
    cycle:rejects(169,n=>n==="169"?a:{...b,item:{...b.item,parent:"169"}}),
    child_mismatch:rejects(169,n=>n==="135"?{...b,children:[]}:rows[n]),
    incomplete_parent:rejects(169,n=>n==="135"?undefined:rows[n]),
    invalid_id:rejects(0,read)
  };
  return {checks,passed:Object.values(checks).every(Boolean)};
}
function main(){
 const argv=process.argv.slice(2);
 if(argv.includes("--help")||argv.length===0){console.log("context.mjs ISSUE --current --cairn-provider ABSOLUTE_PATH [--pretty] | ISSUE [--live] [--strict] [--pretty] [--ref REF] | --fixtures-for ISSUE [--ref REF] | --fixture ID [--ref REF] | --self-test. Run from repository checkout; read-only.");return;}
 let ref="HEAD",pretty=false,live=false,strict=false,mode="issue",id=null,current=false,provider=null;
 for(let i=0;i<argv.length;i++){const a=argv[i];if(a==="--current")current=true;else if(a==="--cairn-provider")provider=argv[++i];else if(a==="--ref")ref=argv[++i];else if(a==="--pretty")pretty=true;else if(a==="--live")live=true;else if(a==="--strict"){strict=true;live=true;}else if(a==="--fixtures-for"){mode="fixture-list";id=Number(argv[++i]);}else if(a==="--fixture"){mode="fixture";id=argv[++i];}else if(a==="--self-test")mode="self";else if(/^\d+$/.test(a)&&id===null)id=Number(a);else throw Error("Unknown argument: "+a);}
 if(!ref||!/^[A-Za-z0-9][A-Za-z0-9._/-]*$/.test(ref)||ref.includes(".."))throw Error("Invalid research ref.");
 if(current){
  if(mode!=="issue"||!Number.isSafeInteger(id)||id<1||live||strict||argv.includes("--ref")||!provider||!isAbsolute(provider))throw Error("Use ISSUE --current --cairn-provider ABSOLUTE_PATH [--pretty].");
  const out=currentContext(id,n=>providerResult(spawnSync(process.execPath,[provider,"get-item","--id",n],{encoding:"utf8",maxBuffer:16*1024*1024,timeout:30000,windowsHide:true})));
  console.log(JSON.stringify(out,null,pretty?2:0));
  if(out.state==="closed")process.exitCode=3;
  return;
 }
 if(provider!==null||argv.includes("--cairn-provider"))throw Error("--cairn-provider requires --current.");
 const emit=x=>console.log(JSON.stringify(x,null,pretty?2:0));
 if(mode==="fixture"||mode==="fixture-list"){
  if(live||strict)throw Error("Fixture lookup is committed reference data, not a live check.");
  const read=n=>JSON.parse(command("git",["show",ref+":"+DIR+"/"+n]));
  const d={catalog:read("fixture-catalog.json"),original:read("source-fixtures.json")};
  if(mode==="fixture-list"){emit(fixtureReferences(d,id));return;}
  const x=fixtureList(d).find(x=>x.id===id);if(!x)throw Error("Unknown fixture: "+id);emit(x);return;
 }
 const raw=Object.fromEntries(FILES.map(n=>[n,command("git",["show",ref+":"+DIR+"/"+n])])),d=loadData(raw);
 if(mode==="self"){const t=selfCheck(d),current=currentSelfCheck();emit({...t,current,passed:t.passed&&current.passed});if(!t.passed||!current.passed)process.exitCode=1;return;}
 if(!Number.isInteger(id))throw Error("Specify an issue number.");
 if(d.delta.closed_known_tasks.includes(id)){emit({issue:id,state:"closed_at_delta",source_commit:d.delta.source_commit,notice:"Historical task; do not implement again. Check GitHub if reopened.",issue_url:"https://github.com/"+REPO+"/issues/"+id});if(strict)process.exitCode=3;return;}
 const brief=buildContext(d,id);
 if(brief.state==="closed"){emit({issue:id,state:"closed_at_delta",source_commit:d.delta.source_commit,notice:"Historical task; do not implement again. Check GitHub if reopened.",issue_url:brief.issue_url});if(strict)process.exitCode=3;return;}
 const paths=[...new Set([...brief.source_entry_points,...brief.regression_leads,...brief.symbol_anchors.map(x=>x.path),"harness/config.json","harness/requirements.json","CONTRIBUTING.md"])];
 let local={status:"not_checked"};
 try{const head=command("git",["rev-parse","HEAD"]).trim();const changed=command("git",["diff","--name-only",brief.baseline,head,"--",...paths]).trim().split(/\r?\n/).filter(Boolean);const dirty=command("git",["status","--porcelain","--untracked-files=all","--",...paths]).trim().split(/\r?\n/).filter(Boolean);local={status:changed.length||dirty.length?"review_changed_paths":"selected_paths_match_baseline",head,changed,dirty};}catch(e){local={status:"unable_to_check",reason:e.message};}
 let remote={status:"not_checked; use --live or inspect current GitHub issue/parent"};
 if(live){try{const ids=[...new Set([id,brief.feature,brief.epic].filter(Boolean))];const checks=ids.map(n=>{const snapshot=d.live.issues.find(x=>x.issue===n);const actual=JSON.parse(command("gh",["api","repos/"+REPO+"/issues/"+n]));const pages=JSON.parse(command("gh",["api","--paginate","--slurp","repos/"+REPO+"/issues/"+n+"/comments?per_page=100"]));const check=compareLive(snapshot,actual,pages.flat());const children=JSON.parse(command("gh",["api","--paginate","--slurp","repos/"+REPO+"/issues/"+n+"/sub_issues?per_page=100"])).flat();const childCheck=compareChildren(d,n,children);const parent=actual.parent_issue_url?Number(actual.parent_issue_url.split("/").pop()):null;const parentChanged=(snapshot.parent??null)!==parent;return {...check,changed:check.changed||childCheck.changed||parentChanged,children:childCheck,parent_changed:parentChanged};});remote={status:checks.some(x=>x.changed)?"review_live_changes":"snapshot_matches_selected_issues",checks};}catch(e){remote={status:"unable_to_check",reason:e.message};}}
 brief.freshness={local,remote,meaning:"Only selected source paths, issue/comment metadata/body and native child lists are compared; no runtime proof or approval. Refresh any changed/unavailable evidence and verify actual write sets before coding. Unchecked is not current."};
 emit(brief);
 if(strict&&(local.status!=="selected_paths_match_baseline"||remote.status!=="snapshot_matches_selected_issues"||brief.architecture.status==="missing"||brief.architecture.status==="stale"))process.exitCode=3;
}
try{main()}catch(e){console.error("context: "+e.message);process.exitCode=2;}
