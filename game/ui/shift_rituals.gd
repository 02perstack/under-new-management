extends "res://game/ui/desk_page.gd"
## #108 and #110: the two shift rituals as desk pages. SHIFT HUDDLE (huddle.gd) shares today's real board
## items with chosen crew for a chosen time: those people leave the floor for the minutes (the simulator
## loses the work), clarity comes only from items actually shared, and each item becomes one owned action.
## SHIFT HANDOVER (handover.gd) is the checklist: the outgoing lead ticks which live facts to write down,
## the incoming lead takes over, and an omitted fact is found late (or by inspecting it) while a written
## machine fault is answered at takeover. Opened from the Daily management page, the People desk, and
## automatically when a new shift starts with a handover waiting. Pages are built once per click.

const Huddle=preload("res://game/sim/huddle.gd")
const Handover=preload("res://game/sim/handover.gd")

const MINUTE_STEPS=[3,5,10,15,30]
const SUPPORTS={"interpreter":"an interpreter","demonstration":"a demonstration at the machine","translated_materials":"notes in their own language"}
const BRIEFING_REASONS={
	"all_participants_need_responses":"Choose at least one item and one person.",
	"choose_current_action_items":"The board changed. Choose the items again.",
	"individual_support_required":"Someone has no support yet. Arrange what each person asked for.",
	"clarify_before_proceeding":"Someone cannot say the action back yet. Give them the support they asked for, then ask again.",
	"allow_time_for_teach_back":"That is too short for everyone to say it back. Choose a longer time or share fewer items.",
	"briefing_already_recorded":"This briefing is already recorded.",
}

var shared: Array=[]            ## huddle: board keys to tell the crew
var attend: Array=[]            ## huddle: worker indices
var owners: Dictionary={}       ## huddle: board key -> worker index
var minutes: int=5
var listen: bool=true
var supports: Dictionary={}     ## briefing: worker index -> the support the player arranged
var written: Array=[]           ## handover: fact keys to write
var author: int=-1
var incoming: int=-1
var drafted_for: int=0

func present() -> Array:
	return range(model().s.workers.size()).filter(func(i): return not model().s.workers[i].has("departed") and model().within_worker_calendar(model().s.workers[i]))

func fresh_draft() -> void:
	if drafted_for==model().get_instance_id(): return
	drafted_for=model().get_instance_id()
	shared=[]
	owners={}
	attend=present().slice(0,3)
	minutes=5
	listen=true
	supports={}
	written=[]
	author=-1
	incoming=-1

## The order or machine a board item is about, as the player knows it (stored as "job:5" or "station:2").
func ref_name(ref: String) -> String:
	var index: int=ref.get_slice(":",1).to_int()
	if ref.begins_with("job:"): return L.f("Order %02d",[index+1])
	if ref.begins_with("station:") and index<model().s.stations.size(): return L.dynamic(model().station_name(model().s.stations[index]))
	return L.dynamic(ref)

func toggle(list: Array, value) -> void:
	if value in list: list.erase(value)
	else: list.append(value)

func back() -> void:
	link(L.t("Daily management"),func(): main.finance_surface.show_daily())
	link(L.t("People desk"),func(): main.people_surface.open_desk())
	link(L.t("Close"),func(): main.report_panel.hide())

# ---------------------------------------------------------------- huddle (#108)

