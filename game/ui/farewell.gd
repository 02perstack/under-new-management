extends RefCounted
## People who leave, said out loud (G-080 to G-082): what a notice means and how long there is to act, the evening note on
## leavers and an exhausted crew, and the goodbye when somebody has gone.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")

const LONG_RUN=5
const Lost=Wellbeing.LostExperience

## Before somebody under notice goes: what nobody else has mastered and, while there is a shift left for it, the one way to keep it here. "" when nothing would be lost.
static func only_line(model, worker: Dictionary) -> String:
	if worker.has("departed") or not worker.get("wellbeing",{}).has("notice"): return ""
	var kinds: Array=Lost.only(model,model.s.workers.find(worker))
	if kinds.is_empty(): return ""
	var work: String=", ".join(kinds.map(func(kind): return L.t(model.TYPES[int(kind)])))
	if model.shift_ended() and int(worker.wellbeing.notice.leave_shift)-int(model.s.business.get("shift",1))<=1:
		return L.f("Nobody else here really knows this work: %s. It goes with %s, and takes longer for about %d shifts.",[work,worker.name,Lost.ALONE])
	return L.f("Nobody else here really knows this work: %s. If %s goes, it takes longer for about %d shifts, and no course or new hire shortens that. Supervised practice beside %s, signed off in time, keeps it here.",[work,worker.name,Lost.ALONE,worker.name])

## What is still missing after somebody went, and how it comes back.
static func gap_lines(model) -> Array:
	var lines: Array=[]
	for worker in Lost.gone(model.s.workers):
		for key in worker.departed.gap:
			var left: int=int(worker.departed.gap[key].left)
			if left>0: lines.append(L.f("Since %s left, %s takes about %d%% longer. It gets better after each shift in which somebody does this work: %d more to go.",[worker.name,L.t(model.TYPES[int(key)]),Lost.percent(left),left]))
	return lines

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
		var only: String=only_line(model,worker)
		if not only.is_empty(): panels.note(panels.comparison,only,UiTheme.WARN_TINT).name="OnlyKnown"
		var index: int=model.s.workers.find(worker)
		main.report_dialogs.report_navigation_link(L.f("Talk to %s",str(worker.name)),main.report_dialogs.show_report,func(): main.talk_to_worker(index))

	var gaps: Array=gap_lines(model)
	if not gaps.is_empty(): panels.note(panels.comparison,"\n".join(gaps+Lost.notes(model).map(func(said): return L.dynamic(said))),UiTheme.WARN_TINT).name="Gap"

## The goodbye to whoever left since this minute. Hired help whose time is over is not a loss, so it gets none.
static func show(parent: Node, model, since: int) -> void:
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
		var words=RichTextLabel.new() # scrolls by wheel and arrow keys when the window is small
		words.name="Words"
		words.text=words_for(model,worker)
		words.custom_minimum_size=Vector2(360,200)
		words.size_flags_vertical=Control.SIZE_EXPAND_FILL
		words.focus_mode=Control.FOCUS_ALL
		row.add_child(words)
		dialog.add_child(row)
		parent.add_child(dialog)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered_clamped(Vector2i(560,460),0.8)

static func words_for(model, worker: Dictionary) -> String:
	var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
	var lines: Array[String]=[L.f("%s left before this shift. Reason: %s.",[worker.name,L.dynamic(str(worker.departed.cause))])]
	lines.append(L.t("What you agreed was not kept." if notice.has("commitment") else "Nobody talked to them after the notice."))
	for skill in worker.skills:
		var others: bool=model.s.workers.any(func(other): return not other.has("departed") and skill in other.skills)
		lines.append(L.f("They could run %s. Others on your crew can too." if others else "They could run %s. Nobody else on your crew can.",[L.t(model.TYPES[int(skill)])]))
		var gap: Dictionary=worker.departed.get("gap",{}).get(str(int(skill)),{})
		if gap.is_empty(): continue
		if gap.get("to","")!="": lines.append(L.f("%s learned it beside them, also this: %s.",[gap.to,L.t(Lost.KNACKS[int(skill)])]))
		elif int(gap.of)==Lost.ALONE: lines.append(L.f("Nobody asked how they did it. That will be missing for about %d shifts of this work, and money does not bring it back.",[Lost.ALONE]))
	return "\n".join(lines)
