extends RefCounted
## #1589: the page on which the learner states an intent before a shift, and, once the clock runs, what the crew did with it and what each gap
## led to (shift_intent.gd). The crew acts on the choices and the amount; the sentences are read back beside the result.
const L=preload("res://game/ui/localization.gd")
const Intent=preload("res://game/sim/shift_intent.gd")
const Log=preload("res://game/sim/intent_log.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const GAPS=["empty","no_amount"]
const LINES={"repair":"Repair a machine that breaks","service":"Service a worn machine","buy":"Order material that an order waits for","other":"Any other trouble"}
const TROUBLE={"late_risk":"an order that will be late","breakdown":"a broken machine","service_due":"a worn machine","material":"missing material","quality_hold":"a quality hold","safety":"a safety stop","cash":"a shortage of cash","power":"a power failure"}
const HOW={"":"Nothing written","alone":"Do it without asking","ask":"Ask me first"}
const BACK="When the shift ends, and the night if you let one run, the limits, the queue rule and the leads are as they were before the page. What you change by hand meanwhile stays."
const FIRST={"":"Nothing written","date":"The earliest promise","value":"The highest value"}

## From the shift plan, over the floor.
static func open(game) -> void:
	game.inspector_history.clear()
	show(game)

static func show(game, problem: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My intent").to_upper()
	game.report_text.set_meta("story",true) # read before writing, so a small window never folds it away
	var open_page: Dictionary={"save":func() -> String: return "","state":{"closed":false}} # apart, because "save" holds the state
	var changed: bool=form(game,open_page) if can_write(game.model) else false
	write(game,problem,changed)
	earlier(game,open_page)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func can_write(model) -> bool:
	return model.s.has("supply") and not model.shift_ended() and not Intent.fixed(model)

## What stands above the form. `changed`: the form is not what the crew was given.
static func write(game, problem: String, changed: bool) -> void:
	var model=game.model
	var now: Dictionary=Intent.data(model.s)
	var lines: Array=[problem]
	if not model.s.has("supply"): lines.append(L.t("A crew can follow an intent in a running business."))
	elif model.shift_ended():
		lines.append(L.t("The shift is over. Write the next page before the next shift."))
		if not now.get("held",true): lines.append(L.t("The limits, the queue rule and the leads are as they were before the page, except what you changed yourself."))
		if not now.is_empty() and model.is_campaign() and not model.s.business.has("night"): lines.append(L.t("If you let the night run now, the crew follows the page until the morning."))
	elif Intent.fixed(model): lines.append(L.t("The crew has your page. It holds until the shift ends, and what is missing on it stays missing. You can still act yourself.")+(" "+L.t(BACK) if now.has("back") else ""))
	else:
		if changed: lines.append(L.t("You have changed the page. The crew does not have the changes yet: it works with the page that you gave. Give it to them again."))
		elif Intent.of_shift(model): lines.append(L.t("The crew has this page. You can change it and give it to them again until the clock runs."))
		lines.append(L.t("Say what the shift is for and what others may decide without you. The crew does what the page says. Where it says nothing, they do nothing and do not tell you.")+" "+L.t("They act on the choices and the amount. The game cannot read your two sentences: they come back to you beside the result."))
		lines.append(L.t("Where you write nothing about material, your stock rules, the dispatch lead and the orders that a daily meeting handed over go on as before. “Ask me first” stops them for the shift, and each request stands under Alerts. The amount limits the stock rules and the dispatch lead too.")+" "+L.t(BACK))
	if not now.is_empty() and (not can_write(model) or not Intent.of_shift(model)): lines.append_array(result(game))
	lines.append(L.t("Your pages are in the practice journal on this device, and everybody who uses the game here can read them. A save holds the choices and the amount, but no sentence."))
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))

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

