extends RefCounted
## #1589: the page on which the learner states an intent before a shift, and, once the clock runs, what the crew did with it and what each gap
## led to (shift_intent.gd). The crew acts on the choices and the amount; the sentences are read back beside the result.
const L=preload("res://game/ui/localization.gd")
const Intent=preload("res://game/sim/shift_intent.gd")
const Log=preload("res://game/sim/intent_log.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const LINES={"repair":"Repair a machine that breaks","service":"Service a worn machine","buy":"Order material that an order waits for","other":"Any other trouble"}
const TROUBLE={"late_risk":"an order that will be late","breakdown":"a broken machine","service_due":"a worn machine","material":"missing material","quality_hold":"a quality hold","safety":"a safety stop","cash":"a shortage of cash","power":"a power failure"}
const HOW={"":"Nothing written","alone":"Do it without asking","ask":"Ask me first"}
const FIRST={"":"Nothing written","date":"The earliest promise","value":"The highest value"}

## From the shift plan, over the floor.
static func open(game) -> void:
	game.inspector_history.clear()
	show(game)

static func show(game, problem: String="") -> void:
	var model=game.model
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My intent").to_upper()
	game.report_text.set_meta("story",true) # read before writing, so a small window never folds it away
	var lines: Array=[problem]
	if not model.s.has("supply"): lines.append(L.t("A crew can follow an intent in a running business."))
	elif Intent.fixed(model): lines.append(L.t("The crew has your page. It holds until the shift ends, and what is missing on it stays missing. You can still act yourself."))
	elif model.shift_ended(): lines.append(L.t("The shift is over. Write the next page before the next shift."))
	else:
		lines.append(L.t("Say what the shift is for and what others may decide without you. The crew does what the page says. Where it says nothing, they do nothing and do not tell you.")+" "+L.t("They act on the choices and the amount. The game cannot read your two sentences: they come back to you beside the result."))
		if Intent.of_shift(model): lines.append(L.t("The crew has this page. You can change it and give it to them again until the clock runs."))
		form(game)
	if not Intent.data(model.s).is_empty() and (not Intent.of_shift(model) or Intent.fixed(model)): lines.append_array(result(game))
	lines.append_array(earlier())
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func picker(game, key: String, label: String, options: Dictionary, chosen: String) -> OptionButton:
	ProjectPanel.add_label(game.report_links,label)
	var pick:=OptionButton.new()
	pick.name=key
	pick.accessibility_name=label
	pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for value in options:
		pick.add_item(L.t(options[value]))
		pick.set_item_metadata(pick.item_count-1,value)
		if value==chosen: pick.select(pick.item_count-1)
	game.report_links.add_child(pick)
	return pick

static func form(game) -> void:
	var run: String=game.run_started # the page may be left because another save opens
	var shift: int=Intent.number(game.model)
	var page: Dictionary=Log.mine(run,shift)
	var links: Node=game.report_links
	var purpose: LineEdit=ProjectPanel.add_input(links,"Purpose",L.t("What is this shift for?"))
	var result_line: LineEdit=ProjectPanel.add_input(links,"Result",L.t("What should be true at the end?"))
	var first: OptionButton=picker(game,"First",L.t("Which order goes first when they cannot do them all?"),FIRST,page.first)
	var told: Dictionary={}
	for line in Intent.LINES:
		var options: Dictionary=HOW.duplicate()
		if line==Intent.OTHER: options.erase("alone") # nothing in the shop lets the crew settle these
		told[line]=picker(game,"Tell_"+line,L.t(LINES[line]),options,page.told.get(line,""))
	var amount: LineEdit=ProjectPanel.add_input(links,"Amount",L.t("How much may each lead spend without asking ($)?"))
	for field in [[purpose,page.purpose],[result_line,page.result],[amount,page.amount]]:
		field[0].max_length=0 # nothing that is pasted is cut
		field[0].text=field[1]
	var now:=func() -> Dictionary:
		var choices: Dictionary={}
		for line in told: if told[line].get_selected_metadata()!="": choices[line]=told[line].get_selected_metadata()
		return {"purpose":purpose.text,"result":result_line.text,"amount":amount.text,"first":first.get_selected_metadata(),"told":choices}
	var save:=func() -> String: return Log.put(run,shift,now.call())
	for field in [purpose,result_line,amount]: ProjectPanel.keep_typed(field,func(_text): game.answer(save.call(),L.t("Saved in your practice journal")))
	for pick in [first]+told.values(): pick.item_selected.connect(func(_index):
		var refused: String=save.call()
		if refused!="": game.refuse(refused))
	var give: Button=game.report_link(L.t("Give it to the crew"),func():
		var refused: String=save.call()
		var written: Dictionary=now.call()
		var limit=-1 if written.amount.strip_edges()=="" else L.typed_whole(written.amount)
		if refused=="" and limit==null: refused=L.number_help(written.amount)
		elif refused=="" and limit<0 and written.amount.strip_edges()!="": refused="Spending limits run from $0 to $100,000 per shift."
		if refused=="": refused=Intent.give(game.model,written.told,limit,written.first)
		show(game,L.dynamic(refused))
		game.answer(refused,L.t("The crew has your page.")))
	give.name="GiveIntent"
	give.alignment=HORIZONTAL_ALIGNMENT_LEFT
	ProjectPanel.add_label(links,L.t("An empty amount leaves the limit of a lead you named; a new lead may then spend nothing. Where nobody is floor lead or dock lead, the first person who can do it gets the job."))

## The sentence of a person, as it was typed.
static func quoted(sentence: String, words: String) -> String:
	return L.t(sentence) % words

static func result(game) -> Array:
	var model=game.model
	var now: Dictionary=Intent.data(model.s)
	var pages: Array=Log.rows().filter(func(row): return row.run==game.run_started and int(row.shift)==int(now.shift))
	var page: Dictionary=pages[-1] if not pages.is_empty() else {"purpose":"","result":""}
	var lines: Array=[L.f("What came of the page of shift %d",[int(now.shift)]) if not model.is_sandbox() else L.t("What came of the page")]
	lines.append("\n".join([quoted("The purpose you wrote: %s",page.purpose) if page.purpose.strip_edges()!="" else L.t("You wrote no purpose. Nobody could work out from it what to do about the things that the page leaves out."),
		quoted("The result you wanted: %s",page.result) if page.result.strip_edges()!="" else L.t("You wrote no result, so nobody can say whether the shift reached it.")]))
	if Intent.of_shift(model): lines.append(L.f("The shop now: %d orders on time, %d late, %s in cash.",[model.on_time(),int(model.s.late),L.money(int(model.s.cash))]))
	var rows: Array=Intent.review(model)
	var gaps: Array=rows.filter(func(row): return row.cause in ["empty","no_amount"])
	lines.append(L.t("No gap in the page has cost time so far.") if gaps.is_empty() else L.f("Gaps in the page that cost time: %d. The longest stands first.",[gaps.size()]))
	if now.first=="": rows.append({"cause":"no_first"})
	else: rows.append({"cause":"first"})
	for row in gaps+rows.filter(func(row): return not row in gaps): lines.append(row_text(model,now,row))
	return lines

static func row_text(model, now: Dictionary, row: Dictionary) -> String:
	var line: String=L.t(LINES[row.line]) if row.has("line") else ""
	match row.cause:
		"empty": return L.f("GAP · %s. Nothing stood there about %s, so nobody did anything and nobody told you. It lasted about %d minutes, first seen at minute %d: %s",[line,L.t(TROUBLE[row.kind]),row.minutes,row.first,L.dynamic(row.text)])
		"no_amount": return L.f("GAP · %s. They were free to do it, but you wrote no amount, so they could spend nothing. The trouble lasted about %d minutes.",[line,row.minutes])
		"ask": return L.f("%s. You wrote “Ask me first”. They told you and waited. It lasted about %d minutes, first seen at minute %d: %s",[line,row.minutes,row.first,L.dynamic(row.text)])
		"done": return L.f("%s. You wrote “Do it without asking”. Done without you, times: %d.",[line,row.times])
		"idle": return L.f("%s. You wrote “Do it without asking”. It was not needed.",[line])
		"refused": return L.f("%s. You wrote “Do it without asking”. Done without you, times: %d. Then it did not work: %s",[line,row.times,L.dynamic(row.note)]) if row.times>0 else L.f("%s. You wrote “Do it without asking”. It did not work: %s",[line,L.dynamic(row.note)])
		"first": return L.f("Which order goes first: you wrote “%s”, and they worked in that order.",[L.t(FIRST[now.first])])
	return L.f("Which order goes first: nothing was written. They kept the queue rule that stood there: %s.",[L.t(model.s.policy)])

## What was written before on this computer, the newest first.
static func earlier() -> Array:
	var rows: Array=Log.rows().filter(func(row): return row.purpose.strip_edges()+row.result.strip_edges()!="")
	if rows.is_empty(): return []
	rows.reverse()
	return [L.t("Pages written on this computer, the newest first")+"\n"+"\n".join(rows.map(func(row): return "• %s: %s" % [row.at.left(10)," / ".join([row.purpose,row.result].filter(func(words): return words.strip_edges()!=""))]))+"\n"+L.t("They are in the practice journal on this device, and everybody who uses the game here can read them. A save holds the choices and the amount, but no sentence.")]
