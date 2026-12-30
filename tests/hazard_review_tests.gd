extends "res://tests/test_case.gd"
## Epic #1488: a group can keep unsigned hazard lessons closed (#1533), and a lesson on law is signed for one place and never
## stands in silently for another (#1541). Every signature here is made up and lives in this test alone.

const Reviews=preload("res://game/sim/review_register.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Module=preload("res://game/sim/method_module.gd")
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")

func signature(entry: Dictionary, place: String, more: Dictionary={}) -> Dictionary:
	return {"subject":"hazard/"+str(entry.id),"verdict":"approved","reviewer":"Invented Person","job":"Safety engineer","date":"2026-12-28",
		"digest":Reviews.digest(LegalBasis.version_for(entry,place)),"place":place,"place_version":int(LegalBasis.profile(place).get("version",0))}.merged(more,true)

func shown(game) -> String:
	return game.report_text.text+"\n"+"\n".join(game.session_panels.story.get_children().filter(func(part): return part is Label and not part.is_queued_for_deletion()).map(func(part): return part.text))

func link(game, text: String) -> Button:
	for button in game.report_links.get_children(): if button.text==text and not button.is_queued_for_deletion(): return button
	return null

func setting(shell, words: String) -> Button:
	for button in shell.menu_box.find_children("*","Button",true,false): if button.text.begins_with(words) and not button.is_queued_for_deletion(): return button
	return null

func places(cases: Array) -> void:
	check(LegalBasis.valid(cases) and cases.all(func(entry): return entry.has("place")),"every hazard lesson names its place or is general")
	check(Module.list().all(func(id): return not Module.load_file(Module.DIR+id+".json").has("error")),"every method lesson that rests on law names its place")
	var module: Dictionary=Module.load_file(Module.DIR+"us9-overtime-pay.json").module
	for wrong in ["atlantis",""]:
		var lost: Dictionary=module.duplicate(true)
		lost.place=wrong
		check(Module.module_issue(lost).contains("Unknown place"),"a method lesson with the place '%s' is refused" % wrong)
	module=module.duplicate(true)
	module.erase("place")
	check(Module.module_issue(module).contains("names its place"),"a method lesson on law without a place is refused")
	var entry: Dictionary=cases[0].duplicate(true)
	entry.place="atlantis"
	check(not LegalBasis.valid([entry]),"an unknown place fails")
	entry.place="nsw"
	check(not LegalBasis.valid([entry]),"a lesson with the law of two places cannot claim one of them")
	entry.sources=entry.sources.filter(func(source): return source.jurisdiction=="New South Wales")
	check(LegalBasis.valid([entry]),"with the law of one place it can")
	entry.places={"atlantis":{"title":"X"}}
	check(not LegalBasis.valid([entry]),"an unknown place among the versions fails")

func signatures(entry: Dictionary) -> void:
	var subject: String="hazard/"+str(entry.id)
	Reviews.records=[signature(entry,"nsw"),signature(entry,"osha_federal",{"verdict":"corrections"})]
	check(not Reviews.signed(subject,entry,"nsw").is_empty() and Reviews.signed(subject,entry,"osha_federal").is_empty() and Reviews.signed(subject,entry,"generic").is_empty(),"an approval for one place is no approval for another, and not of the general text")
	check(Reviews.places(subject,entry)=={"nsw":"signed","osha_federal":"not approved"},"each place keeps a state of its own: %s" % Reviews.places(subject,entry))
	Reviews.records=[signature(entry,"nsw",{"place_version":0}),signature(entry,"generic")]
	check(Reviews.signed(subject,entry,"nsw").is_empty() and Reviews.places(subject,entry)=={"nsw":"changed","generic":"signed"},"a signature falls back to draft when the law behind its place changed, and the others stay")
	var two: Dictionary=entry.duplicate(true)
	two.places={"nsw":{"situation":"Made-up text for New South Wales."}}
	Reviews.records=[signature(two,"nsw"),signature(two,"generic")]
	two.places.nsw.situation+=" Changed."
	check(Reviews.signed(subject,two,"nsw").is_empty() and not Reviews.signed(subject,two,"generic").is_empty(),"changing the version of one place ends that signature alone")
	Reviews.records=[]

func learner_place(entry: Dictionary) -> void:
	var subject: String="hazard/"+str(entry.id)
	var two: Dictionary=entry.duplicate(true)
	two.places={"nsw":{"situation":"Made-up text for New South Wales."}}
	var said: Array=[]
	for lang in ["en","es"]:
		L.select_locale(lang)
		for here in ["","nsw","osha_federal","elsewhere"]:
			LegalBasis.here=here
			said.append(Reviews.place_line(subject,two))
			var shown_text: String=LegalBasis.version_for(two,Reviews.place_for(subject,two)).situation
			check((shown_text==two.places.nsw.situation)==(here=="nsw"),"only a learner in New South Wales reads that version, not one in '%s'" % here)
	check(said[1]=="This version is for: New South Wales (model WHS laws)." and said[2].contains("There is no version of this lesson for United States federal OSHA, general industry") and said[3].contains("for the place where you work") and said[0].contains("under Settings"),"the page says which version this is: %s" % [said.slice(0,4)])
	check(range(4).all(func(i): return said[i]!=said[i+4]),"and says it in Spanish: %s" % [said.slice(4)])
	L.select_locale("en")
	LegalBasis.here="nsw"
	two.places={}
	two.place="us_federal"
	check(Reviews.place_line(subject,two).contains("written for one place only: United States federal law"),"a lesson for one country says so to a learner in another")
	Reviews.records=[signature(entry,"nsw")]
	check(Reviews.place_for(subject,entry)=="nsw" and Results.status(entry).contains("Invented Person"),"the general text signed for a place counts there")
	LegalBasis.here="osha_federal"
	check(Results.status(entry).contains("not reviewed"),"and nowhere else")
	LegalBasis.here=""
	Reviews.records=[]

func reviewed_only(game, cases: Array) -> void:
	var entry: Dictionary=cases[0]
	var other: Dictionary=cases[1]
	game.shell.open_settings()
	var button: Button=setting(game.shell,"Hazard lessons:")
	check(button!=null and button.text=="Hazard lessons: all, drafts too" and Ui.player_cases().size()==cases.size(),"drafts are open until a group closes them")
	button.pressed.emit()
	check(setting(game.shell,"Hazard lessons:").text=="Hazard lessons: only reviewed ones" and Reviews.only and game.shell.settings.get_value("gameplay","reviewed_only"),"one setting closes them, and it is kept")
	check(Ui.player_cases().is_empty(),"with nobody's signature every hazard lesson is closed")
	game.shell.enter_session()
	Ui.show_list(game)
	check(game.report_text.text.contains("%d of %d are held back, because no qualified person has signed them." % [cases.size(),cases.size()]),"the list says how many are held back and why: "+game.report_text.text)
	CasesUi.show_list(game)
	check(link(game,"Plant hazard lessons")!=null,"the way to that reason stays open")
	check(game.open_hazard_lesson(str(entry.id)).contains("opens only reviewed"),"a learning package gets the reason too")
	Reviews.records=[signature(entry,"generic")]
	Ui.show_case(game,str(entry.id))
	check(game.report_text.text.contains(str(entry.situation)) and game.report_text.text.contains("Reviewed by Invented Person, Safety engineer, on 2026-12-28."),"a signed lesson opens and names who signed it")
	check(shown(game).contains("This is the general version."),"and says which version it is")
	Ui.show_case(game,str(other.id))
	check(not game.report_text.text.contains(str(other.situation)),"an unsigned one does not open")
	Ui.show_list(game)
	check(game.report_text.text.contains("%d of %d are held back" % [cases.size()-1,cases.size()]),"the count follows")
	LegalBasis.here="nsw"
	Ui.show_case(game,str(entry.id))
	check(game.report_text.text.contains(str(entry.situation)) and shown(game).contains("There is no version of this lesson for New South Wales"),"the general signature opens the general version elsewhere, with the warning")
	LegalBasis.here=""
	Reviews.only=false
	Ui.show_list(game)
	check(game.report_text.text.contains("1 of %d lessons here were reviewed by a named person." % cases.size()) and not game.report_text.text.contains("no qualified person has checked these"),"with drafts open the list tells them apart")
	Reviews.records=[]
	game.shell.settings.set_value("player","place","atlantis")
	game.shell.apply_settings()
	check(LegalBasis.here=="","a place this game does not know counts as not said")

func run() -> void:
	L.install()
	L.select_locale("en")
	var cases: Array=Ui.cases()
	places(cases)
	signatures(cases[0])
	learner_place(cases[0])
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	L.select_locale("en")
	reviewed_only(game,cases)
	if failures.is_empty(): print("PASS: hazard review %d checks: unsigned lessons stay closed on request, and a signature holds for one place." % checks)
	quit(int(not failures.is_empty()))