## SHIFT HUDDLE. shift_rituals.gd:show_huddle
func show_huddle(note: String="") -> void:
	fresh_draft()
	begin("SHIFT HUDDLE","huddle")
	var today: Dictionary=Huddle.board(model())
	var all: Array=today.items+today.info
	shared=shared.filter(func(k): return Huddle.keys(today).has(k))
	var need: int=Huddle.needed_minutes(shared.size(),listen)
	var lines: Array=[L.f("SHIFT HUDDLE · minute %d",[int(today.minute)])]
	if not note.is_empty(): lines.append(L.dynamic(note))
	lines.append(L.t("Everyone in the huddle is off the floor for its minutes. Only items you share stick; time to listen is what makes people raise problems."))
	lines.append(L.t("TODAY'S BOARD"))
	if all.is_empty(): lines.append(L.t("  Nothing on the floor needs a huddle today."))
	for item in all:
		var picked: bool=item.key in shared
		lines.append("  "+("[x] " if picked else "[ ] ")+L.dynamic(item.condition))
	lines.append(L.f("%d item(s) and %s need at least %d minutes. Chosen: %d minutes with %d people = %d person-minutes off the floor.",
		[shared.size(),L.t("listening") if listen else L.t("no listening"),need,minutes,attend.size(),minutes*attend.size()]))
	var records: Array=model().s.get(Huddle.KEY,{}).get("records",[])
	if not records.is_empty(): lines.append(L.t("HUDDLES HELD"))
	for rec in records:
		lines.append("  "+L.f("Huddle %d · minute %d · %d min × %d people = %d person-minutes · %d item(s) · %d wasted person-minutes",
			[int(rec.id),int(rec.minute),int(rec.minutes),rec.participants.size(),int(rec.person_minutes),rec.shared.size(),Huddle.wasted_person_minutes(rec)]))
	for item in all:
		link(L.f("Share: %s",[L.dynamic(item.condition)]),func():
			toggle(shared,item.key)
			show_huddle())
	for item in today.items:
		var chosen: int=int(owners.get(item.key,-1))
		link(L.f("Owner of %s: %s",[ref_name(str(item.ref)),worker_name(chosen) if chosen>=0 else L.f("%s (board default)",[item.owner])]),func():
			var crew: Array=[-1]+present()
			owners[item.key]=crew[(crew.find(chosen)+1)%crew.size()]
			show_huddle())
	people_and_time_links(show_huddle)
	link(L.t("Time to listen: on") if listen else L.t("Time to listen: off"),func():
		listen=not listen
		show_huddle())
	link(L.t("Hold the huddle"),func():
		var picked: Dictionary={}
		for key in owners:
			if key in shared: picked[key]=owners[key]
		var result: Dictionary=Huddle.hold(model(),attend.duplicate(),shared.duplicate(),minutes,listen,picked)
		main.answer("" if result.ok else str(result.text),result.text)
		main.refresh()
		show_huddle(result.text))
	link(L.t("Before the shift"),func(): main.preparation_page.open())
	main.report_navigation_link("Say thank you",show_huddle,func(): preload("res://game/ui/recognition_ui.gd").open(main))
	main.report_navigation_link("The crew's own standards",show_huddle,func(): preload("res://game/ui/standards_ui.gd").open(main))
	link(L.t("Brief a team with several first languages"),show_briefing)
	if not model().s.get("business",{}).get("daily_actions",[]).is_empty(): link(L.t("Review owned actions"),main.finance_surface.show_actions)
	back()
	finish(lines)

func people_and_time_links(reopen: Callable) -> void:
	for index in present():
		link(L.f("%s: %s",[worker_name(index),L.t("attends") if index in attend else L.t("stays on the floor")]),func():
			toggle(attend,index)
			reopen.call())
	link(L.f("Duration: %d minutes",[minutes]),func():
		minutes=MINUTE_STEPS[(MINUTE_STEPS.find(minutes)+1)%MINUTE_STEPS.size()]
		reopen.call())

# ---------------------------------------------------------------- briefing in several first languages (#543)

## The support a colleague asks for in this exercise. It follows the place in the crew list, never a name or a look.
func asked_support(index: int) -> String:
	return Huddle.ACCESS_METHODS[index%Huddle.ACCESS_METHODS.size()]

## What a colleague says back about an action: the action itself once they were briefed the way they asked, else nothing yet.
func teach_back(index: int, action: String) -> String:
	return action if supports.get(index,"")==asked_support(index) else ""

