import {spawnSync} from "node:child_process";
const root="docs/research/implementation-readiness";
function reconcile(committed,working,allowed,central){
 const unique=a=>[...new Set(a)].sort();
 const changed=unique([...committed,...working]), permitted=new Set(allowed),serial=new Set(central);
 return {changed,undeclared:changed.filter(x=>!permitted.has(x)),central_touched:changed.filter(x=>serial.has(x)),allowed_not_touched:unique(allowed).filter(x=>!changed.includes(x))};
}
function git(args){const r=spawnSync("git",args,{encoding:"utf8",timeout:30000,maxBuffer:4*1024*1024});if(r.error||r.status!==0)throw Error("Git read failed: "+args[0]);return r.stdout;}
function parsePaths(s){return s.split("\0").filter(Boolean)}
function main(){
 const args=process.argv.slice(2);
 if(args.includes("--self-test")){let a=reconcile(["game/sim/simulation.gd","old.gd"],["new.gd","old.gd"],["game/sim/simulation.gd","new.gd"],["game/sim/simulation.gd"]);let b=reconcile([],[],["new.gd"],[]);let tests={union:a.changed.length===3,unexpected:a.undeclared.join()==="old.gd",central:a.central_touched.join()==="game/sim/simulation.gd",clean:b.changed.length===0&&b.allowed_not_touched.length===1};console.log(JSON.stringify(tests));if(!Object.values(tests).every(Boolean))process.exitCode=1;return;}
 let issue=null,base=null,allowed=[],ref="origin/research/implementation-readiness-2026-12-04",next="",blocker="",evidence="",strict=false;
 for(let j=0;j<args.length;j++){let a=args[j];if(a==="--base")base=args[++j];else if(a==="--allow")allowed.push(args[++j]);else if(a==="--ref")ref=args[++j];else if(a==="--next")next=args[++j];else if(a==="--blocker")blocker=args[++j];else if(a==="--evidence")evidence=args[++j];else if(a==="--strict")strict=true;else if(/^\d+$/.test(a)&&issue===null)issue=Number(a);else throw Error("Unknown argument "+a)}
 if(!issue||!base||!allowed.length)throw Error("Usage: session-check.mjs ISSUE --base START_COMMIT --allow EXACT_PATH [--allow EXACT_PATH] [--next TEXT] [--blocker TEXT] [--evidence REPORT_PATH] [--strict]");
 if(!/^[a-f0-9]{40}$/.test(base))throw Error("Use the full starting commit SHA.");
 if(!ref||!/^[A-Za-z0-9][A-Za-z0-9._/-]*$/.test(ref)||ref.includes(".."))throw Error("Invalid ref");
 if(allowed.some(x=>!x||x.startsWith("/")||x.includes("\\")||x.split("/").some(p=>p===".."||p==="."||p==="")||/[:\r\n\0]/.test(x)))throw Error("Allow paths must be exact repository-relative slash paths");
 if([next,blocker,evidence].some(x=>typeof x!=="string"||x.length>500))throw Error("Checkpoint annotations must be at most 500 characters each");
 const map=JSON.parse(git(["show",ref+":"+root+"/native-task-ownership.json"]));
 const ix=JSON.parse(git(["show",ref+":"+root+"/live-context-snapshot.json"]));
 const entry=ix.issues.find(x=>x.issue===issue);if(!entry||!["feature","task"].includes(entry.kind))throw Error("Unknown feature/task in snapshot");
 const head=git(["rev-parse","HEAD"]).trim(),branch=git(["rev-parse","--abbrev-ref","HEAD"]).trim();
 if(git(["merge-base",base,head]).trim()!==base)throw Error("Starting commit is not an ancestor of current HEAD");
 // --no-renames counts both old and new paths, not only destination. NUL delimiters preserve spaces.
 const committed=parsePaths(git(["diff","--no-renames","--name-only","-z",base,head]));
 const working=[...parsePaths(git(["diff","--no-renames","--name-only","-z","HEAD"])),...parsePaths(git(["ls-files","--others","--exclude-standard","-z"]))];
 const result=reconcile(committed,working,allowed,map.central_serial_paths);
 const own=map.tasks.find(x=>x.issue===issue);
 const out={schema:1,scope:"checkpoint_not_test_or_approval",issue,title:entry.title,branch,base,head,declared_exact_paths:[...new Set(allowed)].sort(),...result,ownership_note:own?.note??"Consult feature packet and shared contract",snapshot_task_state:own?.state??"refresh_live_before_start",next_action:next||"not supplied",blocker:blocker||"not supplied",evidence_pointer:evidence||"not supplied; no test status inferred",notice:"Changes measured since declared start commit plus current staged/unstaged/untracked nonignored paths. No lease, concurrency enforcement, live issue refresh, or test verification. Shared paths need integration-owner coordination."};
 console.log(JSON.stringify(out));if(strict&&(out.undeclared.length||out.central_touched.length||own?.state.startsWith("closed")))process.exitCode=3;
}
try{main()}catch(e){console.error(e.message);process.exitCode=2}
