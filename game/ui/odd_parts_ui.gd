extends RefCounted
## #1700: the page of odd_parts.gd. Parts are put on and taken off; what the door then does is worked out from their sums. A working
## answer can be copied as a short text, and a text from somebody else can be typed in and tried. Nothing is saved.
const L=preload("res://game/ui/localization.gd")
const Odd=preload("res://game/sim/odd_parts.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const BarrierReport=preload("res://game/ui/barrier_report.gd")
const LidUi=preload("res://game/ui/lid_trials_ui.gd")

static func part_text(i: int) -> String:
	var part: Dictionary=Odd.PARTS[i]
	return L.f("%d. %s. %s Price %s, pull %d, drag %d.",[i+1,L.t(part.name),L.t(part.made),L.money(part.price),part.pull,part.drag])

static func verdict(result: Dictionary) -> String:
	var lines: Array=[L.f("Together: price %s, pull %d, drag %d, pull minus drag %d.",[L.money(result.price),result.pull,result.drag,result.speed])]
	if "dear" in result.fails: lines.append(L.f("It costs more than the %s there is.",[L.money(Odd.BUDGET)]))
	if "short" in result.fails: lines.append(L.f("The door does not reach the latch: that takes a pull of %d.",[Odd.NEEDED]))
	if "stuck" in result.fails: lines.append(L.t("The drag holds all the pull: the door stays open."))
	if "slam" in result.fails: lines.append(L.f("The door slams: pull minus drag must be %d at most.",[Odd.MOST]))
	if result.fails.is_empty(): lines.append(L.t("It works: the door closes gently and latches."))
	return " ".join(lines)

## `focus` names the button that keeps the keyboard; `note` says what became of a typed text.
static func show(game, picked: Array=[], focus: String="", note: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("A door and odd parts").to_upper()
	game.report_text.set_meta("story",true)
	var result: Dictionary=Odd.judge(picked)
	var lines: Array=[Lessons.page_badge()+" "+L.t("The door, the parts and their figures are invented."),L.f("The workshop door slams. Make it close by itself, reach the latch and not slam, for %s at most. No part here was chosen for you.",[L.money(Odd.BUDGET)])]
	lines.append(L.f("A pull closes the door and a drag holds it back. Pull must be %d or more to latch, and pull minus drag from 1 to %d.",[Odd.NEEDED,Odd.MOST]))
	lines.append("\n".join(range(Odd.PARTS.size()).map(part_text)))
	if note!="": lines.append(note)
	if picked.is_empty(): lines.append(L.t("Nothing is on the door yet."))
	else: lines.append(L.f("On the door: %s.",[", ".join(picked.map(func(i): return L.t(Odd.PARTS[i].name)))])+" "+verdict(result))
	var works: bool=result.fails.is_empty()
	if works: lines.append(L.f("To share this answer, give somebody this text: %s",[Odd.code(picked)]))
	var buttons: Dictionary={}
	for i in Odd.PARTS.size():
		var id: String="Part_%d" % (i+1)
		var on: bool=i in picked
		var next: Array=picked.filter(func(other): return other!=i) if on else picked+[i]
		buttons[id]=game.report_link(L.f("Take off: %s" if on else "Put on: %s",["%d. %s" % [i+1,L.t(Odd.PARTS[i].name)]]),func(): show(game,next,id))
		buttons[id].name=id
	if works:
		buttons["Copy"]=game.report_link(L.t("Copy the answer text"),func(): BarrierReport.copy.call(Odd.code(picked)); show(game,picked,"Copy",L.t("Copied.")))
		buttons["Copy"].name="Copy"
	var field: LineEdit=ProjectPanel.add_input(game.report_links,"SharedAnswer",L.t("A shared answer, for example DOOR:1,2"))
	field.max_length=40
	var attempt:=func():
		var read: Array=Odd.read(field.text)
		if read.is_empty(): show(game,picked,"TryShared",L.t("That is not an answer text. It looks like DOOR:1,2, with each part number once."))
		else: show(game,read,"TryShared",L.t("The shared answer is on the door. The game has tried it as it tries yours."))
	field.text_submitted.connect(func(_text): attempt.call())
	buttons["TryShared"]=game.report_link(L.t("Try the shared answer"),attempt)
	buttons["TryShared"].name="TryShared"
	LidUi.offer_reading(game)
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if buttons.has(focus): buttons[focus].grab_focus.call_deferred()
