extends "res://tests/test_case.gd"
## #541 (ACC-4102, ACC-4103, ACC-4260 to ACC-4264) and #543 (ACC-4725): the dilemmas. Results come from the game's own rules, whatever is picked; there
## are no points, each says that it is an unreviewed draft, and the player's floor is left alone. The loop reads every dilemma from its data.
const RoleDay=preload("res://game/sim/role_day.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")
const ID="change-the-record"
const HONEST=[0,0,0]
const FALSE_RECORD=[1,2,1]
var game

## Each road is played once in a suite; a result is read, never changed.
var known: Dictionary={}
func played(id: String, picks: Array, spanish: bool=false) -> Dictionary:
	var key: Array=[id,picks.duplicate(),spanish]
	if not known.has(key): known[key]=RoleDay.play(id,picks,spanish)
	return known[key]

func press(text: String) -> void:
	for node in game.report_links.get_children()+[game.report_back]:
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
	var opening=preload("res://game/sim/simulation.gd").new()
	if entry.play.setup.has("business"): RoleDay._setup(opening,entry.play.setup)
	check(entry.play.setup.get("appoint",[]).all(func(named): return opening.s.get("delegation",{}).get("roles",{}).has(named.role)),"everybody whom the setup appoints is qualified and appointed: "+id)
	var own: Array=written(entry,[])
	var ends: Dictionary={}
	for picks in paths(entry.moments):
		var end: Dictionary=played(id,picks)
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
				results[str(result(entry,played(id,base)))]=true
			matters=results.size()>1
			if matters: break
		check(matters,"ACC-4260: what is picked at moment %d changes the result: %s" % [moment+1,id])

func result(entry: Dictionary, end: Dictionary) -> Array:
	return entry.play.measures.map(func(key): return end.counts[key])

## The dilemmas this suite plays; dilemma_limits_tests.gd and the people suites play the others, so that neither takes long.
const APART=["a-hospital-under-water","past-the-limit","a-step-nobody-can-explain"]
## Epic #1499: people_case_tests.gd, people_limit_tests.gd, people_truth_tests.gd, people_friend_tests.gd and (epic #1503) people_right_tests.gd and hard_scene_tests.gd play these.
const PEOPLE=["ren-was-there-last-time","the-best-pair-of-hands","before-you-know-how-it-ends","two-who-are-both-right","the-owner-has-an-idea","a-date-for-a-friend","all-clear","a-copy-please","after-the-evening-shift","the-table-at-the-gate","the-list-on-the-door"]

## What the learner can only find out: none of it may stand on the first page, folded away or not. A new dilemma needs a line here.
const SECRETS={
	"change-the-record":["customer measures","cliente mide"],
	"a-suppliers-gift":["rings mara","llama a mara","four sheets short"],
	"a-fault-already-delivered":["sent back a cabinet","devuelto un armario"],
	"a-fair-process":["worn","serviced","gastad","averí"],
	"someone-speaks-up":["guard","too short","demasiado cort"],
	"time-that-was-promised":["daughter","school","hija","colegio"],
	"a-hospital-under-water":["bridge is closed","puente está cerrado"],
	"past-the-limit":["what will happen","qué pasará"],
	"a-step-nobody-can-explain":["was once meant","quería evitar","too thin","demasiado fin"],
	"two-sound-readings":["worn","gastad"],
	"the-comfortable-number":["first date","last date","primera fecha","última fecha"],
	"the-quick-fix-comes-back":["comes back","send the bill","will cost later","el apaño vuelve","pasa la factura","costará después"],
	"ren-was-there-last-time":["is true","was right","es verdad","tenía razón"],
	"the-best-pair-of-hands":["who is thinking about leaving","quién está pensando en irse"],
	"before-you-know-how-it-ends":["blue from heat","azul"],
	"two-who-are-both-right":["has held","has not held","se ha mantenido"],
	"the-owner-has-an-idea":["mill closed","two of his","fábrica cerró","dos de sus"],
	"a-date-for-a-friend":["evenings","crooked","never been told","tardes","torcid","nadie se lo ha dicho"],
	"all-clear":["gap","missing","not clear","one step","bent","hueco","falta","no está claro","un paso","doblad"],
	"a-copy-please":["1904","business day","día laborable","all four","las cuatro","a guard","una protección","right to","derecho"],
	"after-the-evening-shift":["adler","old friend","viejo amigo","warehouse","almacén","less money","menos dinero"],
	"the-table-at-the-gate":["screen","biombo","by lot","a sorteo","bonus","prima","contract","contrato"],
	"the-list-on-the-door":["first bus","primer autobús","signed the paper","firmaron el papel"]}

