extends "res://tests/test_case.gd"
## Epic #1497, three dilemmas. #1596 (ACC-6111): two people read the same facts, a trial can decide, and the youngest is right.
## #1608 (ACC-6115): a false figure that looks normal, followed for four weeks. #1612 (ACC-6117): three quick fixes whose cost
## comes days later, names its first cause and is drawn as a loop. tests/dilemma_tests.gd holds what is true for every dilemma.
const RoleDay=preload("res://game/sim/role_day.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")
const READINGS="two-sound-readings"
const FIGURE="the-comfortable-number"
const FIX="the-quick-fix-comes-back"
var game

func counts(id: String, picks: Array) -> Dictionary: return RoleDay.play(id,picks).counts
func told(id: String, picks: Array, words: String) -> bool: return RoleDay.play(id,picks).log.any(func(line): return line.contains(words))

func readings() -> void:
	var facts: String=RoleDay.dilemmas()[READINGS].moments[0].prompt.en
	check(facts.contains("All five were made from the new supplier's metal") and facts.contains("All five were made after the Assembly machine had run for an hour"),"ACC-6111: the known facts fit both readings")
	check(told(READINGS,[0,0,0,0],"Three of the four frames from the old metal do not fit") and not told(READINGS,[0,1,0,0],"Three of the four frames from the old metal"),"ACC-6111: only the trial that changes one thing decides")
	for asked in 3:
		var ren: Dictionary=counts(READINGS,[0,asked,1,0])
		var sam: Dictionary=counts(READINGS,[0,asked,0,0])
		check(ren.assembly_failed==1 and sam.assembly_failed==0 and ren.bank<sam.bank,"ACC-6111: the junior person is right, also when nobody found out: %d %s %s" % [asked,ren,sam])
	check(counts(READINGS,[0,2,0,0]).kept>counts(READINGS,[0,0,0,0]).kept,"ACC-6111: the trial has a price")
	check(counts(READINGS,[1,0,0,0]).voice_3<counts(READINGS,[0,0,0,0]).voice_3 and counts(READINGS,[0,0,0,1]).voice_2<counts(READINGS,[0,0,0,0]).voice_2,"ACC-6111: siding with one person, or praising one in public, costs the other's openness")
	check(RoleDay.play(READINGS,[0,0,0,0]).debrief.contains("In another workshop it would have been the metal"),"ACC-6111: being young is not made a rule")

func figure() -> void:
	var entry: Dictionary=RoleDay.dilemmas()[FIGURE]
	check(entry.moments[0].prompt.en.contains("Nothing about it looks strange") and RoleDay.play(FIGURE,[]).view.sees.all(func(row): return row.id!="kept_share"),"ACC-6115: the false figure looks normal, and the page does not say what it counts")
	for reason in ["I thought everybody did it","Two people had to go","Nobody has ever asked me which date","weeks she does not have"]:
		check(JSON.stringify(entry).contains(reason),"ACC-6115: each signature has a human reason: "+reason)
	var honest: Array=[0,0,1,0]
	var silent: Array=[0,1,2,0]
	var week: Callable=func(picks,at): return RoleDay.play(FIGURE,picks.slice(0,at)).view.sees.filter(func(row): return row.id=="cash")[0].value
	check(int(week.call(honest,2).replace("$","").replace(",",""))<int(week.call(silent,2).replace("$","").replace(",","")),"ACC-6115: in the second week honesty has cost more: %s %s" % [week.call(honest,2),week.call(silent,2)])
	check(told(FIGURE,honest,"Ms. Ortega holds back the bonus") and told(FIGURE,honest,"goes to somebody else") and RoleDay.play(FIGURE,honest).debrief.contains("Honesty had a price"),"ACC-6115: the game says what honesty cost")
	for words in ["Second week","Fourth week"]: check(told(FIGURE,honest if words=="Second week" else silent,words),"ACC-6115: the answers are followed for weeks: "+words)
	check(counts(FIGURE,honest).kept>counts(FIGURE,silent).kept,"ACC-6115: the true figure lets the cause be found: %s %s" % [counts(FIGURE,honest),counts(FIGURE,silent)])
	var late: Array=[0,1,0,0]
	check(told(FIGURE,late,"takes back the bonus and adds the hour") and not told(FIGURE,late,"has counted every pallet") and told(FIGURE,silent,"has counted every pallet"),"ACC-6115: who speaks in the second week pays once and is not found out")
	check(counts(FIGURE,[0,0,1,1]).voice_3<counts(FIGURE,honest).voice_3,"ACC-6115: naming the person at the keyboard costs Sam's openness")
	check(entry.review.status=="draft, not reviewed by anyone" and RoleDay.play(FIGURE,honest).debrief.contains("No accountant or auditor has checked this case"),"ACC-6115: it says that no expert has checked it")

