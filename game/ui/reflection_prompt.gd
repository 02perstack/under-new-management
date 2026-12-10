extends RefCounted
## The reflection dialog: one short optional question. Closing it skips it; nothing else depends on the answer.

const L=preload("res://game/ui/localization.gd")
const Reflection=preload("res://game/sim/reflection.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

## #80: the model, a node to hold the dialog and the callbacks it uses.
static func open(model, parent: Node, save: Callable, set_status: Callable, refused: Callable=Callable()) -> ConfirmationDialog:
	var dialog:=ConfirmationDialog.new()
	dialog.title=L.t("Reflection (optional)")
	dialog.ok_button_text=L.t("Save reflection")
	dialog.cancel_button_text=L.t("Skip")
	var body:=VBoxContainer.new()
	var prompt:=Label.new()
	prompt.text=L.t("What did this shift teach you, and what will you try next time?")
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.x=420
	body.add_child(prompt)
	var field:=LineEdit.new()
	field.name="ReflectionText"
	field.max_length=Reflection.LIMIT
	field.text=model.s.get("reflection",{}).get("text","")
	field.placeholder_text=L.t("One or two sentences")
	body.add_child(field)
	var feedback:=Label.new()
	feedback.name="ReflectionFeedback"
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	dialog.add_child(body)
	dialog.confirmed.connect(func():
		var error: String=Reflection.record(model,field.text)
		if not error.is_empty():
			feedback.text=L.t(error)
			if refused.is_valid(): refused.call_deferred()
			dialog.show.call_deferred()
			return
		save.call()
		set_status.call(L.t("Reflection saved on this device."))
		dialog.queue_free())
	Dialogs.present(parent,dialog)
	field.grab_focus()
	return dialog
