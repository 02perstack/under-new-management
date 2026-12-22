extends "res://tests/test_case.gd"
## #541 (ACC-4102, ACC-4103, ACC-4260 to ACC-4264): the dilemmas. Results come from the game's own rules, whatever is picked; there
## are no points, each says that it is an unreviewed draft, and the player's floor is left alone. The loop reads every dilemma from its data.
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

## Every text a dilemma can put under "What happened", up to its first {figure}.
func written(value, found: Array) -> Array:
	if value is Dictionary:
		for key in value:
			if key in ["after","else"]: found.append(str(value[key].en).get_slice("{",0))
			written(value[key],found)
	elif value is Array:
		for item in value: written(item,found)
	return found

## A third of all paths, chosen so that the picks of any moments but one are played in every combination.
func paths(moments: Array) -> Array:
	var all: Array=[[]]
	for moment in moments:
		var longer: Array=[]
		for picks in all: for i in moment.options.size(): longer.append(picks+[i])
		all=longer
	return all.filter(func(picks): return picks.reduce(func(total,i): return total+i,0)%3==0)

## Whatever holds for every dilemma, read from its data alone.
func follow(id: String, entry: Dictionary) -> void:
	bilingual(entry,id)
	check(not RoleDay.roles().has(id) and entry.play_goals.is_empty() and entry.review.status=="draft, not reviewed by anyone","ACC-4260: no goals, no score, and marked as an unreviewed draft: "+id)
	check(entry.moments.size() in range(3,6) and entry.moments.all(func(m): return m.options.size() in [2,3]) and entry.tradeoffs.size()>=3,"ACC-4260: a few moments, each with two or three options, and what each road gains and costs: "+id)
	var own: Array=written(entry,[])
	var ends: Dictionary={}
	for picks in paths(entry.moments):
		var end: Dictionary=RoleDay.play(id,picks)
		check(end.done and end.valid and end.debrief.find("{")<0,"ACC-4260: every path ends in a valid state: %s %s %s" % [id,picks,end.debrief])
		for line in end.log: check(line.find("{")<0 and own.any(func(text): return line.begins_with(text)),"ACC-4260: no path tells the player an internal refusal: %s %s %s" % [id,picks,line])
		ends[JSON.stringify(result(entry,end))]=true
	check(ends.size()>=6,"ACC-4260: different picks end differently: %s has %d ends" % [id,ends.size()])
	for moment in entry.moments.size():
		var matters: bool=false
		for road in 2: # from the road of first options, then from the road of last options
			var base: Array=entry.moments.map(func(m): return 0 if road==0 else m.options.size()-1)
			var results: Dictionary={}
			for i in entry.moments[moment].options.size():
				base[moment]=i
				results[str(result(entry,RoleDay.play(id,base)))]=true
			matters=results.size()>1
			if matters: break
		check(matters,"ACC-4260: what is picked at moment %d changes the result: %s" % [moment+1,id])

func result(entry: Dictionary, end: Dictionary) -> Array:
	return entry.play.measures.map(func(key): return end.counts[key])