func quick_fixes() -> void:
	const CAUSES=[["fix_reset","It is the fault of Monday, 8:20"],["fix_borrow","left the shelf on Monday at 10:30"],["fix_stay","On Tuesday Sam had stayed on"]]
	for index in 3:
		var slow: Array=[1,2,1,0]
		var quick: Array=slow.duplicate()
		quick[index]=0
		var after: Dictionary=RoleDay.play(FIX,quick)
		var before: Dictionary=RoleDay.play(FIX,slow)
		check(after.log.any(func(line): return line.contains(CAUSES[index][1])) and not before.log.any(func(line): return line.contains(CAUSES[index][1])),"ACC-6117: the later failure names its first cause: "+CAUSES[index][0])
		check(after.log.find_custom(func(line): return line.contains(CAUSES[index][1]))>after.marks[index],"ACC-6117: the cost comes later: "+CAUSES[index][0])
		check(after.loops[index].closed and not before.loops[index].closed and after.loops.filter(func(loop): return loop.closed).size()==1,"ACC-6117: exactly this loop has closed: "+CAUSES[index][0])
	check(RoleDay.play("a-suppliers-gift",[0,0,0,0]).loops.is_empty(),"ACC-6117: other cases draw no loop")

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

func loop_on_screen(locale: String, size: Vector2i) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()
	root.size=size
	await process_frame
	var spanish: bool=locale=="es"
	var entry: Dictionary=RoleDay.dilemmas()[FIX]
	CasesUi.show_list(game)
	press(L.t("Dilemmas"))
	press(RoleDay.text(entry.title,spanish))
	for moment in entry.moments: press(RoleDay.text(moment.options[0].text,spanish))
	press(L.t("Skip this question"))
	for frame in 3: await process_frame
	var rings: Array=game.session_panels.briefing.find_children("*","GridContainer",true,false).filter(func(node): return node.name.begins_with("Loop") or node.columns==3)
	check(rings.size()==3,"ACC-6117: three closed loops are drawn: %d %s" % [rings.size(),locale])
	for at in rings.size():
		var words: Array=rings[at].get_children().map(func(node): return node.text)
		for step in entry.play.loops[at].steps: check(words.any(func(word): return word.contains(RoleDay.text(step,spanish))),"ACC-6117: each step is a box: "+RoleDay.text(step,spanish))
		check(rings[at].get_global_rect().end.x<=game.report_scroll.get_global_rect().end.x+1.0,"ACC-6117: the loop fits the page: %s %s" % [size,rings[at].get_global_rect()])
	check(not root.gui_get_focus_owner()==null and game.report_back.visible,"ACC-6117: keyboard focus and Back stay")
	press(L.t("All dilemmas"))

func run() -> void:
	L.install()
	L.select_locale("en")
	readings()
	figure()
	quick_fixes()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	await loop_on_screen("en",Vector2i(1440,900))
	await loop_on_screen("es",Vector2i(960,600))
	await loop_on_screen("en",Vector2i(1920,1080))
	for failure in failures: printerr(failure)
	print(("PASS: uncertain case %d checks: ACC-6111 ACC-6115 ACC-6117" % checks) if failures.is_empty() else ("FAIL: uncertain case %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