## BRIEFING IN SEVERAL LANGUAGES. shift_rituals.gd:show_briefing
func show_briefing(note: String="") -> void:
	fresh_draft()
	begin("BRIEFING IN SEVERAL LANGUAGES","huddle")
	var today: Array=Huddle.board(model()).items
	var told: Array=today.filter(func(item): return item.key in shared)
	var need: int=Huddle.needed_minutes(told.size(),true)+attend.size()*told.size()
	var lines: Array=[L.f("BRIEFING IN SEVERAL LANGUAGES · minute %d",[int(model().s.minute)])]
	if not note.is_empty(): lines.append(note)
	lines.append(L.t("The crew in this exercise share no first language. Ask each person which support works for them, then let them say the action back in their own way."))
	lines.append(L.t("Saying it back shows the message arrived. It does not qualify anyone to repair or restart a machine."))
	lines.append(L.f("What people have said back stays with them: each works a little faster for the next %d batches. An ordinary huddle does that for %d, and only when it shares two items or more.",[Huddle.SAID_BACK_BATCHES,Huddle.EFFECT_BATCHES]))
	lines.append(L.t("TODAY'S BOARD"))
	if today.is_empty(): lines.append(L.t("  Nothing on the floor needs a huddle today."))
	for item in today:
		lines.append("  "+("[x] " if item.key in shared else "[ ] ")+L.dynamic(item.condition))
		lines.append("      "+L.f("Action: %s",[L.dynamic(item.action)]))
	lines.append(L.t("THE TEAM"))
	for index in attend:
		lines.append("  "+L.f("%s asks for %s.",[worker_name(index),L.t(SUPPORTS[asked_support(index)])]))
		for item in told:
			var said: String=teach_back(index,item.action)
			lines.append("      "+(L.t("Cannot say the action back yet.") if said.is_empty() else L.f("Says back: %s",[L.dynamic(said)])))
	lines.append(L.f("%d item(s) with %d people need at least %d minutes, one of them per person and item to say it back. Chosen: %d minutes.",[told.size(),attend.size(),need,minutes]))
	var held: Array=model().s.get(Huddle.KEY,{}).get("records",[]).filter(func(rec): return rec.has("access"))
	if not held.is_empty(): lines.append(L.t("BRIEFINGS HELD"))
	for rec in held:
		lines.append("  "+L.f("Huddle %d · minute %d · %d min · %s",[int(rec.id),int(rec.minute),int(rec.minutes),
			", ".join(rec.access.map(func(entry): return "%s: %s" % [worker_name(int(entry.worker)),L.t(SUPPORTS[entry.method])]))]))
	for item in today:
		link(L.f("Share: %s",[L.dynamic(item.condition)]),func():
			toggle(shared,item.key)
			show_briefing())
	for index in attend:
		var given: String=supports.get(index,"")
		link(L.f("Support for %s: %s (change)",[worker_name(index),L.t(SUPPORTS.get(given,"none yet"))]),func():
			supports[index]=Huddle.ACCESS_METHODS[(Huddle.ACCESS_METHODS.find(given)+1)%Huddle.ACCESS_METHODS.size()]
			show_briefing())
	people_and_time_links(show_briefing)
	link(L.t("Hold the briefing"),func():
		var responses: Array=attend.map(func(index):
			var said: Dictionary={}
			for item in told: said[item.key]=teach_back(index,item.action)
			return {"worker":index,"method":supports.get(index,""),"answers":said})
		var result: Dictionary=Huddle.accessible_hold(model(),attend.duplicate(),told.map(func(item): return item.key),minutes,responses)
		var said: String=L.dynamic(str(result.text)) if result.has("text") else L.t(BRIEFING_REASONS.get(result.reason,result.reason))
		main.answer("" if result.ok else said,said)
		main.refresh()
		show_briefing(said))
	link(L.t("Shift huddle"),show_huddle)
	back()
	finish(lines)

# ---------------------------------------------------------------- handover (#110)

func pending() -> Dictionary:
	var rows: Array=Handover.records(model())
	return rows[rows.size()-1] if not rows.is_empty() and not rows[rows.size()-1].has("ack") else {}

