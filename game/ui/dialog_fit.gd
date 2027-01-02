extends RefCounted
## Keeps every dialog on screen with its buttons reachable. A dialog measures wrapped labels before they have a
## width, so it could open thousands of pixels tall with Apply and Cancel below the screen. Once a dialog has
## laid out at its real width this shrinks it to its contents, caps it at the screen and recentres it.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const NumberBox=preload("res://game/ui/length_box.gd")
const GamepadInput=preload("res://game/ui/gamepad_input.gd")
const MARGIN=16

## Shows a dialog that removes itself when cancelled or closed: the usual end of a short confirmation.
static func present(parent: Node, dialog: AcceptDialog, size: Vector2i=Vector2i.ZERO) -> void:
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	parent.add_child(dialog)
	dialog.popup_centered(size)

static func watch(tree: SceneTree) -> void:
	if tree.root.has_meta("dialog_fit"): return
	tree.root.set_meta("dialog_fit",true)
	tree.node_added.connect(added)

static func added(node: Node) -> void:
	if node is SpinBox and not node.has_meta("typing_watched"):
		node.set_meta("typing_watched",true)
		NumberBox.watch_typing(node)
	if node is Window and not node.has_meta("steered"):
		node.set_meta("steered",true)
		GamepadInput.steer(node)
	if node is Popup: grow(node)
	if not (node is AcceptDialog or node is Popup) or node is FileDialog: return
	var ref: WeakRef=weakref(node)
	if node is PopupMenu:
		node.about_to_popup.connect(func(): if ref.get_ref()!=null: grow(ref.get_ref()))
		return
	node.visibility_changed.connect(func():
		var window=ref.get_ref()
		if window==null or not window.visible: return
		grow(window)
		if window is ConfirmationDialog: point_out(window)
		if window is AcceptDialog: settle(ref))

## In a small window, dialogs, menus and tooltips get the text growth of the HUD and reports.
static func grow(window: Window) -> void:
	var size: int=UiTheme.body_size(UiTheme.window_pixels(window.get_tree().root))
	# A long menu takes the largest text that still shows its last row. One that scrolls at any size keeps the full text.
	var row_fit: int=int((screen_size(window).y/window.item_count-6)/1.4) if window is PopupMenu and window.item_count>0 else size
	if row_fit>=UiTheme.BODY_SIZE: size=mini(row_fit,size)
	if window.theme==null or window.has_meta("text_growth"):
		window.set_meta("text_growth",size)
		window.theme=UiTheme.text_theme(size)
	elif window.theme.default_font_size in [UiTheme.BODY_SIZE,window.get_meta("own_growth",0)]:
		window.set_meta("own_growth",size)
		UiTheme.set_text_size(window.theme,size)

## A form's own action is the orange main button. A question ("Replace this save?") recommends neither answer, and
## neither does a form marked "discards" because it would drop unsaved work.
static func point_out(dialog: ConfirmationDialog) -> void:
	var main: Button=dialog.get_ok_button()
	if main.theme_type_variation.is_empty() and dialog.dialog_text.is_empty() and not dialog.get_meta("discards",false):
		main.theme_type_variation="AccentButton"

static func settle(ref: WeakRef) -> void:
	for pass_index in 2:
		var dialog=ref.get_ref()
		if dialog==null or not dialog.is_inside_tree(): return
		await dialog.get_tree().process_frame
		dialog=ref.get_ref()
		if dialog==null or not dialog.is_inside_tree() or not dialog.visible: return
		fit(dialog)

## Only a dialog that runs past the screen is changed, so every dialog that already fits keeps its authored size.
static func fit(dialog: Window) -> void:
	var screen: Vector2i=screen_size(dialog)
	var limit: Vector2i=screen-Vector2i(MARGIN*2,MARGIN*3)
	# #62: a line wider than the screen wraps, or its dialog could never be made to fit. A larger window undoes it.
	for label in dialog.find_children("*","Label",true,false):
		if label.autowrap_mode!=TextServer.AUTOWRAP_OFF and not label.has_meta("wrapped_to_fit"): continue
		var across: float=label.get_theme_font("font").get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if across>limit.x-MARGIN*2 else TextServer.AUTOWRAP_OFF
		label.set_meta("wrapped_to_fit",true)
	if dialog.size.y<=limit.y and dialog.size.x<=limit.x and Rect2i(Vector2i.ZERO,screen).encloses(Rect2i(dialog.position,dialog.size)): return
	var need: Vector2i=Vector2i(dialog.get_contents_minimum_size().ceil())
	# The blueprint library is one tall column: it takes the largest text that still shows its last button.
	var words: int=dialog.theme.default_font_size if dialog is PopupPanel and dialog.theme!=null else 0
	while words>UiTheme.BODY_SIZE and need.y>limit.y:
		words-=1
		dialog.theme=UiTheme.text_theme(words)
		need=Vector2i(dialog.get_contents_minimum_size().ceil())
	dialog.size=Vector2i(mini(maxi(dialog.size.x,need.x),limit.x),mini(maxi(need.y,120),limit.y))
	dialog.position=(screen-dialog.size)/2
	dialog.position.y=maxi(dialog.position.y,MARGIN*2)

## The main viewport in design units (dialogs are embedded in it).
static func screen_size(dialog: Window) -> Vector2i:
	return Vector2i(dialog.get_tree().root.get_visible_rect().size)
