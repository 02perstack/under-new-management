extends RefCounted
## #1751: which moments of the played role days were enjoyed, and roles to look at because of them. Nothing here reads a
## score. The ticks are kept with the player's settings on this device.
const L=preload("res://game/ui/localization.gd")
const Career=preload("res://game/sim/career.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const SECTION="liked_moments"

## The roles whose day has been played, in the order of the file.
static func played(game) -> Array:
	var roles: Dictionary=RoleDay.roles()
	return roles.keys().filter(func(id): return roles[id].has("moments") and game.shell.settings.has_section_key("role_days",id))

## {role id: [moment numbers]}; anything that does not fit the data any more is left out.
static func liked(game) -> Dictionary:
	var found: Dictionary={}
	for id in played(game):
		var stored=game.shell.settings.get_value(SECTION,id,[])
		var moments: int=RoleDay.roles()[id].moments.size()
		if stored is Array: found[id]=stored.filter(func(at): return at is int and at>=0 and at<moments)
	return found

static func text(entry: Dictionary) -> String:
	return RoleDay.text(entry,L.spanish())

## The question of a moment away from its day. Its numbers belong to a day that is over, so each one is left open.
static func question(moment: Dictionary, spanish: bool) -> String:
	var said: String=RegEx.create_from_string("\\{\\w+\\|[^|}]*\\|([^}]*)\\}").sub(RoleDay.text(moment.prompt,spanish),"$1",true)
	return RegEx.create_from_string("\\{\\w+\\}").sub(said,"…",true)

static func open(game) -> AcceptDialog:
	var dialog:=AcceptDialog.new()
	dialog.name="LikedWork"
	dialog.title=L.t("Which moments did you like?")
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(640,420)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	dialog.add_child(scroll)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(700,520))
	JournalUi.label(L.t("Tick the moments you liked doing. It does not matter how well they went: nothing here is scored. Your ticks stay on this device."),body)
	var result:=VBoxContainer.new()
	result.name="Suggestions"
	var ticked: Dictionary=liked(game)
	for id in ticked:
		var role: Dictionary=RoleDay.roles()[id]
		JournalUi.label(text(role.title),body).theme_type_variation="HeadingLabel"
		for at in role.moments.size():
			var box:=CheckBox.new()
			box.name="Liked_%s_%d" % [id,at]
			box.text=question(role.moments[at],L.spanish())
			box.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			box.button_pressed=at in ticked[id]
			box.toggled.connect(func(on: bool):
				var now: Array=liked(game).get(id,[]).filter(func(other): return other!=at)
				if on: now.append(at)
				game.shell.settings.set_value(SECTION,id,now)
				clear(result)
				if game.shell.settings.save(game.shell.SETTINGS_PATH)!=OK: JournalUi.label(L.t("Your ticks could not be saved on this device."),result).name="NotSaved")
			body.add_child(box)
	JournalUi.button(L.t("Show jobs to look at"),"ShowJobs",body,func(): show(game,dialog,result))
	body.add_child(result)
	# The focus starts at the top, and the list follows it only afterwards: before the text has its width, it would jump.
	var start=func() -> void:
		body.find_children("Liked_*","CheckBox",true,false)[0].grab_focus()
		scroll.follow_focus=true
	start.call_deferred()
	return dialog

static func clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

static func show(game, dialog: AcceptDialog, result: VBoxContainer) -> void:
	clear(result)
	var ticked: Dictionary=liked(game)
	var found: Array=Career.suggest(ticked,played(game))
	if found.is_empty():
		JournalUi.label(L.t("Tick at least one moment first." if ticked.values().all(func(list): return list.is_empty()) else "You have played every job of this kind. Read their days again, or tick other moments."),result).name="NoJobs"
		return
	var roles: Dictionary=RoleDay.roles()
	var file: Dictionary=RoleDay._file(Career.LIKED)
	JournalUi.label(L.t("Ideas to look at, not a judgement of you. What is hard is how this game's day puts it: it is not a study of the job, and no person who does the job has checked it."),result).name="Limits"
	for index in found.size():
		var idea: Dictionary=found[index]
		JournalUi.label(text(roles[idea.id].title),result).theme_type_variation="HeadingLabel"
		JournalUi.label(L.f("You liked this, as %s: %s",[text(roles[idea.from].title).to_lower(),question(roles[idea.from].moments[idea.moment],L.spanish())]),result).name="Because%d" % index
		JournalUi.label(L.f("Both are about %s.",[text(file.kinds[idea.kind])]),result)
		JournalUi.label(L.f("What is hard: %s",[text(file.roles[idea.id].hard)]),result).name="Hard%d" % index
		var link: Button=JournalUi.button(L.f("Open the day: %s",[text(roles[idea.id].title)]),"TryRole%d" % index,result,func():
			dialog.queue_free()
			var days=load("res://game/ui/role_day_ui.gd")
			game.inspector_history.step(game,"CAREER",func(): load("res://game/ui/career_ui.gd").show_career(game),func(): days.show_start(game,idea.id)))
		link.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