## SHIFT HANDOVER. shift_rituals.gd:show_handover
func show_handover(note: String="") -> void:
	fresh_draft()
	begin("SHIFT HANDOVER","handover")
	var lines: Array=[L.f("SHIFT HANDOVER · shift %d · minute %d",[int(model().s.get("business",{}).get("shift",1)),int(model().s.minute)])]
	if not note.is_empty(): lines.append(L.dynamic(note))
	lines.append(L.t("Nothing written here changes the floor: machines, stock and safety stops stay exactly as they are. What is left out is found late, or when you inspect it."))
	var open: Dictionary=pending()
	if not model().s.has("business"):
		lines.append(L.t("Handover belongs to a running business."))
	elif not open.is_empty(): takeover_page(open,lines)
	else: write_page(lines)
	var rows: Array=Handover.records(model())
	if not rows.is_empty() and rows[rows.size()-1].has("ack"): review_lines(rows[rows.size()-1],lines)
	back()
	finish(lines)

func write_page(lines: Array) -> void:
	var rows: Array=Handover.facts(model())
	var crew: Array=range(model().s.workers.size()).filter(func(i): return not model().s.workers[i].has("departed"))
	if author<0 and not crew.is_empty(): author=crew[crew.size()-1]
	written=written.filter(func(k): return rows.any(func(r): return r.key==k))
	lines.append(L.t("CHECKLIST · tick what you will write down"))
	if rows.is_empty(): lines.append(L.t("  No faults, stops, deliveries or open actions to hand over."))
	for row in rows: lines.append("  "+("[x] " if row.key in written else "[ ] ")+L.dynamic(row.text)+" · "+L.f("due minute %d",[int(row.due)]))
	for row in rows:
		link(L.f("Write: %s",[L.dynamic(row.text)]),func():
			toggle(written,row.key)
			show_handover())
	link(L.f("Outgoing lead: %s",[worker_name(author)]),func():
		author=crew[(crew.find(author)+1)%crew.size()]
		show_handover())
	link(L.t("Write the handover"),func():
		var result: Dictionary=Handover.create(model(),author,written.duplicate())
		main.answer("" if result.ok else str(result.text),result.text)
		main.refresh()
		show_handover(result.text))

func takeover_page(open: Dictionary,lines: Array) -> void:
	var omitted: Array=Handover.omitted(open)
	lines.append(L.f("Handover %d by %s is waiting: %d of %d facts written, %d left out.",[int(open.id),worker_name(int(open.author)),open.written.size(),open.facts.size(),omitted.size()]))
	for fact in open.facts: lines.append("  "+(L.t("written") if fact.key in open.written else L.t("NOT written"))+" · "+L.dynamic(fact.text))
	var crew: Array=present().filter(func(i): return i!=int(open.author))
	if not incoming in crew: incoming=crew[0] if not crew.is_empty() else -1
	for fact in open.facts:
		if fact.key in omitted:
			link(L.f("Add to handover: %s",[L.dynamic(fact.text)]),func():
				var result: Dictionary=Handover.amend(model(),int(open.id),fact.key)
				main.answer("" if result.ok else str(result.text),result.text)
				show_handover(result.text))
	if crew.size()>1: link(L.f("Incoming lead: %s",[worker_name(incoming)]),func():
		incoming=crew[(crew.find(incoming)+1)%crew.size()]
		show_handover())
	link(L.f("Take over as %s",[worker_name(incoming)]),func():
		var result: Dictionary=Handover.take_over(model(),int(open.id),incoming)
		main.answer("" if result.ok else str(result.text),result.text)
		main.refresh()
		show_handover(result.text))

func review_lines(rec: Dictionary,lines: Array) -> void:
	lines.append(L.f("HANDOVER %d · taken over by %s at minute %d",[int(rec.id),worker_name(int(rec.ack.by)),int(rec.ack.minute)]))
	var minute: int=int(model().s.minute)
	for row in Handover.problems(model(),int(rec.id)):
		var answer: String=" · "+L.f("answered at minute %d: %s",[int(row.response.minute),L.dynamic(str(row.response.text))]) if not row.response.is_empty() else ""
		lines.append("  "+L.dynamic(row.line)+answer)
		if not row.written and not Handover.known(rec,row.key,minute):
			link(L.f("Inspect now: %s",[L.dynamic(row.text)]),func():
				var result: Dictionary=Handover.inspect(model(),int(rec.id),row.key)
				Handover.advance(model())
				main.answer("" if result.ok else str(result.text),result.text)
				main.refresh()
				show_handover(result.text))
