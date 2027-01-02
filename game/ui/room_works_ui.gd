extends RefCounted
## #290 #291 #292: the Room works dialog for the selected room. Wall buttons move one wall out or in with a live
## preview of the size, price, time and anything in the way; Renovate lists the other room types with price and time;
## Demolish shows the refund, the time and what must move out first. Opened by a second click on a selected room or by
## the dismantle key; the work itself is room_works.gd.
## `current` returns the model of the open game; `done` gets what the model said and whether work began (#80).

const Works=preload("res://game/sim/room_works.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Remarks=preload("res://game/sim/room_remarks.gd")
const Voices=preload("res://game/ui/room_voices.gd")
const LookFields=preload("res://game/ui/look_fields.gd")
const L=preload("res://game/ui/localization.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

## Wall button caption, then the change to [x, y, width, height].
const WALLS=[["West wall out",[-1,0,1,0]],["West wall in",[1,0,-1,0]],["East wall out",[0,0,1,0]],["East wall in",[0,0,-1,0]],
	["North wall out",[0,-1,0,1]],["North wall in",[0,1,0,-1]],["South wall out",[0,0,0,1]],["South wall in",[0,0,0,-1]]]


static func open(parent: Node, current: Callable, uid: int, done: Callable, pull: Callable=Callable(), repaint: Callable=func(): pass, run_on: Callable=Callable()) -> AcceptDialog:
	var item: Dictionary=Works.room_item(current.call().s,uid)
	var room: Dictionary=Works.room_of(current.call().s,item)
	if room.is_empty(): return null
	var existing: Node=parent.get_node_or_null("RoomWorksDialog")
	if existing!=null and not existing.is_queued_for_deletion(): return existing
	var dialog=AcceptDialog.new()
	dialog.name="RoomWorksDialog"
	dialog.confirmed.connect(dialog.queue_free)
	dialog.title=L.f("Room works: %s",L.site_name(str(room.name)))
	dialog.ok_button_text=L.t("Close")
	var content: VBoxContainer=page(dialog)
	var summary=Label.new()
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(summary)
	var running: Dictionary=Works.active(current.call().s,uid)
	var b: Array=room.bounds
	summary.text=L.f("%s · %d × %d tiles · %s",[L.row_text(Placement.row(str(item.id)),"name"),int(b[2]),int(b[3]),L.t("closed for works") if room.get("closed",false) else L.t("open")])
	if not running.is_empty():
		summary.text+="\n"+upper_first(L.f("%s under way, ready at minute %d.",[L.t(Works.NAMES[running.kind]),int(running.finish)]))
		var at: int=Works.stage(running,int(current.call().s.minute))
		summary.text+="\n"+L.f("Stage %d of 3: %s.",[at+1,L.t(Works.STAGES[running.kind][at])])
		if run_on.is_valid(): # #1943
			var skip=Button.new()
			skip.text=L.t("Run on until it is ready")
			skip.pressed.connect(func():
				dialog.queue_free()
				run_on.call(int(running.finish),uid))
			content.add_child(skip)
		if not room.get("closed",false): crew_says(content,current.call(),room) # nobody is in a closed room
		DialogFit.present(parent,dialog,Vector2i(620,440))
		return dialog
	var held: Dictionary={"target":b.duplicate()}
	var preview=Label.new()
	preview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var start=Button.new()
	start.text=L.t("Start resize")
	var refresh=func():
		var target: Array=held.target
		var offer: Dictionary=Works.quote(current.call(),uid,"resize",target)
		preview.text=L.f("New size %d × %d tiles",[int(target[2]),int(target[3])])+" · "+(str(offer.summary) if offer.ok else str(offer.error))
		start.disabled=not offer.ok
	content.add_child(section(L.t("Resize: move a wall")))
	if pull.is_valid() and not room.has("tiles"):
		var on_floor=Button.new()
		on_floor.text=L.t("Pull the walls on the floor")
		on_floor.pressed.connect(func():
			dialog.queue_free()
			pull.call())
		content.add_child(on_floor)
	var grid=HFlowContainer.new()
	content.add_child(grid)
	for wall in WALLS:
		var button=Button.new()
		button.text=L.t(wall[0])
		button.pressed.connect(func():
			var next: Array=[]
			for index in 4: next.append(int(held.target[index])+int(wall[1][index]))
			if next[0]<0 or next[1]<0 or next[2]<1 or next[3]<1 or next[2]>Placement.MAX_AREA or next[3]>Placement.MAX_AREA: return
			held.target=next
			refresh.call()
		)
		grid.add_child(button)
	content.add_child(preview)
	start.pressed.connect(func():
		finish(current.call(),dialog,Works.start(current.call(),uid,"resize",held.target),done)
	)
	content.add_child(start)
	refresh.call()
	content.add_child(section(L.t("Look: free, and it changes nothing else")))
	LookFields.room(content,current,func(): return Works.room_of(current.call().s,Works.room_item(current.call().s,uid)),repaint)
	LookFields.colour(content,current,repaint)
	content.add_child(section(L.t("Renovate: change what the room is for")))
	var picker=OptionButton.new()
	var types: Array[String]=Works.renovation_types(item)
	for id in types:
		var offer: Dictionary=Works.quote(current.call(),uid,"renovate",id)
		picker.add_item("%s · %s · %s" % [L.row_text(Placement.row(id),"name"),L.money(offer.cost),L.f("%d minutes",offer.minutes)])
	content.add_child(picker)
	var renovate_note=Label.new()
	renovate_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(renovate_note)
	var renovate=Button.new()
	renovate.text=L.t("Start renovation")
	var update_renovation=func(_index=0):
		var offer: Dictionary=Works.quote(current.call(),uid,"renovate",types[picker.selected])
		renovate_note.text=str(offer.summary) if offer.ok else str(offer.error)
		renovate.disabled=not offer.ok
	picker.item_selected.connect(update_renovation)
	update_renovation.call()
	renovate.pressed.connect(func():
		finish(current.call(),dialog,Works.start(current.call(),uid,"renovate",types[picker.selected]),done)
	)
	content.add_child(renovate)
	content.add_child(section(L.t("Demolish")))
	var demolition: Dictionary=Works.quote(current.call(),uid,"demolish")
	var demolish_note=Label.new()
	demolish_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	demolish_note.text=str(demolition.summary) if demolition.ok else str(demolition.error)
	content.add_child(demolish_note)
	var demolish=Button.new()
	demolish.text=L.t("Start demolition")
	demolish.disabled=not demolition.ok
	demolish.pressed.connect(func():
		finish(current.call(),dialog,Works.start(current.call(),uid,"demolish"),done)
	)
	content.add_child(demolish)
	crew_says(content,current.call(),room)
	var flags: Array[String]=Works.misfits(current.call())
	if not flags.is_empty():
		var flag_label=Label.new()
		flag_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		flag_label.text=L.t("Equipment that does not fit:")+"\n"+"\n".join(PackedStringArray(flags))
		content.add_child(flag_label)
	DialogFit.present(parent,dialog,Vector2i(620,820))
	return dialog


## The page of a dialog: it scrolls, so Close stays on the screen however long it is (#1943).
static func page(dialog: AcceptDialog) -> VBoxContainer:
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(560,360)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return content


## #1945: every remark with its cause, for who cannot press the sentence on the floor.
static func crew_says(content: Control, model, room: Dictionary) -> void:
	content.add_child(section(L.t("What the crew say about this room")))
	var said=Label.new()
	said.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var remarks: Array=Remarks.remarks(model,room)
	said.text=L.t("Nothing stands out: they neither miss nor praise anything.") if remarks.is_empty() else "\n".join(PackedStringArray(remarks.map(func(remark): return Voices.sentence(remark)+" "+Voices.why(remark))))
	content.add_child(said)


## A room that came with the site has no works, but the crew speak of it too.
static func open_remarks(parent: Node, model, room: Dictionary) -> AcceptDialog:
	var dialog=AcceptDialog.new()
	dialog.name="RoomRemarks"
	dialog.title=L.site_name(str(room.name))
	dialog.ok_button_text=L.t("Close")
	dialog.confirmed.connect(dialog.queue_free)
	crew_says(page(dialog),model,room)
	DialogFit.present(parent,dialog)
	return dialog


static func upper_first(text: String) -> String: return text.left(1).to_upper()+text.substr(1)


static func section(text: String) -> Label:
	var label=Label.new()
	label.text=text
	label.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	return label


static func finish(model, dialog: AcceptDialog, said: String, done: Callable) -> void:
	dialog.queue_free()
	done.call(said,Works.succeeded(model))
