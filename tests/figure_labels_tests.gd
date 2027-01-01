extends "res://tests/test_case.gd"
## Issue #1527: each technical figure or rule of a hazard lesson is called real, simplified or invented, in the data and on the page.
const Figures=preload("res://game/sim/figure_labels.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Module=preload("res://game/sim/method_module.gd")
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")

func page(game) -> String:
	var words: Array=[game.report_text.text]
	for part in [game.session_panels.story,game.session_panels.briefing]: for label in part.find_children("*","Label",true,false): if not label.is_queued_for_deletion(): words.append(label.text)
	for link in game.report_links.get_children(): if link is Button and not link.is_queued_for_deletion(): words.append(link.text)
	return "\n".join(words)

func shape(entry: Dictionary) -> void:
	check(Figures.problem(entry)=="","the labels of a lesson stand: "+Figures.problem(entry))
	var real: Array=entry.figures.filter(func(figure): return figure.kind=="real")
	for wrong in [["kind","guess","not labelled"],["kind","","not labelled"],["text",{"en":"35 degrees"},"English and Spanish"],["source","https://example.org/","without a dated source"]]:
		var broken: Dictionary=entry.duplicate(true)
		broken.figures[entry.figures.find(real[0])][wrong[0]]=wrong[1]
		check(Figures.problem(broken).contains(wrong[2]),"a figure with %s “%s” is refused: %s" % [wrong[0],wrong[1],Figures.problem(broken)])
	var undated: Dictionary=entry.duplicate(true)
	for source in undated.sources: source.erase("checked")
	check(Figures.problem(undated).contains("dated source"),"a real figure needs the day its source was read")
	var twice: Dictionary=entry.duplicate(true)
	twice.figures.append({"text":{"en":"36","es":"36"},"kind":"invented"})
	check(Figures.problem(twice).contains("part of another"),"no figure gets two labels")
	var module: Dictionary=Module.load_file(Module.DIR+"us9-overtime-pay.json").module.duplicate(true)
	module.figures[0].erase("kind")
	check(Module.module_issue(module).contains("not labelled"),"a method lesson has the same shape and the same check")

## What stands beside the 3D model of the open lesson, with its danger shown; "" when the lesson has no model.
func beside_model(game) -> String:
	for link in game.report_links.get_children():
		if not link is Button or link.is_queued_for_deletion() or link.text!=L.t("Look at it in 3D"): continue
		link.pressed.emit()
		var view: Control=game.view_3d
		view.show_danger()
		var words: String="\n".join(view.find_children("*","Label",true,false).map(func(label): return label.text))
		view.close()
		return words
	return ""

func hazard_pages(game, cases: Array) -> void:
	for spanish in [false,true]:
		L.select_locale("es" if spanish else "en")
		for entry in cases:
			var facts: Dictionary=Ui.Lesson.shown(entry).reduce(func(out, fact): return out.merged({fact:0}),{})
			Ui.played[entry.hash()]=entry.responses.map(func(_response): return facts) # made-up results, so the note about the model shows
			Ui.show_case(game,str(entry.id))
			var before: String=page(game)
			check(before.contains(L.t(Figures.LEGEND)),"%s says what the signs mean" % entry.id)
			var shown: String=before
			for at in entry.responses.size():
				await process_frame # closed pages are freed here; without it every search reads all of them again
				Ui.ask_cost(game,str(entry.id),at,cases) # the costs are read here, before any result
				shown+=page(game)
				Ui.show_case(game,str(entry.id),at)
				shown+=page(game)
			var beside: String=beside_model(game)
			check((beside=="")==Ui.model_for(str(entry.id)).is_empty(),"%s: the page beside the model was read" % entry.id)
			shown+=beside+Results.guide(entry)
			for figure in entry.figures:
				var said: String=str(figure.text.es if spanish else figure.text.en)
				check(shown.contains("%s [%s]" % [said,L.t(Figures.KINDS[figure.kind])]) and not shown.replace("%s [" % said,"").contains(said),"%s: the label stands beside “%s” everywhere" % [entry.id,said])
				if figure.kind=="real": check(shown.contains(str(Figures.source_of(entry,figure).title)) and shown.contains(L.f("Read on %s.",[str(Figures.source_of(entry,figure).checked)])),"%s: “%s” names its source and date" % [entry.id,said])
	L.select_locale("en")

func signs() -> void:
	var words: Dictionary={}
	for kind in Figures.KINDS:
		L.select_locale("en")
		var english: String=L.t(Figures.KINDS[kind])
		L.select_locale("es")
		words[english]=L.t(Figures.KINDS[kind])
		check(english.split(" ").size()==2 and (kind=="real")==(words[english]==english) and words[english][0]==english[0],"a sign and a word in both languages: %s, %s" % [english,words[english]])
		check(preload("res://game/ui/ui_theme.gd").body_font().has_char(english.unicode_at(0)),"the font has the sign of "+kind)
	check(words.size()==3 and L.t(Figures.LEGEND)!=Figures.LEGEND and L.t(Figures.UNLABELLED)!=Figures.UNLABELLED,"three labels, and their promise in Spanish")
	L.select_locale("en")

func module_pages(game) -> void:
	for spanish in [false,true]:
		L.select_locale("es" if spanish else "en")
		var module: Dictionary=Module.load_file(Module.DIR+"us9-overtime-pay.json").module
		var player=Player.open(game,"us9-overtime-pay")
		await process_frame
		var shown: String="\n".join(root.find_children("*","Label",true,false).filter(func(label): return not label.is_queued_for_deletion()).map(func(label): return label.text))
		check(shown.contains(L.t(Figures.LEGEND)),"a method lesson says what the signs mean")
		check(shown.contains("[%s]" % L.t(Figures.KINDS.real)) and Figures.sources(module).all(func(line): return shown.contains(line)),"it shows its real figures with source and date")
		for dialog in root.find_children("*","AcceptDialog",true,false): dialog.queue_free()
		await process_frame
	L.select_locale("en")

func run() -> void:
	L.install()
	L.select_locale("en")
	var cases: Array=Ui.player_cases()
	shape(cases.filter(func(entry): return entry.id=="heat-and-deadline")[0])
	signs()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	await hazard_pages(game,cases)
	await module_pages(game)
	if failures.is_empty(): print("PASS: figure labels %d checks: every figure is called real, simplified or invented, with a word and a sign." % checks)
	quit(int(not failures.is_empty()))
