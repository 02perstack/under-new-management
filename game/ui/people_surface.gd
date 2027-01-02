extends "res://game/ui/desk_page.gd"
## The delegation, site cases, labour planning, sign-off windows, floor walks,
## manual handling and equipment profiles in the game, on the PEOPLE DESK clipboard (crew panel
## "People desk", Game menu id 15, machine drawer "Handling check"). Every page is report text plus
## focusable link buttons, so it works by mouse and by keyboard (Tab / arrows, Enter). Pages are built
## once per click; nothing here runs per frame.
##
##   PX-043 PX-044 HC-05  DELEGATION: a holder, a different qualified backup and a spending limit per role,
##                  edited on the page; the acting person (holder, else backup) acts within the role's scope
##                  and limit; an absence can be simulated; the owner can override a lead's decision; every
##                  attempt is in the audit trail with who, when, authority and what changed.
##   HF-29          SITE CASES: script an absence, breakdown, supplier delay or quality hold owned by a
##                  role; follow fired → escalated → responded → resumed → verified; verify; compare two.
##   PX-042 MF-037 PX-046  ROSTER BOARD: next-shift coverage gaps with their minutes, causes and eligible
##                  replacements; a standard or surge labour plan inside qualified coverage and hours with
##                  the overtime and training-gap consequences; sign-off windows booked with conflicts.
##   PX-049         FLOOR WALK: walk to a machine and see the observation, the operator's explanation and any
##                  concern tied to an operating choice; relationship notes from earlier walks.
##   PX-008         CREW ADVICE: each worker speaks in their own voice about a real observation, skill gap or
##                  production event; the evidence opens from the advice.
##   HF-13 HF-15 HF-16 HF-17  HANDLING AND EQUIPMENT at the selected machine: manual tasks against a site
##                  profile, lift trucks and the crane against the route and the bay, journey time with
##                  turns, crossings and waits, clearance conflicts, re-route or pause, and the buy / lease /
##                  dock slot / route comparison with capacity, labour and cash; equipment units retained.
##   HC-05 HC-20    OVERNIGHT HANDOVER (morning report): who led, cash, stock, unfinished orders and who holds
##                  them, lead actions and owner overrides with reasons, cases waiting for follow-up, what each
##                  person is doing now, fatigue and the safety controls in force.
##   HC-21          SITE CASES shows the imported case's brief above its scripted disruptions.

