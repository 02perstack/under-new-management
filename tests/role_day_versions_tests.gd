extends "res://tests/test_case.gd"
## Epic #1490, the rules without the screen: numbered versions of a day (#1547), sound reasoning apart from luck (#1566) and results
## that arrive later (#1558).

const RoleDay=preload("res://game/sim/role_day.gd")
const LATER="sales_representative"

var measured: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://harness/role-day-sets.json"))

func picks_of(text: String) -> Array:
	return Array(text.split("")).map(func(pick): return int(pick))

func won(day: Dictionary) -> bool:
	return day.goals.all(func(goal): return goal.met)

func versions(id: String, role: Dictionary) -> void:
	var best: Array=role.play_best.map(func(pick): return int(pick))
	var values: Dictionary={}
	for number in range(RoleDay.VERSIONS+1):
		var drawn: Dictionary=RoleDay.varied(RoleDay.entry_for(id),number).play.drawn
		values[JSON.stringify(drawn)]=true
		for fact in role.play.vary: check(drawn[fact.id]>=int(fact.from) and drawn[fact.id]<=int(fact.to) and (drawn[fact.id]-int(fact.from))%int(fact.step)==0,"%s version %d keeps %s within its limits: %s" % [id,number,fact.id,drawn])
	check(values.size()>=RoleDay.VERSIONS-1,"%s: the versions differ from each other: %d" % [id,values.size()])
	var written: Dictionary=RoleDay.varied(RoleDay.entry_for(id),0)
	written.play.erase("drawn")
	check(written==RoleDay.entry_for(id),id+": number 0 is the day as written")
	var first: Dictionary=RoleDay.play(id,best,false,{},3)
	check(JSON.stringify(first)==JSON.stringify(RoleDay.play(id,best,false,{},3)),id+": the same number and choices are the same day")
	check(range(1,RoleDay.VERSIONS+1).any(func(number): return RoleDay.play(id,best,false,{},number).counts!=first.counts),id+": another number is another day")
	for number in range(1,RoleDay.VERSIONS+1):
		var wins: Array=measured[id].versions[str(number)]
		check(not wins.is_empty() and won(RoleDay.play(id,picks_of(wins[0]),number%2==1,{},number)),"%s version %d can be won as measured" % [id,number])
		var open: Dictionary=RoleDay.play(id,[],number%2==1,{},number)
		check(open.valid and not open.prompt.contains("{"),"%s version %d fills its first page" % [id,number])

func refused(why: String, change: Callable, says: String, id: String) -> void:
	var role: Dictionary=RoleDay.entry_for(id)
	change.call(role)
	var bad: Array=RoleDay.problems(id,role)
	check(bad.any(func(line): return line.contains(says)),"%s is refused: %s" % [why,bad])

func limits() -> void:
	var id: String="maintenance_manager"
	var wear=func(role): return role.play.vary.filter(func(fact): return str(fact.at[1])=="wear")[0]
	refused("a place that does not exist",func(role): wear.call(role).at=["setup","wear","9"],"a number in the setup",id)
	refused("a fact outside the setup and the events",func(role): wear.call(role).at=["length"],"a number in the setup",id)
	refused("limits without the day as written",func(role): wear.call(role).from=int(wear.call(role).to)-int(wear.call(role).step),"leave out the day as written",id)
	refused("no step",func(role): wear.call(role).step=0,"leave out the day as written",id)
	refused("a service that is no longer due",func(role): wear.call(role).from=5,"whether a service is due",id)
	refused("a text that names the number",func(role): role.moments[0].prompt.en+=" It reads %d." % int(RoleDay.varied(RoleDay.entry_for(id),0).play.drawn[wear.call(role).id]),"is written as",id)
	refused("an event past a decision",func(role): role.play.vary=[{"id":"stop_at","at":["events",0,"at"],"from":90,"to":100,"step":5}],"past a decision",id)

