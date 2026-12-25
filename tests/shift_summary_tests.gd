extends "res://tests/test_case.gd"
## #430: the end-of-shift summary matches the shift record, labels its baseline, never replaces it unasked and
## celebrates the first kept promise once.

const ShiftSummary=preload("res://game/ui/shift_summary.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.fork_baseline()
	for minute in range(60):
		game.model.tick()
		game.ghost.tick()
	var model=game.model
	var ghost=game.ghost
	# Same minute, captured at the opening, shift not over: still a snapshot of progress, labelled with its limits.
	assert(ShiftSummary.baseline_kind(model,ghost,0)=="snapshot")
	assert(ShiftSummary.baseline_kind(model,null)=="none")
	assert(ShiftSummary.baseline_kind(model,ghost,30)=="snapshot")
	ghost.s.minute=59
	assert(ShiftSummary.baseline_kind(model,ghost)=="unmatched")
	assert(ShiftSummary.build(model,ghost)[1].contains("not compared"))
	ghost.s.minute=model.s.minute
	var lines: Array[String]=ShiftSummary.build(model,ghost,30)
	var text: String="\n".join(lines)
	assert(lines[0]=="WHAT YOUR CHANGE ACHIEVED")
	assert(text.contains("saved at 08:30 and played to 09:00"),text)
	assert(text.contains("Observed: %+d orders on time"%(model.on_time()-ghost.on_time())),text)
	assert(text.contains("Cost:") and text.contains("does not prove") or text.contains("not attributed"),text)
	assert(text.contains(Insights.suggestion(model)))
	# Shipped, invoiced and collected are three separate figures, taken from the record.
	model.s.earned=700
	model.s.finance={"collected":200}
	var money: String=ShiftSummary.money_line(model)
	assert(money.contains("invoiced $700") and money.contains("collected $200"),money)
	# A real edit appears as a change and as a cost; the wording then stops short of causation.
	model.layout_history.append({"minute":60,"cost":150,"removed":-1})
	var changed: String="\n".join(ShiftSummary.build(model,ghost,30))
	assert(changed.contains("1 layout edits") and changed.contains("$150") and changed.contains("does not prove"),changed)

	# Replacing a recorded baseline asks first; the saved one stays until the player agrees.
	var saved=game.ghost
	game.fork_baseline()
	assert(game.ghost==saved,"baseline replaced without asking")
	game.fork_baseline(true)
	assert(game.ghost!=saved and game.ghost_taken_at==model.s.minute)

	# First promise: celebrated once, skippable, and shown with the muted-safe text.
	assert(ShiftSummary.first_promise(model,false)==(model.on_time()>0))
	assert(not ShiftSummary.first_promise(model,true))
	# T-096: material is a decision too. What was bought, from whom and for how much is told, and it counts as a change.
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty())
	game.supplier_picker.select(1)
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty())
	assert(game.supplier_picker.selected==0,"a new shift opens with no supplier chosen from the last one")
	assert("\n".join(ShiftSummary.build(game.model,game.ghost,0)).contains("No recorded change"))
	game.model.buy_material(1,1)
	var bought: Dictionary=ShiftSummary.changes(game.model,game.ghost)
	assert(bought.bought.size()==1 and bought.extra_material>0,str(bought))
	var material: String="\n".join(ShiftSummary.build(game.model,game.ghost,0))
	assert(material.contains("Material: ") and material.contains("Your purchases: 08:00 Express, ") and not material.contains("No recorded change"),material)
	print("PASS: shift summary")
	quit()
