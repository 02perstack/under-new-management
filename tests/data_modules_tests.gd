extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules on charts of data: DA1 (Pareto chart), DA2 (histogram, run chart, scatter plot) and
## DA3 (control limits and run rules), ACC-4900 to ACC-4904, and QU9 (Pareto, fishbone, scatter, #633), ACC-5140 to ACC-5142.
## The helpers come from the planning and warehouse suite.
## Published examples are asserted as printed; the module's own cases are worked out again here from what is on the sheet.
const Player=preload("res://game/ui/module_player.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	published()
	da1()
	da2()
	da3()
	qu9()
	refused()
	await on_screen()
	for file in ["da1-pareto-analysis","da2-run-chart","da3-control-limits-run-rules","qu9-pareto-fishbone-scatter"]: spanish_numbers(file)
	if failures.is_empty(): print("PASS: data modules %d checks: ACC-4900, ACC-4901, ACC-4902, ACC-4903, ACC-4904, ACC-5140, ACC-5141, ACC-5142" % checks)
	quit(0 if failures.is_empty() else 1)

func spanish_numbers(file: String) -> void:
	var line:=RegEx.create_from_string("\"es\": \".*")
	var english:=RegEx.create_from_string("\\$\\d|\\d,\\d{3} \\$|\\d,000|\\d\\.\\d{1,2}(?!\\d)")
	var bad: Array=line.search_all(FileAccess.get_file_as_string("res://Training/modules/%s.json" % file)).map(func(m): return m.get_string()).filter(func(t): return english.search(t)!=null)
	check(bad.is_empty(),"%s: Spanish numbers in the Spanish style %s" % [file,bad])

func shares(counts: Array) -> Array: # running shares in %
	var all: float=counts.reduce(func(a,b): return a+b)
	var out: Array=[]
	var sum: float=0
	for x in counts:
		sum+=x
		out.append(100.0*sum/all)
	return out

func near(a: Array, b: Array, tolerance: float) -> bool:
	return a.size()==b.size() and range(a.size()).all(func(i): return absf(a[i]-b[i])<=tolerance)

func in_bins(values: Array, edges: Array) -> Array: # a value on a border belongs to the group that starts there
	return range(edges.size()-1).map(func(i): return values.filter(func(x): return x>=edges[i] and x<edges[i+1]).size())

## Points until a signal on average: rule 1 with "a of b beyond z steps on one side", for normal points moved by `shift` steps.
func run_length(shift: float, a: int, b: int, z: float) -> float:
	var beyond: Callable=func(x): return 1.0-Stats.normal_cdf(x)
	var up: float=beyond.call(z-shift)-beyond.call(3.0-shift)
	var down: float=beyond.call(z+shift)-beyond.call(3.0+shift)
	var chance: Dictionary={"u":up,"d":down,"m":1.0-up-down-beyond.call(3.0-shift)-beyond.call(3.0+shift)}
	var states: Dictionary={"":1.0}
	var total: float=0
	for step in 20000:
		var alive: float=states.values().reduce(func(p,q): return p+q,0.0)
		total+=alive
		if alive<0.000001: break
		var next: Dictionary={}
		for s in states:
			for c in chance:
				if chance[c]<0.000000001: continue
				var seen: String=s+c
				if seen.count("u")>=a or seen.count("d")>=a: continue
				var kept: String=seen.right(b-1) if b>1 else ""
				next[kept]=next.get(kept,0.0)+states[s]*chance[c]
		states=next
	return total

func published() -> void:
	# Oregon State EM 8771, Figures 1 to 4 and Table 1: 473 defects; the printed shares are rounded one by one, then added.
	var defects: Array=[194,105,61,44,31,18,11,4,3,2]
	check(defects.reduce(func(a,b): return a+b)==473 and near(shares(defects),[41,63,76,85,92,96,98,98.8,99.4,99.8],0.7),"DA1 published: running shares of 473 defects "+str(shares(defects)))
	var cost: Array=[4.92,2.34,1.76,1.75,1.0,0.72,0.32,0.09,0.06,0.03]
	check(near(shares(cost).slice(0,6),[38,56,69,82,90,96],1.0) and absf(0.41*12-cost[0])<0.001,"DA1 published: running shares by relative cost "+str(shares(cost)))
	# OpenStax, section 1.3: 3, 5, 3, 6, 2 and 1 of 20 students add up to .15 .40 .55 .85 .95 1.00.
	check(near(shares([3,5,3,6,2,1]),[15,40,55,85,95,100],0.001),"DA1 published: cumulative relative frequency")
	# OpenStax, section 2.2, Example 2.8: books bought by 50 students, groups from 0.5 to 6.5.
	var books: Array=[]
	for pair in [[1,11],[2,10],[3,16],[4,6],[5,5],[6,2]]:
		for n in pair[1]: books.append(pair[0])
	check(books.size()==50 and in_bins(books,[0.5,1.5,2.5,3.5,4.5,5.5,6.5])==[11,10,16,6,5,2],"DA2 published: histogram of 50 students")
	# University of Maryland, answer file: 20 daily means, median 54, 10 runs, no value on the median.
	var days: Array=[57.25,30,70,39.75,46,69.75,57.5,41.75,56.5,63.5,72,47.75,40,51.25,28.25,66.5,77,61.25,38.75,51.5]
	var read: Dictionary=Stats.runs(days,54)
	check(read.runs==10 and read.useful==20 and read.longest<6 and absf(Stats.percentile(days,50)-54)<0.2,"DA2 published: 20 daily means give 10 runs "+str(read))
	# Oregon State EM 9109: 12 samples of 5, centre 6.56, average range 2.5; sample 6 is outside, and nothing is after it is taken out.
	var means: Array=[7.08,6.07,6.88,6.44,7.74,5.04,6.51,5.91,6.09,7.48,7.30,6.16]
	var ranges: Array=[3.1,3.0,4.3,3.4,1.9,0.6,2.6,2.1,3.1,1.2,1.3,3.4]
	check(absf(Stats.mean(means)-6.56)<0.01 and absf(Stats.mean(ranges)-2.5)<0.01,"DA3 published: centre and average range")
	var step: float=0.577*Stats.mean(ranges)/3
	check(Stats.run_rule(means,Stats.mean(means),step,1)==6,"DA3 published: sample 6 is the first outside the limits")
	means.remove_at(5)
	ranges.remove_at(5)
	step=0.577*Stats.mean(ranges)/3
	check(Stats.run_rule(means,Stats.mean(means),step,1)==0,"DA3 published: without sample 6 the process is in control")
	# Champ and Woodall 1987, Table 1, as printed in the documentation of the R package spc.
	# The shared normal curve is good to seven decimals, which moves 370.40 by 0.02.
	for row in [[0.0,370.40,225.44,166.05,152.73],[0.6,119.67,57.92,33.99,33.64],[1.0,43.89,20.01,12.66,14.58],[2.0,6.30,3.65,3.68,4.89]]:
		for i in 4:
			var rule: Array=Stats.RUN_RULES[i]
			var points: float=run_length(row[0],rule[0],rule[1],rule[2])
			check(absf(points-row[i+1])<maxf(0.02,0.0002*row[i+1]),"DA3 published: shift %s, rules 1 and %d: %.2f points, printed %.2f" % [row[0],i+1,points,row[i+1]])

## Ticket numbers on a sheet: {name: count}, each number once.
func tally(sheet: Array, names: Dictionary) -> Dictionary:
	var one:=RegEx.create_from_string("(\\d+) ([A-Za-z][a-z ]*)")
	var seen: Dictionary={}
	for line in sheet:
		for hit in one.search_all(line.en.get_slice(": ",1)):
			if names.has(hit.get_string(2)): seen[int(hit.get_string(1))]=names[hit.get_string(2)]
	var out: Dictionary={}
	for k in seen: out[seen[k]]=out.get(seen[k],0)+1
	return out

## Every plan a player can choose in one column of a register: [{picks, metrics}].
func every_plan(m: Dictionary, sid: String, column: String, judged: Callable) -> void:
	var spec: Dictionary=Module.register_spec(m,sid)
	var options: Array=Reg.column(spec,column).choices.map(func(c): return str(c.id))
	var rows: Array=spec.rows.map(func(r): return str(r.id))
	for i in int(pow(options.size(),rows.size())):
		var picks: Dictionary={}
		var n: int=i
		for r in rows:
			picks[r]=options[n%options.size()]
			n/=options.size()
		judged.call(picks)

func totals(m: Dictionary, sid: String, picks: Dictionary) -> bool:
	return Module.scenario(m,sid).task.criteria.all(func(c):
		if c.kind!="total": return true
		var sum: float=0
		for r in picks: sum+=float(c.amounts[r][picks[r]])
		return sum<=float(c.get("max",INF))+0.0001 and sum>=float(c.get("min",-INF))-0.0001)

func with_reasons(picks: Dictionary, column: String) -> Dictionary:
	var cells: Dictionary={}
	for r in picks:
		cells[r+"."+column]=picks[r]
		cells[r+".reason"]="The chart shows where it pays."
	return cells

## The plans that meet every total: their number, and that no wrong idea is among them.
func plans(m: Dictionary, sid: String, column: String, wanted: int, sound: Callable) -> void:
	var fit: Array=[]
	every_plan(m,sid,column,func(picks): if totals(m,sid,picks): fit.append(picks))
	check(fit.size()==wanted and fit.all(sound),"%s %s: %d plans fit, and no wrong idea is among them" % [m.id,sid,fit.size()])
	for picks in fit:
		var got: Dictionary=judge(m,sid,with_reasons(picks,column))
		check(got.keys().filter(func(k): return k.begins_with("crit.")).all(func(k): return got[k]),"%s %s: the game accepts %s" % [m.id,sid,picks])
	for rival in Module.scenario(m,sid).task.rivals:
		var picks: Dictionary={}
		for k in rival.cells: picks[k.get_slice(".",0)]=rival.cells[k]
		check(not totals(m,sid,picks),"%s %s: the simple rule '%s' fails" % [m.id,sid,rival.label.en])

## Everything else right, but the plan by a simple rule or with one choice for every row: the lesson is not passed.
func lazy_plans(m: Dictionary, sid: String, column: String, right: Dictionary) -> void:
	var tries: Array=Module.scenario(m,sid).task.rivals.map(func(r): return r.cells)
	for choice in Reg.column(Module.register_spec(m,sid),column).choices:
		var same: Dictionary={}
		for row in Module.register_spec(m,sid).rows: same["%s.%s" % [row.id,column]]=str(choice.id)
		tries.append(same)
	for cells in tries:
		var picks: Dictionary={}
		for k in cells: picks[k.get_slice(".",0)]=cells[k]
		var book: Dictionary=right.duplicate(true)
		Rubric.record(book,sid,judge(m,sid,with_reasons(picks,column)),20)
		check(Rubric.evaluate(m,book,"en").status=="not_passed","%s %s: right figures and the plan %s do not pass" % [m.id,sid,picks])

func da1() -> void:
	var file:="da1-pareto-analysis.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var kinds: Dictionary={"label":"label","dent":"dent","scratch":"scratch","does not fit":"fit","no cause written":"unknown"}
	var counted: Dictionary=tally(Module.scenario(m,"s1").sheet,kinds)
	var s1: Dictionary=right_cells(m,"s1")
	check(counted=={"label":18,"dent":11,"scratch":6,"fit":3,"unknown":2} and counted.keys().all(func(k): return s1[k+".count"]==counted[k]),"DA1 s1: the tickets on the sheet, each number once "+str(counted))
	var carriers: Dictionary=tally(Module.scenario(m,"f1").sheet.slice(0,4),{"North":"north","River":"river","Hill":"hill","Coast":"coast"})
	var f1: Dictionary=right_cells(m,"f1")
	check(carriers=={"north":9,"river":6,"hill":3,"coast":2} and carriers.keys().all(func(k): return f1[k+".count"]==carriers[k]),"DA1 f1: the late slips "+str(carriers))
	var trips: Dictionary={"north":300,"river":60,"hill":100,"coast":100}
	check(trips.keys().all(func(k): return absf(f1[k+".rate"]+0.05-100.0*carriers[k]/trips[k])<0.001),"DA1 f1: late per 100 deliveries")
	check(trips.keys().reduce(func(a,b): return a if f1[a+".rate"]>f1[b+".rate"] else b)=="river","DA1 f1: the carrier with the most late ones is not the one that is late most often")
	var unit: Dictionary={"label":4,"dent":12,"scratch":6,"fit":120}
	var s2: Dictionary=right_cells(m,"s2")
	check(unit.keys().all(func(k): return s2[k+".money"]==counted[k]*unit[k]),"DA1 s2: tickets times the cost of one")
	for one in [["s1","tickets",counted],["s2","money",unit.keys().reduce(func(a,k): a[k]=counted[k]*unit[k]; return a,{})],["s3","places",{"press":33,"saw":12,"wash":9,"pack":6}],["f1","late",carriers]]:
		var order: Array=one[2].keys()
		order.sort_custom(func(a,b): return one[2][a]>one[2][b])
		check(m.registers[one[1]].answer.rank.accept==[order],"DA1 %s: the order is from most to fewest" % one[0])
		var share: Array=shares(order.map(func(k): return one[2][k]))
		var cells: Dictionary=right_cells(m,one[0])
		check(range(order.size()).all(func(i): return absf(cells[order[i]+".cum"]+0.6-share[i])<0.001),"DA1 %s: running shares %s" % [one[0],share])
		slips(m,one[0])
	check(m.registers.tickets.answer.rank.accept[0][0]=="label" and m.registers.money.answer.rank.accept[0]==["fit","dent","label","scratch"],"DA1: by money the order turns round")
	var by_kind: Dictionary=Module.scenario(m,"s3").task.charts[1]
	check(by_kind.value.max()-by_kind.value.min()==2 and by_kind.value.reduce(func(a,b): return a+b)==60 and right_cells(m,"s3")["press.count"]>60*0.5,"DA1 s3: one grouping is flat, the other has more than half in one bar")
	# s4: what the sheet says about each problem gives the hours and the saving of each choice.
	var rules: Array=Module.scenario(m,"s4").task.criteria
	for r in {"label":[30,4],"press":[12,40],"scratch":[20,9],"manual":[6,50],"bolt":[1,60]}:
		var q: Array={"label":[30,4],"press":[12,40],"scratch":[20,9],"manual":[6,50],"bolt":[1,60]}[r]
		check(rules[1].amounts[r]=={"project":q[0]*q[1]*0.8,"fix":q[0]*q[1]*0.4,"hold":0.0,"leave":0.0},"DA1 s4 %s: the saving is number x cost x share" % r)
	plans(m,"s4","do",2,func(x): return x.bolt=="hold" and x.label!="project" and x.press=="project")
	finish(m,file,p,{"s4":with_reasons({"label":"leave","press":"project","scratch":"leave","manual":"fix","bolt":"hold"},"do")})
	lazy_plans(m,"s4","do",p.book)
	# The chart follows the player's own order, and an empty table draws nothing.
	var chart: Dictionary=Module.charts(m,"s1",{"state":{"cells":s1,"order":["label","dent","scratch","fit","unknown"]}},"es")[0]
	check(chart.marks.map(func(x): return x.value)==[18.0,11.0,6.0,3.0,2.0] and chart.marks[0].label=="Etiqueta" and absf(chart.marks[4].share-99.4)<0.01,"DA1: the chart shows the player's own table "+str(chart.marks))
	check(Module.charts(m,"s1",{"state":Reg.new_state(m.registers.tickets)},"en")[0].marks.all(func(x): return x.value==null),"DA1: an empty table draws no bars")

func da2() -> void:
	var file:="da2-run-chart.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var lines: Dictionary={}
	for i in 3: lines["abc"[i]]=Array(Module.scenario(m,"s3").sheet[i].en.get_slice("(N): ",1).split(", ")).map(func(x): return float(x))
	var sorted: Array=lines.values().map(func(v): var c: Array=v.duplicate(); c.sort(); return c)
	check(sorted[0]==sorted[1] and sorted[1]==sorted[2] and Stats.mean(lines.a)==50.0 and Stats.percentile(lines.a,50)==50.0,"DA2: three lines with the same twelve values, average and median 50")
	check(Stats.runs(lines.a,50)=={"runs":2,"longest":6,"useful":12} and Stats.runs(lines.b,50).runs==12 and Stats.runs(lines.c,50).runs==7,"DA2: only the order tells them apart")
	var s1: Dictionary=right_cells(m,"s1")
	for i in 2:
		var desk: Array=Array(Module.scenario(m,"s1").sheet[i].en.get_slice("(N): ",1).split(", ")).map(func(x): return float(x))
		var groups: Array=in_bins(desk,[40,45,50,55,60])
		check(groups==[1,5,4,2] and range(4).all(func(j): return s1["b%d.%s" % [j+1,"ab"[i]]]==groups[j]),"DA2 s1: the histogram of the tickets on the desk "+str(groups))
	var s2: Dictionary=right_cells(m,"s2")
	check(range(12).all(func(i): return s2["h%d.value" % (i+1)]==lines.a[i] and s2["h%d.side" % (i+1)]==("above" if lines.a[i]>50 else "below")),"DA2 s2: the run chart in the order of time is line A")
	var s3: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(s3.runs_a==2 and s3.runs_b==12 and s3.runs_c==7 and s3.first==46.5 and s3.second==53.5 and s3.signals==[2,12,7].filter(func(r): return r<3 or r>11).size(),"DA2 s3: "+str(s3))
	for sid in ["s1","s2"]: slips(m,sid)
	slips(m,"s4",{},{"t5.y":null})
	var dots: Array=Module.charts(m,"s4",{"state":{"cells":right_cells(m,"s4"),"order":["t1","t2","t3","t4","t5","t6"]}},"en")[0].marks
	check(dots.filter(func(d): return d.value!=null).size()==5 and dots[0].along==180.0 and dots[0].value==44.0,"DA2 s4: five dots, tray 5 left out")
	plans(m,"s5","do",4,func(x): return x.a in ["start","sort"] and x.b!="leave" and x.b!="adjust" and x.c!="adjust")
	check(Module.charts(m,"s5",{},"en").map(func(c): return c.marks.map(func(x): return float(x.value)))==[lines.a,lines.b,lines.c],"DA2 s5: the plan stands under the charts it has to be read from")
	var wait: Array=Module.scenario(m,"f1").task.charts[0].value
	var f1: Dictionary=Walk.right(Module.scenario(m,"f1"))
	check(f1.median==8 and f1.useful==12 and f1.runs==2 and f1.longest==6 and absf(f1.now-35/6.0)<0.001 and absf(Stats.mean(wait)-8.5)<0.05,"DA2 f1: "+str(f1))
	finish(m,file,p,{"s5":with_reasons({"a":"start","b":"split","c":"leave"},"do")})
	lazy_plans(m,"s5","do",p.book)
	var drawn_line: Dictionary=Module.charts(m,"f1",{"values":{"median":8.0}},"en")[0]
	check(drawn_line.lines.size()==1 and drawn_line.lines[0].at==8.0 and Module.charts(m,"f1",{"values":{}},"en")[0].lines.is_empty(),"DA2 f1: the median line appears once the player has worked it out")

func da3() -> void:
	var file:="da3-control-limits-run-rules.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var numbers: Callable=func(sid,i): return Array(Module.scenario(m,sid).sheet[i].en.get_slice("): ",1).split(", ")).map(func(x): return float(x))
	var means: Array=numbers.call("s1",0)
	var ranges: Array=numbers.call("s1",1)
	means.remove_at(6)
	ranges.remove_at(6)
	var s1: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var reach: float=0.577*Stats.mean(ranges)
	check(means.size()==10 and near([s1.mean,s1.range,s1.ucl,s1.lcl,s1.step],[Stats.mean(means),Stats.mean(ranges),Stats.mean(means)+reach,Stats.mean(means)-reach,reach/3],0.001),"DA3 s1: limits without the explained subgroup "+str(s1))
	check(means.all(func(x): return x<s1.ucl and x>s1.lcl),"DA3 s1: the other ten, the high one too, lie within the limits")
	var points: Array=numbers.call("s2",1)+numbers.call("s2",2)
	var s2: Dictionary=right_cells(m,"s2")
	var first: Array=range(1,5).map(func(rule): return Stats.run_rule(points,50,1,rule))
	check(first==[20,17,14,16] and ["one","two","four","eight"].all(func(k): var i: int=["one","two","four","eight"].find(k); return s2[k+".first"]==first[i] and s2[k+".delay"]==first[i]-8),"DA3 s2: first signals "+str(first))
	slips(m,"s2")
	check(Stats.run_rule([52.2,47.8,50],50,1,2)==0 and Stats.run_rule([52.2,50,52.2],50,1,2)==3 and Stats.run_rule([47.8,50,47.8],50,1,2)==3,"DA3: two of three count on the same side only, above or below")
	check(Stats.run_rule([50,51,51,51,51,51,51,51],50,1,4)==0 and Stats.run_rule([51,51,51,51,51,51,51,51],50,1,4)==8,"DA3: a point on the centre line breaks a row of eight")
	var s3: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(near([s3.false1,s3.false8,s3.miss1,s3.miss8,s3.saved],[480/370.4,480/152.73,43.89*30,14.58*30,(43.89-14.58)*30-(480/152.73-480/370.4)*60],0.01),"DA3 s3: false alarms against missed shifts "+str(s3))
	var table: Dictionary={0.0:[370.40,225.44,166.05,152.73],0.6:[119.67,57.92,33.99,33.64],1.0:[43.89,20.01,12.66,14.58],2.0:[6.30,3.65,3.68,4.89]}
	var charts: Dictionary={"torque":[200,1.0,50],"fill":[400,1.0,10],"label":[400,2.0,5],"oven":[200,0.6,5]}
	var rules: Array=Module.scenario(m,"s4").task.criteria
	for c in charts:
		for i in 4:
			var way: String=["one","two","four","eight"][i]
			check(absf(rules[0].amounts[c][way]-charts[c][0]/table[0.0][i])<0.001 and absf(rules[1].amounts[c][way]-table[charts[c][1]][i]*charts[c][2])<0.06,"DA3 s4 %s %s: alarms and loss come from the published table" % [c,way])
	plans(m,"s4","rules",7,func(x): return x.torque!="one" and x.values().any(func(v): return v!=x.torque))
	for way in ["one","two","four","eight"]: check(not totals(m,"s4",{"torque":way,"fill":way,"label":way,"oven":way}),"DA3 s4: the same rules everywhere fail ("+way+")")
	var sample: Array=numbers.call("f1",1)
	var f1: Dictionary=Walk.right(Module.scenario(m,"f1"))
	check(near([f1.lcl,f1.step],[120-0.729*8.23,0.729*8.23/3],0.001) and f1.rule3==0 and f1.rule4==13 and range(1,4).all(func(r): return Stats.run_rule(sample,120,f1.step,r)==0) and absf(f1.alarms-600/152.73)<0.001,"DA3 f1: only the eighth point in a row speaks "+str(f1))
	finish(m,file,p,{"s4":with_reasons({"torque":"four","fill":"two","label":"one","oven":"two"},"rules")})
	lazy_plans(m,"s4","rules",p.book)
	var upset: Dictionary=Module.charts(m,"s1",{"values":{"mean":50.0,"ucl":53.0,"lcl":47.0}},"en")[0]
	check(upset.lines.size()==3 and range(11).filter(func(i): return upset.marks[i].out)==[6],"DA3 s1: with the player's limits only subgroup 7 gets the other shape")

