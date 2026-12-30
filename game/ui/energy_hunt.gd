extends "res://game/ui/hazard_hunt.gd"
## #1755: the third walk on the floor, for energy that nobody needs. On a quiet floor the machines show what a report does
## not: a lamp that is on, air that hisses, heat at the gate. One press notes it, and the debrief stands on the floor with
## the price of each place for a year. Bar, card, flags and marks are the safety walk's own. Rules: energy_walk.gd.
const Energy=preload("res://game/sim/energy_walk.gd")

const KIND_NAMES={"running":["Runs for nothing","Machines"],"leak":["Air leak","Investigate"],"heat":["Heat lost","Walls"]}
const AMBER=Color("e8b54a")

func _init(host) -> void:
	super(host)
	prefix="Energy"

func walking() -> bool: return Energy.active(main.model)
func debriefing() -> bool: return shown!=null and shown==main.model and main.model.s.get(Energy.KEY,{}).get("closed",false)
func sorts() -> Dictionary: return KIND_NAMES
func book() -> Dictionary: return main.model.s[Energy.KEY]
func notes_at(station: int) -> Array: return book().notes.filter(func(row): return int(row.station)==station)
func wraps() -> bool: return true

func start() -> String:
	if not clear_floor(): return ""
	if main.running: main.toggle_run()
	var message: String=Energy.start(main.model)
	if not message.is_empty():
		main.refuse(L.t(message))
		return message
	noted=[-1,""]
	shown=null
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Press a machine, look, listen and feel. Then note what is wasted there."))
	main.refresh()
	return ""

func finish() -> void:
	Energy.finish(main.model)
	shown=main.model
	finished_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Walk finished. Press a marked machine to see what was there."))
	main.refresh()
	settle()

func press(kind: String) -> void:
	var at: int=main.selected_station
	var message: String=Energy.note(main.model,at,kind)
	if not message.is_empty():
		main.refuse(L.t(message))
		return
	var kept: bool=notes_at(at).any(func(row): return row.kind==kind)
	noted=[at,kind] if kept else [-1,""]
	planted_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("action" if kept else "ui")
	if kept: main.set_status(L.f("Noted at %s: %s.",[machine(at),L.t(KIND_NAMES[kind][0])]))
	main.refresh()

func machine(station: int) -> String:
	return L.dynamic(main.model.station_name(main.model.s.stations[station]))

func noted_at(station: int) -> String:
	return "".join(notes_at(station).map(func(row): return " · "+L.t(KIND_NAMES[row.kind][0]))) if walking() and station>=0 else ""

func tally() -> void:
	results.clear()
	if not debriefing(): return
	result=Energy.debrief(main.model)
	for part in ["found","missed","unproven"]:
		for row in result[part]: results.get_or_add(int(row.station),{"found":[],"unproven":[],"missed":[]})[part].append(row)

func fill_bar(on: bool) -> void:
	var words: Array=[]
	if on:
		words.append(L.f("Energy walk · Notes: %d",book().notes.size()))
		if not book().quiet: words.append(L.t("The machines are loud. You will miss a motor or a leak: come back when nothing is being made."))
	else:
		words.append(L.f("You found %d of %d.",[result.found.size(),result.found.size()+result.missed.size()]))
		words.append(L.f("What you found costs about %s a year, at example prices. No report shows it.",L.money(int(result.found_cents)/100)))
		if not book().quiet: words.append(L.t("It was too loud to count motors and leaks. Walk again when nothing is being made."))
		elif not result.missed.is_empty(): words.append(L.f("Next time: %s",L.t(Energy.KINDS[result.missed[0].kind].why)))
	bar_text.text=" ".join(words)
	finish_button.text=L.t("Finish" if on else "Walk again")
	close_button.text=L.t("Close")
	close_button.visible=not on

func show_kinds() -> void:
	reason.hide()
	var at: int=main.selected_station
	intro.text="\n".join(Energy.noticed(main.model,at).map(func(row): return L.f(row[0],row[1]))+[used(at)])
	var here: Array=notes_at(at).map(func(row): return row.kind)
	for kind in buttons:
		var button: Button=buttons[kind]
		var flagged: bool=kind in here
		button.text=("✓ " if flagged else "")+L.t(KIND_NAMES[kind][0])
		button.theme_type_variation="ChipButtonAccent" if flagged else ""
		button.tooltip_text=L.t(Energy.KINDS[kind].why)
		UiTheme.set_accessible(button,L.t(KIND_NAMES[kind][0])+(" · "+L.t("Noted.") if flagged else ""),button.tooltip_text)
	back_button.text=L.t("Close")

## What the records know about this machine.
func used(station: int) -> String:
	return L.f("In the records: %.1f kWh, all of it while it worked.",Energy.machine_kwh(main.model.s.stations[station]))

func show_result() -> void:
	var here: Dictionary=results.get(main.selected_station,{"found":[],"unproven":[],"missed":[]})
	var lines: Array=here.found.map(func(row): return L.f("Found · %s",priced(row.kind)))+here.missed.map(func(row): return L.f("Missed · %s",priced(row.kind)))
	for row in here.unproven: lines.append(L.f("Nothing here shows this: %s.",L.t(KIND_NAMES[row.kind][0])))
	if here.found.any(func(row): return row.kind=="running"): lines.append(L.t("From now on somebody switches it off in the evening."))
	if (here.found+here.missed).any(func(row): return row.kind=="leak"): lines.append(L.t("A service puts on a new hose."))
	intro.text="\n".join(lines) if not lines.is_empty() else L.t("No waste here that you could notice.")

func priced(kind: String) -> String:
	var spec: Dictionary=Energy.KINDS[kind]
	return L.f("%s: %.1f kW for %s hours a year, about %s (example values)",[L.t(KIND_NAMES[kind][0]),spec.watts/1000.0,L.number(int(spec.hours)),L.money(Energy.year_cents(kind)/100)])

## The floor shows it too: a lit lamp, three arcs of air, three waves of heat. Shapes differ as well as colours.
func draw() -> void:
	if walking() and not main.build_mode:
		var u: float=maxf(main.zoom,1.6 if main.hud.compact else 1.0)
		for index in main.model.s.stations.size():
			var at: Vector2=main.floor_camera.iso(centre(index))+Vector2(-26,-44)*main.zoom
			for row in book().key:
				if int(row.station)!=index: continue
				cue(at,u,row.kind)
				at.x-=22*u
	super()

func cue(at: Vector2, u: float, kind: String) -> void:
	Batched.circle(main,at,10*u,UiTheme.INK)
	Batched.circle(main,at,8.5*u,UiTheme.CREAM)
	match kind:
		"running":
			Batched.circle(main,at,4*u,AMBER)
			for step in 8: Batched.line(main,at+Vector2.from_angle(TAU*step/8)*5*u,at+Vector2.from_angle(TAU*step/8)*7*u,UiTheme.INK,1.4*u,true)
		"leak": for radius in [2.5,4.5,6.5]: Batched.arc(main,at-Vector2(3,0)*u,radius*u,-0.9,0.9,8,UiTheme.INK,1.4*u,true)
		"heat": for x in [-3.5,0.0,3.5]: Batched.polyline(main,PackedVector2Array([at+Vector2(x,5)*u,at+Vector2(x+1.5,2)*u,at+Vector2(x-1.5,-2)*u,at+Vector2(x,-5)*u]),MISSED,1.6*u,true)
