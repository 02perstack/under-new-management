extends "res://tests/test_case.gd"
## Every mistake a method module lists is really shown by each case its `exposed_by` names: one wrong answer there brings it
## up, while a blank page, the right answer and every other accepted answer name nothing. A wrong answer that the data ties to
## a mistake must bring up that mistake.
## It reads every file in Training/modules. A new module needs nothing here, unless a detector reads a whole plan (`crit.`):
## then add a passing plan to GOOD, and to WRONG a mistake that takes more than one change.
const Module=preload("res://game/sim/method_module.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Walk=preload("res://tests/module_walk.gd")

## Modules still being written, by the start of the file name.
const SKIP=[]
## A passing plan for a register that has no single key: {module: {scenario: {column: {row: choice}}}}.
const GOOD={
	"framework-example":{"s3":{"sev":{"press":4},"lik":{"crane":2,"press":2,"label":3}}},
	"pr15-load-and-queues":{"s4":{"limit":{"repair":60,"frames":90,"paint":80,"pack":75}}},
	"cm5-service-level":{"s5":{"target":{"order":"t90","billing":"t80"}}},
	"crm1-crew-resource-management":{"a1":{"who":{"first":"lead","query":"sup","crane":"deputy","brief":"s2"},"how":{"first":"loop","query":"two","crane":"two","brief":"signed"}}},
	"fi4-break-even":{"s5":{"line":{"housing":"b","clip":"a"}}},
	"fi5-capital-budgeting":{"s5":{"decide":{"press":"fund","table":"fund","oven":"no"}}},
	"hop27-human-performance":{"a1":{"action":{"lockout":"kit","reports":"follow","tool":"plan"}}},
	"hp11-safety-quality-cost-tradeoff":{"s4":{"do":{"outside":"yes","later":"yes"}}},
	"hp12-target-gaming":{"a1":{"measure":{"safety":"open_reports","delivery":"orig","packing":"net_good","press":"demand"},"guard":{"safety":"confidential","delivery":"log","packing":"returns","press":"wip"}}},
	"hp27-problem-analysis":{"a1":{"action":{"contain":"hold","interact":"swap","revision":"drawing","gauge":"master"}}},
	"hp27-safety-ii-resilience":{"a1":{"action":{"monitor":"log","anticipate":"less","respond":"stop","learn":"go"}}},
	"hp3-precursor-severity":{"a1":{"action":{"barrier":"barrier","jam":"lock","wrap":"trend"}}},
	"hp4-critical-control-verification":{"a1":{"action":{"roof":"rail","shredder":"lockout","truck":"barrier"}}},
	"hp8-bad-news-up":{"a1":{"action":{"first":"thank","parts":"hold","customer":"tell","feedback":"named","follow":"review"}}},
	"hp9-operator-early-fault-finding":{"c1":{"who":{"a":"do","b":"do","c":"look","d":"look","e":"look","f":"maint","g":"maint"}}},
	"le4-standard-work":{"s4":{"when":{"load":"before","deburr":"next","gauge":"during","walk":"during","unload":"after"}}},
	"lr35-union-organizing-decision":{"a1":{"action":{"pay":"refer","talk":"leave","late":"records","closure":"facts","lead":"legal"}}},
	"pr11-wip-limits":{"s4":{"limit":{"saw":1,"weld":3,"paint":2,"pack":2}}},
	"pr12-yield-and-scrap":{"s4":{"do":{"cut":"gauge","mach":"none","paint":"none"}}},
	"qu1-control-charts":{"s5":{"plan":{"bore":"xbar_hourly","coat":"imr_shift","wall":"xbar_shift","label":"imr_hourly"}}},
	"qu2-process-capability":{"s5":{"work":{"press":"centre","seal":"none","brake":"chart","paint":"gauge"}}},
	"qu3-gauge-study":{"s5":{"role":{"p1":"use","p2":"use","p3":"use","p4":"use","p5":"leave","p6":"leave","p7":"use","p8":"use","p9":"leave"}}},
	"sa1-hierarchy-of-controls":{"s4":{"control":{"crossing":"eliminate","lifting":"admin","noise":"engineer","wet":"engineer"}}},
	"sa2-risk-matrix":{"s4":{"lik":{"mixer":2,"fumes":3},"sev":{"fumes":3},"control":{"mixer":"eliminate","dock":"engineer","fumes":"admin","cuts":"ppe"}}},
	"sa25-electrical-safety":{"s2":{"now":{"plan":"remove"},"who":{"plan":"electrician"},"dead":{"plan":"tested"},"back":{"plan":"repair"},"trace":{"plan":"system"}},"f1":{"now":{"plan":"remove"},"who":{"plan":"electrician"},"dead":{"plan":"tested"},"back":{"plan":"repair"},"trace":{"plan":"system"}}},
	"sa26-work-at-height":{"a1":{"action":{"lamp":"lower","filter":"ground","gauge":"remote"}}},
	"sa27-confined-space":{"s3":{"use":{"isolate":"in","valve":"out","tests":"in","sniff":"out","vent":"in","standby":"in","sharedstandby":"out","siterescue":"in","hiredrescue":"in","call":"out","permit":"in","email":"out","keepdate":"out","movedate":"in"}}},
	"sa3-job-safety-analysis":{"s4":{"basis":{"meet":"watched","lift":"watched","stack":"asked"},"control":{"meet":"separate","lift":"trolley","stack":"deliver"}}},
	"sa4-human-performance-learning":{"a1":{"action":{"alarm":"fix","cabin":"remove","board":"indicator","cut":"assess"}}},
	"su1-reorder-eoq":{"s5":{"service":{"bearing":"s90","film":"s99"}}},
	"su2-abc-xyz":{"s4":{"rule":{"board":"forecast_buy","grease":"to_order","estop":"two_bin"}}},
	"su3-demand-forecasting":{"s5":{"method":{"filter":"ma","belt":"trend","pump":"ses"},"data":{"belt":"raw"}}},
	"us10-tariff-cost":{"s3":{"source":{"gasket":"home","casting":"overseas"}}},
	"us11-workers-comp-two-states":{"a1":{"action":{"first":"care","state":"both","details":"private","money":"estimate","return":"limits"}}},
	"us9-overtime-pay":{"a1":{"who":{"b1":"ana","b2":"ben","b3":"ben","b4":"chi"}}},
	"wa2-picking-methods":{"s2":{"round":{"o1":"r2","o2":"r3","o3":"r1","o4":"r2","o5":"r3","o6":"r1","o7":"r1","o8":"r2"}},"f1":{"round":{"t1":"r2","t2":"r1","t3":"r3","t4":"r2","t5":"r3","t6":"r1","t7":"r1"}}},
	"da1-pareto-analysis":{"s4":{"do":{"label":"leave","press":"project","scratch":"leave","manual":"fix","bolt":"hold"}}},
	"da2-run-chart":{"s5":{"do":{"a":"start","b":"split","c":"leave"}}},
	"da3-control-limits-run-rules":{"s4":{"rules":{"torque":"four","fill":"two","label":"one","oven":"two"}}},
	"pr2-master-schedule":{"s2":{"make":{"w1":40.0,"w2":20.0,"w3":60.0,"w4":20.0,"w5":60.0,"w6":40.0}},"f1":{"make":{"d1":40.0,"d2":80.0,"d3":80.0,"d4":40.0,"d5":80.0}}},
	"pr3-bill-of-materials":{"s5":{"bench":{"w1":0.0,"w2":20.0,"w3":30.0,"w4":30.0,"w5":30.0,"w6":0.0},"frame":{"w1":20.0,"w2":30.0,"w3":30.0,"w4":0.0,"w5":0.0,"w6":0.0},"slat":{"w1":30.0,"w2":180.0,"w3":180.0,"w4":180.0,"w5":0.0,"w6":0.0}}},
	"pr4-rough-cut-capacity":{"s3":{"tables":{"w1":28.0,"w2":32.0,"w3":40.0,"w4":24.0,"w5":40.0,"w6":32.0},"benches":{"w1":62.0,"w2":66.0,"w3":60.0,"w4":32.0,"w5":64.0,"w6":48.0},"extra":{"w1":0.0,"w2":0.0,"w3":0.0,"w4":0.0,"w5":0.0,"w6":0.0}},"f1":{"hips":{"d1":5.0,"d2":4.0,"d3":3.0,"d4":6.0,"d5":4.0},"hands":{"d1":5.0,"d2":6.0,"d3":3.0,"d4":2.0,"d5":6.0}}},
	"pr6-dispatch-rules":{"s4":{"turn":{"clinic":1.0,"school":2.0,"bakery":3.0,"cinema":4.0,"brewery":5.0,"port":6.0,"farm":7.0}},"f1":{"turn":{"emergency":1.0,"study":2.0,"surgery":3.0,"dialysis":4.0,"wards":5.0,"clinic":6.0}}},
	"pr7-lot-sizes":{"s3":{"brackets":{"w1":40.0,"w2":80.0,"w3":0.0,"w4":80.0,"w5":50.0,"w6":50.0},"covers":{"w1":40.0,"w2":0.0,"w3":70.0,"w4":0.0,"w5":40.0,"w6":30.0}},"f1":{"order":{"w1":130.0,"w2":0.0,"w3":150.0,"w4":0.0,"w5":100.0,"w6":0.0}}},
	"ma1-asset-criticality":{"c1":{"task":{"retort":"service","palletiser":"service","compressor":"service","filler":"none","pump":"none","labeller":"none"}}},
	"ma2-rcm":{"c1":{"task":{"divert":"test","interlock":"test","switch":"restrict","seal":"none","belt":"cbm","board":"none"}}},
	"ma3-fmeca":{"c1":{"task":{"lid":"replace","motor":"replace","oil":"replace","belt":"cbm","lift":"test","timer":"none"}}},
	"ma4-risk-based-inspection":{"c1":{"interval":{"valve":"w26","seal":"w4","pump":"w8","gearbox":"w26","fan":"w26"}}},
	"ma5-tpm-six-losses":{"c1":{"action":{"stops":"care","setup":"project","scrap":"care","press":"none","guard":"planned"}}},
	"ma6-autonomous-maintenance":{"c1":{"owner":{"sight":"op_shift","drain":"op_week","chain":"tech","sensor":"op_shift","motor":"tech","noise":"op_week"}}},
	"ma7-condition-based":{"s4":{"check":{"press":"fortnight","gear":"fortnight","fan":"twice","motor":"monthly","guard":"proof"},"suspect":{"press":"retake","gear":"retake","fan":"retake","motor":"retake","guard":"inspect"}}},
	"ma8-monitoring-technique":{"c1":{"method":{"bearing":"oil","gear":"oil","terminal":"thermo","gland":"ultra","fan":"rtf"}}},
	"ma9-pm-optimisation":{"c1":{"do":{"a":"join","b":"drop","c":"drop","d":"keep","e":"keep","f":"keep","g":"keep","h":"keep"}}},
	"ma10-run-to-failure":{"s2":{"policy":{"lamp":"rtf","pump_a":"rtf","pump_b":"test","standby":"test","printer":"service"}}},
	"ma11-reliability-block-diagrams":{"c1":{"buy":{"pump":"standby","capper":"none","air":"standby","conveyor":"none"}}},
	"ma12-mtbf-mttr":{"c1":{"action":{"filler":"none","labeller":"check","packer":"kit"}}},
	"sa7-energy-isolation":{"s4":{"do":{"who":"own","hold":"locks","check":"try","restart":"auth","fault":"cause"}}},
	"sa8-permit-to-work":{"s4":{"use":{"move":"in","clear":"out","extinguisher":"out","authorise":"in","selfsign":"out","watch":"in","passby":"out","decantlater":"in","decantbefore":"out","decantbeside":"out","handover":"in","rollover":"out","close":"in","closeearly":"out"}}},
	"op1-daily-meetings":{"s4":{"how":{"danger":"ask","numbers":"tell","today":"ask","old":"tell","new":"ask","clamp":"tell"}}},
	"op2-daily-board":{"s4":{"how":{"s":"hand","q":"hand","d":"hand","c":"list","p":"list"},"red":{"s":"owner","q":"owner","d":"owner","c":"owner","p":"owner"}}},
	"op3-shift-handover":{"s4":{"how":{"press":"look","alarm":"look","steel":"repeat","lot":"repeat","call":"repeat"}}},
	"op5-job-status-boards":{"s4":{"how":{"where":"place","stuck":"word","next":"word","full":"place","done":"word"},"when":{"where":"move","stuck":"move","next":"morning","full":"month","done":"move"}}},
	"op6-agendas-and-actions":{"s4":{"slot":{"party":"later","numbers":"message","scrap":"first","overdue":"second","dock":"first","saturday":"first"}}},
	"op7-problem-huddles":{"s4":{"role":{"ramon":"just","omar":"try","ines":"hold","marta":"check","ana":"after","paul":"after"}}},
	"ma15-root-cause-analysis":{"s4":{"do":{"bearing":"once","seal":"once","basket":"once","full":"good","notice":"talk"}}},
	"pe6-skills-matrix":{"s4":{"do":{"ana":"teach","ben":"truck","carla":"none","dev":"none","eva":"mix","felix":"none"}}},
	"qu13-nonconformance-and-capa":{"s4":{"when":{"holder":"no","remind":"no","tag":"today","camera":"no","others":"week","store":"today","gauge":"week","away":"today","count":"six"}}},
	"fi2-standard-costing-and-variances":{"s4":{"grade":{"bench":"best","table":"standard","crate":"cheap","pallet":"cheap","shelf":"best"}}},
	"ma18-work-planning-and-scheduling":{"s4":{"day":{"chain":"wed","burner":"wed","slicer":"wed","mixer":"thu","lift":"tue","pump":"tue","fan":"no"}}},
	"pe10-rosters-and-overtime":{"s4":{"who":{"mon":"dev","wed":"ana","fri":"ben","sat":"ben","sun":"temp"}}},
	"le6-a3-problem-solving":{"s3":{"do":{"colour":"b","form":"a","filter":"b","hinges":"c"}}},
	"le8-dmaic":{"s5":{"when":{"chain":"shift","heat":"week","count":"week","samples":"month","all":"no","gun":"no"},"act":{"chain":"each","heat":"each","count":"out","samples":"each","all":"each","gun":"each"}}},
	"da14-kpi-design":{"s4":{"do":{"time":"b","right":"a","safe":"c","cost":"b"}}},
	"sa13-just-culture":{"s4":{"do":{"bonus":"c","rule":"b","way":"a","answer":"c","talk":"c"}}},
	"qu4-process-fmea":{"s4":{"do":{"strap":"cause","hinge":"cause","book":"check","bag":"check","scratch":"cause","tray":"leave"}}},
	"le25-littles-law":{"s4":{"how":{"cut":"limit","join":"leave","paint":"small","pack":"limit"}}},
	"da16-is-is-not":{"s4":{"when":{"timer":"tue","chill":"no","spray":"wed","moist":"no","temp":"tue","all":"no","lab":"no","more":"no"}}},
	"sa11-near-miss-reporting":{"s4":{"do":{"send":"c","name":"a","sort":"c","answer":"b","show":"b"}}},
	"qu8-cost-of-poor-quality":{"s4":{"when":{"rim":"jan","jig":"jan","course":"no","parts":"jan","box":"jul","dents":"jul","test":"no","poster":"no"}}},
	"tr2-job-instruction":{"s4":{"when":{"lars":"a","kim":"b","noa":"a","gil":"no","zoe":"b","yan":"no","tess":"no"}}},
	"sa15-leading-lagging-indicators":{"s4":{"do":{"repairs":"c","guards":"c","sensors":"b","leaks":"b","red":"c"}}},
	"ma13-weibull-analysis":{"s4":{"when":{"heater":"500","hose":"1000","card":"run","gasket":"run","chain":"1000","blade":"run"}}},
	"ma16-critical-spares-min-max":{"s4":{"min":{"knife":4,"switch":2,"shaft":1,"seal":5,"display":0},"max":{"knife":6,"switch":3,"shaft":1,"seal":9,"display":0}}},
	"le19-go-and-see":{"s3":{"way":{"saw":"look","brass":"check","crew":"check","oven":"tally","cust":"ask"}}},
	"qu9-pareto-fishbone-scatter":{"s3":{"next":{"blade":"look","batch":"swap","glue":"look","steps":"leave","fixture":"ask","gauge":"look"}}},
	"sa10-incident-timeline":{"s4":{"act":{"corner":"place","pallets":"plan","rush":"plan","reports":"plan"},"owner":{"corner":"site","pallets":"sup","rush":"site","reports":"sup"},"check":{"corner":"watch","pallets":"watch","rush":"watch","reports":"watch"}}},
	"sa24-machine-guarding":{"s4":{"do":{"feed":"method","guard":"interlock","restart":"auth","reports":"reopen","order":"date"}}},
	"sa28-lifting-operations":{"s2":{"weight":{"plan":"plate"},"hoist":{"plan":"loan_checked"},"sling":{"plan":"a60_750"},"area":{"plan":"after"},"lead":{"plan":"competent"}},"f1":{"weight":{"plan":"plate"},"hoist":{"plan":"own_checked"},"sling":{"plan":"a45_750"},"area":{"plan":"after"},"lead":{"plan":"competent"}}},
	"su14-invoice-matching":{"s4":{"check":{"rent":"two","small":"inv","parts":"three","repair":"three","new":"three"}}},
	"su16-lead-time-variation":{"s4":{"way":{"bearing":"steady","motor":"steady","film":"b95","seal":"b95","pump":"promise"}}},
	"su17-cycle-counting":{"s4":{"do":{"dear":"yearfix","alike":"yearfix","small":"year","stop":"quarterfix","cut":"yearfix"}}},
	"pj1-critical-path":{
		"s3":{"cut":{"off":0,"out":2,"floor":1,"crate":0,"cable":0,"panel":1,"place":0,"wire":1,"test":0}},
		"s4":{"start":{"cool":0,"old":3,"duct":3,"roof":11,"new":7,"panel":3,"join":11,"fan":14,"burn":16}}},
	"fi7-weekly-cash-forecast":{
		"s3":{"do":{"norte":"leave","sur":"agree","lease":"agree","loan":"leave","guard":"leave"}},
		"s4":{"how":{"deposit":"some","split":"none","loan":"lot","stock":"none"}}},
	"fi12-special-order":{"s4":{"go":{"mill":"take","builder":"refuse","school":"take","farm":"refuse","broker":"refuse","garage":"take"}}},
	"wa1-slotting":{"s2":{"place":{"gloves":"A1","tape":"A2","filters":"B1","oil":"C1","valves":"B2","hoses":"B3","acid":"C2","signs":"A3"}},"f1":{"shelf":{"masks":"h1","syringes":"h2","drip":"h4","splints":"h3"}}},
	"wa11-mobile-plant-and-people":{"a1":{"action":{"meet":"reroute","stack":"rebook","cut":"fence","sight":"trail"}}},
	"le12-bottleneck":{
		"s3":{"do":{"lunch":"1","plates":"1","sort":"1","check":"0","over":"1","cutter":"0","second":"0"}},
		"s4":{"cut":{"mon":10,"tue":60,"wed":40,"thu":60,"fri":40}},
		"s5":{"do":{"saw":"3","glue":"1","sand":"2","var":"0"}}},
	"le9-faster-changeovers":{
		"s2":{"do":{"heat":"1","clamps":"1","hose":"0","sheet":"1","cart":"0","leak":"0"}},
		"s3":{"start":{"run":0,"fetch":0,"lay":14,"lock":20,"out":23,"clean":23,"load":31,"in":30,"hose":38,"guard":38,"first":43,"store":41}},
		"s5":{"extra":{"lids":600,"cups":0,"grips":0},"runs":{"lids":0,"cups":25,"grips":30}}},
	"le1-value-stream-mapping":{"s4":{"do":{"sheet":"flow","weld":"shelf","paint":"keep","assy":"flow","done":"shelf"}}},
	"le10-kanban-loops":{"s2":{"cards":{"bracket":8.0,"hinge":3.0,"cover":7.0}},"s4":{"cards":{"cast":5.0,"plate":11.0,"screw":2.0,"motor":3.0},"size":{"cast":10.0,"plate":20.0,"screw":500.0,"motor":10.0}},"f1":{"cards":{"dress":7.0,"drip":5.0,"glove":5.0}}},
	"le13-takt-line-balancing":{"s4":{"station":{"a":"1","c":"1","e":"1","b":"2","g":"2","d":"3","f":"4","h":"4"}}},
	"le16-oee":{"s4":{"action":{"l1":"leave","l2":"fix","l3":"fix","l4":"fix","l5":"leave","l6":"leave"}}},
	"le2-eight-wastes":{"s2":{"action":{"r1":"leave","r2":"fix","r3":"fix","r4":"fix","r5":"leave","r6":"fix"}}},
	"wa4-putaway-replenishment":{
		"s3":{"min":{"gloves":60,"tape":40,"filters":30,"valves":16,"signs":8},"max":{"gloves":120,"tape":70,"filters":50,"valves":35,"signs":25}},
		"s5":{"place":{"filters":"mid","valves":"mid","motors":"mid","loose":"dock"}},
		"f1":{"min":{"water":72,"juice":42,"milk":24,"soup":12},"max":{"water":108,"juice":84,"milk":60,"soup":36}}},
	"wa5-stock-rotation":{"s5":{"A":{"d4":40},"B":{"d2":30},"R":{"d6":20},"C":{"d7":30,"d10":20},"D":{"d9":30,"d10":10}},"f1":{"P":{"d1":4},"Q":{"d3":5},"S":{"d2":5,"d5":5,"d6":1},"U":{"d4":4,"d6":2}}},
}
## Mistakes that take more than one change: {module: {scenario: [{cell: value}, ...]}}, laid over the right answer.
const WRONG={
	"ma1-asset-criticality":{"c1":[{"palletiser.task":"none","filler.task":"service"}]},
	"le16-oee":{"s4":[{"l1.action":"fix","l2.action":"leave","l4.action":"leave"}]},
	"wa4-putaway-replenishment":{"s3":[{"gloves.max":80}],"f1":[{"water.max":84}]},
	"pj1-critical-path":{
		"s3":[{"cable.cut":4},{"floor.cut":4,"out.cut":0,"panel.cut":0,"wire.cut":0}],
		"s4":[{"new.start":5},{"roof.start":3,"fan.start":9}]},
	"fi7-weekly-cash-forecast":{"s4":[{"deposit.how":"lot","loan.how":"none"}]},
	"le12-bottleneck":{"s3":[{"lunch.do":"0","second.do":"1"},{"cutter.do":"1"}],"s5":[{"var.do":"1"},{"saw.do":"1","glue.do":"2","sand.do":"3"}]},
	"le9-faster-changeovers":{"s3":[{"in.start":28},{"store.start":30}]},
	"wa5-stock-rotation":{
		"s5":[{"d2.B":0,"d2.A":30,"d4.A":10,"d6.R":0,"d6.B":20},{"d4.R":30,"d4.A":10,"d6.R":0,"d6.A":20},{"d9.D":0,"d9.C":30}],
		"f1":[{"d2.S":0,"d2.Q":5,"d3.Q":1,"d3.S":4},{"d4.U":0,"d4.Q":1,"d4.S":3}]},
}

var at: String="" # the module being judged, so that each message says where to look

func check(condition: bool, label: String) -> void: super.check(condition,at+label)

func plan_value(accept):
	return (float(accept.min)+float(accept.max))/2.0 if accept is Dictionary else accept

## The right answer. A plan row with no single key is taken from GOOD, or left blank.
func right(m: Dictionary, s: Dictionary) -> Dictionary:
	match str(s.task.type):
		"decision":
			var best: Dictionary=s.task.options[0]
			for o in s.task.options:
				if int(o.level)>int(best.level): best=o
			return {"choice":best.id}
		"calculation": return {"values":Walk.right(s)}
		"talk": return {"said":s.task.best}
		"diagram": return {"links":s.task.accept[0]}
	var spec: Dictionary=Module.register_spec(m,str(s.id))
	var cells: Dictionary={}
	var answers: Dictionary=spec.get("answer",{}).get("cells",{})
	for k in answers: cells[k]=plan_value(answers[k].accept[0])
	var plan: Dictionary=GOOD.get(m.id,{}).get(s.id,{})
	for c in plan:
		for r in plan[c]: cells[Reg.key(r,c)]=plan[c][r]
	for r in Reg.rows(spec):
		for c in Reg.columns(spec):
			if str(c.kind)=="text": cells[Reg.key(str(r.id),str(c.id))]="It does its job; a person can check this reason."
	return ranked(spec,cells)

## A register answer in the order its own scores give.
func ranked(spec: Dictionary, cells: Dictionary) -> Dictionary:
	var state: Dictionary={"cells":cells,"order":[]}
	state.order=Reg.sorted_order(spec,state)
	return {"state":state}

func with_cells(m: Dictionary, s: Dictionary, cells: Dictionary) -> Dictionary:
	return ranked(Module.register_spec(m,str(s.id)),right(m,s).state.cells.merged(cells,true))

func blank(m: Dictionary, s: Dictionary) -> Dictionary:
	return {"state":Reg.new_state(Module.register_spec(m,str(s.id)))} if s.task.type=="register" else {"choice":"","values":{},"links":[],"said":[]}

## Answers wrong in one place, by a slip the module knows or another option in the list, and the plans in WRONG.
## Each is {answer, what, says: the mistake the data ties to exactly this answer, or ""}.
func slips(m: Dictionary, s: Dictionary) -> Array:
	var out: Array=[]
	var good: Dictionary=right(m,s)
	match str(s.task.type):
		"decision":
			for o in s.task.options:
				if o.id!=good.choice: out.append({"answer":{"choice":o.id},"what":str(o.id),"says":""})
		"talk": # every talk that misses a goal
			for said in Walk.talks(s.task):
				if not Module.check_task(m,str(s.id),{"said":said},"en").metrics["ok.talk"]: out.append({"answer":{"said":said},"what":str(said),"says":""})
		"calculation":
			for item in s.task.items:
				for e in item.get("errors",[]): out.append({"answer":{"values":good.values.merged({item.id:float(e.near)},true)},"what":"%s = %s" % [item.id,e.near],"says":str(e.get("misconception",""))})
		"register":
			var spec: Dictionary=Module.register_spec(m,str(s.id))
			for r in Reg.rows(spec):
				for c in Reg.columns(spec):
					var k: String=Reg.key(str(r.id),str(c.id))
					var rule: Dictionary=spec.get("answer",{}).get("cells",{}).get(k,{})
					var errors: Dictionary=rule.get("errors",{})
					var picks: Array=[]
					match str(c.kind):
						"choice": picks=c.choices.map(func(x): return x.id)
						"score": picks=range(int(Reg.scale_of(spec,c).min),int(Reg.scale_of(spec,c).max)+1)
						"number": picks=errors.keys().map(func(x): return float(x))
					for pick in picks:
						if rule.get("accept",[]).any(func(a): return Reg.accepts(a,pick)) or good.state.cells.get(k)==pick: continue
						var known=errors.get(str(int(pick)) if pick is float and pick==roundf(pick) else str(pick),"")
						out.append({"answer":with_cells(m,s,{k:pick}),"what":"%s = %s" % [k,pick],"says":str(known.get("misconception","")) if known is Dictionary else ""})
			for cells in WRONG.get(m.id,{}).get(s.id,[]): out.append({"answer":with_cells(m,s,cells),"what":str(cells),"says":""})
	return out

## The right answers with one cell changed to another accepted option.
func other_right(m: Dictionary, s: Dictionary) -> Array:
	var out: Array=[]
	if s.task.type=="diagram": return s.task.accept.slice(1).map(func(links): return {"links":links})
	if s.task.type=="talk": return Walk.talks(s.task).filter(func(said): return Module.check_task(m,str(s.id),{"said":said},"en").metrics["ok.talk"]).map(func(said): return {"said":said})
	if s.task.type!="register": return out
	var answers: Dictionary=Module.register_spec(m,str(s.id)).get("answer",{}).get("cells",{})
	for k in answers:
		for a in answers[k].accept.slice(1): out.append(with_cells(m,s,{k:plan_value(a)}))
	return out

func named(m: Dictionary, sid: String, response: Dictionary) -> Array:
	var book: Dictionary=Rubric.new_book()
	Rubric.record(book,sid,Module.check_task(m,sid,response,"en").metrics,1)
	return Rubric.misconceptions(m,book,"en").map(func(x): return x.id)

func judge(m: Dictionary) -> void:
	for s in Walk.scenarios_of(m):
		var sid: String=str(s.id)
		var good: Dictionary=right(m,s)
		var marked: Dictionary=Module.check_task(m,sid,good,"en")
		check(marked.items.all(func(i): return i.ok),sid+": the model answer used here is marked right")
		if GOOD.get(m.id,{}).has(sid): check(marked.get("criteria",[]).all(func(c): return c.ok),sid+": the plan in GOOD passes")
		check(named(m,sid,blank(m,s)).is_empty(),"%s: a blank page names %s" % [sid,named(m,sid,blank(m,s))])
		check(named(m,sid,good).is_empty(),"%s: the right answer names %s" % [sid,named(m,sid,good)])
		for other in other_right(m,s): check(named(m,sid,other).is_empty(),"%s: another accepted answer names %s" % [sid,named(m,sid,other)])
		var found: Dictionary={}
		for slip in slips(m,s):
			var names: Array=named(m,sid,slip.answer)
			for x in names: found[x]=true
			check(slip.says=="" or slip.says in names,"%s: %s should name '%s', it names %s (is it listed, with this case in exposed_by?)" % [sid,slip.what,slip.says,names])
		for x in m.misconceptions:
			if sid in x.exposed_by: check(found.has(x.id),"%s: exposed_by lists it for '%s', but no wrong answer there brings that up" % [sid,x.id])

func run() -> void:
	var read: int=0
	for file in DirAccess.get_files_at(Module.DIR):
		if not file.ends_with(".json") or SKIP.any(func(start): return file.begins_with(start)): continue
		var before: Array=[checks,failures.size()]
		at=file.trim_suffix(".json")+" "
		var loaded: Dictionary=Module.load_file(Module.DIR+file)
		check(loaded.has("module"),"does not load: "+str(loaded.get("error","")))
		if loaded.has("module"): judge(loaded.module)
		read+=1
		if failures.size()>before[1]: print("FAIL %s%d of %d checks" % [at,failures.size()-before[1],checks-before[0]])
	at=""
	check(read>=57,"every module file is read")
	# The marks a detector reads: what was picked is recorded, and a blank records nothing.
	var hp4: Dictionary=Module.load_file(Module.DIR+"hp4-critical-control-verification.json").module
	var picked: Dictionary=Module.check_task(hp4,"s1",{"state":{"cells":{"c3.hold":"no"},"order":[]}},"en").metrics
	check(picked["pick.c3.hold"]=="no" and not picked.has("pick.c1.hold") and Module.check_task(hp4,"f1",{"state":{"cells":{},"order":[]}},"en").metrics.keys().all(func(k): return not k.begins_with("pick.")),"a register records what was picked and leaves blanks out")
	var hp11: Dictionary=Module.load_file(Module.DIR+"hp11-safety-quality-cost-tradeoff.json").module
	check(Module.check_task(hp11,"s2",{"choice":"run_all_today"},"en").metrics.choice=="run_all_today" and not Module.check_task(hp11,"s2",{"choice":""},"en").metrics.has("choice"),"a decision records the option chosen")
	if failures.is_empty():
		print("PASS: misconception exposure %d checks: ACC-4580" % checks)
		quit(0)
	else:
		print("FAIL: misconception exposure %d of %d checks failed" % [failures.size(),checks])
		quit(1)
