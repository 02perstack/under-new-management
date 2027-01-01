extends RefCounted
## #1948: the gallery of finished places (game/sim/place_gallery.gd): take a picture of this floor, keep it with a name,
## open an entry as a copy in the site designer, delete one.
const Gallery=preload("res://game/sim/place_gallery.gd")
const Trial=preload("res://game/sim/layout_trial.gd")
const Company=preload("res://game/sim/company.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const RoomWorksUi=preload("res://game/ui/room_works_ui.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const PICTURE=Vector2(192,120)

static func open(game) -> AcceptDialog:
	game.running=false
	var dialog=AcceptDialog.new()
	dialog.name="Gallery"
	dialog.title=L.t("Gallery of finished places")
	dialog.ok_button_text=L.t("Close")
	dialog.confirmed.connect(dialog.queue_free)
	var content: VBoxContainer=RoomWorksUi.page(dialog)
	var found: Dictionary=Gallery.read_all()
	content.add_child(words(L.f("%d of %d places kept. A copy opens in the site designer with sample orders; shelves and other loose items stay out of it.",[found.places.size(),Gallery.LIMIT])))
	var take=Button.new()
	take.name="TakePicture"
	take.text=L.t("Take a picture of this floor")
	take.pressed.connect(func():
		dialog.queue_free()
		take_picture(game))
	content.add_child(take)
	if found.places.size()>=Gallery.LIMIT:
		take.disabled=true
		content.add_child(words(Gallery.full()))
	elif not game.shell.session_open or game.shell.is_open():
		take.disabled=true
		content.add_child(words(L.t("Start or continue a factory to take a picture of it: Settings, Display and accessibility, This factory.")))
	else: content.add_child(words(L.t("The menus go away. Move the floor as you like it; Enter takes the picture and Escape leaves.")))
	for place in found.places: content.add_child(card(game,dialog,place))
	if not found.skipped.is_empty():
		var skipped: Label=words(L.f("Left alone, because they are damaged or are not places of this game: %s",[", ".join(PackedStringArray(found.skipped))]))
		skipped.name="Skipped"
		content.add_child(skipped)
	DialogFit.present(game,dialog,Vector2i(680,620))
	(dialog.get_ok_button() if take.disabled else take).grab_focus()
	return dialog

static func words(text: String) -> Label:
	var label=Label.new()
	label.text=text
	label.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # names are the player's own
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return label

static func results(row: Dictionary) -> String:
	return L.f("Shift %d, minute %d · %d of %d orders delivered, %d on time · %d machines, %d people · %s in cash",
		[int(row.shift),int(row.minute),int(row.delivered),int(row.orders),int(row.on_time),int(row.machines),int(row.crew),L.money(int(row.cash))])

static func picture_of(image: Image) -> TextureRect:
	var picture=TextureRect.new()
	picture.texture=ImageTexture.create_from_image(image)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size=PICTURE
	return picture

static func card(game, dialog: AcceptDialog, place: Dictionary) -> Control:
	var row=HBoxContainer.new()
	row.name="Place"
	row.add_child(picture_of(place.picture))
	var side=VBoxContainer.new()
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var heading: Label=words(place.name)
	heading.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	side.add_child(heading)
	side.add_child(words(place.date+"\n"+results(place.results)))
	var buttons=HFlowContainer.new()
	side.add_child(buttons)
	for entry in [["OpenCopy","Open a copy",func(): open_copy(game,dialog,place)],["Delete","Delete…",func(): delete(game,dialog,place)]]:
		var button=Button.new()
		button.name=entry[0]
		button.text=L.t(entry[1])
		button.accessibility_name="%s %s" % [button.text,place.name]
		button.pressed.connect(entry[2])
		buttons.add_child(button)
	return row

static func take_picture(game) -> void:
	game.floor_camera.enter_photo_mode()
	if game.floor_camera.photo_hidden.is_empty(): return
	game.floor_camera.photo_for=func(image: Image): ask_name(game,image)

static func ask_name(game, image: Image) -> ConfirmationDialog:
	var dialog=ConfirmationDialog.new()
	dialog.name="KeepPlace"
	dialog.title=L.t("Keep this place")
	dialog.ok_button_text=L.t("Keep in the gallery")
	dialog.dialog_hide_on_ok=false
	var content: VBoxContainer=RoomWorksUi.page(dialog)
	if image!=null and not image.is_empty(): content.add_child(picture_of(image))
	content.add_child(words(results(Gallery.results_of(game.model))))
	content.add_child(words(L.t("Name of the place")))
	var name_input=LineEdit.new()
	name_input.name="PlaceName"
	name_input.max_length=60
	name_input.accessibility_name=L.t("Name of the place")
	name_input.text=Company.name_of(game.model.s)
	content.add_child(name_input)
	dialog.register_text_enter(name_input)
	var problem: Label=words("")
	problem.name="Problem"
	content.add_child(problem)
	dialog.confirmed.connect(func():
		var kept: Dictionary=Gallery.keep(name_input.text,game.model,image)
		if kept.has("error"):
			problem.text=kept.error
			return
		game.set_status(L.f("%s is in the gallery: Settings, Display and accessibility.",[name_input.text.strip_edges()]))
		Exchange.when_kept(game.get_tree(),kept.path,func(stays: bool):
			if not stays: game.refuse(NOT_KEPT))
		dialog.queue_free())
	DialogFit.present(game,dialog)
	name_input.grab_focus()
	name_input.select_all()
	return dialog

const NOT_KEPT="The browser did not store the file, because its storage is full or blocked. It is gone when you close this page."

static func open_copy(game, dialog: AcceptDialog, place: Dictionary) -> void:
	var go=func():
		dialog.hide()
		dialog.queue_free()
		game.open_site_setup(place.plan)
	var left: String=Trial.kept()
	if left.is_empty() or JSON.parse_string(left)==JSON.parse_string(place.plan):
		go.call()
		return
	ask(dialog,L.f("The site designer still holds your plan “%s”. The copy takes its place there. Undo brings it back until you close the designer; to keep it longer, save it there first.",[str(JSON.parse_string(left).get("name",""))]),"Open the copy",go)

static func delete(game, dialog: AcceptDialog, place: Dictionary) -> void:
	ask(dialog,L.f("Delete “%s” from the gallery? Its picture, results and plan are gone for good.",[place.name]),"Delete",func():
		var gone: bool=Gallery.remove(place.path)
		dialog.name="GalleryClosed"
		dialog.hide()
		dialog.queue_free()
		open(game)
		if not gone: game.refuse("The entry could not be deleted. Close programs using the file, then try again."))

static func ask(parent: Node, question: String, yes: String, act: Callable) -> void:
	var asking=ConfirmationDialog.new()
	asking.name="Ask"
	asking.dialog_text=question
	asking.dialog_autowrap=true
	asking.ok_button_text=L.t(yes)
	asking.confirmed.connect(act)
	DialogFit.present(parent,asking,Vector2i(520,0))
	asking.get_cancel_button().grab_focus()
