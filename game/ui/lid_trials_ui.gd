extends RefCounted
## #1694: the page of lid_trials.gd. Twelve buttons change one setting by one step; the notebook lists every trial, newest last.
## It lives only in the buttons of the page. No hint is given.
const L=preload("res://game/ui/localization.gd")
const Lid=preload("res://game/sim/lid_trials.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

## The page is one scroll with its buttons under the text, so the keys need buttons to read back.
static func offer_reading(game) -> void:
	for pair in [["ReadBack",-1,"Read further back"],["ReadOn",1,"Read further on"]]:
		var by: int=pair[1]
		game.report_link(L.t(pair[2]),func(): game.report_scroll.scroll_vertical+=by*int(game.report_scroll.size.y*0.8)).name=pair[0]

static func design_text(design: Array) -> String:
	return ", ".join(range(design.size()).map(func(i): return "%s %d" % [L.t(Lid.SETTINGS[i]),design[i]]))

static func result_text(count: int) -> String:
	if count==1: return L.t("1 of 6 checks passes.")
	return L.f("%d of 6 checks pass.",[count])

static func known_text(row: Dictionary) -> String:
	var parts: Array=[]
	for pair in row.ruled: parts.append(L.f("%s is not %s.",[L.t(Lid.SETTINGS[pair[0]]),", ".join(pair[1].map(func(step): return str(step)))]))
	for pair in row.proven: parts.append(L.f("%s must be %d.",[L.t(Lid.SETTINGS[pair[0]]),pair[1]]))
	if parts.is_empty() and row.after<row.before: parts.append(L.t("Some combinations are out, but no step of any one setting yet."))
	return " ".join(parts)

static func verdict(row: Dictionary) -> String:
	if row.after<row.before: return L.t("Well done: this trial ruled something out.")
	if row.repeat: return L.t("You have tried this exact lid before. It told you nothing new.")
	return L.t("This trial ruled nothing new out.")

## Row 0 is the lid as it stands; row `i` is trial `i`.
static func entry(rows: Array, i: int) -> String:
	var row: Dictionary=rows[i]
	var head: String=L.t("As it stands.")
	if i>0:
		for s in Lid.SETTINGS.size():
			if row.design[s]!=rows[i-1].design[s]: head=L.f("Trial %d. %s from %d to %d.",[i,L.t(Lid.SETTINGS[s]),rows[i-1].design[s],row.design[s]])
	return "\n".join([head+" "+result_text(row.count),design_text(row.design),(verdict(row)+" " if i>0 else "")+known_text(row)])

static func show(game, book: Dictionary={}, focus: String="") -> void:
	if book.is_empty(): book=Lid.fresh()
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("A lid that does not leak").to_upper()
	game.report_text.set_meta("story",true)
	var rows: Array=book.rows
	var now: Dictionary=rows[-1]
	var lines: Array=[L.f("A food box leaks. Its lid has six settings, each with steps 1 to %d, and each setting has exactly one right step. The bench test shows how many of the six are right, not which. A trial changes one setting by one step.",[Lid.STEPS])]
	if rows.size()>1: lines.append(entry(rows,rows.size()-1)) # beside the buttons on a wide screen; the notebook ends with it above them on a small one
	lines.append(Lessons.page_badge()+" "+L.t("The box and its rule are invented."))
	lines.append(L.t("NOTEBOOK, newest last"))
	for i in rows.size(): lines.append(entry(rows,i))
	# the latest entry and what is left stand last, right above the buttons
	var left: int=book.left.size()
	lines.append(L.f("The lid now: %s.",[design_text(now.design)])+" "+(L.t("Your trials leave 1 possible lid.") if left==1 else L.f("Your trials leave %s possible lids.",[L.num(left)])))
	if now.count==Lid.SETTINGS.size():
		lines.append(L.f("All six checks pass: the lid holds. You needed %d trials.",[rows.size()-1]))
	var buttons: Dictionary={}
	for s in Lid.SETTINGS.size():
		for by in [1,-1]:
			var id: String="Step_%d_%s" % [s,"up" if by>0 else "down"]
			buttons[id]=game.report_link(L.f("%s: one step up" if by>0 else "%s: one step down",[L.t(Lid.SETTINGS[s])]),func(): show(game,Lid.change(book,s,by),id))
			buttons[id].name=id
			buttons[id].disabled=now.design[s]+by<1 or now.design[s]+by>Lid.STEPS
	game.report_link(L.t("Start a new notebook"),func(): show(game)).name="NewNotebook"
	offer_reading(game)
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if buttons.has(focus): buttons[focus].grab_focus.call_deferred()
