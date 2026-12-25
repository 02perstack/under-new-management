extends "res://tests/test_case.gd"
## ACC-3058 (#1287): from the crew panel the player states required and desirable skills, compares
## candidates, hires through People.hire_reviewed and sees the coverage and training gap that result.

const L=preload("res://game/ui/localization.gd")
const People=preload("res://game/sim/people.gd")

var game

func press(prefix: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text.begins_with(prefix):
			node.pressed.emit()
			return true
	return false

func state() -> String:
	return JSON.stringify(game.model.s)

## Presses a hire link that must be refused: nothing changes and the message is translatable.
func refused(candidate: int, message: String) -> void:
	var before: String=state()
	check(press("Hire candidate %d" % candidate),"hire link %d" % candidate)
	check(state()==before,"refusal changes nothing: "+message)
	check(People.hire_reviewed(game.model,[2],[1],candidate-1)==message,"refusal: "+message)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.launch(1,false)
	await process_frame
	game.model.s.release_paused=true
	game.open_people()
	game.people_panel.find_child("Recruit",true,false).pressed.emit()
	check(game.report_text.text.begins_with("HIRING"),"the crew panel opens the hiring page: "+game.report_text.text)
	# A mark left over from another game, for a process this business does not have, must not block hiring.
	game.people_surface.criteria[99]=1
	check(game.people_surface.chosen(1).is_empty(),"a stale skill mark is ignored")
	game.people_surface.criteria.clear()
	var workers: int=game.model.s.workers.size()
	check(press("Hire candidate 2"),"hire link before criteria")
	check(game.model.s.workers.size()==workers,"no hire without a required skill")
	# Inspection required, Assembly desirable.
	check(press("I need Inspection"),"G-083 one plain button asks for Inspection")
	check(press("I need Assembly"),"Assembly to required")
	check(press("Assembly is required"),"Assembly to desirable")
	check(game.report_text.text.contains("Required: Inspection") and game.report_text.text.contains("Desirable: Assembly"),game.report_text.text)
	check(not game.report_text.text.contains("Dani"),"names stay hidden before the hire")
	check(game.report_text.text.contains("Assembler interested in quality and process design") and game.session_panels.briefing.get_node_or_null("NewHire")==null,"G-083 each candidate says something about their work, and no face is shown")
	# Candidate 1 (Fabrication, Assembly) lacks Inspection.
	refused(1,"Candidate does not yet meet the recorded required skills.")
	check(game.report_text.text.contains("NOT HIRED · Candidate does not yet meet"),"the page says why: "+game.report_text.text)
	var cash: float=game.model.s.cash
	game.model.s.cash=0.0
	refused(2,"Recruitment requires $480 in cash.")
	game.model.s.cash=cash
	var crew: Array=game.model.s.workers.duplicate(true)
	for y in game.model.site_height():
		for x in game.model.site_width():
			var filler: Dictionary=crew[0].duplicate(true)
			filler.merge({"cell":[x,y],"departed":0},true)
			game.model.s.workers.append(filler)
	refused(2,"There is no accessible floor tile for a new hire.")
	game.model.s.workers=crew
	check(People.hire_reviewed(game.model,[2],[1],99)=="Choose an available candidate.","no such candidate")
	# Candidate 4 is the inspector with no Assembly: allowed, and Assembly is left to training.
	var before: int=game.model.s.workers.filter(func(worker): return 2 in worker.skills).size()
	check(press("Hire candidate 4"),"hire the inspector")
	check(game.model.s.workers.back().name=="Noor" and is_equal_approx(game.model.s.cash,cash-People.HIRE_COST),"hired at the normal cost")
	var shown: String=game.report_text.text
	check(shown.contains("Inspection %d → %d" % [before,before+1]),"coverage change is shown: "+shown)
	check(shown.contains("Training gap: Noor cannot yet do Assembly"),"the missed desirable skill is a training gap: "+shown)
	check(shown.contains("Meet Noor. Inspector keen to learn other processes.") and game.session_panels.briefing.get_node_or_null("NewHire")!=null,"G-083 the new colleague is introduced by name and face")
	check(not shown.contains("Candidate 4 ·"),"the hired candidate leaves the shortlist")
	var joined: String="Noor joined for $480 and earns $36/hr."
	check(L.spanish_entry("%s joined for $%d and earns $36/hr.")!="","hire message has Spanish")
	L.select_locale("es")
	check(L.dynamic(joined).begins_with("Noor se incorpora"),"hire message translates: "+L.dynamic(joined))
	for message in ["Candidate does not yet meet the recorded required skills.","Specify at least one required process skill."]:
		check(L.dynamic(message)!=message,"refusal translates: "+message)
	game.people_surface.show_hiring()
	check(game.report_text.text.begins_with("CONTRATACIÓN"),game.report_text.text)
	for text in game.report_text.text.split("\n")+PackedStringArray(game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)):
		check(not text.contains("Candidate") and not text.contains("Required") and not text.contains("qualified"),"untranslated: "+text)
	L.select_locale("en")
	if failures.is_empty(): print("PASS: hiring page")
	quit(1 if failures.size() else 0)
