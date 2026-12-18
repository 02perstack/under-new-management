extends RefCounted
## #447: what a machine's task asks of a body. The player records four demands, tries a design change
## against a projected exposure over the coming shifts, and then makes it or picks another.

const Ergo=preload("res://game/sim/safety_ergonomics.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Ergonomics"

const SHIFTS=20
const CHECKPOINTS=[1,5,10,20]
## A shift here is 220 minutes, so three hours is the most one task can take.
const HOURS=[1,2,3]
## The values offered for each demand, one per band.
const VALUES={"reach_cm":[25,40,55,75],"force_kg":[3,8,15,25],"reps_hour":[60,200,450,800],"carry_m":[3,8,15,25]}
const NAMES={"reach_cm":"Reach: %d cm from the body","force_kg":"Force: %d kg to lift or push","reps_hour":"Repetition: %d times an hour","carry_m":"Carry: %d m each trip"}

var machine: int=0
var change: int=0
var hours: int=1
var draft: Dictionary={"reach_cm":2,"force_kg":2,"reps_hour":1,"carry_m":2}

func build(ui, lines: Array) -> void:
	var model=ui.model()
	var s: Dictionary=model.s
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t("A game model for comparing designs, not an ergonomic assessment method. Bands, scores, exposure and costs are teaching values. Nothing here is bought, and the machines do not run differently: every result on this tab is a projection."))
	lines.append(L.t("At a real workplace: watch one task with the person who does it. Measure the reach, weigh the load, count the cycles and pace the carry. Change the worst one first, then ask them whether it helped."))
	if s.stations.is_empty():
		lines.append(L.t("This floor needs a machine before a task can be described."))
		return
	machine=machine%s.stations.size()
	var at: String=L.dynamic(model.station_name(s.stations[machine]))
	ui.link(L.f("Machine: %s (change)",at),func():
		machine+=1
		ui.result=[]
		ui.open())
	var row: Dictionary=Ergo.task(model,machine)
	if row.is_empty():
		lines.append("")
		lines.append(L.f("DESCRIBE THE TASK AT %s · set each demand to what you would see there, then record it.",at))
		for demand in Ergo.DEMANDS:
			ui.link(L.f("%s (change)",L.f(NAMES[demand],VALUES[demand][draft[demand]])),func():
				draft[demand]=(int(draft[demand])+1)%4
				ui.open())
		ui.link(L.t("Record this task"),func():
			var task: Dictionary={}
			for demand in Ergo.DEMANDS: task[demand]=VALUES[demand][draft[demand]]
			var message: String=Ergo.describe(model,machine,task)
			ui.say(message,Ergo.task(model,machine).is_empty()))
		return
	var minutes: int=HOURS[hours%HOURS.size()]*60
	var now: Dictionary=Ergo.with_changes(row,row.changes)
	lines.append("")
	lines.append(L.f("THE TASK AT %s · demand score %d of 12",[at,Ergo.score(now)]))
	for demand in Ergo.DEMANDS:
		lines.append("  "+L.f("%s · band %d of 3",[L.f(NAMES[demand],int(now[demand])),Ergo.band(demand,int(now[demand]))]))
	lines.append("  "+L.f("Changes made: %s",L.t("none") if row.changes.is_empty() else ", ".join(row.changes.map(func(c): return L.t(Ergo.CHANGES[c].title)))))
	if "rotation" in row.changes: lines.append("  "+L.t("Rotation is on: this person does the task half the time. The task is as hard as before, and someone else does the other half."))
	ui.link(L.f("Time at this task: %d h a shift (change)",minutes/60),func():
		hours+=1
		ui.open())
	var options: Array=Ergo.options(model,machine,minutes)
	if options.is_empty():
		lines.append(L.t("Every design change here has been made. Watch the task again with the person who does it."))
	else:
		lines.append("")
		lines.append(L.t("CHANGES YOU COULD MAKE"))
		for option in options:
			lines.append("  "+L.f("%s · estimated cost %s · score after %d · saves %s points a shift",[L.t(option.title),model.dollars(option.cost),option.score,points(option.saved)]))
		change=change%options.size()
		var key: String=options[change].change
		var series: Array=Ergo.exposure_series(model,machine,SHIFTS,minutes,[key])
		lines.append("")
		lines.append(L.f("EXPOSURE OVER TIME · projection, %d h a shift. Points are the demand score times the hours at the task.",minutes/60))
		var top: int=maxi(1,int(series.back().current))
		for shift in CHECKPOINTS:
			var point: Dictionary=series[shift-1]
			lines.append("  "+L.f("After %d shifts, as it is:  %s %s",[shift,bar(point.current,top),points(point.current)]))
			lines.append("  "+L.f("After %d shifts, with the change:  %s %s",[shift,bar(point.proposed,top),points(point.proposed)]))
		ui.link(L.f("Try: %s (change)",L.t(Ergo.CHANGES[key].title)),func():
			change+=1
			ui.open())
		ui.link(L.f("Make this change: %s",L.t(Ergo.CHANGES[key].title)),func(): make(ui,key,minutes))
	ui.link(L.t("Describe this task again (clears its changes)"),func():
		s[Ergo.KEY].tasks.erase(str(machine))
		ui.say("Describe the task again.",false))

## Makes the change and says what it did to the projection; one that missed says what to look at instead.
func make(ui, key: String, minutes: int) -> void:
	var model=ui.model()
	var row: Dictionary=Ergo.task(model,machine)
	var before: int=Ergo.per_shift(row,row.changes,minutes)
	var message: String=Ergo.apply(model,machine,key)
	var after: int=Ergo.per_shift(row,row.changes,minutes)
	var extra: Array=[L.f("Projected over %d shifts: %s points before this change, %s after.",[SHIFTS,points(before*SHIFTS),points(after*SHIFTS)])]
	if after==before:
		var now: Dictionary=Ergo.with_changes(row,row.changes)
		var worst: String=Ergo.DEMANDS[0]
		for demand in Ergo.DEMANDS:
			if Ergo.band(demand,int(now[demand]))>Ergo.band(worst,int(now[worst])): worst=demand
		if Ergo.score(now)==0: extra.append(L.t("That changed nothing: every demand of this task was already in the lowest band. Measure before you spend."))
		else: extra.append(L.f("That changed nothing: it does not touch what makes this task hard. The worst demand is still this: %s. Measure first, then pick the change that moves it.",L.f(NAMES[worst],int(now[worst]))))
	ui.say(message,false,extra)

func points(tenths: int) -> String:
	return "%d%s%d" % [tenths/10,L.decimal_mark(),tenths%10]

func bar(value: int, top: int) -> String:
	return "█".repeat(value*20/top)+"░".repeat(20-value*20/top)
