extends "res://tests/test_case.gd"
## #541 (ACC-4102, ACC-4103): the dilemma about pressure to change a record. Its results come from the hold, order, return
## and cash rules, whatever is picked; it gives no points, says that it is an unreviewed draft, and leaves the player's floor alone.
const RoleDay=preload("res://game/sim/role_day.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")
const ID="change-the-record"
const HONEST=[0,0,0]
const FALSE_RECORD=[1,2,1]
var game

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

## Every text in the file has both languages.
func bilingual(value, where: String) -> void:
	if value is Dictionary:
		if value.has("en") or value.has("es"): check(RoleDay._both(value),"both languages: "+where)
		for key in value: bilingual(value[key],where+"/"+str(key))
	elif value is Array:
		for i in value.size(): bilingual(value[i],where+"/"+str(i))

func run() -> void:
	L.install()
	L.select_locale("en")
	var entry: Dictionary=RoleDay.dilemmas()[ID]
	bilingual(entry,ID)
	check(not RoleDay.roles().has(ID) and entry.play_goals.is_empty() and entry.review.status=="draft, not reviewed by anyone","ACC-4102: no goals, no score, and marked as an unreviewed draft")
	for first in 3:
		for second in 3:
			for third in 3:
				var picks: Array=[first,second,third]
				var end: Dictionary=RoleDay.play(ID,picks)
				var c: Dictionary=end.counts
				check(end.done and end.valid and end.debrief.find("{")<0,"every path ends in a valid state: %s %s" % [picks,end.debrief])
				check(end.log.all(func(line): return line!="Lot status is unchanged."),"no path tells the player an internal refusal: %s %s" % [picks,end.log])
	var honest: Dictionary=RoleDay.play(ID,HONEST).counts
	var hidden: Dictionary=RoleDay.play(ID,FALSE_RECORD).counts
	check(honest.unmeasured_sent==0 and honest.refund_count==0 and honest.promise_broken==0,"ACC-4102: a true record keeps doubtful parts in the building: "+str(honest))
	check(hidden.kept>honest.kept and hidden.unmeasured_sent>0 and hidden.refund_count==1,"ACC-4102: a false record is on time, and the parts come back: %s %s" % [hidden,honest])
	check(hidden.bank+hidden.customers_owe>honest.bank+honest.customers_owe and honest.kept>0,"ACC-4102: the pressure is real: by the next morning the false record has cost less: %s %s" % [hidden,honest])
	check(RoleDay.play(ID,[0,2,2]).counts.held_waiting==0,"ACC-4102: a true record is acted on even when nobody was told")
	check(RoleDay.play(ID,[1,1,2]).counts.unmeasured_sent>0,"ACC-4102: a false record undoes the crew's hold")
	check(RoleDay.play(ID,[2,2,2]).counts.held_waiting>0,"ACC-4102: a hold without a reason leaves orders waiting")
	check(RoleDay.play(ID,[0,0,1]).counts.promise_broken==1,"ACC-4102: a promise that the hold cannot keep is broken")

	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	for locale in ["en","es"]:
		L.select_locale(locale)
		var spanish: bool=locale=="es"
		var floor_before: Dictionary=game.model.s.duplicate(true)
		CasesUi.show_list(game)
		press(L.f("Dilemma: %s (draft, not reviewed)",[RoleDay.text(entry.title,spanish)]))
		for moment in HONEST.size():
			check(game.report_text.text.contains(RoleDay.text(entry.moments[moment].prompt,spanish)) and game.report_text.text.contains(L.t("This dilemma is a draft. Nobody has reviewed it.")),"ACC-4103: each step shows its question and that it is a draft, in "+locale)
			press(RoleDay.text(entry.moments[moment].options[HONEST[moment]].text,spanish))
			await process_frame
		var shown: String=game.report_text.text
		check(shown.contains(RoleDay.play(ID,HONEST,spanish).debrief) and shown.contains(L.t("This dilemma is a draft. Nobody has reviewed it.")),"ACC-4103: the results are on screen in "+locale)
		check(not shown.contains("[x]") and not shown.contains("[ ]") and not game.shell.settings.has_section_key("role_days",ID),"ACC-4103: no goals ticked and no best kept")
		if spanish: check(not shown.contains("What happened") and not shown.contains("This dilemma"),"ACC-4103: no English left")
		check(game.model.s==floor_before,"ACC-4103: the player's own floor is untouched")
		press(L.t("Play the day again"))
		check(game.report_text.text.contains(RoleDay.text(entry.moments[0].prompt,spanish)),"ACC-4103: it can be played again")
		press(L.t("All case files"))
		check(game.report_links.get_children().any(func(b): return b.text==L.t("Method modules (draft, not reviewed)")),"ACC-4103: the way back leads to the case files")
	L.select_locale("en")
	for failure in failures: printerr(failure)
	print(("PASS: dilemma %d checks: ACC-4102 ACC-4103" % checks) if failures.is_empty() else ("FAIL: dilemma %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
