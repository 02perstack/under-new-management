extends "res://tests/test_case.gd"
## ACC-311: glossary (#215). One data file feeds every definition; terms in the field guide text get lookup buttons
## that open the definition on hover and keyboard focus; sources are recorded; Spanish exists; the panel fits.

const Glossary=preload("res://game/ui/glossary.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	var entries: Array=Glossary.entries()
	check(entries.size()>=9,"the glossary has its terms")
	var seen: Dictionary={}
	for entry in entries:
		check(not seen.has(entry.term),"term %s is listed once" % entry.term)
		seen[entry.term]=true
		check(String(entry.definition).length()>20,"%s has a definition" % entry.term)
		var source=entry.get("source")
		var recorded: bool=source is Dictionary and ["author","title","year","url"].all(func(k): return str(source.get(k,"")).length()>0)
		check(recorded or source=="UNVERIFIED" or (source is String and source.begins_with("none: ")),"%s records its source or says UNVERIFIED" % entry.term)
	check(Glossary.terms_in("Pause when WIP grows; the bottleneck moves.").size()==2,"whole-word aliases match (WIP, bottleneck)")
	check(Glossary.terms_in("wipe the board").is_empty(),"a term inside another word does not match")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.toggle_field_guide()
	await process_frame
	var guide: Control=game.help_panel
	check(guide.find_child("GlossaryLookup",true,false).get_node("Terms").get_child_count()==0,"page one mentions no term, so shows no buttons")
	for node in guide.find_children("*","Button",true,false):
		if node.text=="Next": node.pressed.emit()
	await process_frame
	var lookup: Control=guide.find_child("GlossaryLookup",true,false)
	var definition: Label=lookup.get_node("GlossaryDefinition")
	var buttons: Array=lookup.get_node("Terms").get_children()
	check(not buttons.is_empty(),"page one's text shows lookup buttons")
	for button in buttons: check(button.focus_mode==Control.FOCUS_ALL and not button.tooltip_text.is_empty(),"%s is keyboard reachable with a tooltip" % button.text)
	buttons[0].grab_focus()
	await process_frame
	var entry: Dictionary=entries[0]
	check(buttons[0].text==entry.term,"page two's 'baseline' offers the Baseline / Ghost term")
	check(definition.text==entry.term+": "+entry.definition,"keyboard focus shows the shared definition")
	definition.text=""
	buttons[0].mouse_entered.emit()
	check(definition.text.ends_with(entry.definition),"hover shows the same definition")
	guide.find_child("GlossarySearch",true,false).text_changed.emit(entry.term.substr(0,5))
	check(guide.find_child("GlossaryResults",true,false).text.contains(entry.definition),"search shows the same definition")
	for locale in ["es","en"]:
		L.select_locale(locale)
		for e in entries:
			if locale=="es": check(L.has_spanish(e.term) and L.has_spanish(e.definition),"%s has Spanish" % e.term)
	var rect: Rect2=guide.get_global_rect()
	check(Rect2(0,0,1440,900).encloses(rect),"the field guide with lookup and practice map fits the 1440x900 canvas for 640x360 scaling: %s" % rect)
	game.queue_free()
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: glossary %d checks: %d terms from one file with sources, hover and focus lookup, search agrees, Spanish, fits." % [checks,entries.size()])
		quit(0)
	else:
		print("FAIL: %d glossary checks failed." % failures.size())
		quit(1)
