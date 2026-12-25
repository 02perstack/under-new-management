extends RefCounted
## People who leave, said out loud (G-080 to G-082): what a notice means and how long there is to act, the evening note on
## leavers and an exhausted crew, and the goodbye when somebody has gone.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")

const LONG_RUN=5

## What somebody's notice means now, first on their page, in the alerts and in the evening; "" without one.
static func notice_line(model, worker: Dictionary) -> String:
	var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
	if notice.is_empty() or worker.has("departed"): return ""
	var line: String=L.f("%s has handed in notice and leaves when shift %d starts. Reason: %s.",[worker.name,int(notice.leave_shift),L.dynamic(str(notice.cause))])
	var last: bool=int(notice.leave_shift)-int(model.s.business.get("shift",1))<=1
	if notice.has("commitment"):
		if notice.get("commitment_kept",true)==false: return line+" "+L.t("What you agreed was not kept.")
		return line+" "+L.t("You agreed a lighter load. It holds if this shift ends below 50% fatigue." if notice.commitment=="rest" else "You agreed to support their ambition. It holds if that happens before this shift ends.")
	if model.shift_ended():
		# A notice comes as a shift closes and runs out as the next one closes, so on most evenings the time to talk is over.
		var left: int=int(notice.leave_shift)-int(model.s.business.get("shift",1))
		return line+" "+L.t("The time to talk is over: nothing was agreed during this shift." if left<=1 else "Next shift is the last chance to talk." if left==2 else "Talk to them next shift and agree something you can keep.")
	return line+" "+L.t("Agree something now. It counts if you keep it before this shift ends.")+(" "+L.t("This is the last shift to change that.") if last else "")

## The evening report: the crew's state beside the result, then everyone under notice with a way to their page.
static func report(main) -> void:
	var model=main.model
	if not Wellbeing.enabled(model): return
	var panels=main.session_panels
	var at: int=1 if panels.comparison.has_node("ShiftVerdict") else 0
	var tired: Array=Wellbeing.exhausted(model)
	if not tired.is_empty():
		var note: Label=panels.note(panels.comparison,L.f("%d of %d people ended the shift exhausted: %s. Tired people work slower, make up their minds to leave and need rest.",
			[tired.size(),Wellbeing.active_count(model.s.workers),", ".join(tired.map(func(worker): return worker.name))]),UiTheme.WARN_TINT)
		note.name="CrewState"
		panels.comparison.move_child(note,at)
	# T-012: the game has no second crew yet, so the evening says so instead of making it look normal.
	var straight: int=int(model.s.business.get("shift",1))
	if straight>=LONG_RUN and int(straight)%LONG_RUN==0:
		var hours: Label=panels.note(panels.comparison,L.f("This is shift %d in a row for the same crew. Real people need days off by law. Plan rest in the Weekly roster, on the Crew panel.",straight),UiTheme.WARN_TINT)
		hours.name="LongRun"
	for worker in Wellbeing.leavers(model):
		var line: Label=panels.note(panels.comparison,notice_line(model,worker),UiTheme.WARN_TINT)
		line.name="Leaver"
		var index: int=model.s.workers.find(worker)
		main.report_dialogs.report_navigation_link(L.f("Talk to %s",str(worker.name)),main.report_dialogs.show_report,func(): main.talk_to_worker(index))

## The goodbye to whoever left since this minute. Hired help whose time is over is not a loss, so it gets none.
static func show(main, since: int) -> void:
	var model=main.model
	for worker in model.s.workers:
		if not worker.has("departed") or worker.has("temporary") or int(worker.departed.minute)<since: continue
		var dialog=AcceptDialog.new()
		dialog.name="Farewell"
		dialog.title=L.f("Goodbye, %s",str(worker.name))
		dialog.ok_button_text=L.t("Continue")
		var row=HBoxContainer.new()
		row.add_theme_constant_override("separation",16)
		var portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
		portrait.present(worker)
		row.add_child(portrait)
		var words=Label.new()
		words.name="Words"
		words.text=words_for(model,worker)
		words.custom_minimum_size.x=360
		words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.add_child(words)
		dialog.add_child(row)
		main.add_child(dialog)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered(Vector2i(520,220))

static func words_for(model, worker: Dictionary) -> String:
	var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
	var lines: Array[String]=[L.f("%s left before this shift. Reason: %s.",[worker.name,L.dynamic(str(worker.departed.cause))])]
	lines.append(L.t("What you agreed was not kept." if notice.has("commitment") else "Nobody talked to them after the notice."))
	for skill in worker.skills:
		var others: bool=model.s.workers.any(func(other): return not other.has("departed") and skill in other.skills)
		lines.append(L.f("They could run %s. Others on your crew can too." if others else "They could run %s. Nobody else on your crew can.",[L.t(model.TYPES[int(skill)])]))
	return "\n".join(lines)