## True when the page is not as the crew has it. `open_page` gets "save"; once its state is "closed", nothing that stands here is kept any more.
static func form(game, open_page: Dictionary) -> bool:
	var run: String=game.run_started # the page may be left because another save opens
	var shift: int=Intent.number(game.model)
	var had: Dictionary=Intent.data(game.model.s).duplicate(true) if Intent.of_shift(game.model) else {}
	var page: Dictionary=Log.mine(run,shift,had)
	var base: Dictionary=Log.base(had,run)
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
	var state: Dictionary=open_page.state
	var save:=func() -> String: return "" if state.closed else Log.put(run,shift,now.call(),had)
	open_page.save=save
	var differs:=func() -> bool: return not had.is_empty() and now.call()!=base
	var shown: Array=[differs.call()]
	for field in [purpose,result_line,amount]: field.text_changed.connect(func(_text):
		if differs.call()==shown[0]: return
		shown[0]=differs.call()
		write(game,"",shown[0]))
	for field in [purpose,result_line,amount]: ProjectPanel.keep_typed(field,func(_text): game.answer(save.call(),L.t("Saved in your practice journal")))
	for pick in [first]+told.values(): pick.item_selected.connect(func(_index):
		var refused: String=save.call()
		if refused!="": game.refuse(refused)
		shown[0]=differs.call()
		write(game,"",shown[0]))
	var give: Button=game.report_link(L.t("Give it to the crew"),func():
		var refused: String=save.call()
		var written: Dictionary=now.call()
		var limit=-1 if written.amount.strip_edges()=="" else L.typed_whole(written.amount)
		if refused=="" and limit==null: refused=L.number_help(written.amount)
		elif refused=="" and limit<0 and written.amount.strip_edges()!="": refused="Spending limits run from $0 to $100,000 per shift."
		if refused=="": refused=Intent.give(game.model,written.told,limit,written.first)
		if refused=="":
			var kept: Dictionary=Log.hand(run,shift,written,had)
			Intent.set_page(game.model,kept.at)
			refused=kept.problem
			state.closed=refused==""
		show(game,L.dynamic(refused))
		game.answer(refused,L.t("The crew has your page.")))
	give.name="GiveIntent"
	give.alignment=HORIZONTAL_ALIGNMENT_LEFT
	ProjectPanel.add_label(links,L.t("An empty amount leaves the limit of a lead you named; a new lead may then spend nothing. Where nobody is floor lead or dock lead, the first person who can do it gets the job."))
	return differs.call()

## The sentence of a person, as it was typed.
static func quoted(sentence: String, words: String) -> String:
	return L.t(sentence) % words

static func result(game) -> Array:
	var model=game.model
	var now: Dictionary=Intent.data(model.s)
	var page: Dictionary=Log.given(now,game.run_started)
	var lines: Array=[L.f("What came of the page of shift %d",[int(now.shift)]) if not model.is_sandbox() else L.t("What came of the page")]
	if page.is_empty(): lines.append(L.t("The two sentences of this page are not on this computer: it was written on another one, or deleted here."))
	else: lines.append("\n".join([quoted("The purpose you wrote: %s",page.purpose) if page.purpose.strip_edges()!="" else L.t("You wrote no purpose. Nobody could work out from it what to do about the things that the page leaves out."),
		quoted("The result you wanted: %s",page.result) if page.result.strip_edges()!="" else L.t("You wrote no result, so nobody can say whether the shift reached it.")]))
	if Intent.of_shift(model): lines.append(L.f("The shop now: %d orders on time, %d late, %s in cash.",[model.on_time(),int(model.s.late),L.money(int(model.s.cash))]))
	var rows: Array=Intent.review(model)
	var gaps: Dictionary={} # each empty place on the page, with everything that came of it
	for row in rows: if row.cause in GAPS: gaps.get_or_add("amount" if row.cause=="no_amount" else row.line,[]).append(row)
	var order: Array=gaps.keys()
	var longest:=func(key: String) -> int: return gaps[key].map(func(row): return row.minutes).max()
	order.sort_custom(func(a,b): return longest.call(a)>longest.call(b))
	lines.append(L.t("No gap in the page has cost time so far.") if gaps.is_empty() else L.f("Gaps in the page that cost time: %d. The longest stands first.",[gaps.size()]))
	for key in order: lines.append(gap_text(model,key,gaps[key]))
	if now.first=="": rows.append({"cause":"no_first"})
	else: rows.append({"cause":"first"})
	for row in rows: if not row.cause in GAPS: lines.append(row_text(model,now,row))
	return lines