func later() -> void:
	var role: Dictionary=RoleDay.roles()[LATER]
	var best: Array=role.play_best.map(func(pick): return int(pick))
	var fact: String=role.play_goals.filter(func(goal): return goal.has("later"))[0].fact
	var lines: Array=role.play_also.filter(func(line): return line.fact==fact)
	check(lines.size()==2,"both ends of the result have a line")
	for spanish in [false,true]:
		var day: Dictionary=RoleDay.play(LATER,best,spanish)
		var line: String=RoleDay.text(lines[0],spanish)
		check(day.debrief.contains(line) and day.later==line and not day.debrief_now.contains(line),"the line waits for the next visit: "+day.later)
		check(not "\n".join(day.log).contains(line) and day.goals.filter(func(goal): return not goal.later.is_empty()).size()==1,"nothing else of the day tells it")
	refused("a hidden danger",func(entry): entry.play_goals[0].fact="unexposed"; entry.play_goals[0].later={"en":"Later.","es":"Luego."},"would withhold a danger",LATER)
	refused("a result a later decision needs",func(entry): entry.play_goals[0].fact="extra_open"; entry.play_goals[0].later={"en":"Later.","es":"Luego."},"which a decision depends on",LATER)
	refused("a reason in one language",func(entry): entry.play_goals[0].later={"en":"Later."},"why",LATER)

## Sound and lucky, sound and unlucky, poor and lucky: the checks see the choices, the goals see the day.
func reasoning() -> void:
	var with_reasons: Array=RoleDay.roles().keys().filter(func(id): return RoleDay.roles()[id].has("play_reasons"))
	check(not with_reasons.is_empty(),"a day has checks of its reasoning")
	for id in with_reasons:
		var role: Dictionary=RoleDay.roles()[id]
		var seen: Dictionary={}
		for example in role.play_examples:
			var picks: Array=example.picks.map(func(pick): return int(pick))
			var day: Dictionary=RoleDay.play(id,picks,false,{},int(example.version))
			seen[[day.reasons.all(func(reason): return reason.met),won(day)]]=true
			check(won(day)==("".join(picks.map(func(pick): return str(pick))) in measured[id].versions[str(int(example.version))]),"the example ends as measured: "+str(example.picks))
		check(seen.has([false,true]) and seen.has([true,false]),"%s shows a lucky win and its opposite: %s" % [id,seen])
		var best: Dictionary=RoleDay.play(id,role.play_best.map(func(pick): return int(pick)))
		check(best.reasons.all(func(reason): return reason.met) and won(best),id+": the best course is sound and wins the day as written")
		check(role.play_reasons.all(func(reason): return RoleDay.sound(reason,role.play_best)),id+": a check needs the choices alone, before the day is played")
	refused("a reason every choice shows",func(entry): entry.play_reasons[0].options=range(entry.moments[int(entry.play_reasons[0].moment)].options.size()),"names no real choice",with_reasons[0])
	refused("an example of a version that does not exist",func(entry): entry.play_examples[0].version=99,"example is incomplete",with_reasons[0])

func run() -> void:
	var with_versions: Array=RoleDay.roles().keys().filter(func(id): return RoleDay.versions(RoleDay.roles()[id])>0)
	check(with_versions.size()>=2,"days with versions: "+str(with_versions))
	for id in with_versions: versions(id,RoleDay.roles()[id])
	check(RoleDay.versions(RoleDay.roles().team_leader)==0 and not RoleDay.varied(RoleDay.entry_for("team_leader"),4).play.has("drawn"),"a day without the block stays as it is, whatever the number")
	limits()
	later()
	reasoning()
	if failures.is_empty(): print("PASS: role day versions %d checks: numbered versions, reasoning apart from luck, results that arrive later." % checks)
	else: print("FAIL: %d of %d role day version checks failed." % [failures.size(),checks])
	quit(int(not failures.is_empty()))
