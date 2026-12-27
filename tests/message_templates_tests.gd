extends "res://tests/test_case.gd"
## ACC-2142..2145 (#83, #999, #1002): composed play messages translate through declared templates (no Spanish-only
## regex), keep names exactly as written, translate in a pack language, and the blank pack template shows every
## interface string with its English.

const L=preload("res://game/ui/localization.gd")
const Es=preload("res://game/ui/localization_es.gd")
const EventText=preload("res://game/sim/event_text.gd")
const Packs=preload("res://game/ui/translation_pack.gd")
const Interface=preload("res://game/ui/interface_strings.gd")

## Spanish-only regex patterns still left (#999). Converting one lowers this; a new one fails the suite.
const PATTERNS_LEFT=147

func sample(template: String) -> Array:
	return EventText.kinds(template).map(func(kind): return 7 if kind=="d" else "Ana")

func run() -> void:
	L.install()
	L.select_locale("es")
	# ACC-2142: every converted message has Spanish with the same placeholders, and a logged line reads through it.
	var other_keys: Dictionary={}
	for table in L.TABLES:
		if table!=Es.EVENTS: other_keys.merge(table)
	for template in EventText.MESSAGES:
		var kinds: String=EventText.MESSAGES[template]
		var spanish: String=L.spanish_entry(template)
		check(not spanish.is_empty() and EventText.kinds(spanish)==EventText.kinds(template),"Spanish keeps the placeholders of: "+template)
		check(kinds.length()==EventText.kinds(template).size(),"every argument has a kind: "+template)
		check(not (Es.EVENTS.has(template) and other_keys.has(template)) and template not in EventText.TEMPLATES,"declared once: "+template)
		var line: String=template % sample(template)
		check(L.dynamic(line)==L.f(template,sample(template)),"a logged line translates through its template: "+line+" -> "+L.dynamic(line))
	# #1004: a shorter template used to take these lines apart and leave half of each in English.
	for whole in [["Ana Ruiz and Jo are assigned to 30m of Welding practice. Sign-off follows.","Ana Ruiz y Jo dedicarán 30 min a practicar Soldadura. Después se requiere aprobación."],
		["This huddle is already recorded.","Esta reunión ya está registrada."],
		["No operator qualified for Welding is available for Shaft.","No hay ningún operario cualificado para Soldadura disponible para Shaft."]]:
		check(L.dynamic(whole[0])==whole[1],"#1004: the whole line is in Spanish: "+L.dynamic(whole[0]))
	check(Es.PATTERNS.size()<=PATTERNS_LEFT,"#999: no new Spanish-only pattern (%d left)" % Es.PATTERNS.size())
	check(EventText.MESSAGES.size()>=350,"#83: the converted messages are declared (%d)" % EventText.MESSAGES.size())

	# ACC-2143 (Stage 69 IL04): a name stays exactly as written even when it is also an interface word, and a
	# number keeps the digits it was logged with.
	var handover: String="%s took over handover %d at minute %d; unwritten facts are found by minute %d unless inspected."
	check(EventText.MESSAGES.get(handover,"")=="onnn","the worker name is declared opaque")
	for name in ["Back","Back %s ñ «x»","Continue"]:
		var shown: String=L.dynamic(handover % [name,3,40,95])
		check(shown.begins_with(name+" recibió el traspaso 3"),"a name is shown as written: "+shown)
	check(L.dynamic("Order 05 needs a replacement batch.").contains("05"),"a zero-padded order keeps its digits: "+L.dynamic("Order 05 needs a replacement batch."))
	var broken: String=L.dynamic("Assembly is broken and unrepaired")
	check(broken.begins_with(L.t("Assembly")) and broken!="Assembly is broken and unrepaired","translatable text still translates: "+broken)
	check(L.untranslated_parts(handover % ["Zoë",1,2,3]).is_empty(),"an opaque name is not a coverage miss")

	# ACC-2144 (#999): a pack language translates a converted message; English locale is unchanged.
	Packs.remove("fr")
	var pack: Dictionary={"format":Packs.FORMAT,"version":1,"locale":"fr","name":"Français",
		"messages":{handover:"%s a repris la relève %d à la minute %d ; les faits non écrits apparaissent à la minute %d sauf inspection.","Report %d escalated to the owner.":"Rapport %d transmis au propriétaire."}}
	check(not Packs.install(JSON.stringify(pack)).has("error"),"the pack installs")
	L.load_packs()
	check(L.select_locale("fr"),"the pack language is selectable")
	check(L.dynamic(handover % ["Back",3,40,95]).begins_with("Back a repris la relève 3 à la minute 40"),"pack: "+L.dynamic(handover % ["Back",3,40,95]))
	check(L.dynamic("Report 12 escalated to the owner.")=="Rapport 12 transmis au propriétaire.","pack translates a converted message")
	L.select_locale("en")
	check(L.dynamic("Report 12 escalated to the owner.")=="Report 12 escalated to the owner.","English is unchanged")
	Packs.remove("fr")
	L.load_packs()

	# ACC-2145 (#1002): the blank template carries converted messages and every interface string set in code.
	var blank: Dictionary=JSON.parse_string(Packs.template(L.TABLES))
	check(blank.messages.get(handover,"")==handover,"the template shows a converted message's English")
	var missing: Array=[]
	for text in shown_strings():
		if not blank.messages.has(text): missing.append(text)
	check(missing.is_empty(),"interface strings missing from the template; add them to game/ui/interface_strings.gd: "+JSON.stringify(missing))
	check(Interface.TEXTS.all(func(text): return blank.messages.get(text,"")==text),"each code-set string shows its English")

	if failures.is_empty(): print("PASS: composed messages translate through templates and the pack template shows its English (%d checks)" % checks)
	else:
		for failure in failures: printerr("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)

## Literal text the code puts on screen: localiser calls and Control text Godot translates on its own.
func shown_strings() -> Array:
	var shown=RegEx.create_from_string("(?:\\b(?:text|tooltip_text|placeholder_text|title|ok_button_text|cancel_button_text|dialog_text)\\s*=\\s*|add_item\\(|add_tab\\(|L\\.(?:t|f)\\()\"((?:[^\"\\\\]|\\\\.)*)\"")
	var letters=RegEx.create_from_string("[A-Za-z]{2}")
	var out: Dictionary={}
	for path in sources("res://game"):
		for found in shown.search_all(FileAccess.get_file_as_string(path)):
			var text: String=found.get_string(1).c_unescape()
			if letters.search(text)!=null: out[text]=true
	return out.keys()

func sources(folder: String) -> Array:
	var out: Array=[]
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"): out.append(folder+"/"+file)
	for sub in DirAccess.get_directories_at(folder): out+=sources(folder+"/"+sub)
	return out