## The numbers behind the words of a sheet, added up: {word: sum}.
func added(lines: Array, words: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for line in lines:
		for hit in RegEx.create_from_string("(label|dent|lid) (\\d+)").search_all(line.en): out[words[hit.get_string(1)]]=out.get(words[hit.get_string(1)],0)+int(hit.get_string(2))
	return out

func qu9() -> void:
	var file:="qu9-pareto-fishbone-scatter.json"
	var p: Dictionary=Walk.walk(self,file,3,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Oregon State EM 8771, Figure 2 and Table 1: [number, relative cost]. Sorted by money, tear-out passes fuzzy grain and loose knots pass burn marks.
	var wood: Dictionary={"size":[194,4.92],"fuzzy":[105,1.76],"tear":[61,2.34],"burn":[44,0.72],"stain":[31,1.75],"knots":[18,1.0],"splits":[11,0.32],"raised":[4,0.06],"dents":[3,0.09],"oil":[2,0.03]}
	var sorted_by: Callable=func(i) -> Array: var keys: Array=wood.keys(); keys.sort_custom(func(a,b): return wood[a][i]>wood[b][i]); return keys
	check(sorted_by.call(0)==["size","fuzzy","tear","burn","stain","knots","splits","raised","dents","oil"] and sorted_by.call(1)==["size","tear","fuzzy","stain","knots","burn","splits","dents","raised","oil"],"QU9 published: by money the order of the ten wood faults changes")
	check(absf(wood.values().reduce(func(sum,x): return sum+x[1],0.0)-12.99)<0.001 and near(shares(sorted_by.call(1).map(func(k): return wood[k][1])).slice(0,4),[38,56,69,82],1.0),"QU9 published: the cost table adds up to 12.99")
	# s1: the cards on the sheet, sorted by fault and in the two groups of the report.
	var cards: Dictionary=added(Module.scenario(m,"s1").sheet.slice(0,2),{"label":"label","dent":"dent","lid":"lid"})
	var unit: Dictionary={"label":2,"dent":8,"lid":100}
	var s1: Dictionary=right_cells(m,"s1")
	check(cards=={"label":50,"dent":20,"lid":5} and cards.keys().all(func(k): return s1[k+".count"]==cards[k] and s1[k+".money"]==cards[k]*unit[k]),"QU9 s1: the cards on the sheet and their money "+str(cards))
	check(Module.scenario(m,"s1").task.charts[0].value==[float(cards.label+cards.lid),float(cards.dent)],"QU9 s1: the report puts labels and lids in one bar")
	check(near(shares([500,160,100]),[s1["lid.cum"]+0.6,s1["dent.cum"]+0.6,s1["label.cum"]+0.6],0.05),"QU9 s1: running shares "+str(shares([500,160,100])))
	check(cards.lid*unit.lid>0.6*760 and cards.lid<0.1*75 and cards.label*unit.label<0.15*760,"QU9 s1: under a tenth of the cards is over 60% of the money, and the most frequent fault under 15%")
	# s2: the figures of each box come from its card. The cloud rises, inside each batch it is flat.
	var s2: Dictionary=right_cells(m,"s2")
	var boxes: Dictionary={"a":[],"b":[]}
	for line in Module.scenario(m,"s2").sheet.slice(0,2):
		for hit in RegEx.create_from_string("Box ([AB]\\d): set (\\d) times?, gap (not measured|[\\d.]+)").search_all(line.en):
			var k: String=hit.get_string(1).to_lower()
			var gap: String=hit.get_string(3)
			check(s2[k+".x"]==float(hit.get_string(2)) and (s2[k+".y"]==float(gap) if gap.is_valid_float() else not s2.has(k+".y") and s2[k+".use"]=="out"),"QU9 s2 %s: the card gives the dot" % k)
			if gap.is_valid_float(): boxes[k[0]].append([float(hit.get_string(2)),float(gap)])
	check(boxes.a.size()==3 and boxes.b.size()==2,"QU9 s2: five boxes with both figures")
	var spread: Callable=func(list) -> float: return list.map(func(x): return x[1]).max()-list.map(func(x): return x[1]).min()
	check(spread.call(boxes.a)<0.11 and spread.call(boxes.b)<0.11 and boxes.b.map(func(x): return x[1]).min()>boxes.a.map(func(x): return x[1]).max()+0.4,"QU9 s2: the batch parts the gaps, the number of settings does not")
	check(boxes.a[2][0]>boxes.b[0][0] and boxes.a[2][1]<boxes.b[0][1],"QU9 s2: a box that was set more often has the smaller gap")
	var dots: Array=Module.charts(m,"s2",{"state":{"cells":s2,"order":["a1","a2","a3","b1","b2","b3"]}},"en")[0].marks
	check(dots.filter(func(d): return d.value!=null).size()==5 and dots[4].value==null and dots[0].label=="A1","QU9 s2: the missing gap is no dot")
	slips(m,"s2",{},{"b2.y":null})
	# s3: every plan, 15,625 in all. A plan that fits tests the batch and changes nothing for good.
	var fit: Array=[]
	every_plan(m,"s3","next",func(picks): if totals(m,"s3",picks): fit.append(picks))
	check(fit.size()==25 and fit.all(func(x): return x.batch=="swap" and x.gauge in ["look","swap"] and "fix" not in x.values() and x.values().any(func(v): return v in ["leave","ask"])),"QU9 s3: %d plans fit, each leaves a cause open" % fit.size())
	var plan: Dictionary={}
	for r in fit[0]: plan[r+".next"]=fit[0][r]
	slips(m,"s3",plan)
	var most_steps: Dictionary=judge(m,"s3",{"batch.next":"swap","steps.next":"swap","gauge.next":"look","blade.next":"look","glue.next":"look","fixture.next":"look"})
	check(not most_steps["crit.time"] and most_steps["crit.words"] and most_steps["crit.test"],"QU9 s3: confirming everything takes more than the 12 hours")
	var hasty: Dictionary=plan.merged({"fixture.next":"fix"},true)
	check(judge(m,"s3",hasty).get("pick.fixture.next")=="fix" and not judge(m,"s3",hasty)["crit.calm"],"QU9 s3: changing the fixture because the dots rise fails")
	# The fishbone is drawn from the player's own entries, right or wrong.
	var empty: Dictionary=Module.charts(m,"s3",{"state":Reg.new_state(m.registers.fish)},"en")[0]
	check(empty.kind=="fish" and empty.bones.size()==4 and empty.bones.all(func(b): return b.causes.is_empty()) and empty.effect=="The lid does not fit","QU9 s3: an empty table draws the bare bones")
	var mine: Dictionary=Module.charts(m,"s3",{"state":{"cells":{"blade.bone":"material","batch.bone":"material","batch.have":"seen","gauge.bone":"measure","gauge.have":"guess","glue.have":"told"},"order":[]}},"es")[0]
	check(mine.bones[0].causes.map(func(x): return [x.label,x.state])==[["Hoja",-1],["Lote",0]] and mine.bones[3].causes.map(func(x): return [x.label,x.state])==[["Calibre",2]] and mine.bones[1].causes.is_empty() and mine.states==["Visto","De oídas","Solo una suposición"],"QU9 s3: the player's causes hang where the player put them "+str(mine.bones))
	# f1: number times price, from the sheet.
	var f1: Dictionary=right_cells(m,"f1")
	var bill: Array=RegEx.create_from_string("(\\d+) [^$]*\\$(\\d+) each").search_all(Module.scenario(m,"f1").sheet[0].en).map(func(hit): return [int(hit.get_string(1)),int(hit.get_string(2))])
	check(bill==[[18,3],[6,12],[2,80]] and [f1["label.money"],f1["corner.money"],f1["seal.money"]]==[54.0,72.0,160.0] and bill.reduce(func(sum,x): return sum+x[0],0)==26,"QU9 f1: the bar of 26 taken apart "+str(bill))
	check(near(shares([160,72,54]),[f1["seal.cum"]+0.55,f1["corner.cum"]+0.55,f1["label.cum"]+0.6],0.1),"QU9 f1: running shares "+str(shares([160,72,54])))
	for sid in ["s1","f1"]: slips(m,sid)
	finish(m,file,p,{"s3":right_cells(m,"s3").merged(plan)})

## A chart that cannot be drawn is refused when the module is loaded.
func refused() -> void:
	for change in [{"kind":"pie"},{"value":"nothing"},{"x":""},{"line":"nothing"},{"lines":[{"name":"Limit","at":"nothing"}]},{"value":[1,2],"labels":["one"]},{"along":"count"}]:
		var m: Dictionary=Module.load_file(Module.DIR+"da1-pareto-analysis.json").module.duplicate(true)
		m.scenarios[0].task.charts[0].merge(change,true)
		check(Module.module_issue(m)!="","a chart with %s is refused" % change)
	for change in [{"effect":""},{"value":"next2"},{"status":"next"},{"title":""}]:
		var m: Dictionary=Module.load_file(Module.DIR+"qu9-pareto-fishbone-scatter.json").module.duplicate(true)
		m.scenarios[2].task.charts[0].merge(change,true)
		check(Module.module_issue(m).contains("fish"),"a fishbone with %s is refused" % change)
	var marks: Array=PageChart.scale_marks(44.0,56.0)
	check(marks.size()>=3 and marks[0]<=44.0 and marks[-1]>=56.0,"the scale covers every value "+str(marks))

## The chart above the table follows what the player types.
func on_screen() -> void:
	root.size=Vector2i(844,390)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.launch_business(1)
	for i in 4: await process_frame
	var d=Player.open(game,"da3-control-limits-run-rules")
	d.find_child("scenario_s1",true,false).pressed.emit()
	for i in 4: await process_frame
	var plots: Array=d.find_children("*","Control",true,false).filter(func(c): return c.get_script()==PageChart)
	check(plots.size()==1,"the chart stands on the page (%d)" % plots.size())
	if plots.size()==1:
		check(plots[0].short_name("Hora 12",11,30.0)=="12" and plots[0].short_name("Hora 12",11,300.0)=="Hora 12","a name that does not fit under the chart becomes its number")
		check(plots[0].data.lines.is_empty(),"no limits before the player has worked them out")
		var field=d.find_child("item_ucl",true,false)
		field.text="53"
		field.text_changed.emit("53")
		await process_frame
		check(plots[0].data.lines.size()==1 and plots[0].data.lines[0].at==53.0 and plots[0].data.marks[6].out,"the player's own limit appears in the chart")
	d.queue_free()
	await fishbone(game)
	game.queue_free()
	for i in 6: await process_frame

## The fishbone on a phone, in a full and in a small window, in both languages: a cause moves to the bone the player picks, and every word stays inside
## the drawing and clear of the other words, also when all causes hang on one bone.
func fishbone(game) -> void:
	for window in [Vector2i(844,390),Vector2i(1440,900),Vector2i(800,600)]:
		for locale in ["en","es"]:
			root.size=window
			L.select_locale(locale)
			for i in 4: await process_frame
			preload("res://game/sim/lesson_place.gd").drop("module/qu9-pareto-fishbone-scatter") # a lesson opens where it stopped (#1689); each round here starts again
			var d=Player.open(game,"qu9-pareto-fishbone-scatter")
			d.find_child("scenario_s3",true,false).pressed.emit()
			for i in 6: await process_frame
			var fish=d.find_children("*","Control",true,false).filter(func(c): return c.get_script()==PageChart)[0]
			check(fish.words*UiTheme.window_scale(window)>=(11.0 if window.x<1440 else 12.5),"QU9 %s %s: the words are large enough to read (%d)" % [window,locale,fish.words])
			var table=d.find_child("Register",true,false)
			table.enter("blade","bone","machine")
			check(fish.data.bones[1].causes.size()==1 and fish.data.bones[1].causes[0].state==-1,"QU9: a cause hangs on the diagram as soon as it has a bone, still unjudged")
			for spread in [["material","machine","method","measure"],["method"]]:
				for i in table.spec.rows.size():
					table.enter(table.spec.rows[i].id,"bone",spread[i%spread.size()])
					table.enter(table.spec.rows[i].id,"have",["seen","told","guess"][i%3])
				for i in 4: await process_frame
				var at: Dictionary=fish.fish_places()
				var whole:=Rect2(Vector2.ZERO,fish.size)
				var words: Array=[at.head]
				var hung: int=0
				for bone in at.bones:
					words.append(bone.name)
					for cause in bone.causes:
						words.append(cause.box.grow_individual(0,-1,0,-1))
						hung+=1
						check((cause.box.end.y<=at.spine+1.0) if bone.tip.y<at.spine else (cause.box.position.y>=at.spine-1.0),"QU9 %s %s: '%s' stays on its side of the spine" % [window,locale,cause.say])
						check(fish.text_width(cause.say)<=cause.box.size.x-fish.words*1.4,"QU9 %s %s: '%s' is whole" % [window,locale,cause.say])
				check(hung==6 and words.all(func(box): return whole.encloses(box)),"QU9 %s %s: the whole fish is inside its drawing" % [window,locale])
				for i in words.size(): for j in i: check(not words[i].intersects(words[j]),"QU9 %s %s: words %d and %d stand clear" % [window,locale,i,j])
			d.queue_free()
			for i in 3: await process_frame
	L.select_locale("en")
