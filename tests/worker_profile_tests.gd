extends "res://tests/test_case.gd"
## #297: clicking a worker shows their qualifications, licences, wage, task and needs in the shared inspector,
## with each non-urgent status explained, in English and Spanish, and it closes with Escape.

const L=preload("res://game/ui/localization.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var hud=game.hud
	Wellbeing.ensure(game.model)
	var worker: Dictionary=game.model.s.workers[0]
	worker.licences=["forklift"]
	worker.wage=0.6
	game.select_worker(0)
	await settle()
	check(hud.card_kind=="worker" and hud.worker_name.text==str(worker.name),"a clicked worker fills the inspector")
	check(not hud.worker_role.text.is_empty(),"the subtitle gives their department and qualifications: "+hud.worker_role.text)
	check(hud.worker_profile.visible and hud.worker_profile.text==L.f("Wage %s/h · %s",["$36",L.f("Licences: %s",L.t("forklift"))]),"the card gives their hourly wage and licences: "+hud.worker_profile.text)
	check(hud.worker_now.text.begins_with(L.f("Now: %s\nState: %s",["",""]).split("\n")[0]),"the card names the job or task they are doing now")
	check(hud.worker_energy.visible and hud.worker_mood.visible,"the card shows their energy and mood needs")
	check(String(hud.worker_energy_bar.get("accessibility_name"))==hud.worker_energy.text,"the energy bar carries its reading for a screen reader")
	check(hud.worker_statuses.text.contains(L.f("Ambition · %s.",L.dynamic(Wellbeing.ambition_text(game.model,str(worker.wellbeing.ambition))))),"the card names what they want: "+hud.worker_statuses.text)
	# Non-urgent statuses explain themselves.
	worker.erase("licences")
	worker.wellbeing.fatigue=Wellbeing.TIRED
	worker.wellbeing.morale=30
	worker.break_until=game.model.s.minute+12
	game.refresh()
	await settle()
	check(hud.worker_profile.text.ends_with(L.t("No licences")),"a worker without licences says so")
	check(hud.worker_statuses.text.contains(L.t("Tired · works 15% slower. A break restores energy.")),"tiredness says what it costs and what helps")
	check(hud.worker_statuses.text.contains(L.f("On break · back in %s.",L.duration(12))),"a break says when they return")
	check(hud.worker_statuses.text.contains(L.f("Low morale · %s. Supporting that lifts their mood.",L.dynamic(Wellbeing.ambition_text(game.model,str(worker.wellbeing.ambition))))),"low morale says what would lift it")
	# A machine card hides the worker-only lines.
	game.selected_station=0
	game.set_floor_drawer("machine",false)
	game.refresh()
	await settle()
	check(not hud.worker_profile.visible and not hud.worker_statuses.visible,"a machine card hides the worker's profile lines")
	game.set_floor_drawer("",false)
	game.selected_station=-1
	game.select_worker(0)
	await settle()
	# Spanish.
	L.select_locale("es")
	game.refresh()
	await settle()
	check(hud.worker_profile.text.begins_with("Salario ") and hud.worker_statuses.text.contains("Cansado"),"the profile reads in Spanish: %s / %s" % [hud.worker_profile.text,hud.worker_statuses.text])
	L.select_locale("en")
	game.refresh()
	await settle()
	var escape=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape)
	await settle()
	check(not hud.worker_card.visible and not game.shell.is_open(),"Escape closes the worker's card")
	if failures.is_empty():
		print("PASS: a clicked worker shows their qualifications, licences, wage, task, needs and explained statuses in the shared inspector, in English and Spanish.")
	quit(1 if not failures.is_empty() else 0)
