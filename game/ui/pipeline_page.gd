extends RefCounted
## #1272: the sales pipeline page. The model (sales_pipeline.gd) decides; this shows it and passes the choice on.
const Pipeline=preload("res://game/sim/sales_pipeline.gd")
const L=preload("res://game/ui/localization.gd")

static func open(main) -> void:
	if Pipeline.open(main.model).is_empty():
		main.refuse("Customer bids are available in campaign businesses.")
		return
	var dialog=AcceptDialog.new()
	dialog.title="Sales pipeline"
	dialog.ok_button_text="Close"
	main.add_child(dialog)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(620,420)
	dialog.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	fill(main,content)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

static func fill(main, content: VBoxContainer) -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var model=main.model
	var book: Dictionary=Pipeline.open(model)
	_text(content,Pipeline.time_line(book))
	_text(content,Pipeline.load_line(model))
	_button(main,content,"Find new enquiries (30m)",Pipeline.search.bind(model))
	for enquiry in book.enquiries:
		content.add_child(HSeparator.new())
		_text(content,Pipeline.enquiry_line(model,enquiry))
		if int(enquiry.stage)<Pipeline.OFFER: _button(main,content,"Follow up (20m)",Pipeline.follow_up.bind(model,int(enquiry.id)))
		elif int(enquiry.stage)==Pipeline.OFFER: _button(main,content,"Accept offer",Pipeline.accept.bind(model,int(enquiry.id)))

static func _text(content: VBoxContainer, text: String) -> void:
	var label=Label.new()
	label.text=L.dynamic(text)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(label)

static func _button(main, content: VBoxContainer, caption: String, action: Callable) -> void:
	var button=Button.new()
	button.text=caption
	button.pressed.connect(func():
		main.set_status(action.call())
		fill(main,content)
		main.refresh())
	content.add_child(button)
