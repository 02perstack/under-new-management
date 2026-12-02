extends RefCounted
## Small scene-tree helpers shared by screens that rebuild their contents.

## Removes every child at once and frees it at the end of the frame, so the container lays out empty now.
static func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