static func gap_text(model, key: String, rows: Array) -> String:
	if key=="amount": return "\n".join([L.t("GAP · The amount. You wrote none, so they were free to act but could spend nothing. What came of it:")]+rows.map(func(row): return "• "+L.f("%s: the trouble lasted about %d minutes",[L.t(LINES[row.line]),row.minutes])))
	var standing: bool=key=="buy" and (int(model.s.get("business",{}).get("purchase_limit",0))>0 or model.s.get("delegation",{}).get("rules",{}).values().any(func(rule): return rule.on))
	return "\n".join([L.f("GAP · %s. Nothing stood there, so only your standing rules and the dispatch lead went on, and nobody told you. What came of it:" if standing else "GAP · %s. Nothing stood there, so nobody did anything and nobody told you. What came of it:",[L.t(LINES[key])])]+rows.map(func(row):
		return "• "+L.f("%s, about %d minutes, first seen at minute %d: %s",[L.t(TROUBLE[row.kind]),row.minutes,row.first,L.dynamic(row.text)])))

static func row_text(model, now: Dictionary, row: Dictionary) -> String:
	var line: String=L.t(LINES[row.line]) if row.has("line") else ""
	match row.cause:
		"ask": return L.f("%s. You wrote “Ask me first”. They told you and waited. It lasted about %d minutes, first seen at minute %d: %s",[line,row.minutes,row.first,L.dynamic(row.text)])
		"done": return L.f("%s. You wrote “Do it without asking”. Done without you, times: %d.",[line,row.times])
		"idle": return L.f("%s. You wrote “Do it without asking”. It was not needed.",[line])
		"used_up": return L.f("%s. You wrote “Do it without asking”. Done without you, times: %d. Then the limit of the lead was used up: %s",[line,row.times,L.dynamic(row.note)])
		"refused": return L.f("%s. You wrote “Do it without asking”. Done without you, times: %d. Then it did not work: %s",[line,row.times,L.dynamic(row.note)]) if row.times>0 else L.f("%s. You wrote “Do it without asking”. It did not work: %s",[line,L.dynamic(row.note)])
		"first": return L.f("Which order goes first: you wrote “%s”, and they worked in that order.",[L.t(FIRST[now.first])])
	return L.f("Which order goes first: nothing was written. They kept the queue rule that stood there: %s.",[L.t(model.s.policy)])

## What was written before on this computer, the newest first, each with its button to delete it.
static func earlier(game, open_page: Dictionary) -> void:
	var rows: Array=Log.rows()
	if rows.is_empty(): return
	rows.reverse()
	var links: Node=game.report_links
	ProjectPanel.add_label(links,L.t("Pages written on this computer, the newest first"))
	for index in rows.size():
		var row: Dictionary=rows[index]
		var when: String=row.at.left(16).replace("T"," ")
		if row.get("draft",false): when+=" · "+L.t("not given to the crew")
		var words: Array=[row.purpose,row.result].filter(func(sentence): return sentence.strip_edges()!="")
		ProjectPanel.add_label(links,"")
		var label: Label=links.get_child(-1)
		label.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # as typed
		label.text="%s: %s" % [when," / ".join(words) if not words.is_empty() else L.t("no sentence")]
		var remove: Button=game.report_link(L.t("Delete"),func(): pass)
		remove.name="DeleteIntent%d" % index
		remove.accessibility_name="%s: %s" % [remove.text,when]
		remove.alignment=HORIZONTAL_ALIGNMENT_LEFT
		remove.pressed.connect(func(): if ProjectPanel.confirmed(remove):
			var refused: String=open_page.save.call() # what is typed above belongs to another page, or goes with this one
			if refused=="": refused=Log.delete(row)
			if refused=="": open_page.state.closed=true
			show(game,L.t(refused) if refused!="" else "")
			game.answer(refused,L.t("The page is deleted.")))
