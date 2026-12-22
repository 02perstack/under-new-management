extends "res://tests/test_case.gd"
## #1004: the planner dialogs are in Spanish. Every player-facing string in the shift plan and Ghost plan
## compare dialogs (game/ui files whose names contain "plan", but not "plant") and in the JSON exchange they
## call has a Spanish entry, so a new planner string without one fails here. English stays the fallback.

const L=preload("res://game/ui/localization.gd")

## Text that reaches the screen as a variable rather than a literal the scan can see.
const EXTRA=["Current factory"]
const CALLED=["game/ui/document_exchange.gd","game/ui/experiment_ui.gd"]

func run() -> void:
	L.install()
	L.select_locale("en")
	var scanned: int=coverage()
	L.select_locale("es")
	check(L.t("Automatic")=="Automático" and L.t("Compare")=="Comparar","the planner dialogs show Spanish when the locale is es")
	check(L.f("%d open orders · WIP limit %d · %s dispatch",[3,8,"batch"])=="3 pedidos abiertos · límite de trabajo en curso 8 · despacho: batch","a formatted planner line is filled in Spanish")
	for change in ["Install Saw","Relocate Saw","Upgrade Saw to Mk 2","Fit fixture on Saw","Remove Saw","Links 1 → 2","No layout or staffing changes","Supplier delay: plan preferred (control: tie)."]:
		check(L.dynamic(change)!=change,"what a plan changes is in Spanish: "+L.dynamic(change))
	L.select_locale("en")
	check(L.t("Automatic")=="Automatic","English fallback for a planner string")
	if failures.is_empty():
		print("PASS: planner Spanish %d checks: %d planner strings in the shift plan and Ghost plan compare dialogs have Spanish, English fallback kept." % [checks,scanned])
		quit(0)
	else:
		print("FAIL: %d planner Spanish checks failed." % failures.size())
		quit(1)

## Scans the planner dialog sources for their literals: labels and titles, button and dialog text, picker
## items, status lines, JSON error results and the L.t / L.f / Localization.t / Localization.f calls.
func coverage() -> int:
	var shown=RegEx.create_from_string("(?:\\b(?:text|title|ok_button_text|cancel_button_text|dialog_text|prefix|tooltip_text|accessibility_name)\\s*=\\s*|add_item\\(|set_status\\(|\"error\"\\s*:\\s*|(?:Localization|L)\\.(?:t|f)\\(\\s*)\"((?:[^\"\\\\]|\\\\.)*)\"")
	var letters=RegEx.create_from_string("[A-Za-z]{2}")
	var files: Array[String]=[]
	for file in DirAccess.get_files_at("res://game/ui"):
		if file.ends_with(".gd") and file.contains("plan") and not file.contains("plant"): files.append("game/ui/"+file)
	files.append_array(CALLED)
	check(files.has("game/ui/shift_plan_ui.gd") and files.has("game/ui/ghost_plan_compare.gd"),"the planner dialogs are found: "+str(files))
	var total: int=0
	for path in files:
		var source: String=FileAccess.get_file_as_string("res://"+path)
		for found in shown.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			if letters.search(text)==null: continue
			check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,text])
			total+=1
	# The experiment desk also answers from variables and conditions, so every sentence in its file is looked at.
	for found in RegEx.create_from_string("\"([A-Z][^\"\\\\]* [^\"]*)\"").search_all(FileAccess.get_file_as_string("res://game/ui/experiment_ui.gd")):
		check(L.has_spanish(found.get_string(1).c_unescape()) or L.untranslated_parts(found.get_string(1).c_unescape()).is_empty(),"the experiment desk: no Spanish for \"%s\"" % found.get_string(1))
	for text in EXTRA: check(L.has_spanish(text),"no Spanish for \"%s\"" % text)
	check(total>=60,"the planner scan finds its strings (%d)" % total)
	return total
