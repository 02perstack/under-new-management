extends "res://tests/test_case.gd"
## ACC-1234 (#154): a case plays end to end in a language added by a translation pack.

const Packs=preload("res://game/ui/translation_pack.gd")
const L=preload("res://game/ui/localization.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func pack(messages: Dictionary) -> Dictionary:
	return {"format":Packs.FORMAT,"version":1,"locale":"fr","name":"Français","messages":messages}

func play(game, source: String) -> String:
	assert(game.start_workplace_case(source).is_empty())
	while not game.model.shift_ended(): game.model.tick()
	return JSON.stringify(game.model.s,"",true)

func run() -> void:
	Packs.remove("fr")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var case_data: Dictionary=JSON.parse_string(Scenario.template())
	case_data.brief="Keep every promise."
	case_data.hints=["Watch Assembly."]
	var source: String=JSON.stringify(case_data)
	var english: String=play(game,source)

	var messages={"Keep every promise.":"Tenez chaque promesse.","Watch Assembly.":"Surveillez l'assemblage.","Hint: %s":"Indice : %s",
		"SITE CASES":"DOSSIERS DU SITE","CASE BRIEF":"RÉSUMÉ DU CAS","Language":"Langue","Panel batch":"Lot de panneaux","Back":""}
	for code in ["esu","zh_Hans","en_GB","es_MX","zh_Hant_TW","es_419"]:
		var variant=pack(messages)
		variant.locale=code
		check(not Packs.parse(JSON.stringify(variant)).has("error"),"accepted locale "+code)
	messages["Mon"]="lun."
	messages["%s shipped %d (100%%)"]="%2$d (100%%) par %1$s"
	for invalid in ["%1$s %1$s","%2$s %1$d","%2$d","%3$d %1$s","%s %2$d"]:
		check(not Packs.valid_message("%s %d",invalid),"reject malformed numbered arguments "+invalid)
	var french=pack(messages)
	french.formats={"decimal":",","group":" ","symbol":"EUR","position":"after"}
	check(not Packs.install(JSON.stringify(french)).has("error"),"the pack installs")
	L.load_packs()
	check(L.languages().map(func(row): return row[0])==["en","es","fr"] and L.select_locale("fr"),"French can be chosen")
	check(L.f("%s shipped %d (100%%)",["Al",4])=="4 (100%) par Al","reorder arguments and keep percent signs")
	check(L.weekday_short("Monday")=="lun." and L.weekday_short("Tuesday")=="Tue","weekday overrides and fallback")
	check(L.money_cents(1234.56)=="1 234,56\u00a0EUR" and L.num(1.5)=="1,5","pack display formats")
	french.formats.group=","
	check(Packs.parse(JSON.stringify(french)).has("error"),"ambiguous separators refused")
	check(L.t("CASE BRIEF")=="RÉSUMÉ DU CAS" and L.job("Panel batch")=="Lot de panneaux","interface and case text translate")
	check(L.t("Back")=="Back" and L.t("Mounting plate batch")=="Mounting plate batch","a missing or empty message stays English, not Spanish")
	var event: String="A line nothing translates."
	check(L.dynamic(event)==event,"an untranslated saved event reads in English")

	check(play(game,source)==english,"the translated case ends in the same state: measurements and saved events are unchanged")
	game.people_surface.show_cases()
	await process_frame
	var shown: String=game.report_text.text
	check(shown.contains("Tenez chaque promesse.") and shown.contains("Indice : Surveillez l'assemblage."),"the case page reads in French: "+shown.left(300))
	game.shell.open_settings()
	await process_frame
	var lists: Array=game.shell.menu_box.find_children("*","OptionButton",true,false).map(func(node): return [node.get_parent().get_child(0).text,node.text])
	check(lists.has(["Langue","Français"]),"Settings shows the language: "+str(lists))
	game.shell.open_title()
	await process_frame

	for bad in [{"Hint: %s":"Indice : %d"},{"Hint: %s":"Indice"},{"CASE BRIEF":"50 % RÉSUMÉ"},{"CASE BRIEF":"[url=x]a[/url]"},{"CASE BRIEF":"voir https://example.invalid"},{"CASE BRIEF":7}]:
		check(Packs.parse(JSON.stringify(pack(bad))).has("error"),"refused: "+str(bad))
	for change in [{"locale":"es"},{"locale":"../x"},{"name":""},{"script":"x"},{"messages":{}}]:
		var candidate: Dictionary=pack(messages)
		candidate.merge(change,true)
		check(Packs.parse(JSON.stringify(candidate)).has("error"),"refused: "+str(change.keys()))
	var saved: String=Packs.template(L.TABLES,Packs.case_texts(game.model))
	var template: Dictionary=Packs.parse(saved)
	check(saved.to_utf8_buffer().size()*3<Packs.MAX_BYTES and template.get("messages",{}).size()*1.2<Packs.MAX_MESSAGES,"a full pack fits with two bytes a letter, and the game has room to grow: %d bytes, %d messages" % [saved.to_utf8_buffer().size(),template.get("messages",{}).size()])
	check(not template.has("error") and template.messages.has("Keep every promise.") and template.messages.size()>1000,"the saved template is a valid pack: "+str(template.get("error","")))
	check(Packs.valid_catalogue(Packs.catalogue_english("catalogue.r06.note"),"La formación cruzada es 50% más rápida") and not Packs.valid_catalogue(Packs.catalogue_english("catalogue.r06.note"),"[url=x]a[/url]") and Packs.catalogue_english("catalogue.").is_empty(),"#1002: a catalogue translation is checked against its English, not its id")
	var blank: Dictionary=JSON.parse_string(Packs.template(L.TABLES))
	var catalogue_keys: Array=blank.messages.keys().filter(func(key): return str(key).begins_with("catalogue."))
	check(catalogue_keys.size()>100 and catalogue_keys.all(func(key): return not str(blank.messages[key]).is_empty()),"#1002: every catalogue entry in the template shows its English")
	check(blank.messages["catalogue.m00.name"]=="Horizontal band saw" and blank.messages["catalogue.stage.0.long"]=="Cutting & stock prep" and blank.messages["catalogue.department.quality.name"]=="Quality" and blank.messages["catalogue.direction.in"]=="In","#1002: catalogue entries carry the catalogue's own English: "+str([blank.messages["catalogue.m00.name"],blank.messages["catalogue.stage.0.long"],blank.messages["catalogue.direction.in"]]))

	Packs.remove("fr")
	L.load_packs()
	check(not L.select_locale("fr") and L.select_locale("en") and L.languages().size()==2,"removing the pack removes the language")
	if failures.is_empty(): print("PASS: a case plays end to end in an installed translation pack with English fallback and unchanged measurements.")
	quit(0 if failures.is_empty() else 1)
