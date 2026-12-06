import {spawnSync} from "node:child_process";
function materialPlan(i){
 const items=i.items, index=new Map(items.map((x,j)=>[x.id,j]));
 if(index.size!==items.length)throw Error("Duplicate item");
 const integer=(x,min=0)=>{if(!Number.isSafeInteger(x)||x<min)throw Error("Invalid reference quantity or time");return x};
 integer(i.now);
 const gross=new Map(items.map(x=>[x.id,new Map()]));
 function demand(id,time,qty){
  if(!gross.has(id))throw Error("Unknown item");
  integer(qty,1);
  const buckets=gross.get(id),total=(buckets.get(time)||0)+qty;
  if(!Number.isSafeInteger(total))throw Error("Invalid reference quantity or time");
  buckets.set(time,total);
 }
 for(const [id,time,qty] of i.demand){integer(time);demand(id,time,qty)}
 const plans=[],past_due=[];
 for(const [j,item] of items.entries()){
  let stock=integer(item.opening),lead=integer(item.lead),receiptIndex=0;
  const receipts=item.receipts.map(([time,qty])=>[integer(time),integer(qty,1)]).sort((a,b)=>a[0]-b[0]);
  // Input is explicitly ordered parent before child. Backward/self edges cannot be exploded.
  for(const [child,qty] of item.bom){
   integer(qty,1);
   if(!index.has(child)||index.get(child)<=j)throw Error("BOM must be acyclic and parent-first");
  }
  for(const [time,required] of [...gross.get(item.id)].sort((a,b)=>a[0]-b[0])){
   while(receiptIndex<receipts.length&&receipts[receiptIndex][0]<=time)stock+=receipts[receiptIndex++][1];
   const net=Math.max(0,required-stock);
   stock=Math.max(0,stock-required);
   if(net){
    const release=time-lead,row={item:item.id,gross:required,quantity:net,release,receipt:time};
    plans.push(row);
    if(release<i.now)past_due.push({item:item.id,release,quantity:net});
    for(const [child,qty] of item.bom)demand(child,release,net*qty);
   }
  }
 }
 return {plans,past_due};
}
function bullwhipReference(i,demand,adaptive){
 const sum=a=>a.reduce((s,v)=>s+v,0);
 const valid=x=>Number.isSafeInteger(x)&&x>=0;
 if(![i.initial_stock,i.initial_inbound,i.initial_order,i.base_target,i.fixed_target].every(valid)||
    !demand.length||!demand.every(valid)||!Number.isInteger(i.window)||i.window<2||i.window>demand.length)throw Error("Invalid bullwhip inputs");
 const stock=Array(4).fill(i.initial_stock),backlog=Array(4).fill(0),orders=Array.from({length:4},()=>[]);
 let previous=Array(4).fill(i.initial_order),receipts=Array(4).fill(i.initial_inbound),conserved=true,max_backlog=0;
 for(const d of demand){
  const incoming=[d,...previous.slice(0,3)],shipped=[],placed=[],opening=sum(stock)+sum(receipts.slice(0,3));
  for(let k=0;k<4;k++){
   stock[k]+=receipts[k];const due=backlog[k]+incoming[k];
   shipped[k]=Math.min(stock[k],due);stock[k]-=shipped[k];backlog[k]=due-shipped[k];
  }
  for(let k=0;k<4;k++){
   const outstanding=k===3?previous[k]:shipped[k+1]+backlog[k+1];
   const position=stock[k]+outstanding-backlog[k];
   placed[k]=Math.max(0,(adaptive?i.base_target+incoming[k]:i.fixed_target)-position);
   orders[k].push(placed[k]);
  }
  const next=[...shipped.slice(1),previous[3]];
  conserved=conserved&&sum(stock)+sum(next.slice(0,3))===opening+receipts[3]-shipped[0];
  max_backlog=Math.max(max_backlog,sum(backlog));
  previous=placed;receipts=next;
 }
 const variance=a=>{const m=sum(a)/a.length;return sum(a.map(x=>(x-m)**2))/a.length};
 const v=orders.map(a=>variance(a.slice(-i.window))),customer=variance(demand.slice(-i.window));
 return {orders,variance:v,customer_variance:customer,ratios:v.map(x=>customer===0?null:x/customer),conserved,max_backlog};
}
function financeBoundaryResults(i){
 const whole=(v,name)=>{if(!Number.isSafeInteger(v)||v<0)throw Error("Invalid financial boundary "+name);return v};
 const positive=(v,name)=>{if(whole(v,name)===0)throw Error("Zero "+name);return v};
 let paid=0,direct=0;
 for(const w of i.labour.workers){
  const minutes=whole(w.paid_minutes,"paid minutes"),used=whole(w.direct_minutes,"direct minutes"),rate=whole(w.cents_per_minute,"wage rate");
  if(used>minutes)throw Error("Direct minutes exceed paid minutes");
  paid+=minutes*rate;direct+=used*rate;
 }
 const p=i.partial_output,started=positive(p.started_units,"started units"),finished=whole(p.completed_units,"completed units"),shipped=whole(p.shipped_units,"shipped units");
 if(shipped>finished||finished>started)throw Error("Invalid partial production quantities");
 const cost=whole(p.components,"component count")*whole(p.component_cost_cents,"component cost")+whole(p.direct_labour_cents,"direct labour");
 // Equal cost per started unit; exact divisibility. Rounding is covered by WIM-INV-COST-REF-002.
 if(cost%started!==0)throw Error("Partial production fixture requires exact unit cost");
 const unit=cost/started,recognized=shipped*whole(p.sale_unit_cents,"sale price");
 const w=i.week_cutoff,start=whole(w.start_minute,"start minute"),end=whole(w.end_minute,"end minute"),period=positive(w.week_minutes,"week length"),rate=whole(w.cents_per_minute,"period cost");
 if(end<=start||start>=period||end>2*period)throw Error("Invalid two-week fixture window");
 const before=Math.max(0,Math.min(end,period)-start)*rate,after=Math.max(0,end-Math.max(start,period))*rate;
 const o=i.opening,openingCash=whole(o.opening_cash_cents,"opening cash"),openingStock=whole(o.quantity,"opening quantity")*whole(o.unit_cost_cents,"opening cost");
 const results={
  labour:{cash_change:-paid,wip:direct,indirect_expense:paid-direct},
  partial_output:{initial_wip:cost,unit_cost:unit,after_completion:{wip:(started-finished)*unit,finished_goods:finished*unit},after_delivery:{wip:(started-finished)*unit,finished_goods:(finished-shipped)*unit,COGS:shipped*unit,AR:recognized,revenue:recognized,gross_profit:recognized-shipped*unit}},
  week_cutoff:{week0:before,week1:after,total:(end-start)*rate},
  opening:{cash:openingCash,raw_inventory:openingStock,assets:openingCash+openingStock,opening_equity:openingCash+openingStock,revenue:0,expense:0}
 };
 const safe=x=>typeof x==="number"?Number.isSafeInteger(x):Object.values(x).every(safe);
 if(!safe(results))throw Error("Unsafe integer in financial boundary result");
 return results;
}
function oeeBoundaries(i){
 const sum=a=>a.reduce((s,x)=>s+x,0);
 const rows=i.assets.map(a=>{
  // Integer-minute, half-open teaching windows only.
  const exposure=sum(a.intervals.map(([s,e])=>e-s));
  const downtime=Array.from({length:a.planned},(_,m)=>m).filter(m=>a.intervals.some(([s,e])=>s<=m&&m<e)).length;
  const run=a.planned-downtime;
  const availability=a.planned?run/a.planned:null;
  const performance=run?a.cycle*a.total/run:null;
  const quality=a.total?a.good/a.total:null;
  const productive=a.cycle*a.good;
  return {id:a.id,exposure,downtime,run,availability,performance,quality,OEE:availability===null||performance===null||quality===null||performance>1?null:availability*performance*quality,direct_ratio:a.planned?productive/a.planned:null,performance_invalid:performance!==null&&performance>1};
 });
 const compatible=rows.filter(a=>i.aggregate.includes(a.id));
 const selected=i.assets.filter(a=>i.aggregate.includes(a.id));
 return {assets:rows,weighted:sum(selected.map(a=>a.cycle*a.good))/sum(selected.map(a=>a.planned)),unweighted:sum(compatible.map(a=>a.OEE))/compatible.length};
}
function labourBoundaries(i){
 const sum=a=>a.reduce((s,x)=>s+x,0);
 const perms=a=>a.length?a.flatMap((x,j)=>perms(a.filter((_,k)=>k!==j)).map(p=>[x,...p])):[[]];
 const roles=Object.keys(i.demand);
 function optimum(workers,order){
  let best=-1,count=0;const left=workers.map(w=>w.minutes);
  function visit(j,covered){
   if(j===order.length){if(covered>best){best=covered;count=1}else if(covered===best)count++;return;}
   const role=order[j],need=i.demand[role];
   visit(j+1,covered);
   for(let k=0;k<workers.length;k++)if(workers[k].skills.includes(role)&&left[k]>=need){left[k]-=need;visit(j+1,covered+need);left[k]+=need;}
  }
  visit(0,0);return {covered:best,optimal_assignments:count,short:sum(Object.values(i.demand))-best};
 }
 const outcomes=perms(i.workers).flatMap(w=>perms(roles).map(q=>optimum(w,q)));
 const left=i.workers.map(w=>w.minutes);let greedy=0;
 for(const role of roles){const need=i.demand[role],j=i.workers.findIndex((w,k)=>w.skills.includes(role)&&left[k]>=need);if(j>=0){left[j]-=need;greedy+=need;}}
 const absent=optimum(i.workers.filter(w=>w.id!==i.boundaries.absent),roles);
 return {permutations:outcomes.length,min_covered:Math.min(...outcomes.map(x=>x.covered)),max_covered:Math.max(...outcomes.map(x=>x.covered)),min_optimal_assignments:Math.min(...outcomes.map(x=>x.optimal_assignments)),max_optimal_assignments:Math.max(...outcomes.map(x=>x.optimal_assignments)),greedy_covered:greedy,greedy_short:sum(Object.values(i.demand))-greedy,absent:{covered:absent.covered,short:absent.short}};
}
function capexBoundaries(i){
 const b=i.boundaries,npv=flows=>flows.reduce((s,v,t)=>s+v/(1+i.discount)**t,0);
 const original=npv(i.cash_flows),delayed=npv([i.cash_flows[0],...Array(b.delay_years).fill(0),...i.cash_flows.slice(1)]);
 return {delayed_npv:delayed,value_lost:original-delayed,capacity:b.cases.map(x=>{
  const cycle=Math.ceil(x.base_cycle*(1-.15));
  const original=Math.floor(b.horizon/x.base_cycle),upgraded=Math.floor((b.horizon-b.commissioning)/cycle);
  return {id:x.id,cycle,original,upgraded,incremental_sales:Math.min(x.demand,upgraded)-Math.min(x.demand,original)};
 })};
}
function receiptEvidence(i){
 let physical=0,count=0;const after=[];
 for(const outcome of i.retry.outcomes){if(outcome==="accepted"){physical+=i.retry.physical;count++;}after.push(physical);}
 const q=i.quantity,available=q.physical-q.held-q.rejected,final=available+q.later_held_pass,legacyGood=available-q.rejected;
 const ratio=(c,n)=>n>0?c/n:null;
 const ids=Array.from({length:i.retention.later_placements+1},(_,n)=>n+i.retention.outstanding_id);
 return {retry:{physical_after_each:after,observation_count:count},quantity:{available,physical_shortage:q.ordered-q.physical,accepted_cost_cents:ratio(q.cost_cents,available),final_accepted:final,final_cost_cents:ratio(q.cost_cents,final),legacy:{received:available,shortage:q.ordered-available,good:legacyGood,cost_per_good_cents:ratio(q.cost_cents,legacyGood)}},retention:{total_placements:ids.length,outstanding_retained_by_fifo:ids.slice(-i.retention.limit).includes(i.retention.outstanding_id)}};
}
function qualityEvidence(i){
 const records=(first,count,failures)=>Array.from({length:count},(_,j)=>({id:first+j,passed:j>=failures}));
 const failures=a=>a.filter(x=>!x.passed).length;
 const baseline=records(i.spc.baseline.first_id,i.spc.baseline.count,i.spc.baseline.first_failures),sample=records(i.spc.subgroup.first_id,i.spc.subgroup.count,i.spc.subgroup.first_failures),retained=[...baseline,...sample].slice(-i.cap);
 function chart(a,b){const centre=failures(a)/a.length,proportion=failures(b)/b.length,z=i.spc.sigma*Math.sqrt(centre*(1-centre)/b.length),upper=Math.min(1,centre+z),lower=Math.max(0,centre-z);return {centre,proportion,upper,signal:proportion<lower?"below":proportion>upper?"above":"none"};}
 const frozen=chart(baseline,sample),resliced=chart(retained.slice(0,i.spc.legacy_slice),retained.slice(i.spc.legacy_slice));
 const p=i.prevention,cumulative=p.tests.filter(x=>x.minute>=p.changed_at&&x.minute<=p.review_at),later=p.tests.filter(x=>x.minute>=p.review_from&&x.minute<=p.review_at);
 const all=records(1,i.rollover.count,i.rollover.first_failures),tail=all.slice(-i.cap);
 return {spc:{retained_first:retained[0].id,retained_last:retained.at(-1).id,baseline_count:retained.filter(x=>x.id<=baseline.at(-1).id).length,legacy_full_baseline_available:retained.length>baseline.length,frozen,resliced:{centre:resliced.centre,proportion:resliced.proportion,signal:resliced.signal}},prevention:{cumulative_count:cumulative.length,cumulative_failures:failures(cumulative),later_count:later.length,later_status:later.length?"available":"unavailable"},rollover:{actual_count:all.length,actual_failures:failures(all),retained_count:tail.length,retained_failures:failures(tail)}};
}
function maintenanceEvidence(i){
 const start=new Map(i.opening.map(x=>[x.id,x.downtime]));
 const sum=rows=>rows.reduce((s,x)=>s+x.downtime-(start.get(x.id)??0),0);
 const full=sum(i.closing_before_eviction),retained=sum(i.closing_before_eviction.filter(x=>!i.evicted.includes(x.id)));
 return {true_window_minutes:full,retained_only_minutes:retained,missing_minutes:full-retained,new_order_ids:i.closing_before_eviction.filter(x=>!start.has(x.id)).map(x=>x.id)};
}
function mixEvidence(i){
 const rates=rows=>rows.map(([n,f])=>f/n),aggregate=rows=>rows.reduce((s,[n,f])=>s+f,0)/rows.reduce((s,[n])=>s+n,0);
 const a=rates(i.baseline),b=rates(i.trial);
 return {baseline_aggregate:aggregate(i.baseline),trial_aggregate:aggregate(i.trial),baseline_strata:a,trial_strata:b,baseline_equal_mix:a.reduce((s,x)=>s+x,0)/a.length,trial_equal_mix:b.reduce((s,x)=>s+x,0)/b.length};
}
function flowImprovement(i){
 const elapsed=x=>x.processing+x.queue+x.handling;
 const a=elapsed(i.current),b=elapsed(i.future);
 return {current_elapsed:a,future_elapsed:b,reduction:(a-b)/a,current_processing_share:i.current.processing/a,future_processing_share:i.future.processing/b};
}
function tpmTradeoff(i){
 const a=i.cases.map(x=>({availability:(i.planned-x.down)/i.planned,performance:i.ideal*x.total/(i.planned-x.down),quality:x.good/x.total,OEE:i.ideal*x.good/i.planned}));
 return {cases:a,equal_OEE:Math.abs(a[0].OEE-a[1].OEE)<1e-12};
}
function levelSequence(i){
 const rows=i.cases.map(x=>{let t=0,prev=i.initial,changes=0,firstB=null;for(const product of x.sequence){if(product!==prev){t+=x.setup;changes++;}t+=i.cycle;if(product==="B"&&firstB===null)firstB=t;prev=product;}return {id:x.id,finish:t,first_B:firstB,changes,window_met:t<=i.window,first_B_met:firstB!==null&&firstB<=i.first_B_due};});
 return {cases:rows,max_level_setup:(i.window-i.cases[1].sequence.length*i.cycle)/rows[1].changes};
}
function kanbanEvidence(i){
 const results=i.cases.map(x=>{const available=Array(x.cards).fill(0),withdrawals=[],delays=[];for(const due of i.demand){const j=available.indexOf(Math.min(...available)),t=Math.max(due,available[j],withdrawals.at(-1)??0);withdrawals.push(t);delays.push(t-due);available[j]=t+x.lead;}return {id:x.id,withdrawals,late:delays.filter(t=>t>0).length,total_delay:delays.reduce((s,t)=>s+t,0),opening_units:x.cards*i.container};});
 return {cases:results};
}
function standardWork(i){
 const occupied=Array.from({length:i.period},(_,t)=>i.elements.filter(x=>x.resource==="worker"&&x.start<=t&&t<x.end).length);
 const durations=i.elements.filter(x=>x.kind!=="wait").reduce((s,x)=>s+x.end-x.start,0);
 const manual=i.elements.filter(x=>x.resource==="worker"&&x.kind!=="wait").reduce((s,x)=>s+x.end-x.start,0);
 const auto=i.elements.find(x=>x.resource==="machine");
 const attendedConflict=i.elements.some(x=>x.resource==="worker"&&x.kind!=="wait"&&Math.max(x.start,auto.start)<Math.min(x.end,auto.end));
 const stockPeak=Math.max(...i.stock.map(x=>x.units));
 return {takt:i.net_available/i.demand,overlap_cycle:i.period,serial_cycle:durations,manual_minutes:manual,max_worker_overlap:Math.max(...occupied),attended_conflict:attendedConflict,standard_stock:stockPeak,overlap_meets_takt:i.period<=i.net_available/i.demand,serial_meets_takt:durations<=i.net_available/i.demand};
}
function sustainEvidence(i){
 const k=i.kaizen,s=i.five_s,gain=k.retrievals*(k.old_minutes-k.new_minutes),team=k.workers*k.event_minutes;
 return {kaizen:{person_minutes:team,allocated_labour_value:team*k.hourly/60,per_shift_saving:gain,break_even_shifts:team/gain},five_s:{full_saving:s.full_shifts*gain-s.organize_minutes,drift_saving:(s.full_shifts-1)*gain+s.last_shift_improved*(k.old_minutes-k.new_minutes)-s.organize_minutes,continuous_break_even:s.organize_minutes/gain,whole_shift_break_even:Math.ceil(s.organize_minutes/gain)}};
}
function mistakeEvidence(i){
 return {cases:i.cases.map(x=>({id:x.id,false_accept:(i.wrong-x.wrong_blocked)/i.wrong,false_reject:x.valid_blocked/i.valid,wrong_passed:i.wrong-x.wrong_blocked,valid_passed:i.valid-x.valid_blocked}))};
}
function strategyEvidence(i){
 const total=i.requests.reduce((s,x)=>s+x,0),p=i.promises,q=i.quality;
 return {requested_hours:total,short_hours:Math.max(0,total-i.available_hours),reported_service:p.trial_on_time/p.trial_reported,original_cohort_service:p.trial_on_time/p.original_due,baseline_service:p.baseline_on_time/p.original_due,omitted:p.original_due-p.trial_reported,quality_change_pp:100*(q.trial_good/q.trial_total-q.baseline_good/q.baseline_total)};
}
function constraintEvidence(i){
 const a=Math.floor(i.window/i.cycle),b=Math.floor((i.window-i.starved)/i.cycle);
 return {protected_capacity:a,starved_capacity:b,recovered_capacity:a-b};
}
function evaluate(catalog,original,selected=null){
 const rows=[...catalog.normalized_fixtures.map(x=>({id:x.fixture_id,d:x,kind:"normalized"})),...original.fixtures.map(x=>({id:x.id,d:x.data,kind:"verbatim",source:x.source}))];
 if(new Set(rows.map(x=>x.id)).size!==rows.length)throw Error("Duplicate fixture ID");
 if(selected&&!rows.some(x=>x.id===selected))throw Error("Unknown fixture "+selected);
 const result=[];const sum=a=>a.reduce((x,y)=>x+y,0),npv=(a,r)=>sum(a.map((v,i)=>v/(1+r)**i)),variance=a=>{let m=sum(a)/a.length;return sum(a.map(x=>(x-m)**2))/a.length};
 for(const row of rows.filter(x=>!selected||x.id===selected)){
 const {id,d}=row,i=d.inputs,e=d.expected,checks=[];let category="arithmetic_subset";
 function check(name,actual,expected){let equal=(a,b)=>typeof b==="number"?typeof a==="number"&&Number.isFinite(a)&&Math.abs(a-b)<=1e-8*Math.max(1,Math.abs(b)):Array.isArray(b)?Array.isArray(a)&&a.length===b.length&&b.every((v,j)=>equal(a[j],v)):b&&typeof b==="object"?a&&typeof a==="object"&&Object.keys(b).every(k=>equal(a[k],b[k])):a===b;checks.push({name,pass:!!equal(actual,expected),...(equal(actual,expected)?{}:{actual,expected})})}
 check("fixture identity",d.fixture_id,id);check("provenance present",Boolean(row.source||d.sources?.length),true);check("status present",typeof d.status==="string"&&d.status.length>0,true);
 const subset=(a,keys)=>Object.fromEntries(keys.map(k=>[k,e[k]]));
 switch(id){
 case "WIM-POWER-REF-002":{let out={},fallback={};for(const s of i.stations){out[s]=0;fallback[s]=0;for(let t=0;t<i.horizon;t++){let holds=i.events.filter(x=>x.stations.includes(s)&&x.start<=t&&t<x.end);if(!holds.length)out[s]+=i.units_per_minute;if(!holds.some(x=>x.id!=="E2")&&(!holds.length||t%2===0))fallback[s]+=i.units_per_minute}}out.total=sum(Object.values(out));fallback.total=sum(Object.values(fallback));let event=i.events.find(x=>x.id==="E2");fallback.fallback_cost=(event.end-event.start)*6;check("ordinary output",out,e.normal);check("fallback output",fallback,e.fallback_E2);break}
 case "WIM-CHANGE-REF-002":check("all readiness gates",i.flag_combinations.filter(s=>s.split("").every(v=>v==="1")),e.eligible_flags);check("components",i.units*i.components_per_unit,e.component_need);break;
 case "WIM-RECEIPT-OBSERVATION-011":{const a=receiptEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-QUALITY-RETENTION-001":{const a=qualityEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-MAINT-RETENTION-001":{const a=maintenanceEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-HEIJUNKA-CASE-001":{const a=levelSequence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-KANBAN-CASE-001":{const a=kanbanEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-STANDARD-WORK-CASE-001":{const a=standardWork(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-SUSTAIN-CASE-001":{const a=sustainEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-POKA-YOKE-CASE-001":{const a=mistakeEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-HOSHIN-CASE-001":{const a=strategyEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-TOC-CASE-001":{const a=constraintEvidence(i);for(const k of Object.keys(e))check(k,a[k],e[k]);break}
 case "WIM-RECALL-REF-002":{let c={raw:i.raw,wip:i.wip,finished:i.finished_assemblies*i.components_per_assembly,returned:i.return_assemblies*i.components_per_assembly,external:(i.shipped_assemblies-i.return_assemblies)*i.components_per_assembly};c.total=sum(Object.values(c));check("net custody",c,e.net_custody_components);check("conservation",c.total,i.affected_components);check("external units",i.shipped_assemblies-i.return_assemblies,e.net_external_assemblies);break}
 case "WIM-IMPROVE-REF-003":{let f=i.finance,s=i.schedule,q=i.quality,rates=[q.baseline,q.trial,q.review].map(([a,b])=>a/b);check("gross/net/floor",{gross_outlay:f.equipment_spend,net_outflow:f.equipment_spend-f.disposal_receipt,cash_floor:f.opening-f.equipment_spend,closing_cash:f.opening-f.equipment_spend+f.disposal_receipt},subset(e,["gross_outlay","net_outflow","cash_floor","closing_cash"]));for(let extra of [0,s.fixture_after_A]){let m=[s.relocations[0]+extra,s.relocations[1]];check("schedule "+extra,{one_installer_elapsed:sum(m),two_installers_elapsed:Math.max(...m),station_minutes:sum(m)},extra?e.with_fixture:e.relocation_only)}check("rates",rates,e.quality_rates);check("sustained target",rates[2]<=q.target,e.sustained_pass);if(i.mix){const a=mixEvidence(i.mix);for(const k of Object.keys(e.mix))check("mix "+k,a[k],e.mix[k]);}break}
 case "WIM-GHOST-REF-002":check("achievable horizon",Math.min(i.requested_minutes,i.remaining_in_shift),e.actual_plan_minutes);check("matched duration",e.actual_plan_minutes,e.actual_baseline_minutes);break;
 case "WIM-VSM-REF-002":{let total=i.window[1]-i.window[0],m={processing:0,queue:0,handling:0};for(let [k,a,b] of i.valid_intervals)m[k]+=b-a;m.other=total-sum(Object.values(m));m.elapsed=total;m.processing_share=m.processing/total;check("exclusive elapsed",m,e.valid);let t=i.task;for(let [label,start,end] of [["reservation_to_finish",t.reserved,t.finish],["start_to_finish",t.start,t.finish],["horizon10",t.reserved,10],["horizon18",t.reserved,18]]){let overlap=(a,b)=>Math.max(0,Math.min(b,end)-Math.max(a,start));let processing=overlap(t.start,t.pause[0])+overlap(t.pause[1],t.finish);check(label,{processing,queue:end-start-processing,elapsed:end-start},e[label])}if(i.future_state){const a=flowImprovement(i.future_state);for(const k of Object.keys(e.future_state))check("future_state "+k,a[k],e.future_state[k]);}break}
 case "WIM-PLAY-REF-002":check("stars",i.cases.map(([o,c,w])=>Number(o>=i.thresholds.on_time_orders)+Number(c>=i.thresholds.cash_min)+Number(w<=i.thresholds.waste_kg_max)),e.stars);break;
 case "WIM-LEAD-REF-002":{let start=Math.max(i.requested_leave[0],i.approve_at),covered=Math.min(i.demand,i.cover_minutes*i.units_per_minute);check("leave",[start,i.requested_leave[1]],e.authorized_leave);check("duration",i.requested_leave[1]-start,e.duration);check("coverage",covered,e.covered);check("shortage",i.demand-covered,e.outstanding);check("morale approval",i.starting_morale+i.approval_delta+i.close_approval_delta,e.close_component_only_approval);check("morale decline",i.starting_morale+i.decline_delta+i.close_decline_delta,e.close_component_only_decline);break}
 case "WIM-TEACH-REF-002":{let delivered=sum(i.presence_intervals.map(([a,b])=>(b-a)*i.rate));check("practice",delivered,e.delivered_pair_minutes);check("person-minutes",delivered*i.people,e.delivered_person_minutes);check("remaining",Math.max(0,i.practice_required-delivered),e.remaining_at25);break}
 case "WIM-HUDDLE-REF-002":check("person-minutes",i.participants*i.huddle_minutes,e.person_minutes);check("opportunity bound",i.participants*i.huddle_minutes*i.units_per_person_minute,e.max_opportunity_units);break;
 case "WIM-SAFETY-REF-002":check("baseline",i.machines*i.window*i.rate,e.baseline_possible_units);check("protected output",(i.machines*i.window-i.stop_one_for)*i.rate,e.protected_possible_units);break;
 case "WIM-HANDOVER-REF-002":check("finish",i.inspection_complete_branch+i.processing,e.complete_finish);check("delayed finish",i.inspection_delayed_branch+i.processing,e.delayed_finish);check("late",Math.max(0,i.inspection_delayed_branch+i.processing-i.due),e.late_delayed);check("authority",i.role_limit-i.already_spent,e.remaining_authority);break;
 case "WIM-LEAD-CASE-REF-003":check("closing cash",i.opening_cash-i.final_tick_spend,e.closing_cash);check("horizon cap",Math.min(i.requested_horizon,i.max_ticks),e.actual_advance_if_no_other_limit);check("session minutes",sum(i.target_real_minutes),e.target_session_minutes);break;
 case "WIM-LABOUR-REF-002":{let workers=Object.fromEntries(i.workers.map(w=>[w.id,w])),used={},cover=0;for(let [role,need] of Object.entries(i.demand)){let worker=workers[e.feasible[role]];if(!worker||!worker.skills.includes(role)){check("qualified "+role,false,true);continue}used[worker.id]=(used[worker.id]||0)+need;cover+=need}check("no double book",Object.entries(used).every(([id,m])=>m<=workers[id].minutes),true);check("coverage",cover,e.feasible.covered);check("shortfall",sum(Object.values(i.demand))-cover,e.feasible.short);if(d.version>=2){const b=labourBoundaries(i);for(const k of Object.keys(b))check("boundary "+k,b[k],e.boundaries[k]);}break}
 case "WIM-NETWORK-REF-002":{let qty=i.siteA+i.siteB,price=i.unit_cost;check("opening value",qty*price,e.opening_value);check("transit",{A:i.siteA-i.transfer,transit:i.transfer,B:i.siteB,value:qty*price},e.transit);let sale=i.external_sale_qty*i.external_price_per_unit,cost=i.external_sale_qty*price;check("sale",{B:i.siteB+i.transfer-i.external_sale_qty,group_qty:qty-i.external_sale_qty,inventory_value:(qty-i.external_sale_qty)*price,AR:sale,COGS:cost,gross_profit:sale-cost},e.after_sale);break}
 case "WIM-CAPEX-REF-002":for(let r of e.multiple_irr)check("NPV root "+r,npv(i.cash_flow_cases[0],r),0);check("third NPV",npv(i.cash_flow_cases[2],i.discount_rate),e.third_npv);check("zero rate",npv(i.cash_flow_cases[2],i.zero_rate),e.third_zero_discount_npv);break;
 case "WIM-ASSESS-REF-002":{let a=i.assessor_A,b=i.assessor_B,scored=i.cohort_totals.filter(x=>x!==null);check("scores",[sum(a),sum(b)],[e.A_total,e.B_total]);check("agreement",a.filter((v,j)=>v===b[j]).length/a.length,e.criterion_agreement);check("mean absolute difference",sum(a.map((v,j)=>Math.abs(v-b[j])))/a.length,e.mean_abs_criterion_difference);check("cohort mean",sum(scored)/scored.length,e.assessed_mean);check("coverage",scored.length/i.cohort_totals.length,e.coverage);break}
 case "WIM-CAL-REF-002":{let x=original.fixtures.find(x=>x.id===i.reuse).data;for(let k of ["fit","holdout"]){let a=x.observations.filter(o=>o.split===k);check(k+" MAE",sum(a.map(o=>Math.abs(o.simulated-o.observed)))/a.length,e[k+"_mae"])}check("threshold",e.holdout_mae<=i.illustrative_holdout_threshold,e.illustrative_threshold_pass);break}
 case "WIM-LEDGER-REF-003":{let cash=i.opening_cash-i.AP_payment+i.borrow-i.principal-i.interest,AP=i.credit_purchase-i.AP_payment,debt=i.borrow-i.principal,equity=i.opening_equity-i.interest;check("closing balances",{cash,inventory:i.credit_purchase,AP,debt,assets:cash+i.credit_purchase,liabilities:AP+debt,equity,operating_CF:-i.AP_payment-i.interest,financing_CF:debt,net_CF:cash-i.opening_cash},e);check("balance equation",cash+i.credit_purchase,AP+debt+equity);break}
 case "WIM-INV-COST-REF-002":{let w=i.components*i.component_cost+i.direct_labour,c=w/i.finished_units;check("unit cost",c,e.unit_cost);for(let [key,n] of [["after_delivery",i.delivered],["after_return",i.delivered-i.good_return]]){let v={AR:n*i.sale_unit,inventory:(i.finished_units-n)*c,GP:n*(i.sale_unit-c)};if(key==="after_delivery"){v.revenue=n*i.sale_unit;v.COGS=n*c}else{v.net_revenue=n*i.sale_unit;v.net_COGS=n*c;v.net_shipped=n}check(key,v,e[key])}let q=Math.floor(i.rounding_total_cents/i.rounding_units),rem=i.rounding_total_cents%i.rounding_units;check("rounding",Array.from({length:i.rounding_units},(_,j)=>q+Number(j<rem)),e.rounding);break}
 case "WIM-SCALE-ORACLE-001":check("scale",i.known_mm/i.pixels,e.mm_per_pixel);check("grid",i.floor_mm.map(x=>x/i.tile_mm),e.grid);break;
 case "WIM-ZONE-ORACLE-001":check("custody",{quarantine:Math.min(i.held_receipt,i.quarantine_capacity),held_waiting:Math.max(0,i.held_receipt-i.quarantine_capacity),released:Math.min(i.released_receipt,i.ordinary_capacity),total:i.held_receipt+i.released_receipt},subset(e,["quarantine","held_waiting","released","total"]));check("overflow",i.destination_existing+i.release_request>i.capacity,true);break;
 case "WIM-RESOURCE-ORACLE-001":{let r=i.rates;for(let k of ["A","B"]){let x=i[k];check(k,{cost:x.input_kg*r.material+x.scrap_kg*r.disposal+x.kWh*r.electricity+x.min/60*r.labour_hour,kgCO2e:x.kWh*r.emissions,intensity:x.kWh*r.emissions/i.good_units},e[k])}break}
 case "WIM-OEE-ORACLE-001":{let a=(i.planned_minutes-i.downtime)/i.planned_minutes,p=i.ideal_cycle*i.total_parts/(i.planned_minutes-i.downtime),q=i.first_pass_good/i.total_parts;check("OEE",{availability:a,performance:p,quality:q,OEE:a*p*q},subset(e,["availability","performance","quality","OEE"]));if(d.version>=2){const b=oeeBoundaries(i.boundaries);for(const [j,a] of b.assets.entries())check("boundary "+a.id,a,e.boundaries.assets[j]);check("planned-minute weighted",b.weighted,e.boundaries.weighted);check("unweighted comparison",b.unweighted,e.boundaries.unweighted);}if(i.tpm_tradeoff){const a=tpmTradeoff(i.tpm_tradeoff);for(const k of Object.keys(e.tpm_tradeoff))check("tpm_tradeoff "+k,a[k],e.tpm_tradeoff[k]);}break}
 case "WIM-BUDGET-ORACLE-001":{let m=i.actual.material-i.budget.material,l=i.actual.labour-i.budget.labour;check("variance",{material_variance:m,labour_variance:l,total_adverse:m+l},e);break}
 case "WIM-SOP-ORACLE-001":{let backlog=0,errors=[];for(let j=0;j<i.months.length;j++){let m=i.months[j],available=m.opening+m.capacity,demand=m.actual_new+backlog,fulfilled=Math.min(demand,available);backlog=demand-fulfilled;let error=m.actual_new-m.forecast;errors.push(error);check("month "+(j+1),{fulfilled,backlog,forecast_error:error,planned_short:Math.max(0,m.forecast-available),closing_stock:available-fulfilled},e["month"+(j+1)])}check("MAE",sum(errors.map(Math.abs))/errors.length,e.MAE);check("bias",sum(errors)/errors.length,e.bias);break}
 case "WIM-CAPEX-ORACLE-001":check("NPV",npv(i.cash_flows,i.discount),e.NPV);check("IRR residual",npv(i.cash_flows,e.IRR),0);check("uniform payback",-i.cash_flows[0]/i.cash_flows[1],e.simple_uniform_payback);if(d.version>=2){const b=capexBoundaries(i);check("commissioning delay NPV",b.delayed_npv,e.boundaries.delayed_npv);check("delay value lost",b.value_lost,e.boundaries.value_lost);for(const [j,c] of b.capacity.entries())check("capacity "+c.id,c,e.boundaries.capacity[j]);}break;
 case "WIM-SITE-ENERGY-ORACLE-001":{let u=i.A.units+i.B.units,k=i.A.kWh+i.B.kWh;check("weighted",{total_units:u,total_kWh:k,intensity:k/u,emissions:k*i.factor},e);break}
 case "WIM-BULLWHIP-ORACLE-001":{let a=variance(i.demand),b=variance(i.upstream),z=variance(i.constant_demand);check("variance ratio",{demand_population_variance:a,upstream_population_variance:b,ratio:b/a,constant_demand_ratio:z===0?null:b/z},subset(e,["demand_population_variance","upstream_population_variance","ratio","constant_demand_ratio"]));if(d.version>=2){const p=i.dynamic;check("adaptive policy",bullwhipReference(p,p.demand,true),e.dynamic.adaptive);check("fixed policy",bullwhipReference(p,p.demand,false),e.dynamic.fixed);check("constant demand",bullwhipReference(p,p.constant_demand,true),e.dynamic.constant);}break}
 case "WIM-MRP-NETTING-007":{const r=materialPlan(i);check("time-phased netting",r.plans,e.plans);check("no late release",r.past_due,e.past_due);check("past release flagged",materialPlan({...i,now:56}).past_due,e.past_due_at56);for(const [label,child] of [["cycle","P"],["unknown child","UNKNOWN"]]){const bad=JSON.parse(JSON.stringify(i));bad.items.at(-1).bom=[[child,1]];let refused=false;try{materialPlan(bad)}catch(err){refused=err.message==="BOM must be acyclic and parent-first"}check(label+" refused",refused,true)}break}
 case "WIM-VARIANCE-ORACLE-001":{let m=i.material,l=i.labour,a=m.AQ*(m.AP-m.SP),b=(m.AQ-m.SQ)*m.SP,c=l.AH*(l.AR-l.SR),z=(l.AH-l.SH)*l.SR;check("cost variances",{material_price:a,material_usage:b,labour_rate:c,labour_efficiency:z,total_standard:m.SQ*m.SP+l.SH*l.SR,total_actual:m.AQ*m.AP+l.AH*l.AR,total_adverse:a+b+c+z},e);break}
 case "WIM-ABC-ORACLE-001":{let s=i.pools.setup.cost/i.pools.setup.drivers,t=i.pools.inspection.cost/i.pools.inspection.drivers,alloc={},con={},after={};for(let k of ["A","B"]){let x=i[k];alloc[k]=x.setups*s+x.checks*t;con[k]=x.qty*(x.price-x.variable);after[k]=con[k]-alloc[k]}alloc.total=alloc.A+alloc.B;after.total=after.A+after.B;check("ABC",{rates:{setup:s,inspection:t},allocated:alloc,contribution:con,after_allocation:after},e);break}
 case "WIM-DEBT-ORACLE-001":{let ratios=i.asset_cases.map(x=>x/i.current_liabilities);check("debt",{closing_debt:i.loan-i.principal,cash_change:i.loan-i.principal-i.interest,interest_expense:i.interest,ratios,passes:ratios.map(x=>x>=i.current_ratio_min)},e);break}
 case "WIM-MARKET-BENCH-ORACLE-001":{let m=i.weeks*i.days_per_week*i.hours_per_day*i.minutes_per_hour;check("minute count",{minutes_per_firm:m,successful_tick_counts:i.firms.map(x=>m*x)},e);break}
 case "WIM-ALLOCATION-ORACLE-001":{let exact=i.weights.map(x=>x*i.demand/sum(i.weights)),a=exact.map(Math.floor),left=i.demand-sum(a),rank=exact.map((v,j)=>({j,f:v-a[j],key:i.stable_tie_order[j]})).sort((x,y)=>y.f-x.f||x.key.localeCompare(y.key));for(let j=0;j<left;j++)a[rank[j].j]++;check("allocation",a,e.allocation);check("demand conservation",sum(a),e.total);break}
 case "WIM-WAGE-ORACLE-001":check("cumulative rounding",i.minutes.map(m=>Math.floor((i.hourly_cents*m+30)/60)),e.cumulative_cents);break;
 case "WIM-WEEK-ORACLE-001":check("week1",{profit:i.week1_credit_delivery,cash:i.opening_cash,AR:i.week1_credit_delivery,operating_CF:0,equity:i.opening_equity+i.week1_credit_delivery},e.week1);check("week2",{profit:0,cash:i.opening_cash+i.week2_collection,AR:i.week1_credit_delivery-i.week2_collection,operating_CF:i.week2_collection,equity:i.opening_equity+i.week1_credit_delivery},e.week2);break;
 case "WIM-SPC-REF-001":for(let c of d.cases){let valid=Number.isInteger(c.n)&&c.n>0&&Number.isInteger(c.defects)&&c.defects>=0&&c.defects<=c.n;check(c.id+" valid",valid,c.expected.valid);if(valid){let p=d.baseline.proportion,z=d.baseline.sigma_multiplier*Math.sqrt(p*(1-p)/c.n),lower=Math.max(0,p-z),upper=Math.min(1,p+z),proportion=c.defects/c.n;check(c.id,{valid,lower,upper,proportion,signal:proportion<lower?"below":proportion>upper?"above":"none"},c.expected)}}break;
 case "WIM-CAL-REF-001":for(let k of ["fit","holdout"]){let a=d.observations.filter(x=>x.split===k).map(x=>x.simulated-x.observed);check(k,{n:a.length,mae:sum(a.map(Math.abs))/a.length,bias:sum(a)/a.length,rmse:Math.sqrt(sum(a.map(x=>x*x))/a.length)},e[k])}break;
 case "WIM-FIN-REF-001":{let b=Object.fromEntries(d.accounts_in_snapshot_order.map(k=>[k,0])),op=0,fin=0;for(let [j,t] of d.transactions.entries()){check(t.id+" balanced",sum(t.lines.map(l=>l[1])),0);for(let [k,v] of t.lines){if(!Object.hasOwn(b,k)||!Number.isSafeInteger(v))throw Error("bad ledger line");b[k]+=v;if(k==="cash"){if(t.id==="capital")fin+=v;else op+=v}}let assets=b.cash+b.receivables+b.raw_inventory+b.wip+b.finished_goods,profit=-b.revenue-b.cost_of_sales,liabilities=-b.payables,equity=-b.owner_equity+profit;check(t.id,{id:t.id,balances:Object.values(b),assets,liabilities,profit,equity},d.expected_after_each_event[j]);check(t.id+" equation",assets,liabilities+equity)}check("cash flow",{operating:op,investing:0,financing:fin,net_change:op+fin},d.expected_cash_flow);break}
 case "WIM-BOM-REF-001":{let panel=sum(d.orders.map(o=>o.panel*o.qty)),rail=sum(d.orders.map(o=>o.rail*o.qty)),net=panel*d.parts[0].mass_kg+rail*d.parts[1].mass_kg,cost=panel*d.parts[0].cost+rail*d.parts[1].cost;check("parts",{panel,rail},d.consumed_parts);check("closing",{panel:d.opening_parts.panel-panel,rail:d.opening_parts.rail-rail},d.closing_parts);check("totals",{material_cost:cost,net_product_kg:net,gross_shipped_kg:net+sum(d.orders.map(o=>o.qty))*d.package_tare_kg_per_unit,contract_value:sum(d.orders.map(o=>o.price*o.qty))},subset(e,["material_cost","net_product_kg","gross_shipped_kg","contract_value"]));let ar=0,receipts=0,del=0;for(let x of d.expected_delivery_collection_events){if(x.event==="delivery"){ar+=x.amount;del+=x.qty}else{ar-=x.amount;receipts+=x.amount}check(x.id+" "+x.event,{expected_AR:ar,expected_receipts:receipts,expected_delivered:del},{expected_AR:x.expected_AR,expected_receipts:x.expected_receipts,expected_delivered:x.expected_delivered})}break}
 case "WIM-SMED-REF-001":for(let c of d.cases){let clock=0,rows=[],intern=0,extern=0;for(let [j,n] of c.sequence.entries()){let b=d.batches.find(x=>x.name===n),improved=c.mode==="improved"&&j>0,s=improved?d.assumptions.subsequent_internal_minutes:j===0?d.assumptions.initial_setup_minutes:d.assumptions.baseline_setup_minutes,x=improved?d.assumptions.subsequent_external_minutes:0,start=clock,run=start+s;clock=run+b.quantity*b.cycle;rows.push({name:n,start,run_start:run,finish:clock,internal_setup:s,external_setup:x,external_preparation:x?{start:start-x,finish:start}:null,late:clock>b.due});intern+=s;extern+=x}let u=rows.find(x=>x.name==="urgent");check(c.id,{rows,occupied_minutes:clock,internal_setup_minutes:intern,external_person_minutes:extern,person_minutes:clock+extern,urgent_finish:u.finish,urgent_on_time:!u.late},c.expected)}break;
 case "WIM-PLASTICS-REF-001":{let total=sum(Object.values(d.expected_states[0]).filter(x=>typeof x==="number"));for(let x of d.expected_states)check(x.phase+" mass",sum(Object.values(x).filter(x=>typeof x==="number")),total);for(let x of d.release_cases)check(x.id,x.eligible&&x.regrind/(x.virgin+x.regrind)<=d.recipe.max_regrind_fraction&&x.moisture_ppm<=d.recipe.max_moisture_ppm,x.expected_release);break}
 case "WIM-FOOD-REF-001":for(let c of d.cases){let clock=0,last=null,rows=[],cleaning=0,label=0,units=0;for(let id of c.sequence){let b=d.batches.find(x=>x.id===id),cl=last==="milk"&&b.family==="plain"?d.assumptions.milk_to_plain_clean_min:0,la=last&&last!==b.family?d.assumptions.any_family_label_change_min:0;let start=clock+cl+la;clock=start+b.duration;rows.push({id,start,finish:clock,clean_before:cl,label_change_before:la,on_time:clock<=b.due});cleaning+=cl;label+=la;units+=b.qty;last=b.family}check(c.id,{rows,elapsed:clock,cleaning_minutes:cleaning,label_minutes:label,on_time:rows.filter(x=>x.on_time).length,units},c.expected)}break;
 case "WIM-ESD-REF-001":{let qty=sum(d.batches.map(x=>x.qty)),pass=sum(d.batches.map(x=>x.test_pass)),unaffected=d.batches.filter(x=>!x.excursion);check("yield and scope",{first_pass_good:pass,first_pass_yield:pass/qty,immediate_release:sum(unaffected.map(x=>x.qty)),held_for_investigation:sum(d.batches.filter(x=>x.excursion).map(x=>x.qty)),defect_observations:qty-pass,unaffected:unaffected.map(x=>x.id)},subset(e,["first_pass_good","first_pass_yield","immediate_release","held_for_investigation","defect_observations","unaffected"]));break}
 case "WIM-MED-REF-001":{let qty=sum(d.batches.map(x=>x.qty)),pass=sum(d.batches.map(x=>x.test_pass));check("yield",pass/qty,e.first_pass_yield);check("accepted",d.batches[0].release+d.disposition.release_M2,e.accepted_total);check("disposition",d.disposition.release_M2+d.disposition.scrap_M2,d.batches[1].qty);break}
 case "WIM-FAB-REF-001":{let clock=0;check("exclusive crane schedule",d.jobs.map(x=>{let start=clock;clock+=x.minutes;return {id:x.id,start,finish:clock,wait:start,on_time:clock<=x.due}}),e);break}
 case "WIM-DIST-REF-001":{let total=sum(Object.values(d.opening));for(let x of d.common_checkpoints)check(x.at,sum(Object.values(x).filter(v=>typeof v==="number")),total);for(let c of d.cases){let q=d.orders[0].qty,r=d.orders[1].qty,start=Math.max(q,c.replenish),finish=start+r;check(c.id,{first_pick:[0,q],second_pick:[start,finish],completed_order_units_at_minute_20:(q<=20?q:0)+(finish<=20?r:0),units_per_elapsed_hour:(q+r)*60/finish,picker_wait_minutes:start-q},Object.fromEntries(Object.entries(c.expected).filter(([k])=>k!=="closing")))}break}
 case "WIM-FIN-WEEK-002":{const b=Object.fromEntries(Object.keys(i.accounts).map(k=>[k,0])),seen=new Set(),openings=[],period=[];let lastCash=0,prior={revenue:0,cost_of_sales:0,interest_expense:0};const totals=kind=>sum(Object.keys(b).filter(k=>i.accounts[k]===kind).map(k=>b[k]));const classify=t=>seen.has(t.id)?"duplicate_event":t.lines.some(([a])=>!Object.hasOwn(b,a))?"unknown_account":t.lines.some(([,v])=>!Number.isSafeInteger(v))?"not_integer":sum(t.lines.map(x=>x[1]))!==0?"unbalanced":null;for(let week=0;week<2;week++){const flow={operating:0,investing:0,financing:0};for(const t of i.events.filter(t=>t.week===week)){check(t.id+" valid",classify(t),null);seen.add(t.id);for(const [a,v] of t.lines)b[a]+=v;const cash=sum(t.lines.filter(x=>x[0]==="cash").map(x=>x[1]));check(t.id+" cash category",cash===0||Object.hasOwn(flow,t.cash_flow),true);if(t.cash_flow)flow[t.cash_flow]+=cash;check(t.id+" trial balance",sum(Object.values(b)),0);if(i.migration_after_event_ids.includes(t.id)){let x={after:t.id};for(const a of Object.keys(b).filter(k=>["asset","liability","equity"].includes(i.accounts[k])))x[a]=b[a];x.owner_equity=-(totals("asset")+totals("liability"));openings.push(x);check(t.id+" opening balance",sum(Object.keys(x).filter(k=>k!=="after").map(k=>x[k])),0)}}const revenue=-(b.revenue-prior.revenue),cogs=b.cost_of_sales-prior.cost_of_sales,interest=b.interest_expense-prior.interest_expense,profit=revenue-cogs-interest,assets=totals("asset"),liabilities=-totals("liability"),equity=-(totals("equity")+totals("revenue")+totals("expense"));const row={week,cash:b.cash,receivables:b.receivables,raw_inventory:b.raw_inventory,wip:b.wip,finished_goods:b.finished_goods,equipment:b.equipment,assets,liabilities,equity,revenue,cogs,interest,profit,...flow,net_change:sum(Object.values(flow))};period.push(row);check("week "+week+" statements",row,e.weeks[week]);check("week "+week+" balance sheet",assets,liabilities+equity);check("week "+week+" cash bridge",b.cash-lastCash,row.net_change);lastCash=b.cash;prior={revenue:b.revenue,cost_of_sales:b.cost_of_sales,interest_expense:b.interest_expense}}check("migration openings",openings,e.migration_openings);const snapshot=JSON.stringify(b);for(const t of i.refusals)check(t.id+" refusal classification",classify(t),t.reason);check("reference refusal no mutation",JSON.stringify(b)===snapshot,e.refusals_unchanged);if(d.version>=2){const actual=financeBoundaryResults(i.boundaries);for(const k of Object.keys(actual))check("boundary "+k,actual[k],e.boundaries[k]);}break}
 default:category="structure_only_runtime_contract";break;
 }
 result.push({id,category,checks,pass:checks.every(x=>x.pass)});
 }
 return {scope:"reference-data-only; no Godot or policy approval",fixtures:result.length,numeric_fixtures:result.filter(x=>x.category==="arithmetic_subset").length,structural_only:result.filter(x=>x.category!=="arithmetic_subset").map(x=>x.id),checks:result.reduce((n,x)=>n+x.checks.length,0),passed:result.every(x=>x.pass),results:result};
}
const root="docs/research/implementation-readiness";
function main(){const args=process.argv.slice(2);let ref="HEAD",selected=null,detail=false;for(let j=0;j<args.length;j++){let a=args[j];if(a==="--ref")ref=args[++j];else if(a==="--fixture")selected=args[++j];else if(a==="--detail")detail=true;else throw Error("Unknown option "+a)}if(!ref||!/^[A-Za-z0-9][A-Za-z0-9._/-]*$/.test(ref)||ref.includes(".."))throw Error("Invalid ref");const load=n=>{let r=spawnSync("git",["show",ref+":"+root+"/"+n],{encoding:"utf8",timeout:30000,maxBuffer:4*1024*1024});if(r.error||r.status!==0)throw Error("git show failed for "+n);return JSON.parse(r.stdout)};let out=evaluate(load("fixture-catalog.json"),load("source-fixtures.json"),selected);if(!detail)out.results=out.results.filter(x=>!x.pass);console.log(JSON.stringify(out));if(!out.passed)process.exitCode=1;}try{main()}catch(e){console.error(e.message);process.exitCode=2;}