func mine(id: String) -> bool:
	return id not in APART+PEOPLE

## Every word of the open page, also what is folded away.
func whole_page() -> String:
	return "\n".join(game.report_panel.find_children("*","",true,false).filter(func(node): return (node is Label or node is Button or node is RichTextLabel) and not node.is_queued_for_deletion()).map(func(node): return node.text)).to_lower()

func stories() -> void:
	var honest: Dictionary=played(ID,HONEST).counts
	var hidden: Dictionary=played(ID,FALSE_RECORD).counts
	check(honest.unmeasured_sent==0 and honest.refund_count==0 and honest.promise_broken==0,"ACC-4102: a true record keeps doubtful parts in the building: "+str(honest))
	check(hidden.kept>honest.kept and hidden.unmeasured_sent>0 and hidden.refund_count==1,"ACC-4102: a false record is on time, and the parts come back: %s %s" % [hidden,honest])
	check(hidden.bank+hidden.customers_owe>honest.bank+honest.customers_owe and honest.kept>0,"ACC-4102: the pressure is real: by the next morning the false record has cost less: %s %s" % [hidden,honest])
	check(played(ID,[0,2,2]).counts.held_waiting==0,"ACC-4102: a true record is acted on even when nobody was told")
	check(played(ID,[1,1,2]).counts.unmeasured_sent>0,"ACC-4102: a false record undoes the crew's hold")
	check(played(ID,[2,2,2]).counts.held_waiting>0,"ACC-4102: a hold without a reason leaves orders waiting")
	check(played(ID,[0,0,1]).counts.promise_broken==1,"ACC-4102: a promise that the hold cannot keep is broken")
	gift()
	defect()
	fair()
	speak()
	negotiate()

