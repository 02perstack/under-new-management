extends RefCounted
## Keeps every dialog on screen with its buttons reachable. A dialog measures wrapped labels before they have a
## width, so it could open thousands of pixels tall with Apply and Cancel below the screen. Once a dialog has
## laid out at its real width this shrinks it to its contents, caps it at the screen and recentres it.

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
	if not node is AcceptDialog or node is FileDialog: return
	var ref: WeakRef=weakref(node)
	node.visibility_changed.connect(func():
		var dialog=ref.get_ref()
		if dialog!=null and dialog.visible: settle(ref))

static func settle(ref: WeakRef) -> void:
	for pass_index in 2:
		var dialog=ref.get_ref()
		if dialog==null or not dialog.is_inside_tree(): return
		await dialog.get_tree().process_frame
		dialog=ref.get_ref()
		if dialog==null or not dialog.is_inside_tree() or not dialog.visible: return
		fit(dialog)

## Only a dialog that runs past the screen is changed, so every dialog that already fits keeps its authored size.
static func fit(dialog: AcceptDialog) -> void:
	var screen: Vector2i=screen_size(dialog)
	var limit: Vector2i=screen-Vector2i(MARGIN*2,MARGIN*3)
	if dialog.size.y<=limit.y and dialog.size.x<=limit.x and dialog.position.y>=0 and dialog.position.y+dialog.size.y<=screen.y: return
	var need: Vector2i=Vector2i(dialog.get_contents_minimum_size().ceil())
	dialog.size=Vector2i(mini(maxi(dialog.size.x,need.x),limit.x),mini(maxi(need.y,120),limit.y))
	dialog.position=(screen-dialog.size)/2
	dialog.position.y=maxi(dialog.position.y,MARGIN*2)

## The main viewport in design units (dialogs are embedded in it).
static func screen_size(dialog: Window) -> Vector2i:
	return Vector2i(dialog.get_tree().root.get_visible_rect().size)