func run() -> void:
	L.install()
	L.select_locale("en")
	var dilemmas: Dictionary=RoleDay.dilemmas()
	for id in dilemmas: follow(id,dilemmas[id])
	var honest: Dictionary=RoleDay.play(ID,HONEST).counts
	var hidden: Dictionary=RoleDay.play(ID,FALSE_RECORD).counts
	check(honest.unmeasured_sent==0 and honest.refund_count==0 and honest.promise_broken==0,"ACC-4102: a true record keeps doubtful parts in the building: "+str(honest))
	check(hidden.kept>honest.kept and hidden.unmeasured_sent>0 and hidden.refund_count==1,"ACC-4102: a false record is on time, and the parts come back: %s %s" % [hidden,honest])
	check(hidden.bank+hidden.customers_owe>honest.bank+honest.customers_owe and honest.kept>0,"ACC-4102: the pressure is real: by the next morning the false record has cost less: %s %s" % [hidden,honest])
	check(RoleDay.play(ID,[0,2,2]).counts.held_waiting==0,"ACC-4102: a true record is acted on even when nobody was told")
	check(RoleDay.play(ID,[1,1,2]).counts.unmeasured_sent>0,"ACC-4102: a false record undoes the crew's hold")
	check(RoleDay.play(ID,[2,2,2]).counts.held_waiting>0,"ACC-4102: a hold without a reason leaves orders waiting")
	check(RoleDay.play(ID,[0,0,1]).counts.promise_broken==1,"ACC-4102: a promise that the hold cannot keep is broken")
	gift()
	defect()
	fair()
	speak()

	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	for id in dilemmas: for locale in ["en","es"]: await on_screen(id,dilemmas[id],locale)
	L.select_locale("en")
	for failure in failures: printerr(failure)
	print(("PASS: dilemma %d checks: ACC-4102 ACC-4103 ACC-4260 ACC-4261 ACC-4262 ACC-4263 ACC-4264" % checks) if failures.is_empty() else ("FAIL: dilemma %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)

func ends(id: String, picks: Array) -> Dictionary:
	return RoleDay.play(id,picks).counts

## #541 criterion 2: tickets from a supplier's rep. The buying limit, supplier results and trust decide what follows.
func gift() -> void:
	const GIFT="a-suppliers-gift"
	var hidden: Dictionary=ends(GIFT,[2,2,1,1])
	var told: Dictionary=ends(GIFT,[1,0,0,0])
	check(hidden.may_sign==0 and hidden.trust_0<50 and told.may_sign==1 and told.trust_0>50,"ACC-4261: a gift that comes out another way costs the right to sign: %s %s" % [hidden,told])
	check(hidden.next_shift_orders<told.next_shift_orders and hidden.sheet_cost<told.sheet_cost,"ACC-4261: the cheaper load leaves the next day short of metal: %s %s" % [hidden,told])
	check(ends(GIFT,[0,0,1,0]).voice_3>ends(GIFT,[1,0,1,0]).voice_3,"ACC-4261: the same order looks different to Sam once there was a gift")
	check(ends(GIFT,[0,0,2,0]).sheet_cost<ends(GIFT,[0,1,2,0]).sheet_cost,"ACC-4261: Mara chooses by what the supplier file says")

## #541 criterion 3: weak hinge screws in cabinets that have already been delivered. Holds, returns, invoices and trust decide what follows.
func defect() -> void:
	const DEFECT="a-fault-already-delivered"
	var told: Dictionary=ends(DEFECT,[0,0,0,0])
	var silent: Dictionary=ends(DEFECT,[2,2,1,2])
	check(told.doors_unaware==0 and told.trust_0<50 and told.voice_2>50,"ACC-4262: telling at once costs Mara's trust and earns Ren's: "+str(told))
	check(silent.doors_unaware>0 and silent.refund_count==2 and silent.trust_0>50 and silent.voice_2<50,"ACC-4262: silence leaves customers who do not know: "+str(silent))
	check(silent.kept>told.kept and silent.bank>told.bank,"ACC-4262: the pressure is real: by the next evening silence has cost less: %s %s" % [silent,told])
	check(told.doors_out<silent.doors_out,"ACC-4262: stopping before anyone is sure keeps doubtful cabinets in the building")
	check(ends(DEFECT,[0,2,2,0]).doors_unaware==0,"ACC-4262: customers can still be told at the last moment")

## #541 criterion 4: a written warning is wanted today. Machine wear, breakdowns, time off and trust decide what follows.
func fair() -> void:
	const FAIR="a-fair-process"
	var checked: Dictionary=ends(FAIR,[0,0,0,0])
	var warned: Dictionary=ends(FAIR,[2,0,0,0])
	check(checked.assembly_failed==0 and warned.assembly_failed==1 and checked.kept>warned.kept,"ACC-4263: whoever looks first finds the worn machine; otherwise it breaks down: %s %s" % [checked,warned])
	check(warned.trust_0>checked.trust_0 and warned.trust_1<checked.trust_1,"ACC-4263: the pressure is real: Mara trusts a quick warning, Jules does not: %s %s" % [checked,warned])
	check(ends(FAIR,[0,1,0,0]).trust_1<checked.trust_1,"ACC-4263: a private reason passed on costs Jules's trust")
	check(ends(FAIR,[1,2,0,0]).kept>ends(FAIR,[1,0,0,0]).kept,"ACC-4263: a later start for Jules costs orders on time")
	check(ends(FAIR,[0,0,2,0]).trust_1<checked.trust_1 and checked.voice_2<50,"ACC-4263: measuring Ren alike costs Ren's openness; not doing it costs Jules's trust")

## #541 criterion 5: Sam says that Ren signs inspections he has not done. How Sam fares decides whether Jules reports a loose guard next morning.
func speak() -> void:
	const SPEAK="someone-speaks-up"
	var stopped: Dictionary=ends(SPEAK,[0,1,1,0])
	var kind: Dictionary=ends(SPEAK,[2,1,1,0])
	var moved: Dictionary=ends(SPEAK,[2,0,0,1])
	check(stopped.refund_count==0 and kind.refund_count==1 and stopped.kept<kind.kept,"ACC-4264: stopping the orders catches the short panel and costs orders on time: %s %s" % [stopped,kind])
	check(ends(SPEAK,[2,0,1,0]).voice_3<kind.voice_3,"ACC-4264: naming Sam costs Sam's openness")
	check(moved.exposed_minutes>0 and kind.exposed_minutes==0,"ACC-4264: when Sam is named and moved, Jules keeps quiet about the guard: %s %s" % [moved,kind])
	check(moved.sam_cuts==1 and kind.sam_cuts==0,"ACC-4264: the course is a real course")
	check(ends(SPEAK,[2,1,1,1]).voice_2<kind.voice_2,"ACC-4264: a warning costs Ren's openness")
	check(ends(SPEAK,[2,2,0,0]).sent<ends(SPEAK,[2,2,0,1]).sent,"ACC-4264: more time for inspections costs orders")

## One dilemma on the screen, always taking the first option.
func on_screen(id: String, entry: Dictionary, locale: String) -> void:
	L.select_locale(locale)
	var spanish: bool=locale=="es"
	var picks: Array=entry.moments.map(func(_moment): return 0)
	var floor_before: Dictionary=game.model.s.duplicate(true)
	CasesUi.show_list(game)
	press(L.f("Dilemma: %s (draft, not reviewed)",[RoleDay.text(entry.title,spanish)]))
	for moment in entry.moments:
		check(game.report_text.text.contains(RoleDay.text(moment.prompt,spanish).get_slice("{",0)) and game.report_text.text.contains(L.t("This dilemma is a draft. Nobody has reviewed it.")),"ACC-4103: each step shows its question and that it is a draft: %s %s" % [id,locale])
		press(RoleDay.text(moment.options[0].text,spanish))
		await process_frame
	var shown: String=game.report_text.text
	check(shown.contains(RoleDay.play(id,picks,spanish).debrief) and shown.contains(L.t("This dilemma is a draft. Nobody has reviewed it.")),"ACC-4103: the results are on screen: %s %s" % [id,locale])
	check(not shown.contains("[x]") and not shown.contains("[ ]") and not game.shell.settings.has_section_key("role_days",id),"ACC-4103: no goals ticked and no best kept: "+id)
	if spanish: check(not shown.contains("What happened") and not shown.contains("This dilemma"),"ACC-4103: no English left: "+id)
	check(game.model.s==floor_before,"ACC-4103: the player's own floor is untouched: "+id)
	press(L.t("Play the day again"))
	check(game.report_text.text.contains(RoleDay.text(entry.moments[0].prompt,spanish).get_slice("{",0)),"ACC-4103: it can be played again: "+id)
	press(L.t("All case files"))
	check(game.report_links.get_children().any(func(b): return b.text==L.t("Method modules (draft, not reviewed)")),"ACC-4103: the way back leads to the case files: "+id)