const PayUi=preload("res://game/ui/pay_ui.gd")
const RecognitionUi=preload("res://game/ui/recognition_ui.gd")
const StandardsUi=preload("res://game/ui/standards_ui.gd")
const SkillsMatrix=preload("res://game/sim/skills_matrix.gd")
const Goals=preload("res://game/planner/scenario_planner.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const CapacityPlan=preload("res://game/sim/capacity_plan.gd")
const People=preload("res://game/sim/people.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Handling=preload("res://game/sim/handling.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const CraneZones=preload("res://game/sim/crane_zones.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const FloorPainter=preload("res://game/render/floor_painter.gd")

const LIMITS=[0,250,500,1500,5000]
const ROLE_ACTIONS={"dock":["purchase"],"floor":["service","stop_work","overtime"],"quality":["quality_hold"],"gm":["purchase","stop_work","quality_hold"]}
const ABSENCE_MINUTES=60
const OVERRIDE_REASONS=["Checked on the floor: safe to continue","A customer promise is at risk","The hold is no longer needed"]
const MAX_REPORT_ORDERS=12
const CASE_LEAD=5
## Labour demand next shift, in minutes per person on the crew qualified for the role: a standard shift
## and a surge. A role nobody on this site is qualified for has no demand (the site does not staff it).
const DEMANDS=[{"name":"Standard shift","operators":110,"handlers":60,"quality":40,"maintenance":60,"supervisors":30},
	{"name":"Surge","operators":260,"handlers":90,"quality":60,"maintenance":90,"supervisors":40}]
## Manual tasks at a machine. The two bracket totes weigh the same; the second is repeated from the floor with a twist.
const TASKS=[
	{"name":"Panel box (light, awkward)","mass_kg":9.0,"size_cm":[110,80,15],"height_cm":75,"reach_cm":25,"lift_cm":50,"per_minute":0.5,"grip":"fair","carry_m":4,"floor":"smooth"},
	{"name":"Bracket tote","mass_kg":11.0,"size_cm":[40,30,25],"height_cm":70,"reach_cm":20,"lift_cm":30,"per_minute":0.2,"grip":"good","carry_m":3,"floor":"smooth"},
	{"name":"Bracket tote from the floor, repeated","mass_kg":11.0,"size_cm":[40,30,25],"height_cm":10,"reach_cm":20,"lift_cm":65,"asymmetry_deg":60,"per_minute":6.0,"long_duration":true,"grip":"good","carry_m":3,"floor":"smooth"},
	{"name":"Fixture plate (two-person)","mass_kg":40.0,"size_cm":[60,60,5],"team":true,"grip":"fair"},
]
## Unit loads delivered from the dock to the machine. The two pallets weigh the same.
const LOADS=[
	{"name":"Sheet stock pallet","kg":900,"length_mm":1200,"width_mm":1000,"entry":"all"},
	{"name":"Long panel crate","kg":900,"length_mm":1900,"width_mm":2300,"load_centre_mm":1300,"entry":"ends"},
]
const TRUCKS=["counterbalance_2t5","reach_1t6","pallet_truck_2t"]
const BAY_LIFTS=[0.0,3.0,5.5]
const VOICES=["direct","careful","upbeat"]

var drafts: Dictionary={}       ## role -> {holder, backup, limit}: the delegation editor
var criteria: Dictionary={}     ## process -> 1 required, 2 desirable: the hiring page
var hired: Dictionary={}        ## {model, name, before}: the last reviewed hire, for its consequences
var refusal: String=""          ## why the last hire did not happen, shown on the page
var demand: int=0
var handling_profile: String="standard"
var handling_aid: String=""
var bay_lift: int=0
var station: int=-1             ## handling page machine
var audit_role: String=""
var override_reason: int=0
var visit_origin: Vector2i=Vector2i(-1,-1)
var visit_model
var visit_serial: int=0

func begin(title: String, name: String) -> void:
	main.people_panel.hide()
	super(title,name)

func desk_title() -> String:
	return "PEOPLE DESK"

func back_links() -> void:
	if page!="desk": link(L.t("People desk"),open_desk).set_meta("way_back",true)
	link(L.t("Back to crew"),func():
		main.report_panel.hide()
		main.hud_panels.open_people())

func role_title(role: String) -> String:
	return L.t(Delegation.ROLES[role].title)

func shift() -> int:
	return int(model().s.get("business",{}).get("shift",1))

# ---------------------------------------------------------------- desk index

## PEOPLE DESK. people_surface.gd:open_desk
func open_desk() -> void:
	begin("PEOPLE DESK","desk")
	var state: Dictionary=model().s.get(Delegation.KEY,{})
	var roles: int=state.get("roles",{}).size()
	var open_cases: int=state.get("cases",[]).filter(func(record): return record.state!="verified").size()
	var gaps: Array=People.next_shift_coverage(model())
	main.session_panels.desk_snapshot([[L.t("Crew"),present_crew().size(),false],
		[L.t("Delegation"),"%d / %d"%[roles,Delegation.ROLE_ORDER.size()],false],
		[L.t("Site cases"),open_cases,open_cases>0],[L.t("Gaps next shift"),gaps.size(),gaps.size()>0]])
	var lines: Array=[L.f("PEOPLE DESK · shift %d · minute %d · %d people",[shift(),int(model().s.minute),present_crew().size()])]
	heading("Who works here")
	if model().s.has("business"): link(L.t("Hiring"),show_hiring)
	link(L.t("Skills matrix"),show_skills)
	link(L.t("Culture"),func():
		var culture=load("res://game/ui/culture_page.gd").new(main)
		culture.back=open_desk
		culture.open())
	link(L.t(PayUi.LINK),func(): PayUi.show(main,open_desk))
	heading("This shift")
	link(L.t("Roster board"),show_roster)
	link(L.t("Before the shift"),func(): main.preparation_page.open())
	link(L.t("Shift huddle"),func(): main.shift_rituals.show_huddle())
	main.report_navigation_link("Say thank you",open_desk,func(): RecognitionUi.open(main))
	main.report_navigation_link("The crew's own standards",open_desk,func(): StandardsUi.open(main))
	preload("res://game/ui/spoke_up_ui.gd").offer(main,open_desk)
	link(L.t("Crew advice"),show_advice)
	link(L.t("Floor walk"),func(): show_walk())
	link(L.t("Shift handover"),func(): main.shift_rituals.show_handover())
	link(L.t("Overnight handover"),show_overnight)
	link(L.t("Weekly review"),func(): preload("res://game/ui/weekly_review_ui.gd").open(main))
	heading("Who decides")
	link(L.t("Delegation"),func(): show_delegation())
	link(L.t("Site cases"),show_cases)
	link(L.t("Monthly capacity"),show_capacity)
	link(L.t("Handling and equipment"),func(): show_handling(main.selected_station))
	link(L.t("Back to crew"),func():
		main.report_panel.hide()
		main.hud_panels.open_people())
	finish(lines)

func present_crew() -> Array:
	var crew: Array=[]
	for index in model().s.workers.size():
		if not model().s.workers[index].has("departed"): crew.append(index)
	return crew

# ---------------------------------------------------------------- hiring (#1287)

func qualified_counts() -> Dictionary:
	var counts: Dictionary={}
	for kind in model().workplace_stages():
		counts[int(kind)]=model().s.workers.filter(func(worker): return not worker.has("departed") and kind in worker.skills).size()
	return counts

func skill_list(skills: Array) -> String:
	if skills.is_empty(): return L.t("none")
	return ", ".join(skills.map(func(kind): return L.t(model().TYPES[int(kind)])))

func chosen(level: int) -> Array:
	return criteria.keys().filter(func(kind): return criteria[kind]==level and kind in model().workplace_stages())

## The candidates stay numbered until hired, so the comparison rests on the stated skills alone.
## people_surface.gd:show_hiring
func show_hiring() -> void:
	begin("HIRING","hiring")
	var lines: Array=[L.f("HIRING · shift %d · cash %s · one hire costs %s",[shift(),L.money(int(model().s.cash)),L.money(People.hire_cost(model()))])]
	var talk: int=People.Neighbours.hire_change(model())
	if talk!=0:
		lines.append(L.f("The neighbours are friendly, so a hire costs %s less." if talk<0 else "The neighbours are upset, so a hire costs %s more.",L.money(absi(talk))))
		link(L.t("The neighbours"),func(): main.operations_desk.crisis.show_neighbours())
	var counts: Dictionary=qualified_counts()
	if not refusal.is_empty(): lines.append(L.f("NOT HIRED · %s",L.dynamic(refusal)))
	refusal=""
	hiring_result(lines,counts)
	lines.append(L.t("PEOPLE QUALIFIED NOW"))
	for kind in counts: lines.append("  %s: %d" % [L.t(model().TYPES[kind]),counts[kind]])
	var required: Array=chosen(1)
	var desirable: Array=chosen(2)
	lines.append(L.f("Required: %s",skill_list(required)))
	lines.append(L.f("Desirable: %s",skill_list(desirable)))
	for kind in counts:
		var key: int=kind
		link(L.f(["I need %s","%s is required. Make it a bonus","%s is a bonus. Leave it out"][criteria.get(key,0)],L.t(model().TYPES[key])),func():
			criteria[key]=(int(criteria.get(key,0))+1)%3
			show_hiring())
	var review: Dictionary=People.recruitment_review(model(),required,desirable)
	if review.has("error"):
		lines.append(L.t("Say what you need first: press one of the buttons below."))
		review=People.recruitment_review(model(),counts.keys())
	lines.append("")
	lines.append(L.t("CANDIDATES"))
	for row in review.rows:
		var number: int=int(row.candidate)+1
		var line: String=L.f("Candidate %d · can do: %s",[number,skill_list(row.skills)])
		if not required.is_empty():
			line+=" · "+(L.t("meets every required skill") if row.required_met else L.f("lacks required: %s",skill_list(row.missing)))
			if not desirable.is_empty(): line+=" · "+L.f("desirable %d of %d",[row.desirable_met.size(),desirable.size()])
		var index: int=row.candidate
		lines.append("  "+line+"\n    "+L.t(People.CANDIDATES[index].note)) # G-083: what they say about their work; name and face stay out of the comparison (#543)
		link(L.f("Hire candidate %d",number),func(): act(hire_candidate(index),show_hiring))
	back_links()
	finish(lines)

func hire_candidate(index: int) -> String:
	var before: Dictionary=qualified_counts()
	var workers: int=model().s.workers.size()
	var message: String=People.hire_reviewed(model(),chosen(1),chosen(2),index)
	if model().s.workers.size()>workers: hired={"model":model(),"name":model().s.workers.back().name,"before":before}
	else: refusal=message
	return message

## What the hire changed, and what training still has to close.
func hiring_result(lines: Array, counts: Dictionary) -> void:
	if hired.get("model")!=model(): return
	var found: Array=model().s.workers.filter(func(worker): return worker.name==hired.name)
	if found.is_empty(): return
	var portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
	portrait.name="NewHire"
	portrait.present(found[0])
	main.session_panels.briefing.add_child(portrait)
	main.session_panels.briefing.show()
	lines.append(L.f("Meet %s. %s.",[hired.name,L.t(found[0].note)]))
	lines.append(L.f("HIRED %s · people qualified, before → now",hired.name))
	for kind in counts: lines.append("  %s %d → %d" % [L.t(model().TYPES[kind]),int(hired.before.get(kind,0)),counts[kind]])
	var missed: Array=chosen(2).filter(func(kind): return kind not in found[0].skills)
	if not missed.is_empty():
		lines.append(L.f("Training gap: %s cannot yet do %s. Close it with supervised practice from Crew.",[hired.name,skill_list(missed)]))
	var thin: Array=counts.keys().filter(func(kind): return counts[kind]<2)
	if not thin.is_empty():
		lines.append(L.f("Fewer than two people qualified: %s. One absence can stop that work.",skill_list(thin)))
	lines.append("")

# ---------------------------------------------------------------- delegation (PX-043, PX-044, HC-05)

func qualified_people(role: String) -> Array:
	return present_crew().filter(func(index): return Delegation.qualified(model(),role,index))

func draft(role: String) -> Dictionary:
	var entry: Dictionary=model().s.get(Delegation.KEY,{}).get("roles",{}).get(role,{})
	if not drafts.has(role) or drafts[role].get("model")!=model().get_instance_id():
		var people: Array=qualified_people(role)
		if not entry.is_empty(): drafts[role]={"holder":int(entry.holder),"backup":int(entry.backup),"limit":int(entry.limit)}
		else: drafts[role]={"holder":people[0] if people.size()>0 else -1,"backup":people[1] if people.size()>1 else -1,"limit":LIMITS[2]}
		drafts[role].model=model().get_instance_id()
	return drafts[role]

## The next qualified person after `current`, skipping `avoid`.
func next_person(role: String, current: int, avoid: int) -> int:
	var people: Array=qualified_people(role).filter(func(index): return index!=avoid)
	if people.is_empty(): return current
	var at: int=people.find(current)
	return people[(at+1)%people.size()]

func acting_text(role: String) -> String:
	var who: Dictionary=Delegation.acting(model(),role)
	if who.is_empty(): return L.t("nobody available")
	return L.f("%s (%s)",[worker_name(int(who.index)),L.dynamic(str(who.authority))])

## A recorded id in words: Spanish has its own entry, English drops the underscores.
func plain(id: String) -> String:
	return L.t(id).replace("_"," ")

func action_label(role: String, action: String) -> Dictionary:
	var target: int=-1
	var minutes: int=0
	var text: String=""
	match action:
		"purchase":
			target=0
			text=L.f("%s: order %s",[role_title(role),L.t(model().MATERIALS[0])])
		"service":
			target=action_station()
			if target<0: return {}
			text=L.f("%s: service %s",[role_title(role),L.dynamic(model().station_name(model().s.stations[target]))])
		"stop_work":
			target=action_station()
			if target<0: return {}
			var on: bool=model().s.stations[target].get("stop_work",false)
			text=L.f("%s: clear stop-work at %s",[role_title(role),L.dynamic(model().station_name(model().s.stations[target]))]) if on else L.f("%s: stop work at %s",[role_title(role),L.dynamic(model().station_name(model().s.stations[target]))])
		"overtime":
			var crew: Array=present_crew()
			if crew.is_empty(): return {}
			target=crew.back()
			minutes=30
			text=L.f("%s: approve 30m overtime for %s",[role_title(role),worker_name(target)])
		"quality_hold":
			text=L.f("%s: release the Assembly hold",role_title(role)) if model().s.get("quality_hold",false) else L.f("%s: hold Assembly release",role_title(role))
	return {"text":text,"target":target,"minutes":minutes}

func action_station() -> int:
	if main.selected_station>=0 and main.selected_station<model().s.stations.size(): return main.selected_station
	return 0 if not model().s.stations.is_empty() else -1

## DELEGATION. people_surface.gd:show_delegation
func show_delegation() -> void:
	begin("DELEGATION","delegation")
	var lines: Array=[L.f("DELEGATION · shift %d · minute %d",[shift(),int(model().s.minute)])]
	var roles: Dictionary=model().s.get(Delegation.KEY,{}).get("roles",{})
	link(L.t("Organisation chart"),func():
		var chart=load("res://game/ui/organisation_page.gd").new(main)
		chart.back=show_delegation
		chart.open())
	link(L.t("Succession plan"),func():
		var plan=load("res://game/ui/succession_page.gd").new(main)
		plan.back=show_delegation
		plan.open())
	link(L.t("Operating rules"),func():
		var rules=load("res://game/ui/operating_rules_page.gd").new(main)
		rules.back=show_delegation
		rules.open())
	for role in Delegation.ROLE_ORDER:
		var entry: Dictionary=roles.get(role,{})
		var scope: String=", ".join(Delegation.ROLES[role].scope.map(func(action): return plain(action)))
		if entry.is_empty():
			lines.append(L.f("%s · unassigned · scope: %s",[role_title(role),scope]))
		else:
			lines.append(L.f("%s · holder %s · backup %s · limit %s, %s left · acting now: %s · scope: %s",[role_title(role),worker_name(int(entry.holder)),
				worker_name(int(entry.backup)),L.money(int(entry.limit)),L.money(Delegation.remaining(model(),role)),acting_text(role),scope]))
		var edit: Dictionary=draft(role)
		var key: String=role
		lines.append(L.f("  Draft: %s, backup %s, limit %s",[worker_name(int(edit.holder)),worker_name(int(edit.backup)),L.money(int(edit.limit))]))
		link(L.f("%s holder: change to %s",[role_title(role),worker_name(next_person(role,int(edit.holder),int(edit.backup)))]),func():
			draft(key).holder=next_person(key,int(draft(key).holder),int(draft(key).backup))
			show_delegation())
		link(L.f("%s backup: change to %s",[role_title(role),worker_name(next_person(role,int(edit.backup),int(edit.holder)))]),func():
			draft(key).backup=next_person(key,int(draft(key).backup),int(draft(key).holder))
			show_delegation())
		var next_limit: int=LIMITS[(LIMITS.find(int(edit.limit))+1)%LIMITS.size()] if int(edit.limit) in LIMITS else LIMITS[0]
		link(L.f("%s limit: change to %s",[role_title(role),L.money(next_limit)]),func():
			draft(key).limit=next_limit
			show_delegation())
		link(L.f("Appoint %s",role_title(role)),func():
			var chosen: Dictionary=draft(key)
			act(Delegation.appoint(model(),key,int(chosen.holder),int(chosen.backup),int(chosen.limit)),show_delegation))
		if entry.is_empty(): continue
		for action in ROLE_ACTIONS[role]:
			var label: Dictionary=action_label(role,action)
			if label.is_empty(): continue
			var chosen_action: String=action
			link(label.text,func(): act(Delegation.act(model(),key,chosen_action,int(label.target),int(label.minutes)).text,show_delegation))
		var holder: int=int(entry.holder)
		if Delegation.present(model(),holder):
			link(L.f("Simulate %s's absence (%dm)",[worker_name(holder),ABSENCE_MINUTES]),func(): act(simulate_absence(holder),show_delegation))
	var overrides: Array=override_options()
	if not overrides.is_empty():
		lines.append("")
		lines.append(L.t("OWNER OVERRIDE"))
		lines.append("  "+L.f("Reason recorded with an override: %s",L.t(OVERRIDE_REASONS[override_reason])))
		link(L.f("Change override reason to: %s",L.t(OVERRIDE_REASONS[(override_reason+1)%OVERRIDE_REASONS.size()])),func():
			override_reason=(override_reason+1)%OVERRIDE_REASONS.size()
			show_delegation())
	for option in overrides:
		lines.append("  "+option.line)
		var chosen: Dictionary=option
		link(option.label,func(): act(override(chosen),show_delegation))
	lines.append("")
	lines.append(L.t("AUDIT TRAIL (latest)"))
	var entries: Array=model().s.get(Delegation.KEY,{}).get("audit",[])
	for entry in entries.slice(maxi(0,entries.size()-6)): lines.append("  "+audit_line(entry))
	if entries.is_empty(): lines.append(L.t("  No delegated actions yet."))
	link(L.t("Full audit trail"),func(): show_audit())
	back_links()
	finish(lines)

## A planned absence window, as a scripted absence case fires it (incident_absences).
## people_surface.gd:simulate_absence
func simulate_absence(index: int) -> String:
	var worker: Dictionary=model().s.workers[index]
	var windows: Array=worker.get("incident_absences",[])
	windows.append([int(model().s.minute),int(model().s.minute)+ABSENCE_MINUTES])
	worker.incident_absences=windows
	var text: String="%s is away from minute %d to %d." % [worker.name,int(model().s.minute),int(model().s.minute)+ABSENCE_MINUTES]
	model().log_event(text)
	return text

func audit_line(entry: Dictionary) -> String:
	var result: String=L.t("done") if entry.result=="done" else L.f("refused: %s",L.dynamic(str(entry.reason)))
	var note: String=" · "+L.dynamic(str(entry.reason)) if entry.result=="done" and not str(entry.reason).is_empty() else ""
	return L.f("#%d · shift %d · minute %d · %s (%s) · %s %s · %s → %s · %s",[int(entry.id),int(entry.shift),int(entry.minute),L.dynamic(str(entry.actor)),
		L.dynamic(str(entry.authority)),plain(str(entry.action)),L.dynamic(str(entry.target)),L.dynamic(str(entry.before)) if not str(entry.before).is_empty() else "—",
		L.dynamic(str(entry.after)) if not str(entry.after).is_empty() else "—",result])+note

## AUDIT TRAIL. people_surface.gd:show_audit
func show_audit(role: String=audit_role) -> void:
	audit_role=role
	begin("AUDIT TRAIL","audit")
	var entries: Array=model().s.get(Delegation.KEY,{}).get("audit",[]).filter(func(entry): return role.is_empty() or entry.role==role)
	var lines: Array=[L.f("AUDIT TRAIL · %s · %d record(s)",[role_title(role) if not role.is_empty() else L.t("every role"),entries.size()])]
	for entry in entries: lines.append(audit_line(entry))
	var order: Array=[""]+Delegation.ROLE_ORDER
	var next: String=order[(order.find(role)+1)%order.size()]
	link(L.f("Show %s",role_title(next) if not next.is_empty() else L.t("every role")),func(): show_audit(next))
	link(L.t("Delegation"),func(): show_delegation())
	back_links()
	finish(lines)

## Decisions a lead took this shift that the owner can reverse: stop-work holds and the Assembly hold.
func override_options() -> Array:
	var options: Array=[]
	var entries: Array=model().s.get(Delegation.KEY,{}).get("audit",[])
	for index in model().s.stations.size():
		if not model().s.stations[index].get("stop_work",false): continue
		var name: String=model().station_name(model().s.stations[index])
		var by: Dictionary=last_done(entries,"stop_work",name)
		if by.is_empty(): continue
		options.append({"action":"stop_work","target":index,"role":by.role,"decision":int(by.id),
			"line":L.f("%s stopped work at %s (#%d, %s)",[L.dynamic(str(by.actor)),L.dynamic(name),int(by.id),role_title(by.role)]),
			"label":L.f("Owner override: clear stop-work at %s",L.dynamic(name))})
	if model().s.get("quality_hold",false):
		var by: Dictionary=last_done(entries,"quality_hold","Assembly release")
		if not by.is_empty():
			options.append({"action":"quality_hold","target":-1,"role":by.role,"decision":int(by.id),
				"line":L.f("%s holds Assembly release (#%d, %s)",[L.dynamic(str(by.actor)),int(by.id),role_title(by.role)]),
				"label":L.t("Owner override: release the Assembly hold")})
	return options

func last_done(entries: Array, action: String, target: String) -> Dictionary:
	for position in range(entries.size()-1,-1,-1):
		var entry: Dictionary=entries[position]
		if entry.action==action and entry.target==target and entry.result=="done" and int(entry.actor_index)>=0: return entry
	return {}

## The accountable owner reverses a lead's decision; the reversal is audited against the role it overrides.
## people_surface.gd:override
func override(option: Dictionary) -> String:
	var outcome: Dictionary=Delegation.perform(model(),option.action,int(option.target),0,"Owner")
	if not outcome.ok: return outcome.text
	Delegation.audit(model(),{"role":option.role,"actor":"Owner","actor_index":-1,"authority":"owner override","action":option.action,
		"target":Delegation.target_text(model(),option.action,int(option.target)),"before":outcome.before,"after":outcome.after,"amount":0,"result":"done",
		"reason":"overrides decision #%d: %s" % [int(option.decision),OVERRIDE_REASONS[override_reason]]})
	var text: String="Owner override of decision #%d: %s" % [int(option.decision),outcome.text]
	model().log_event(text)
	return text

# ---------------------------------------------------------------- site cases (HF-29)

func case_line(record: Dictionary) -> String:
	var subject: String=L.dynamic(Delegation.case_subject(model(),record).trim_prefix(" · "))
	var owner: String=role_title(record.owner)+("" if record.owner==record.original_owner else " "+L.f("(was %s)",role_title(record.original_owner)))
	var steps: String=" → ".join(record.sequence.map(func(entry): return L.f("%s %s (%s)",[L.t(entry.step),L.clock(int(entry.minute)),L.dynamic(str(entry.by))])))
	var line: String=L.f("%s · %s%s · minute %d · owner %s · %s",[record.id,L.t(record.kind),(" · "+subject) if not subject.is_empty() else "",int(record.minute),owner,L.t(record.state)])
	if not steps.is_empty(): line+=" · "+steps
	if record.has("resume_condition"): line+=" · "+L.f("resumed: %s",L.dynamic(str(record.resume_condition)))
	if record.has("note"): line+=" · "+L.f("verified: %s",L.dynamic(str(record.note)))
	return line

## SITE CASES. people_surface.gd:show_cases
func show_cases() -> void:
	begin("SITE CASES","cases")
	var cases: Array=model().s.get(Delegation.KEY,{}).get("cases",[])
	var lines: Array=[L.f("SITE CASES · minute %d · %d case(s)",[int(model().s.minute),cases.size()])]
	var brief: String=str(model().s.get("workplace",{}).get("brief",""))
	if not brief.is_empty():
		lines.append(L.t("CASE BRIEF"))
		lines.append(L.t(brief))   # the author's words; a translation pack may carry them
		lines.append("")
	var goal: Dictionary=Goals.goal_status(model())
	if not goal.is_empty(): lines.append(L.f("OBJECTIVE · %s · now %s · target %s · %s",[L.t(goal.label),L.num(goal.value),L.num(goal.target),L.t("met" if goal.met else "not met yet")]))
	var hints=model().s.get("workplace",{}).get("hints",[])
	if hints is Array:
		for hint in hints: lines.append(L.f("Hint: %s",L.t(str(hint))))
	var sources: Dictionary=model().s.get("workplace",{}).get("input_sources",{})
	if not sources.is_empty(): lines.append(L.f("ASSUMPTIONS · %s",", ".join(sources.keys().map(func(key): return L.f("%s: %s",[L.t(str(key).replace("_"," ")),L.t(str(sources[key]))])))))
	if not goal.is_empty() or (hints is Array and not hints.is_empty()) or not sources.is_empty(): lines.append("")
	for record in cases: lines.append(case_line(record))
	if cases.is_empty(): lines.append(L.t("No scripted cases. Script one below to rehearse a response."))
	var at: int=int(model().s.minute)+CASE_LEAD
	var machine: int=action_station()
	var crew: Array=present_crew()
	var specs: Array=[]
	if machine>=0: specs.append([{"kind":"breakdown","minute":at,"owner":"floor","station":machine},L.f("Script a breakdown at %s in %dm (floor lead)",[L.dynamic(model().station_name(model().s.stations[machine])),CASE_LEAD])])
	if not crew.is_empty(): specs.append([{"kind":"absence","minute":at,"owner":"floor","worker":crew.back(),"duration":60},L.f("Script %s's absence in %dm (floor lead)",[worker_name(crew.back()),CASE_LEAD])])
	if model().s.has("supply"): specs.append([{"kind":"supplier_delay","minute":at,"owner":"dock","duration":40},L.f("Script a supplier delay in %dm (dock lead)",CASE_LEAD)])
	specs.append([{"kind":"quality_hold","minute":at,"owner":"quality"},L.f("Script a quality hold in %dm (quality lead)",CASE_LEAD)])
	specs.append([{"kind":"absence" if not crew.is_empty() else "quality_hold","minute":at,"owner":"dock","worker":crew.front() if not crew.is_empty() else -1,"duration":30},
		L.f("Script %s's absence in %dm (dock lead, outside its recovery authority)",[worker_name(crew.front()) if not crew.is_empty() else "",CASE_LEAD])])
	for spec in specs:
		var chosen: Dictionary=spec[0]
		link(spec[1],func(): act(Delegation.script_case(model(),chosen),show_cases))
	for record in cases:
		if record.state!="resumed": continue
		var id: String=record.id
		var role: String=verifier(record)
		link(L.f("Verify %s as %s",[id,role_title(role)]),func(): act(Delegation.verify(model(),id,role,"Checked on the floor: work resumed safely."),show_cases))
	var done: Array=cases.filter(func(record): return record.has("fired_at"))
	if done.size()>=2:
		var compared: Dictionary=Delegation.compare(done[done.size()-2],done.back())
		lines.append("")
		lines.append(L.t("COMPARE THE LATEST TWO"))
		for row in compared.rows:
			lines.append(L.f("%s (%s, %s → %s): %s · response %s · resumed %s · escalated %s",[row.id,L.t(row.kind),role_title(row.owner),role_title(row.final_owner),
				" → ".join(row.sequence.map(func(step): return L.t(step))),L.f("%dm",int(row.response_minutes)) if int(row.response_minutes)>=0 else L.t("none"),
				L.f("%dm",int(row.resume_minutes)) if int(row.resume_minutes)>=0 else L.t("not yet"),L.t("yes") if row.escalated else L.t("no")]))
			lines.append("  "+L.f("Prevention: %s",L.t(row.prevention)))
	back_links()
	finish(lines)

## The role that verifies: the case owner when it has recovery authority, else the general manager.
func verifier(record: Dictionary) -> String:
	if record.kind in Delegation.ROLES[record.owner].recovery and not Delegation.acting(model(),record.owner).is_empty(): return record.owner
	return "gm"

# ---------------------------------------------------------------- roster board (PX-042, MF-037, PX-046)

const PEAK_NAMES={"overtime":"Overtime","temporary":"Temporary worker","decline":"Decline work"}

const IDEA_DEFAULT="Remove the cause of this delay"
const IDEA_DECLINE_REASON="Not a priority this shift"

func idea_line(idea: Dictionary) -> String:
	var head: String=L.f("%s proposes: %s",[idea.worker,L.dynamic(str(idea.text))])
	match str(idea.status):
		"proposed": return L.f("%s · after: %s · waiting for your answer",[head,idea.event.text])
		"trial": return L.f("%s · trial running, %dm protected",[head,Wellbeing.IDEA_MINUTES])
		"scheduled": return L.f("%s · scheduled for shift %d",[head,int(idea.start_shift)])
		"declined": return L.f("%s · declined: %s",[head,L.dynamic(str(idea.reason))])
	var result: Dictionary=Wellbeing.idea_result(model(),int(idea.id))
	return L.f("%s · measured: %s · credit to %s",[head,L.t(str(result.verdict)),result.worker])

func peak_line(option: Dictionary) -> String:
	if option.get("unavailable",false): return L.f("%s: not available",L.t(PEAK_NAMES[option.kind]))
	return L.f("%s: wage cost %s · %dm overtime · %dm short · %dm declined · %d tired",[L.t(PEAK_NAMES[option.kind]),L.money_cents(int(option.cost_cents)/100.0),int(option.overtime_minutes),int(option.short_minutes),int(option.declined_minutes),int(option.tired)])

func labour_demand() -> Dictionary:
	var row: Dictionary=DEMANDS[demand]
	var wanted: Dictionary={}
	for role in People.LABOUR_ROLES:
		var qualified: int=present_crew().filter(func(index): return People.covers(model(),index,role)).size()
		if qualified>0: wanted[role]=int(row[role])*qualified
	return wanted

## SKILLS MATRIX and MONTHLY CAPACITY (#119, #120). Read only; training is a suggestion.
func show_skills() -> void:
	begin("SKILLS MATRIX","skills")
	var data: Dictionary=SkillsMatrix.from_model(model())
	var kinds: Array=data.matrix.kinds
	var lines: Array=[L.f("SKILLS MATRIX · at least %d qualified per process (assumption)",[int(data.minimum)])]
	for name in data.matrix.workers:
		lines.append("  "+L.f("%s: %s",[name,", ".join(kinds.filter(func(kind): return data.matrix.cells[int(kind)][name]).map(func(kind): return L.t(model().TYPES[int(kind)])))]))
	for row in data.coverage:
		lines.append(L.dynamic("%s: %d qualified, %d present now%s" % [model().TYPES[row.kind],row.qualified.size(),row.present.size(),
			" · SINGLE POINT OF FAILURE" if row.single_point else ""]+(" · UNCOVERED NOW" if row.uncovered else "")))
	for row in data.scenarios:
		if not row.uncovered.is_empty(): lines.append(L.dynamic("If %s is away: %s uncovered" % [row.absent[0],", ".join(row.uncovered.map(func(kind): return model().TYPES[int(kind)]))]))
	for row in data.suggestions: lines.append(L.dynamic("Suggested, not applied: train %s in %s (%s)" % [row.worker,model().TYPES[row.kind],row.reason]))
	lines.append("")
	lines.append(L.t("STAFF A PROCESS NEXT SHIFT · only people the matrix lists as qualified can work overtime"))
	for row in data.coverage:
		if not (row.single_point or row.uncovered): continue
		for option in SkillsMatrix.staffing_options(model(),int(row.kind)):
			var kind: int=int(row.kind)
			var option_copy: Dictionary=option
			link(L.dynamic("%s: %s %s · $%d · %s" % [model().TYPES[kind],option.action,option.name,option.cost,
				"now" if option.delay_shifts==0 else "from shift +%d, half speed" % option.delay_shifts]),
				func(): act(SkillsMatrix.staff(model(),kind,option_copy.action,int(option_copy.worker),int(option_copy.minutes)),show_skills))
	back_links()
	finish(lines)
	var people: Array=data.matrix.workers.map(func(name): return {"name":name,"cells":kinds.map(func(kind): return data.matrix.cells[int(kind)][name])})
	main.session_panels.add_chart(null if people.is_empty() or kinds.is_empty() else PageChart.matrix(L.t("Who is qualified for what"),kinds.map(func(kind): return L.t(model().TYPES[int(kind)])),
		people,data.coverage.map(func(row): return row.qualified.size()),int(data.minimum)),L.t("There is nobody to show in a matrix yet."))

func show_capacity() -> void:
	begin("MONTHLY CAPACITY","capacity")
	var plan: Dictionary=CapacityPlan.from_model(model())
	var lines: Array=[L.f("MONTHLY CAPACITY · %d days from minute %d · open orders only",[CapacityPlan.MONTH_DAYS,int(model().s.minute)])]
	for row in plan.rows:
		lines.append(L.dynamic("%s: %dm required of %dm available · %d%% utilised · %s%s" % [model().TYPES[row.kind],row.required,row.available,roundi(minf(row.utilisation,9.99)*100),row.state,
			"" if row.wait<0.0 or row.wait==INF else " · est. queue wait %dm" % roundi(row.wait)]))
	for row in plan.warnings: lines.append(L.dynamic("! %s: %s" % [model().TYPES[row.kind],row.text]))
	lines.append(L.dynamic("Approximation: "+plan.approximation))
	lines.append("")
	lines.append(L.t("DEMAND PLAN · forecast, plan versus actual (orders per month)"))
	var months: Array=CapacityPlan.months(model())
	for index in months.size():
		var row: Dictionary=months[index]
		var text: String="Month %d: forecast %d + safety %d + backlog %d vs stock %d + capacity %d: short %d" % [index+1,row.forecast,row.safety,row.backlog_in,row.opening,row.capacity,row.shortage]
		if row.has("actual"): text+=L.f(" · actual %d (error %+d) · fulfilled %d · backlog %d",[row.actual,row.actual-row.forecast,row.fulfilled,row.backlog_out])
		lines.append(L.dynamic(text))
	var measured: Dictionary=CapacityPlan.errors(months)
	if not measured.errors.is_empty():
		lines.append(L.dynamic("Forecast error: mean absolute %.1f, mean signed %+.1f, tracking signal %+.1f%s. A zero mean error alone is not a good forecast." % [measured.mae,measured.bias,measured.tracking," · BIASED" if measured.biased else ""]))
	var open_month: bool=not months.is_empty() and not months.back().has("actual")
	if not open_month: link(L.t("Commit next month's plan"),func(): act(CapacityPlan.commit(model()),show_capacity))
	else:
		link(L.t("Close month: actual = open orders"),func(): act(CapacityPlan.close(model(),model().s.jobs.filter(func(job): return not OrderStatus.is_finished(job)).size()),show_capacity))
	back_links()
	finish(lines)

## ROSTER BOARD. people_surface.gd:show_roster
func show_roster() -> void:
	begin("ROSTER BOARD","roster")
	var window: Array=People.next_shift_window(model())
	var held: Dictionary=People.draft(model())
	if not held.is_empty(): demand=int(held.demand) # #1302: the draft is offered back as it was left, also after a load
	var lines: Array=[L.f("ROSTER BOARD · next shift minutes %d–%d",[int(window[0]),int(window[1])])]
	var panels=main.session_panels
	var table=GridContainer.new()
	table.name="ShiftCoverage"
	table.columns=3
	panels.briefing.add_child(table)
	panels.briefing.show()
	for title in ["Crew","Skills matrix","Next shift"]:
		panels.cell(table,L.t(title),"70405b","ffffff")
	for index in present_crew():
		var worker: Dictionary=model().s.workers[index]
		var fill="f4e8ef" if table.get_child_count()%2 else "fffaf2"
		var available=People.available_minutes(model(),worker,window)
		panels.cell(table,str(worker.name),fill,"402636")
		panels.cell(table," / ".join(worker.skills.map(func(kind): return L.t(model().TYPES[int(kind)]))),fill,"402636")
		panels.cell(table,"%d / %d min"%[available,int(window[1])-int(window[0])],"ffe0a6" if available<int(window[1])-int(window[0]) else "c0e7d3","253c45",true)
		var notes: Array=[]
		if People.onboarding(model(),worker): notes.append(L.t("onboarding"))
		if People.restriction_active(model(),worker): notes.append(L.f("restricted: no %s",", ".join(worker.restricted_duties.roles.map(func(role): return L.t(role)))))
		var overtime: int=People.overtime_minutes(worker,shift()+1)
		if overtime>0: notes.append(L.f("%dm overtime next shift",overtime))
		var booked=worker.get("sign_off_window",{})
		if booked is Dictionary and not booked.is_empty(): notes.append(L.f("sign-off %dm–%dm with %s",[int(booked.start),int(booked.end),worker_name(int(booked.assessor))]))
		for entry in worker.get("reserved_work",[]): notes.append(L.f("reserved %dm–%dm: %s",[int(entry.start),int(entry.end),L.dynamic(str(entry.reason))]))
		if not notes.is_empty(): lines.append(L.f("%s · %s · %d of %dm available next shift%s",[worker.name," / ".join(worker.skills.map(func(kind): return L.t(model().TYPES[int(kind)]))),
			People.available_minutes(model(),worker,window),int(window[1])-int(window[0])," · "+" · ".join(notes) if not notes.is_empty() else ""]))
		for entry in worker.get("sign_off_history",[]):
			lines.append("  "+L.f("%s sign-off %dm–%dm with %s: %s at minute %d (%s)",[L.t(model().TYPES[int(entry.kind)]),int(entry.start),int(entry.end),entry.assessor,
				L.t(entry.result),int(entry.minute),L.t("in the window") if entry.in_window else L.t("outside the window")]))
	lines.append("")
	lines.append(L.t("COVERAGE FORECAST"))
	var gaps: Array=People.next_shift_coverage(model())
	for gap in gaps:
		var names: Array=gap.eligible.map(func(entry): return L.f("%s (%s)",[entry.name,L.dynamic(entry.action)]))
		lines.append("  "+L.f("%s uncovered %dm–%dm · %s · eligible: %s",[L.t(gap.stage),int(gap.start),int(gap.end),
			"; ".join(gap.causes.map(func(cause): return L.dynamic(cause))) if not gap.causes.is_empty() else L.t("nobody qualified"),", ".join(names) if not names.is_empty() else L.t("none")]))
	if gaps.is_empty(): lines.append(L.t("  Every process has qualified cover through the next shift."))
	var plan: Dictionary=People.labour_plan(model(),labour_demand())
	lines.append("")
	lines.append(L.f("LABOUR PLAN · %s · shift %d · %s",[L.t(DEMANDS[demand].name),int(plan.shift),L.t("within qualified coverage") if plan.within_coverage else L.t("coverage gap")]))
	for row in plan.rows:
		lines.append("  "+L.f("%s: %dm needed · %dm regular · %dm overtime · %dm short · qualified %s",[L.t(row.role),int(row.needed),int(row.regular),int(row.overtime),int(row.gap),
			", ".join(row.qualified) if not row.qualified.is_empty() else L.t("nobody")]))
	for line in plan.consequences: lines.append("  ! "+L.dynamic(line))
	var peak: Dictionary=People.peak_options(model(),labour_demand())
	var crew: Array=present_crew()
	if not peak.has("error"):
		lines.append("")
		lines.append(L.t("PEAK · OVERTIME, A TEMPORARY WORKER OR DECLINING WORK"))
		for option in peak.options: lines.append("  "+peak_line(option))
	if not held.is_empty():
		lines.append("  "+L.f("DRAFT kept at minute %d · %s",[int(held.minute),L.t("STALE: availability changed since it was made") if held.stale else L.t("still current")]))
		if held.stale: link(L.t("Keep this draft again"),func(): People.keep_draft(model(),demand); show_roster())
		link(L.t("Discard the draft"),func(): People.discard_draft(model()); show_roster())
	link(L.f("Switch plan to: %s",L.t(DEMANDS[(demand+1)%DEMANDS.size()].name)),func():
		demand=(demand+1)%DEMANDS.size()
		People.keep_draft(model(),demand)
		show_roster())
	link(L.t("Apply this labour plan"),func(): act(People.apply_draft(model(),People.labour_plan(model(),labour_demand())),show_roster))
	if model().s.has("business") and crew.size()>1:
		link(L.t("Agree an adjusted work window"),func():
			var window_page=load("res://game/ui/adjustment_page.gd").new(main)
			window_page.back=show_roster
			window_page.open())
	if not peak.has("error"):
		for option in peak.options:
			if option.get("unavailable",false): continue
			var kind: String=option.kind
			link(L.f("Run the next shift on: %s",L.t(PEAK_NAMES[kind])),func(): act(People.choose_peak(model(),labour_demand(),kind),show_roster))
	if not crew.is_empty():
		var index: int=crew.back()
		if not People.restriction_active(model(),model().s.workers[index]):
			link(L.f("Restrict %s's duties: no handling for 2 shifts",worker_name(index)),func(): act(People.set_restricted(model(),index,["handlers"],2,"back strain"),show_roster))
	lines.append("")
	lines.append(L.t("IMPROVEMENT IDEAS"))
	var ideas: Array=model().s.get("improvements",[])
	for idea in ideas:
		lines.append("  "+idea_line(idea))
		var id: int=int(idea.id)
		match str(idea.status):
			"proposed":
				link(L.f("Fund %s's idea now",idea.worker),func(): act(Wellbeing.respond_idea(model(),id,"fund"),show_roster))
				link(L.f("Schedule %s's idea for next shift",idea.worker),func(): act(Wellbeing.respond_idea(model(),id,"schedule"),show_roster))
				link(L.f("Decline %s's idea",idea.worker),func(): act(Wellbeing.respond_idea(model(),id,"decline",IDEA_DECLINE_REASON),show_roster))
			"trial": link(L.f("Measure %s's trial",idea.worker),func(): act(Wellbeing.measure_idea(model(),id),show_roster))
	for source in Wellbeing.idea_sources(model()):
		var event: int=int(source.event)
		lines.append("  "+L.f("Recorded: %s",source.text))
		link(L.f("Ask %s for an idea",source.worker),func(): act(Wellbeing.raise_idea(model(),event,IDEA_DEFAULT),show_roster))
	if ideas.is_empty() and Wellbeing.idea_sources(model()).is_empty(): lines.append("  "+L.t("No recorded delay names a worker yet."))
	lines.append("")
	lines.append(L.t("SIGN-OFF WINDOWS"))
	var learners: int=0
	for index in crew:
		var worker: Dictionary=model().s.workers[index]
		if not worker.has("practice"): continue
		learners+=1
		var kind: int=int(worker.practice.kind)
		var start: int=maxi(int(model().s.minute)+int(worker.practice.get("remaining",0)),int(model().s.minute))
		lines.append("  "+L.f("%s learning %s · practice ends at minute %d",[worker.name,L.t(model().TYPES[kind]),start]))
		var booking=worker.get("sign_off_window",{})
		if Practice.ready(worker) and booking is Dictionary and not booking.is_empty() and not Practice.available(model(),worker):
			lines.append("  "+L.f("%s is busy: rebook the sign-off for when they are free",worker.name))
		elif Practice.ready(worker) and booking is Dictionary and not booking.is_empty():
			var learner_index: int=index
			var by: int=int(booking.assessor)
			link(L.f("Sign off %s with %s now",[worker.name,worker_name(by)]),func(): act(model().sign_off_worker(learner_index,by),show_roster))
		for assessor in crew:
			if assessor==index or kind not in model().s.workers[assessor].skills: continue
			var learner: int=index
			var chosen: int=assessor
			var when: int=start
			link(L.f("Book %s's %s sign-off with %s at %dm",[worker.name,L.t(model().TYPES[kind]),worker_name(assessor),when]),func():
				var booked: Dictionary=Practice.schedule_sign_off(model(),learner,chosen,when)
				act(booked.text,show_roster))
	if learners==0: lines.append(L.t("  Nobody is in supervised practice."))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- floor walk (PX-049)

## FLOOR WALK. people_surface.gd:show_walk
func show_walk(walked: Dictionary={}, at: int=-1) -> void:
	begin("FLOOR WALK","walk")
	var lines: Array=[L.f("FLOOR WALK · minute %d",int(model().s.minute))]
	lines.append(L.t("Observe from this desk or visit on the floor. Walking is optional and does not increase production."))
	if visit_model==model() and visit_origin!=Vector2i(-1,-1):
		link(L.t("Return to walk starting point"),return_from_visit)
	if not walked.is_empty():
		if int(walked.get("record_index",0))<0: lines.append(L.t(walked.text))
		lines.append(L.f("At %s:",L.dynamic(model().station_name(model().s.stations[at]))))
		for finding in walked.findings:
			lines.append("  "+L.f("[%s] %s · choice: %s",[L.t(finding.kind),L.dynamic(finding.text),L.t(finding.choice)]))
			if int(finding.order)>=0:
				var order: int=int(finding.order)
				var result: Dictionary=walked
				var station_index: int=at
				main.report_dialogs.report_navigation_link(L.f("Evidence · Order %02d",order+1),func(): show_walk(result,station_index),func(): main.report_dialogs.inspect_order(order))
		var operator: int=int(model().s.stations[at].busy)
		if walked.spoke_with and operator>=0:
			lines.append("  "+L.f("You spoke with %s. Morale %d.",[worker_name(operator),int(model().s.workers[operator].get("wellbeing",{}).get("morale",0))]))
	for index in model().s.stations.size():
		var chosen: int=index
		link(L.f("Walk to %s",L.dynamic(model().station_name(model().s.stations[index]))),func(): show_walk(People.floor_walk(model(),chosen),chosen))
		link(L.f("Visit %s on floor",L.dynamic(model().station_name(model().s.stations[index]))),func(): visit_station(chosen))
	lines.append("")
	lines.append(L.t("RELATIONSHIP NOTES"))
	var walks: Array=model().s.get("floor_walks",[])
	for walk_index in walks.size():
		var walk: Dictionary=walks[walk_index]
		if walk_index<walks.size()-6 and walk.get("follow_up",{}).get("status","closed")=="closed": continue
		lines.append("  "+L.f("Shift %d minute %d · %s · %s: %s",[int(walk.shift),int(walk.minute),L.dynamic(model().station_name(model().s.stations[int(walk.station)])),
			worker_name(int(walk.worker)) if int(walk.worker)>=0 else L.t("no operator"),L.dynamic(str(walk.text))]))
		var chosen_walk: int=walk_index
		if walk.has("follow_up"):
			var follow: Dictionary=walk.follow_up
			lines.append(L.f("Follow-up %d · %s · %s · review shift %d minute %d · %s",[walk_index+1,worker_name(int(follow.owner)),follow.action,int(follow.due_shift),int(follow.due_minute),L.t(follow.status)]))
			for review in follow.reviews:
				lines.append(L.f("Review shift %d minute %d: %s",[int(review.shift),int(review.minute),review.evidence]))
			if follow.status!="closed": link(L.f("Review follow-up %d",walk_index+1),func(): open_walk_response(chosen_walk,true))
		else:
			link(L.f("Record follow-up for visit %d",walk_index+1),func(): open_walk_response(chosen_walk,false))
	for index in present_crew():
		var visits: int=walks.filter(func(walk): return int(walk.worker)==index).size()
		var record: Dictionary=model().s.workers[index].get("wellbeing",{})
		if visits>0 or not record.is_empty():
			lines.append("  "+L.f("%s · spoken with %d time(s) · morale %d · fatigue %d%%",[worker_name(index),visits,int(record.get("morale",0)),int(record.get("fatigue",0))/10]))
	if walks.is_empty(): lines.append(L.t("  No walks yet. Walk to a machine to see what is happening there."))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- crew advice (PX-008)

## The voice a worker speaks in, fixed by their name so it stays recognisable across shifts.
static func voice(worker: Dictionary) -> String:
	var total: int=0
	for code in str(worker.name).to_utf8_buffer(): total+=code
	return VOICES[total%VOICES.size()]

## One piece of advice per person on the crew, each citing real evidence: an order waiting or late in their
## process (production event), a process only they can run or nobody present can run (skill gap), their
## machine's wear or their own fatigue (observation). people_surface.gd:advice
static func advice(source_model) -> Array:
	var rows: Array=[]
	var stages: Array=source_model.workplace_stages()
	for index in source_model.s.workers.size():
		var worker: Dictionary=source_model.s.workers[index]
		if worker.has("departed"): continue
		var row: Dictionary={"worker":index,"name":worker.name,"voice":voice(worker)}
		var waiting: Array=source_model.s.jobs.filter(func(job): return job.status=="Waiting" and int(job.stage) in worker.skills)
		var late: Array=source_model.s.jobs.filter(func(job): return job.status not in ["Delivered","Scheduled"] and not job.has("component_for") and int(job.due)<int(source_model.s.minute))
		var reworked: Array=source_model.s.jobs.filter(func(job): return job.get("reworked",false) and job.status!="Delivered")
		var alone: Array=stages.filter(func(kind): return int(kind) in worker.skills and source_model.s.workers.filter(func(other): return not other.has("departed") and int(kind) in other.skills).size()==1)
		var tired: bool=int(worker.get("wellbeing",{}).get("fatigue",0))>=Wellbeing.TIRED
		var machine: int=int(worker.get("station",-1))
		if not waiting.is_empty():
			var queued: int=waiting.size()
			row.merge({"kind":"production event","evidence":"order","id":int(waiting[0].id),"stage":int(waiting[0].stage),"count":queued})
		elif not late.is_empty():
			row.merge({"kind":"production event","evidence":"late","id":int(late[0].id),"due":int(late[0].due)})
		elif not reworked.is_empty() and 2 in worker.skills:
			row.merge({"kind":"production event","evidence":"rework","id":int(reworked[0].id)})
		elif not alone.is_empty():
			row.merge({"kind":"skill gap","evidence":"skill","stage":int(alone[0])})
		elif tired:
			row.merge({"kind":"observation","evidence":"fatigue","fatigue":int(worker.wellbeing.fatigue)/10})
		elif machine>=0 and machine<source_model.s.stations.size() and int(source_model.s.stations[machine].get("wear",0))>=source_model.SERVICE_INTERVAL:
			row.merge({"kind":"observation","evidence":"wear","station":machine,"wear":int(source_model.s.stations[machine].wear)})
		else:
			var gap: Array=source_model.training_gaps(worker)
			if gap.is_empty(): row.merge({"kind":"observation","evidence":"steady"})
			else: row.merge({"kind":"skill gap","evidence":"learn","stage":int(gap[0])})
		rows.append(row)
	return rows

## The advice in the worker's voice (localised). people_surface.gd:advice_text
func advice_text(row: Dictionary) -> String:
	var fact: String
	var ask: String
	match row.evidence:
		"order":
			fact=L.f("Order %02d is waiting for %s, with %d batch(es) queued for my process.",[int(row.id)+1,L.t(model().TYPES[int(row.stage)]),int(row.count)])
			ask=L.t("check who is free before releasing more")
		"late":
			fact=L.f("Order %02d was due at minute %d and is still open.",[int(row.id)+1,int(row.due)])
			ask=L.t("expedite it or warn the customer")
		"rework":
			fact=L.f("Order %02d needed rework after inspection.",int(row.id)+1)
			ask=L.t("look at its setup history before the next batch")
		"skill":
			fact=L.f("I'm the only one on the crew who can run %s.",L.t(model().TYPES[int(row.stage)]))
			ask=L.t("cross-train a second person")
		"learn":
			fact=L.f("I can't run %s yet, and that limits where you can put me.",L.t(model().TYPES[int(row.stage)]))
			ask=L.t("give me supervised practice when it's quiet")
		"fatigue":
			fact=L.f("I'm at %d%% fatigue and my batches are slowing down.",int(row.fatigue))
			ask=L.t("give me a break after this batch")
		"wear":
			fact=L.f("%s wear is %d; failures start at %d.",[L.dynamic(model().station_name(model().s.stations[int(row.station)])),int(row.wear),model().FAILURE_WEAR])
			ask=L.t("plan a service before it breaks")
		_:
			fact=L.t("Nothing in my area is queued, late or wearing out right now.")
			ask=L.t("keep the current plan")
	match row.voice:
		"direct": return L.f("%s: %s Do this: %s.",[row.name,fact,ask])
		"careful": return L.f("%s: I've been keeping an eye on this. %s If it were me, I'd %s.",[row.name,fact,ask])
	return L.f("%s: Good news, this one's fixable. %s Let's %s!",[row.name,fact,ask])

## CREW ADVICE. people_surface.gd:show_advice
func show_advice() -> void:
	begin("CREW ADVICE","advice")
	var lines: Array=[L.f("CREW ADVICE · minute %d",int(model().s.minute))]
	for row in advice(model()):
		lines.append(advice_text(row))
		lines.append("  "+L.f("Evidence: %s",L.t(row.kind)))
		var label: String=L.f("Evidence · %s",row.name)
		match row.evidence:
			"order","late","rework":
				var order: int=int(row.id)
				main.report_dialogs.report_navigation_link(L.f("Evidence · %s · Order %02d",[row.name,order+1]),show_advice,func(): main.report_dialogs.inspect_order(order))
			"wear":
				var machine: int=int(row.station)
				main.report_dialogs.report_navigation_link(L.f("Evidence · %s · %s",[row.name,L.dynamic(model().station_name(model().s.stations[machine]))]),show_advice,func(): main.hud_panels.focus_station(machine))
			_:
				var index: int=int(row.worker)
				main.report_dialogs.report_navigation_link(label,show_advice,func(): main.hud_panels.talk_to_worker(index))
	for node in main.report_links.get_children():
		if node is Button: node.focus_mode=Control.FOCUS_ALL
	back_links()
	finish(lines)

# ---------------------------------------------------------------- handling and equipment (HF-13, HF-15, HF-16, HF-17)

func tile_mm() -> int:
	return Vehicles.tile_cm(model())*10

## Free tiles across a tile, perpendicular to travel, the tile itself included (at most two either side).
func across(cell: Vector2i, horizontal: bool) -> Dictionary:
	var count: int=1
	var object: String="wall"
	for side in [-1,1]:
		for step in range(1,3):
			var probe: Vector2i=cell+(Vector2i(0,side*step) if horizontal else Vector2i(side*step,0))
			if model().blocked(probe):
				if step<=1 or object=="wall": object=blocker(probe)
				break
			count+=1
	return {"tiles":count,"object":object}

func blocker(cell: Vector2i) -> String:
	for index in model().s.stations.size():
		var row: Dictionary=model().s.stations[index]
		if Rect2i(model().cell_vec(row.cell),model().footprint_size(row)).has_point(cell): return model().station_name(row)
	return "wall"

## The route from the receiving dock to a machine's service point as straight segments with turns,
## clearance (the narrowest free width) and the object at that pinch. people_surface.gd:route_segments
func route_segments(index: int, closed: Vector2i=Vector2i(-1,-1)) -> Dictionary:
	var start: Vector2i=model().receiving_cell()
	var target: Vector2i=model().service_cell(index)
	var path: Array=model().path_between(start,target,closed,model().SafetyIncidents.restricted_tiles(model().s))
	var tiles: Array=[start]
	for step in path: tiles.append(model().cell_vec(step))
	var segments: Array=[]
	var pinch: Vector2i=Vector2i(-1,-1)
	var narrowest: int=1000000
	var service_points: Dictionary={}
	for other in model().s.stations.size():
		if other!=index: service_points[model().service_cell(other)]=true
	for position in range(1,tiles.size()):
		var direction: Vector2i=tiles[position]-tiles[position-1]
		var horizontal: bool=direction.y==0
		var width: Dictionary=across(tiles[position],horizontal)
		var clear: int=int(width.tiles)*tile_mm()
		if segments.is_empty() or segments.back().direction!=direction:
			segments.append({"id":"S%d" % (segments.size()+1),"direction":direction,"tiles":0,"length_m":0.0,"clear_mm":clear,"object":width.object,
				"turns":0 if segments.is_empty() else 1,"grade_percent":0.0,"crossing":false,"from":tiles[position-1]})
		var segment: Dictionary=segments.back()
		segment.tiles=int(segment.tiles)+1
		segment.length_m=float(segment.tiles)*float(tile_mm())/1000.0
		segment.to=tiles[position]
		if clear<int(segment.clear_mm):
			segment.clear_mm=clear
			segment.object=width.object
		if service_points.has(tiles[position]): segment.crossing=true
		if clear<narrowest:
			narrowest=clear
			pinch=tiles[position]
	return {"segments":segments,"reachable":not path.is_empty() or start==target,"pinch":pinch}

## People on the route now hold the segment they stand on for 45 s (a shared crossing).
func reservations(segments: Array) -> Array:
	var holds: Array=[]
	for worker in model().s.workers:
		if worker.has("departed"): continue
		var cell: Vector2i=model().cell_vec(worker.cell)
		for segment in segments:
			if Rect2i(Vector2i(mini(segment.from.x,segment.to.x),mini(segment.from.y,segment.to.y)),Vector2i(absi(segment.to.x-segment.from.x)+1,absi(segment.to.y-segment.from.y)+1)).has_point(cell):
				holds.append({"segment":segment.id,"from":0.0,"to":45.0,"by":str(worker.name)})
				break
	return holds

## The bay in front of a machine: the free depth out from its service side (at most three tiles), which a
## truck turns into with the load. people_surface.gd:bay
func bay(index: int) -> Dictionary:
	var cell: Vector2i=model().service_cell(index)
	var out: Vector2i=model().SERVICE_DIRECTIONS[int(model().s.stations[index].get("rotation",0))]
	var depth: int=0
	while depth<3 and not model().blocked(cell+out*depth): depth+=1
	return {"lift_m":BAY_LIFTS[bay_lift],"aisle_mm":depth*tile_mm(),"approach":"end"}

func crane_zone() -> Dictionary:
	for zone in CraneZones.zones(model().s):
		if zone.kind=="overhead": return zone
	return {}

func crane_operator() -> int:
	for index in present_crew():
		if "crane" in model().s.workers[index].get("licences",[]): return index
	return present_crew().front() if not present_crew().is_empty() else -1

func forklift_drivers() -> int:
	return present_crew().filter(func(index): return "forklift" in model().s.workers[index].get("licences",[])).size()

func check_line(entry: Dictionary) -> String:
	return L.f("%s %s: %s",[L.t("pass") if entry.ok else L.t("FAIL"),L.t(entry.check),L.dynamic(entry.evidence)])

## The handling, route and equipment comparison for one machine. people_surface.gd:handling_report
func handling_report(index: int) -> Dictionary:
	var route: Dictionary=route_segments(index)
	var alternative: Dictionary=route_segments(index,route.pinch) if route.pinch.x>=0 else {"segments":[],"reachable":false}
	var routes: Array=[route.segments]
	if alternative.reachable and not alternative.segments.is_empty(): routes.append(alternative.segments)
	var holds: Array=reservations(route.segments)
	var plans: Array=[]
	for unit_load in LOADS:
		var row: Dictionary={"load":unit_load,"trucks":[],"options":Equipment.handling_options(unit_load,bay(index))}
		for id in TRUCKS:
			row.trucks.append({"id":id,"check":Equipment.check_lift_truck(id,unit_load,bay(index)),"route":Equipment.plan_route(id,unit_load,routes,holds,0.0,"this move")})
		plans.append(row)
	var zone: Dictionary=crane_zone()
	var crane: Dictionary={} if zone.is_empty() else Equipment.check_crane(model(),zone,model().cell_vec(model().s.stations[index].cell),{"kg":900,"lift_cm":300},"single_hook",crane_operator())
	var fastest: Dictionary=plans[0].trucks[0].route
	var cycle: float=2.0*float(fastest.get("seconds",120.0))+Equipment.HANDLING_S if fastest.get("feasible",false) else 600.0
	var base: Dictionary={"profile":"counterbalance_2t5","units":1,"licensed_drivers":forklift_drivers(),"cycle_seconds":cycle,"waiting_minutes":20,
		"demand_moves":maxi(8,model().s.jobs.filter(func(job): return job.status!="Delivered").size()*6),"shift_minutes":model().SHIFT_LENGTH,"horizon":4}
	var compare: Array=Equipment.compare_options(base,[{"kind":"buy"},{"kind":"lease","shifts":4},{"kind":"dock_slot","saves_minutes":15},
		{"kind":"route","cycle_seconds":maxf(60.0,cycle*0.8),"cost":1500}])
	return {"route":route,"alternative":alternative,"routes":routes,"holds":holds,"plans":plans,"crane":crane,"zone":zone,"compare":compare,"bay":bay(index)}

## HANDLING AND EQUIPMENT. people_surface.gd:show_handling
func show_handling(index: int=-1) -> void:
	if index<0 or index>=model().s.stations.size(): index=station if station>=0 and station<model().s.stations.size() else action_station()
	begin("HANDLING AND EQUIPMENT","handling")
	if index<0:
		finish([L.t("Place a machine to check handling and equipment.")])
		return
	station=index
	var name: String=L.dynamic(model().station_name(model().s.stations[index]))
	var report: Dictionary=handling_report(index)
	var lines: Array=[L.f("HANDLING AND EQUIPMENT · %s · site profile: %s",[name,L.t(Handling.PROFILES[handling_profile].label)])]
	lines.append(L.f("Profile basis: %s",L.t(Handling.PROFILES[handling_profile].source)))
	lines.append("")
	lines.append(L.f("MANUAL TASKS · %s",L.t("no aid") if handling_aid.is_empty() else L.t(Handling.AIDS[handling_aid].label)))
	for task in TASKS:
		var plan: Dictionary=Handling.plan(task,handling_profile,handling_aid)
		var lift: Dictionary=plan.lift
		var detail: String=L.t("reviewed method required") if lift.method=="reviewed_method" else (L.t("held beyond reach: no safe hand-lift limit") if float(lift.index)<0.0 else L.f("limit %.1f kg · index %.2f",[float(lift.limit_kg),float(lift.index)]))
		lines.append("  "+L.f("%s · %.0f kg · %s · plan: %s",[L.t(task.name),float(task.mass_kg),detail,plain(str(plan.method))]))
		for reason in lift.reasons: lines.append("    · "+L.dynamic(reason))
		if not plan.push.is_empty():
			lines.append("    · "+L.f("push: starting %d N, keeping it moving %d N · %s",[int(plan.push.initial_n),int(plan.push.sustained_n),L.t("within the site limits") if plan.push.ok else "; ".join(plan.push.reasons.map(func(reason): return L.dynamic(reason)))]))
	link(L.f("Switch site profile to: %s",L.t(Handling.PROFILES["cautious" if handling_profile=="standard" else "standard"].label)),func():
		handling_profile="cautious" if handling_profile=="standard" else "standard"
		show_handling(station))
	link(L.t("Plan without an aid") if not handling_aid.is_empty() else L.t("Plan with a platform cart"),func():
		handling_aid="" if not handling_aid.is_empty() else "cart"
		show_handling(station))
	lines.append("")
	var route: Dictionary=report.route
	lines.append(L.f("ROUTE FROM THE DOCK · %d segment(s) · bay aisle %d mm · bay lift %.1f m",[route.segments.size(),int(report.bay.aisle_mm),float(report.bay.lift_m)]))
	for segment in route.segments:
		lines.append("  "+L.f("%s %.0f m · %d turn(s) · %d mm clear (%s)%s",[segment.id,float(segment.length_m),int(segment.turns),int(segment.clear_mm),L.dynamic(str(segment.object)),
			" · "+L.t("shared crossing") if segment.crossing else ""]))
	if not route.reachable: lines.append(L.t("  No route reaches this machine from the dock."))
	for hold in report.holds: lines.append("  "+L.f("%s is held by %s for %.0f s",[hold.segment,hold.by,float(hold.to)-float(hold.from)]))
	if report.routes.size()>1: lines.append("  "+L.f("Alternative route: %d segment(s) around the narrowest point",report.alternative.segments.size()))
	for plan in report.plans:
		var unit_load: Dictionary=plan.load
		lines.append("")
		lines.append(L.f("%s · %d kg · %d × %d mm · options: %s",[L.t(unit_load.name),int(unit_load.kg),int(unit_load.length_mm),int(unit_load.width_mm),
			", ".join(plan.options.map(func(id): return L.t(Equipment.profile(id).label))) if not plan.options.is_empty() else L.t("none")]))
		for truck in plan.trucks:
			var check: Dictionary=truck.check
			var journey: Dictionary=truck.route
			var travel: String
			if journey.feasible: travel=L.f("journey %.0f s (%.0f s waiting) on route %d · %s",[float(journey.seconds),float(journey.wait_seconds),int(journey.route)+1,plain(journey.action)])
			else: travel=L.f("journey: %s",plain(journey.action))
			lines.append("  "+L.f("%s · %s · %s",[L.t(Equipment.profile(truck.id).label),L.t("fits the bay"),travel]) if check.ok else L.f("%s · cannot do it: %s",[L.t(Equipment.profile(truck.id).label),", ".join(check.failed.map(func(failure): return plain(failure)))]))
			for entry in check.checks:
				if not entry.ok: lines.append("    · "+check_line(entry))
			for conflict in journey.get("conflicts",[]): lines.append("    · "+L.f("clearance conflict: %s",L.dynamic(conflict.text)))
	lines.append("")
	if report.crane.is_empty(): lines.append(L.t("OVERHEAD CRANE · none on this site"))
	else:
		lines.append(L.f("OVERHEAD CRANE · %s · %s",[report.zone.name,L.t("can lift here") if report.crane.ok else L.f("cannot lift here: %s",", ".join(report.crane.failed.map(func(failure): return plain(failure))))]))
		for entry in report.crane.checks: lines.append("  "+check_line(entry))
	lines.append("")
	lines.append(L.t("COMPARE RESPONSES (4 shifts)"))
	for row in report.compare:
		lines.append("  "+L.f("%s · %d moves a shift (%+d) · %s · %d operator minutes, %d driver(s) · cash now %s · per shift %s · over the period %s",[plain(row.option),int(row.capacity),
			int(row.capacity_change),L.t("meets demand") if row.meets_demand else L.t("short of demand"),int(row.operator_minutes),int(row.drivers_needed),
			L.money(int(row.cash_now)),L.money(int(row.per_shift)),L.signed_money(-int(row.horizon_cash))]))
	# Campaign crews start without licences, so a bought forklift or crane needs a certified operator.
	var drivers: Array=present_crew().filter(func(i): return "forklift" in model().s.workers[i].get("licences",[]))
	var operators: Array=present_crew().filter(func(i): return "crane" in model().s.workers[i].get("licences",[]))
	lines.append("")
	lines.append(L.f("LICENCES · %d forklift driver(s) · %d crane operator(s)",[drivers.size(),operators.size()]))
	for licence in ["forklift","crane"]:
		var holders: Array=drivers if licence=="forklift" else operators
		var candidates: Array=present_crew().filter(func(i): return i not in holders)
		if candidates.is_empty(): continue
		var who: int=candidates[0]
		var person: String=model().s.workers[who].name
		link(L.f("Certify %s as a forklift driver" if licence=="forklift" else "Certify %s as a crane operator",person),func():
			var error: String=Vehicles.grant_licence(model(),who,licence)
			act(error if not error.is_empty() else L.f("%s is certified.",person),func(): show_handling(station)))
	var units: Array=model().s.get(Equipment.KEY,{}).get("units",[])
	if not units.is_empty():
		lines.append("")
		lines.append(L.t("EQUIPMENT UNITS"))
	for unit in units:
		var state: String=L.t("available")
		if int(unit.charging_until)>int(model().s.minute): state=L.f("charging until minute %d",int(unit.charging_until))
		elif int(unit.service_until)>int(model().s.minute): state=L.f("in service until minute %d",int(unit.service_until))
		lines.append("  "+L.f("%s %s · %s · since shift %d · %dh %02dm worked · condition %d%% · %d service(s), %d charge(s) · %s",[unit.id,L.t(Equipment.profile(unit.profile).label),
			L.t("leased") if unit.leased else L.t("bought"),int(unit.acquired_shift),int(unit.minutes)/60,int(unit.minutes)%60,int(unit.condition),int(unit.services),int(unit.charges),state]))
		if int(unit.fleet)>=0:
			lines.append("    "+L.f("Connected to floor vehicle: %s",L.site_name(model().s.fleet.units[int(unit.fleet)].name)))
			link(L.f("Disconnect %s",unit.id),func(): act(Equipment.bind_unit(model(),unit.id,-1),func(): show_handling(station)))
		else:
			lines.append("    "+L.t("Not connected to a floor vehicle. Place a matching vehicle in Build, then connect its operating record here."))
			var fleet: Array=model().s.get("fleet",{}).get("units",[])
			for fleet_index in fleet.size():
				if fleet[fleet_index].type==Equipment.FLEET_TYPES.get(unit.profile,"") and Equipment.record_for(model(),fleet_index).is_empty():
					link(L.f("Connect %s to %s",[unit.id,fleet[fleet_index].name]),func(): act(Equipment.bind_unit(model(),unit.id,fleet_index),func(): show_handling(station)))
	lines.append(L.t("Operating records charge lease per shift and energy while working. Connected vehicles stop during charging and service; unconnected records add no floor capacity."))
	link(L.f("Change bay lift height to %.1f m",BAY_LIFTS[(bay_lift+1)%BAY_LIFTS.size()]),func():
		bay_lift=(bay_lift+1)%BAY_LIFTS.size()
		show_handling(station))
	link(L.t("Lease a counterbalance truck for the peak"),func(): act(Equipment.add_unit(model(),"counterbalance_2t5",true),func(): show_handling(station)))
	if model().s.stations.size()>1:
		var next: int=(index+1)%model().s.stations.size()
		link(L.f("Next machine: %s",L.dynamic(model().station_name(model().s.stations[next]))),func(): show_handling(next))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- overnight handover (HC-05, HC-20)

## What a person is doing now, as the floor shows it. people_surface.gd:duty
func duty(worker: Dictionary) -> String: return duty_for(model(),worker)

## Static so a headless run can read the same words the handover shows.
static func duty_for(model, worker: Dictionary) -> String:
	if worker.has("departed"): return "left the company"
	var marker: String=FloorPainter.status_for(model,worker)
	match worker.task:
		"Break room": return "on a break in the break room"
		"To break room": return "walking to the break room"
		"To purchasing office": return "walking to the office for purchasing"
		"Dock duty": return "packing and loading at the dispatch dock"
		"Inbound dock duty": return "unloading at the receiving dock"
		"Equipment duty","Vehicle duty": return "driving equipment"
	if marker=="BREAK": return "on a break"
	if marker in ["OFF SHIFT","TIME OFF","AWAY"]: return "off: "+marker.to_lower()
	if int(worker.job)>=0 and int(worker.station)>=0: return "working at "+model.station_name(model.s.stations[int(worker.station)])
	if int(worker.training)>0: return "training"
	return "available"

## OVERNIGHT HANDOVER. people_surface.gd:show_overnight
func show_overnight() -> void:
	begin("OVERNIGHT HANDOVER","overnight")
	var state: Dictionary=model().s.get(Delegation.KEY,{})
	var lines: Array=[L.f("OVERNIGHT HANDOVER · shift %d · minute %d",[shift(),int(model().s.minute)])]
	lines.append(L.t("WHO LEADS"))
	for role in Delegation.ROLE_ORDER:
		if state.get("roles",{}).has(role): lines.append("  "+L.f("%s: %s",[role_title(role),acting_text(role)]))
	if state.get("roles",{}).is_empty(): lines.append(L.t("  Nobody is appointed. Appoint leads on the delegation page before you leave the floor."))
	money_and_orders(lines)
	# Read before the new shift has run (or on the rolling casual clock), the shift just ended counts too.
	var rolled: bool=int(model().s.minute)==model().shift_start() or model().s.get("casual_factory",false)
	var since: int=shift()-1 if rolled else shift()
	var entries: Array=state.get("audit",[]).filter(func(entry): return int(entry.shift)>=since and entry.action!="appoint")
	lines.append(L.f("LEAD ACTIONS THIS SHIFT · %d",entries.filter(func(entry): return entry.authority!="owner override").size()))
	for entry in entries.slice(maxi(0,entries.size()-8)):
		if entry.authority!="owner override": lines.append("  "+audit_line(entry))
	var overrides: Array=entries.filter(func(entry): return entry.authority=="owner override")
	lines.append(L.f("OWNER OVERRIDES · %d",overrides.size()))
	for entry in overrides: lines.append("  "+audit_line(entry))
	var follow: Array=state.get("cases",[]).filter(func(record): return record.state!="verified")
	lines.append(L.f("FOLLOW-UP · %d case(s) not yet verified",follow.size()))
	for record in follow: lines.append("  "+case_line(record))
	lines.append(L.t("ON THE FLOOR NOW"))
	for worker in model().s.workers:
		if worker.has("departed"): continue
		var record: Dictionary=worker.get("wellbeing",{})
		var tired: String=" · "+L.f("tired (%d%%)",int(record.fatigue)/10) if int(record.get("fatigue",0))>=Wellbeing.TIRED else ""
		lines.append("  "+L.f("%s · %s%s",[worker.name,L.dynamic(duty(worker)),tired]))
		var story: String=Wellbeing.summary(model(),worker)
		if record.has("notice") or not record.get("request",{}).is_empty(): lines.append("    "+L.dynamic(story.replace("\n"," · ")))
	lines.append(L.t("SAFETY CONTROLS"))
	var controls: Array=[]
	for index in model().s.stations.size():
		if model().s.stations[index].get("stop_work",false): controls.append(L.f("stop-work at %s",L.dynamic(model().station_name(model().s.stations[index]))))
	if model().s.get("quality_hold",false): controls.append(L.t("Assembly release on hold"))
	for link in model().s.get("links",[]):
		if link.has("stop"): controls.append(L.f("belt stopped to (%d,%d)",[int(link.to[0]),int(link.to[1])]))
	for incident in model().s.get("safety_incidents",[]):
		if int(incident.minute)<=int(model().s.minute) and not incident.has("controlled_at"): controls.append(L.f("open incident: %s",L.t(str(incident.hazard))))
	lines.append("  "+("; ".join(controls) if not controls.is_empty() else L.t("no stop-work, holds or open incidents")))
	link(L.t("Delegation"),func(): show_delegation())
	link(L.t("Site cases"),show_cases)
	back_links()
	finish(lines)

## Cash, stock and every unfinished order with whoever holds it. people_surface.gd:money_and_orders
func money_and_orders(lines: Array) -> void:
	var s: Dictionary=model().s
	var when: Dictionary=model().calendar_snapshot()
	lines.append(L.f("Day %d · %02d:%02d",[when.day,when.hour,when.minute]))
	var change: int=int(s.cash)-int(s.get("finance",{}).get("shift",{}).get("cash_open",s.cash))
	lines.append(L.f("CASH %s · %s%s since the shift opened",[L.money(int(s.cash)),"-" if change<0 else "+",L.money(absi(change))]))
	if s.has("supply"):
		var stock: Array=[]
		for kind in s.supply.stock.size():
			stock.append(L.f("%s %d (%d incoming)",[L.t(model().MATERIALS[kind]),int(s.supply.stock[kind]),Delegation.incoming(model(),kind)]))
		lines.append(L.f("STOCK · %s"," · ".join(stock)))
	var open: Array=range(s.jobs.size()).filter(func(index): return s.jobs[index].status!="Delivered" and not s.jobs[index].has("component_for"))
	lines.append(L.f("UNFINISHED ORDERS · %d",open.size()))
	for index in open.slice(0,MAX_REPORT_ORDERS):
		var job: Dictionary=s.jobs[index]
		var held: String=L.t("no one holding it")
		for worker in s.workers:
			if int(worker.job)==index: held=L.f("held by %s",worker.name)
		lines.append("  "+L.f("Order %02d · %s · %s · due minute %d · %s",[int(job.id)+1,L.dynamic(str(job.name)),L.t(str(job.status)),int(job.due),held]))
	if open.size()>MAX_REPORT_ORDERS: lines.append("  "+L.f("and %d more",open.size()-MAX_REPORT_ORDERS))

## Follow the actual owner sprite path, then take a fresh observation on arrival.
func visit_station(index: int) -> void:
	if index<0 or index>=model().s.stations.size(): return
	var destination: Vector2i=model().service_cell(index)
	var path: Array=model().path_between(Vector2i(main.owner_pos),destination)
	if path.is_empty() and Vector2i(main.owner_pos)!=destination:
		main.refuse(L.t("No reachable route to this machine. Desk observation remains available."))
		return
	if visit_model!=model() or visit_origin==Vector2i(-1,-1): visit_origin=Vector2i(main.owner_pos)
	visit_model=model()
	visit_serial+=1
	var serial: int=visit_serial
	main.running=false
	main.walking=true
	main.owner_path=path
	main.report_panel.hide()
	main.set_status(L.t("Walking to the machine. Click another tile or leave walk mode to cancel."))
	while is_instance_valid(main) and visit_model==model() and serial==visit_serial and not main.owner_path.is_empty():
		await main.get_tree().process_frame
	if not is_instance_valid(main) or visit_model!=model() or serial!=visit_serial or not main.walking: return
	if Vector2i(main.owner_pos)!=destination: return
	main.selected_station=index
	show_walk(People.floor_walk(model(),index),index)
	main.save_game(3)

func return_from_visit():
	if visit_model!=model() or visit_origin==Vector2i(-1,-1): return
	var destination: Vector2i=visit_origin
	var path: Array=model().path_between(Vector2i(main.owner_pos),destination)
	if path.is_empty() and Vector2i(main.owner_pos)!=destination:
		main.refuse(L.t("The return route is blocked. Choose another reachable floor tile."))
		return
	visit_serial+=1
	var serial: int=visit_serial
	main.owner_path=path
	main.report_panel.hide()
	while is_instance_valid(main) and visit_model==model() and serial==visit_serial and not main.owner_path.is_empty():
		await main.get_tree().process_frame
	if not is_instance_valid(main) or visit_model!=model() or serial!=visit_serial: return
	if Vector2i(main.owner_pos)==destination:
		visit_origin=Vector2i(-1,-1)
		main.walking=false
		show_walk()

func open_walk_response(index: int, reviewing: bool) -> void:
	var current=model()
	var walks: Array=current.s.get("floor_walks",[])
	if index<0 or index>=walks.size(): return
	var original: Dictionary=walks[index]
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Review floor follow-up" if reviewing else "Record floor follow-up")
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	body.name="Response"
	body.custom_minimum_size.x=480
	dialog.add_child(body)
	var prompt=Label.new()
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt.text=L.t("Record what changed. The original observation remains unchanged." if reviewing else "Name an accountable owner, a concrete action and when to review it.")
	body.add_child(prompt)
	var owner=OptionButton.new()
	owner.name="Owner"
	owner.accessibility_name=L.t("Follow-up owner")
	for worker in present_crew(): owner.add_item(worker_name(worker),worker)
	owner.visible=not reviewing
	body.add_child(owner)
	var note=LineEdit.new()
	note.name="Note"
	note.max_length=160
	note.placeholder_text=L.t("Observed result" if reviewing else "Action to take")
	body.add_child(note)
	var delay=SpinBox.new()
	delay.name="Delay"
	delay.min_value=1
	delay.max_value=220
	delay.value=30
	delay.suffix=L.t("minutes until review")
	delay.visible=not reviewing
	delay.get_line_edit().accessibility_name=L.t("Minutes until follow-up review")
	body.add_child(delay)
	var complete=CheckButton.new()
	complete.name="Complete"
	complete.text=L.t("Action completed; close this follow-up")
	complete.visible=reviewing
	body.add_child(complete)
	var feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	dialog.confirmed.connect(func():
		if current!=model() or index>=current.s.get("floor_walks",[]).size() or current.s.floor_walks[index]!=original:
			dialog.queue_free()
			return
		var message: String=People.review_walk_follow_up(current,index,note.text,complete.button_pressed) if reviewing else People.assign_walk_follow_up(current,index,owner.get_selected_id(),note.text,int(delay.value))
		if not message.begins_with("Follow-up "):
			feedback.text=L.t(message)
			return
		main.save_game(3)
		dialog.queue_free()
		act(L.t(message),func(): show_walk())
	)
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered()
	note.grab_focus()
