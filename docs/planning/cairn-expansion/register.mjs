#!/usr/bin/env node
// Native Cairn registration. Default is read-only. Use from the WIM checkout.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {spawnSync} from "node:child_process";
const dir=path.dirname(fileURLToPath(import.meta.url));
const load=name=>JSON.parse(fs.readFileSync(path.join(dir,name),"utf8"));
const args=process.argv.slice(2);
const opt=name=>{const i=args.indexOf(name);return i<0?null:args[i+1]};
const root=opt("--cairn-root");
const apply=args.includes("--apply");
const amendmentsOnly=args.includes("--amendments");
const parentFilter=opt("--parent");
const all=args.includes("--all");
const repo="02perstack/under-new-management";
const read=load("new-epics.json");
const amendments=load("existing-issue-amendments.json");
const crosswalk=load("candidate-crosswalk.json");
const fatal=m=>{throw new Error(m)};
function run(program,argv,input){
  const p=spawnSync(program,argv,{input,encoding:"utf8",maxBuffer:32*1024*1024});
  if(p.error||p.status!==0)fatal(program+" "+argv.join(" ")+": "+(p.error?.message||p.stderr||p.stdout));
  let data;try{data=JSON.parse(p.stdout)}catch{fatal("Non-JSON response: "+p.stdout.slice(0,300))}
  if(data?.ok===false)fatal(JSON.stringify(data));
  return data;
}
function adapter(argv,input){return run(process.execPath,[path.join(root,"providers","github.js"),...argv],input)}
function validate(kind,draft,audience=""){
  const argv=[path.join(root,"structure.js"),kind,"-"];
  if(kind==="feature")argv.push("--for",audience);
  const x=run(process.execPath,argv,draft);
  if(!x.ok||x.warnings?.length)fatal("Review structure result: "+JSON.stringify(x));
}
const normalize=s=>s.trim().replace(/\s+/g," ").toLowerCase();
const groups=read.epics.map(e=>({parent:e.issue,title:e.title,persona:e.persona,newEpic:true,features:e.features}));
for(const n of [...new Set(amendments.extraFeatures.map(f=>f.parent))]){
  const persona={67:"player",97:"supervisor",102:"instructor"}[n];
  groups.push({parent:n,persona,newEpic:false,features:amendments.extraFeatures.filter(f=>f.parent===n)});
}
const chosen=parentFilter?groups.filter(g=>String(g.parent)===parentFilter):groups;
if(!root)fatal("Pass --cairn-root <absolute path to installed skills/cairn>.");
if(!fs.existsSync(path.join(root,"providers","github.js"))||!fs.existsSync(path.join(root,"structure.js")))fatal("Cairn root is not the installed skills/cairn directory.");
if(apply&&(!/^\d+$/.test(parentFilter||"")||all))fatal("Apply requires exactly one --parent N; bulk writes disabled during consolidation. Dry run is default.");
if(apply&&!/^https:\/\/github\.com\/02perstack\/(under-new-management|work-in-motion-)\/issues\/\d+#issuecomment-\d+$/.test(opt("--approval-reference")||""))fatal("Apply requires --approval-reference pointing to the recorded owner approval. The operator must verify its exact scope; a URL is not itself approval.");
if(parentFilter&&!chosen.length&&!amendmentsOnly)fatal("Unknown parent");
const target=adapter(["target"]);
if(normalize(String(target.target||""))!==repo)fatal("Wrong GitHub checkout: "+JSON.stringify(target));
adapter(["access","--for","link-child"]);
const titles=new Set();
const ids=new Set();
for(const e of read.epics){validate("epic",e.draft)}
for(const g of groups)for(const f of g.features){
  if(titles.has(normalize(f.title))||ids.has(f.id))fatal("Duplicate draft "+f.id);
  titles.add(normalize(f.title));ids.add(f.id);validate("feature",f.draft,g.persona);
}
if(crosswalk.rows.length!==301||new Set(crosswalk.rows.map(r=>r.candidate)).size!==301)fatal("Incomplete/duplicate crosswalk");
for(const row of crosswalk.rows)if(!row.owner.startsWith("#")&&!row.owner.startsWith("D")&&!ids.has(row.owner))fatal("Invalid owner "+row.owner);
const allItems=run("gh",["api","--paginate","--slurp","repos/"+repo+"/issues?state=all&per_page=100"]).flat().filter(i=>!i.pull_request);
const index=new Map();
for(const issue of allItems){const k=normalize(issue.title);if(!index.has(k))index.set(k,[]);index.get(k).push(issue)}
function existingFor(f,g,children){
  const match=index.get(normalize(f.title))||[];
  if(match.length>1)fatal("Multiple existing titles for "+f.id+": "+match.map(x=>x.number));
  if(!match.length)return null;
  const i=match[0];
  if(i.state!=="open")fatal("Closed same-title issue #"+i.number+"; review evidence before recreating "+f.id);
  const current=children.find(c=>String(c.id)===String(i.number));
  if(current){if(current.kind!=="feature")fatal("Same title is not a feature #"+i.number);return {id:String(i.number),linked:true}}
  const item=adapter(["get-item","--id",String(i.number)]).item;
  if(item.kind!=="feature"||item.parent)fatal("Existing title belongs elsewhere: #"+i.number+" parent "+item.parent);
  if((item.body||"").trim()!==f.draft.split("\n").slice(2).join("\n").trim())fatal("Existing orphan differs from approved draft: #"+i.number);
  return {id:String(i.number),linked:false};
}
// Use a line scanner rather than the regex for replacement, preserving other sections.
function criteriaBounds(body){
  const lines=body.replace(/\r\n/g,"\n").split("\n");
  const i=lines.findIndex(l=>/^## Acceptance Criteria\s*$/i.test(l));
  if(i<0)fatal("Parent lacks Acceptance Criteria");
  let j=i+1;while(j<lines.length&&!/^## /.test(lines[j]))j++;
  return {lines,i,j,items:lines.slice(i+1,j).filter(l=>l.trim()).map(l=>{const m=/^\s*\d+\.\s+(.+?)\s*$/.exec(l);if(!m)fatal("Unexpected acceptance content: "+l);return m[1]})}
}
function replaceCriteria(body,refs){
  const {lines,i,j}=criteriaBounds(body);
  return [...lines.slice(0,i+1),"",...refs.map((id,k)=>(k+1)+". #"+id),"",...lines.slice(j)].join("\n").trimEnd()+"\n";
}
const result=[];
if(!amendmentsOnly){
  // Preflight every selected parent before any write.
  const plans=chosen.map(g=>{
    const state=adapter(["get-item","--id",String(g.parent)]);
    if(state.item.kind!=="epic"||state.item.state!=="open"||(g.title&&state.item.title!==g.title))fatal("Unexpected parent #"+g.parent);
    const children=state.children;
    const old=criteriaBounds(state.item.body).items;
    const permitted=new Set(g.features.map(f=>normalize(f.title)));
    for(const x of old){
      if(/^#\d+$/.test(x)){
        if(!children.some(c=>"#"+c.id===x))fatal("Parent #"+g.parent+" has a reference that is not a native child: "+x);
      }else if(!g.newEpic||!permitted.has(normalize(x)))fatal("Unexpected acceptance criterion in #"+g.parent+": "+x);
    }
    if(g.newEpic&&children.some(c=>!permitted.has(normalize(c.title))))fatal("Unexpected child on new epic #"+g.parent+"; reconcile manually");
    const resolved=g.features.map(f=>({f,existing:existingFor(f,g,children)}));
    if(apply&&resolved.some(x=>x.existing&&!x.existing.linked))fatal("Existing orphan requires manual Cairn link/reconciliation before any write on #"+g.parent);
    return {g,state,old,resolved};
  });
  for(const p of plans){
    const {g,state,old,resolved}=p;
    if(!apply){result.push({parent:g.parent,create:resolved.filter(x=>!x.existing).length,alreadyLinked:resolved.filter(x=>x.existing?.linked).length,recoverOrphans:resolved.filter(x=>x.existing&&!x.existing.linked).length});continue}
    const newIds=[];
    for(const x of resolved){
      let id=x.existing?.id;
      if(x.existing&&!x.existing.linked)fatal("Existing orphan requires manual Cairn link/reconciliation before registration: "+x.f.id);
      if(!x.existing?.linked){
        const saved=adapter(["save-item","--kind","feature","--parent",String(g.parent),"--file","-"],x.f.draft);
        id=String(saved.item.id);
        if(saved.parent!==String(g.parent))fatal("Native parent not confirmed for "+x.f.id);
      }
      newIds.push(id);
      console.log(JSON.stringify({feature:x.f.id,issue:Number(id),parent:g.parent}));
    }
    const fresh=adapter(["get-item","--id",String(g.parent)]);
    if(fresh.item.body!==state.item.body)fatal("Parent body changed during registration; children are safe, rerun after review #"+g.parent);
    if(newIds.some(id=>!fresh.children.some(c=>String(c.id)===id&&c.kind==="feature")))fatal("Native link missing #"+g.parent);
    const existingRefs=old.filter(x=>/^#\d+$/.test(x)).map(x=>x.slice(1));
    const refs=g.newEpic?newIds:[...new Set([...existingRefs,...newIds])];
    if(fresh.children.some(c=>c.state==="open"&&!refs.includes(String(c.id))))fatal("Unrepresented native child on #"+g.parent+"; review before replacing criteria");
    const draft="# "+fresh.item.title+"\n\n"+replaceCriteria(fresh.item.body,refs);
    validate("epic",draft);
    if(fresh.item.body.trim()!==draft.split("\n").slice(2).join("\n").trim())adapter(["save-item","--kind","epic","--id",String(g.parent),"--file","-"],draft);
    const verified=adapter(["get-item","--id",String(g.parent)]);
    if(criteriaBounds(verified.item.body).items.join(",")!==refs.map(x=>"#"+x).join(","))fatal("Parent criteria readback failed #"+g.parent);
    result.push({parent:g.parent,linked:newIds,criteriaVerified:true,architecture:"run Cairn architecture status and refresh before task breakdown"});
  }
}
if(amendmentsOnly){
  // Preserve existing feature bodies and task references. A versioned Cairn
  // comment records the requested expansion for architecture/task review.
  const selected=parentFilter?amendments.amendments.filter(a=>String(a.issue)===parentFilter):amendments.amendments;
  if(!selected.length)fatal("No amendment selected");
  for(const a of selected){
    const old=allItems.find(i=>i.number===a.issue);
    if(!old||old.state!=="open"||!old.labels.some(l=>l.name==="feature"))fatal("Amendment target not an open feature #"+a.issue);
    const note="**Decision:** Preserve this feature as the owner of the proposed expansion.\n\nThe consolidated product plan assigns an additional outcome to this issue. Keep its existing title, requirements, tasks, owner decisions and evidence. Architecture review is required before adding implementation tasks. Previously excluded scope remains gated.\n\nSee the canonical amendment for #"+a.issue+" at https://github.com/"+repo+"/blob/32989394aa2787d43c70a9778c177106dcbf8176/docs/planning/cairn-expansion/existing-issue-amendments.json.";
    validate("comment",note);
    if(apply){const v=adapter(["comment","--on",String(a.issue),"--key","product-expansion-20261204","--file","-"],note);result.push({issue:a.issue,comment:v.comment.url,created:v.created})}
    else result.push({issue:a.issue,action:"record scoped design comment"});
  }
}
console.log(JSON.stringify({mode:apply?"apply":"read-only",result},null,2));
