extends "res://tests/test_case.gd"
## #1703: every file in Training/library passes the automatic check, the public list matches the files, and a player finds, checks and shares a case.
const Pack=preload("res://game/sim/content_pack.gd")
const CaseLibrary=preload("res://game/sim/case_library.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")
const PAGE="res://docs/SHARED_CASES.md"

var game

func run() -> void:
	files()
	refusals()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for locale in ["en","es"]:
		L.select_locale(locale)
		listed()
		await process_frame
	L.select_locale("en")
	await share()
	if failures.is_empty(): print("PASS: %d checks: shared cases are checked file by file, listed with maintainer, licence, length and who checked them, and a player shares a case of their own (ACC-6082)." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func pack_of(file: String) -> Dictionary:
	return Pack.parse(FileAccess.get_file_as_string(CaseLibrary.FOLDER.path_join(file)))

## The check that a submitted case goes through: one file in the folder, and this suite says what is wrong with it.
func files() -> void:
	var rows: Array=[]
	var names: Array=CaseLibrary.files()
	check(not names.is_empty(),"the library has a case")
	for file in names:
		var checked: Dictionary=pack_of(file)
		check(checked.has("pack"),"%s: %s" % [file,checked.get("error","")])
		if not checked.has("pack"): continue
		var pack: Dictionary=checked.pack
		check(pack.id+".json"==file,file+" carries the identifier of its pack")
		var found: Array=CaseLibrary.problems(pack)
		check(found.is_empty(),file+": "+str(found))
		if not pack.has("about"): continue
		check(CaseLibrary.is_shared(pack),file+" stands in the library of the game")
		var who: Array=CaseLibrary.checks(pack).map(func(row): return "%s, %s" % [row.name,row.on])
		rows.append("| %s | %s | %d | %s | %s | %s |" % [pack.name,L_en(pack.about.setting),int(pack.about.minutes),pack.about.licence,pack.about.maintainer,"nobody yet" if who.is_empty() else "; ".join(who)])
	var page: String=FileAccess.get_file_as_string(PAGE).replace("\r\n","\n")
	var table: String=page.get_slice("<!-- list -->\n",1)
	check(table.strip_edges()=="\n".join(["| Case | Setting | Minutes | Licence | Maintainer | Checked by |","|---|---|---|---|---|---|"]+rows),"docs/SHARED_CASES.md lists the cases as they are. Its table should be:\n"+"\n".join(rows))
	var noted=JSON.parse_string(FileAccess.get_file_as_string(CaseLibrary.FOLDER.path_join(CaseLibrary.CHECKS)))
	for row in noted.checks:
		check(row.keys()==["id","digest","name","did","on"] and row.on.length()==10 and Pack.valid_name(row.name) and names.has(row.id+".json"),"a check names the case, the person, what they did and the day: "+str(row))

func L_en(text) -> String:
	return text.en if text is Dictionary else text

func example() -> Dictionary:
	return pack_of("reading-room-shelves.json").pack

func refusals() -> void:
	for change in [["minutes",3,"minutes"],["minutes","20","minutes"],["licence","All rights reserved","licence"],["licence",7,"licence"],["maintainer"," ","looks after"],["setting","","where"],["setting","x".repeat(601),"where"],
			["setting","See https://example.org","damaged"],["made_with",["Ana, welder"],"agreed"],["made_with",[""],"took part"],["agreed","yes","agreed"],["email","x","damaged"]]:
		var pack: Dictionary=example()
		pack.about[change[0]]=change[1]
		check(Pack.validate_pack(pack).get("error","").contains(change[2]),"%s=%s is refused: %s" % [change[0],change[1],Pack.validate_pack(pack).get("error","")])
	var agreed: Dictionary=example()
	agreed.about.merge({"made_with":["Ana, welder"],"agreed":true})
	check(Pack.validate_pack(agreed).has("pack"),"people who agreed can be named")
	check(CaseLibrary.checks(agreed,[{"id":agreed.id,"digest":CaseLibrary.digest(example()),"name":"A"}]).is_empty(),"a case that changed since it was checked counts as unchecked")
	check(CaseLibrary.checks(example(),[{"id":agreed.id,"digest":CaseLibrary.digest(example()),"name":"A"}]).size()==1,"an unchanged case keeps its check")
	check(not CaseLibrary.is_shared(agreed),"a changed copy is not the shared case")
	var silent: Dictionary=example()
	silent.erase("about")
	check(CaseLibrary.problems(silent).size()==1,"a pack without setting, licence and maintainer does not pass")
	var address: Dictionary=example()
	address.scenarios[0].scenario.brief="Questions to\nana@example.org please"
	check(CaseLibrary.problems(address).size()==1 and CaseLibrary.problems(address)[0].detail=="ana@example.org","an address is found and named")

func library() -> ConfirmationDialog:
	return game.get_children().filter(func(child): return child is ConfirmationDialog and not child.is_queued_for_deletion() and child.find_child("CasePicker",true,false)!=null).back()

func listed() -> void:
	var dialog: ConfirmationDialog=game.casual_mode.open_workshop_library()
	var picker: ItemList=dialog.find_child("CasePicker",true,false)
	var source: OptionButton=dialog.find_child("CaseSource",true,false)
	var all: int=picker.item_count
	source.select(1)
	source.item_selected.emit(1)
	check(picker.item_count==CaseLibrary.shared().reduce(func(sum,pack): return sum+(1 if pack.has("season") else pack.scenarios.size()+int(pack.has("campaign"))),0) and picker.item_count<all,"the filter leaves the shared cases")
	var row: int=range(picker.item_count).filter(func(index): return picker.get_item_text(index).begins_with(L.t("Shelves for the reading room")))[0]
	var facts: String=picker.get_item_text(row).get_slice("\n",1)
	check(facts==("Compartido · 25 min · sin revisar · Responsable: %s" if L.spanish() else "Shared · 25 min · not checked · Maintainer: %s") % L.t("The project, as an example"),facts)
	picker.select(row)
	picker.item_selected.emit(row)
	var told: String=dialog.find_children("*","Label",true,false).filter(func(label): return label.text.contains("MIT")).map(func(label): return label.text)[0]
	check(told.contains("biblioteca de un pueblo" if L.spanish() else "town library") and told.contains("Nadie ha revisado" if L.spanish() else "Nobody has checked this case yet."),told)
	var remove: Button=dialog.find_children("*","Button",true,false).filter(func(button): return button.text=="Remove pack…")[0]
	check(remove.disabled and remove.tooltip_text=="This case comes with the game.","a case of the game cannot be removed")
	source.select(2)
	source.item_selected.emit(2)
	check(picker.item_count==0 and dialog.find_children("*","Label",true,false).any(func(label): return label.text==L.t("Nobody has checked a shared case yet.")),"no case claims a check that nobody made")
	dialog.queue_free()

func share() -> void:
	var dialog: ConfirmationDialog=game.casual_mode.open_workshop_library()
	dialog.find_child("ShareCase",true,false).pressed.emit()
	var form: ConfirmationDialog=dialog.find_children("*","ConfirmationDialog",true,false).back()
	var at=func(key: String): return form.find_child(key,true,false)
	var own: Dictionary=JSON.parse_string(Scenario.template())
	own.name="My bench"
	var from: String=ProjectSettings.globalize_path("user://my-bench.json")
	var file=FileAccess.open(from,FileAccess.WRITE)
	file.store_string(JSON.stringify(own))
	file.close()
	at.call("ShareFile").pressed.emit()
	form.find_children("*","FileDialog",true,false).back().file_selected.emit(from)
	await process_frame
	check(at.call("ShareWhich").get_item_text(at.call("ShareWhich").selected)=="My bench" and at.call("ShareSetting").text.is_empty(),"a scenario file becomes the case to share")
	form.confirmed.emit()
	check(at.call("ShareFeedback").text.contains("where the case happens"),at.call("ShareFeedback").text)
	at.call("ShareSetting").text="A workshop I made up. Write to me@example.org"
	at.call("ShareMaintainer").text="Kim"
	at.call("ShareMinutes").value=40
	at.call("SharePeople").text="Ana, welder\n\n"
	form.confirmed.emit()
	check(at.call("ShareFeedback").text.contains("agreed"),"nobody is named without their agreement: "+at.call("ShareFeedback").text)
	at.call("ShareAgreed").button_pressed=true
	form.confirmed.emit()
	check(at.call("ShareFeedback").text.contains("me@example.org") and Pack.load_installed().packs.is_empty(),"an address stops the case: "+at.call("ShareFeedback").text)
	at.call("ShareSetting").text="A workshop I made up."
	form.confirmed.emit()
	var saved: String=ProjectSettings.globalize_path("user://shared.json")
	form.find_children("*","FileDialog",true,false).back().file_selected.emit(saved)
	await process_frame
	await process_frame
	var pack: Dictionary=Pack.parse(FileAccess.get_file_as_string(saved)).get("pack",{})
	check(pack.get("about",{}).get("maintainer")=="Kim" and pack.about.made_with==["Ana, welder"] and int(pack.about.minutes)==40 and CaseLibrary.problems(pack).is_empty(),"the file passes the same check: "+str(pack.get("about")))
	check(Pack.load_installed().packs.map(func(row): return row.id)==[pack.id] and game.status.text.contains("My bench passed the check"),game.status.text)
	var picker: ItemList=library().find_child("CasePicker",true,false)
	check(range(picker.item_count).any(func(index): return picker.get_item_text(index)=="My bench\nImported · 40 min · not checked · Maintainer: Kim"),"the list shows the case and its maintainer")
	for path in [from,saved]: DirAccess.remove_absolute(path)