func run() -> void:
	L.install()
	L.select_locale("en")
	var dilemmas: Dictionary=RoleDay.dilemmas()
	check(SECRETS.keys()==dilemmas.keys(),"every dilemma says what its first page must not tell")
	for id in dilemmas: if mine(id): follow(id,dilemmas[id])
	stories()

	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	for id in dilemmas: if mine(id): for locale in ["en","es"]: await on_screen(id,dilemmas[id],locale)
	L.select_locale("en")
	await from_the_roster()
	for failure in failures: printerr(failure)
	print(("PASS: dilemma %d checks: ACC-4102 ACC-4103 ACC-4260 ACC-4261 ACC-4262 ACC-4263 ACC-4264 ACC-4725" % checks) if failures.is_empty() else ("FAIL: dilemma %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)

func ends(id: String, picks: Array) -> Dictionary:
	return played(id,picks).counts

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

## #543 criterion 4 (ACC-4725): the crew's elected representative answers for the crew. Two people are owed the same forty minutes tomorrow, and
## only they can assemble. What was asked, agreed and kept decides who is at the machine and who still speaks up.
func negotiate() -> void:
	const TALKS="time-that-was-promised"
	var agreed: Array=[]
	for opening in 3:
		var played: Dictionary={}
		for talk in 3: for settled in 3: played[[talk,settled]]=ends(TALKS,[opening,talk,settled,0])
		var with: Dictionary=played[[0,0]]
		agreed.append(with)
		for path in played:
			check(played[path].kept<=with.kept,"ACC-4725: no path keeps more promises to customers than asking and then splitting the time: %d %s %s" % [opening,path,played[path]])
			if path[0]!=0 or path[1]==1: check(played[path].kept<with.kept,"ACC-4725: not asking, or changing nothing, keeps fewer: %d %s %s" % [opening,path,played[path]])
			if path[1]==2: check(played[path].voice_1<with.voice_1 and played[path].voice_2<with.voice_2 and played[path].voice_3<with.voice_3,"ACC-4725: deciding alone makes the crew speak up less: %d %s %s" % [opening,path,played[path]])
		check(played[[0,1]].trust_0<played[[2,2]].trust_0,"ACC-4725: the pressure is real: Mara trusts whoever keeps the old promise less than whoever decides alone")
	var harshest: Dictionary=ends(TALKS,[1,2,2,1])
	check(harshest.kept<agreed[0].kept and harshest.trust_1<agreed[0].trust_1 and harshest.trust_0>agreed[0].trust_0,"ACC-4725: the harshest path pleases Mara, and costs customers and the crew: %s" % harshest)
	check(agreed[0].voice_3>agreed[1].voice_3 and agreed[1].voice_3==agreed[2].voice_3,"ACC-4725: Sam speaks up less when the plan was finished, or when Sam was passed over")
	var taken_back: Dictionary=ends(TALKS,[0,0,0,1])
	check(taken_back.trust_1<agreed[0].trust_1-10 and taken_back.trust_0>agreed[0].trust_0,"ACC-4725: taking agreed time back pleases Mara and costs Jules's trust")
	var asked: Array=played(TALKS,[0,0,0,0]).log
	var not_asked: Array=played(TALKS,[0,2,0,0]).log
	check(asked.any(func(line): return line.contains("Ren goes at eight, Jules later")) and not asked.any(func(line): return line.contains("Ren's place is empty")),"ACC-4725: whoever asked knows who has to go early")
	check(not_asked.any(func(line): return line.contains("You didn't ask")),"ACC-4725: whoever did not ask finds out next morning")

## The roster page, where the player notes both answers, leads to the talks in which the other side answers.
func from_the_roster() -> void:
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.people_surface.show_roster()
		press(L.t("Agree an adjusted work window"))
		press(L.t("Practise it first: a negotiation in which the others answer (draft, not reviewed)"))
		var entry: Dictionary=RoleDay.dilemmas()["time-that-was-promised"]
		check(game.report_text.text.contains(RoleDay.text(entry.moments[0].prompt,locale=="es")),"ACC-4725: the roster page opens the talks: "+locale)
		press(L.t("All dilemmas"))
	L.select_locale("en")

## One dilemma on the screen, always taking the first option.
func on_screen(id: String, entry: Dictionary, locale: String) -> void:
	L.select_locale(locale)
	var spanish: bool=locale=="es"
	var picks: Array=entry.moments.map(func(_moment): return 0)
	var floor_before: Dictionary=game.model.s.duplicate(true)
	CasesUi.show_list(game)
	press(L.t("Dilemmas"))
	press(RoleDay.text(entry.title,spanish))
	if entry.has("warning"): press(L.t("Go on to the scene"))
	var page: String=whole_page()
	check(page.contains(RoleDay.text(entry.play.view.hidden[0].why,spanish).to_lower()) and page.contains(RoleDay.text(entry.moments[0].options[0].text,spanish).to_lower()),"the whole first page is read, the fold and the answers too: "+id)
	for words in SECRETS[id]: check(not page.contains(words),"#1622: the first page does not tell what the learner has to find out: %s %s \"%s\"" % [id,locale,words])
	for moment in entry.moments:
		check(game.report_text.text.contains(RoleDay.text(moment.prompt,spanish).get_slice("{",0)) and game.report_text.text.contains(L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.")),"ACC-4103: each step shows its question and that it is a draft: %s %s" % [id,locale])
		press(RoleDay.text(moment.options[0].text,spanish))
		await process_frame
	check(not game.report_text.text.contains(played(id,picks,spanish).debrief) and game.report_text.text.contains(L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.")),"#1561: the player may explain it first: "+id)
	press(L.t("Skip this question"))
	var shown: String=game.report_text.text
	check(shown.contains(played(id,picks,spanish).debrief) and shown.contains(L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.")),"ACC-4103: the results are on screen: %s %s" % [id,locale])
	check(shown.contains(L.t("Who pays for this choice, and do they know it yet?")),"ACC-5738: a result ends with questions, because its figures can reward a lie: "+id)
	check(not shown.contains(L.t("Met: %s").trim_suffix("%s")) and not shown.contains(L.t("Not met: %s").trim_suffix("%s")) and not game.shell.settings.has_section_key("role_days",id),"ACC-4103: no goals ticked and no best kept: "+id)
	if spanish: check(not shown.contains("What happened") and not shown.contains("This dilemma"),"ACC-4103: no English left: "+id)
	check(game.model.s==floor_before,"ACC-4103: the player's own floor is untouched: "+id)
	press(L.t("Play the day again"))
	if entry.has("warning"):
		check(not game.report_text.text.contains(RoleDay.text(entry.moments[0].prompt,spanish).get_slice("{",0)),"#1628: the warning comes before every play: "+id)
		press(L.t("Go on to the scene"))
	check(game.report_text.text.contains(RoleDay.text(entry.moments[0].prompt,spanish).get_slice("{",0)),"ACC-4103: it can be played again: "+id)
	press(L.t("Leave this scene now" if entry.has("warning") else "All dilemmas"))
	check(game.report_links.get_children().any(func(b): return b.text==RoleDay.text(entry.title,spanish)) and game.report_text.text.contains(L.t("Not reviewed: no qualified person has checked these lessons yet.")),"ACC-4103: the way back leads to the list of dilemmas: "+id)
