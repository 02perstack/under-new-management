extends RefCounted
## #1272: the sales pipeline page. The model (sales_pipeline.gd) decides; this shows it and passes the choice on.
## `current` returns the model of the open game; `done` gets what the model said after each choice (#80).
const Pipeline=preload("res://game/sim/sales_pipeline.gd")
const Plan=preload("res://game/sim/market_plan.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const L=preload("res://game/ui/localization.gd")

static func open(parent: Node, current: Callable, refuse: Callable, done: Callable) -> void:
	if Pipeline.open(current.call()).is_empty():
		refuse.call("Customer bids are available in campaign businesses.")
		return
	var dialog=AcceptDialog.new()
	dialog.title="Sales pipeline"
	dialog.ok_button_text="Close"
	parent.add_child(dialog)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(620,420)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED # long captions wrap instead
	dialog.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	fill(current,done,content)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

static func clear(content: VBoxContainer) -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

## #196: the customer groups, the marketing money and the player's own product.
static func fill_groups(current: Callable, done: Callable, content: VBoxContainer) -> void:
	clear(content)
	var model=current.call()
	var plan: Dictionary=Plan.plan(model)
	var product: Dictionary=plan.get("product",{})
	_way(content,"Back to the enquiries",func(): fill(current,done,content))
	var act=func(caption: String, action: Callable): _button(current,done,content,caption,action,fill_groups)
	_text(content,L.t("Your own product"))
	if product.is_empty(): _text(content,L.f("None yet. Developing one costs %s, and %s each shift while it is on sale. It takes one shift, grows, and ages.",[L.money(Plan.DEVELOP_COST),L.money(Plan.SUPPORT_COST)]))
	else:
		var now: Dictionary=Plan.phase(product)
		_text(content,L.f("%s for %s · %s · customers pay %d%% · %s each shift",[L.t(Catalog.MODULES[int(product.module)].name),L.t(Plan.Pipeline.GROUPS[int(product.group)].name),L.t(now.name),now.price,L.money(Plan.SUPPORT_COST)]))
		if Plan.can_renew(product): act.call(L.f("Renew it for %s: it grows again",[L.money(Plan.RENEW_COST)]),Plan.renew.bind(model))
		act.call(L.t("Withdraw it"),Plan.withdraw.bind(model))
	if int(plan.get("aim",-1))>=0: act.call(L.t("Look for every customer again"),Plan.aim.bind(model,-1))
	for group in Plan.Pipeline.GROUPS.size():
		var kind: Dictionary=Plan.Pipeline.GROUPS[group]
		var brought: Dictionary=Plan.result(model,group)
		content.add_child(HSeparator.new())
		_text(content,L.t(kind.name)+(" · "+L.t("your search looks for them") if int(plan.get("aim",-1))==group else ""))
		_text(content,L.t(kind.about))
		_text(content,L.f("So far: %s earned · %d of %d orders on time · %d enquiries for %s of marketing",[L.money(brought.revenue),brought.on_time,brought.delivered,int(plan.get("found",[0,0,0])[group]),L.money(int(plan.get("spent",[0,0,0])[group]))]))
		if int(plan.get("aim",-1))!=group: act.call(L.f("Search among them: %s",[L.t(kind.name)]),Plan.aim.bind(model,group))
		if int(plan.get("paid",0))==0:
			for level in Plan.MARKETING.size(): act.call(L.f("%s to them: %s",[L.t(Plan.MARKETING[level].name),L.money(Plan.MARKETING[level].cost)]),Plan.advertise.bind(model,group,level))
		elif int(plan.group)==group: _text(content,L.t("Marketing paid. It brings its enquiries with the next shift."))
		if product.is_empty():
			for module in Plan.ideas(model,group):
				var extra: Array=Catalog.added_stages(module).map(func(stage): return L.t(model.TYPES[stage]))
				act.call(L.f("Develop for them: %s",[L.t(Catalog.MODULES[module].name)])+("" if extra.is_empty() else " · "+L.f("needs %s",[", ".join(extra)])),Plan.develop.bind(model,group,module))

static func fill(current: Callable, done: Callable, content: VBoxContainer) -> void:
	clear(content)
	var model=current.call()
	var book: Dictionary=Pipeline.open(model)
	_text(content,Pipeline.time_line(book))
	_text(content,Pipeline.load_line(model))
	_way(content,"Customer groups, marketing and your own product",func(): fill_groups(current,done,content))
	_button(current,done,content,"Find new enquiries (30m)",Pipeline.search.bind(model))
	for enquiry in book.enquiries:
		content.add_child(HSeparator.new())
		_text(content,Pipeline.enquiry_line(model,enquiry))
		if int(enquiry.stage)<Pipeline.OFFER: _button(current,done,content,"Follow up (20m)",Pipeline.follow_up.bind(model,int(enquiry.id)))
		elif int(enquiry.stage)==Pipeline.OFFER: _button(current,done,content,"Accept offer",Pipeline.accept.bind(model,int(enquiry.id)))

static func _text(content: VBoxContainer, text: String) -> void:
	var label=Label.new()
	label.text=L.dynamic(text)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(label)

static func _way(content: VBoxContainer, caption: String, open_page: Callable) -> void:
	var button=Button.new()
	button.text=caption
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(func():
		open_page.call()
		focus_first(content))
	content.add_child(button)

## The pressed button is gone after a refill, so the keyboard starts again at the top.
static func focus_first(content: VBoxContainer) -> void:
	for child in content.get_children():
		if child is Button:
			child.grab_focus.call_deferred()
			return

static func _button(current: Callable, done: Callable, content: VBoxContainer, caption: String, action: Callable, page: Callable=fill) -> void:
	var button=Button.new()
	button.text=caption
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var shown=current.call()
	button.pressed.connect(func():
		var said: String=action.call() if current.call()==shown else "" # a page of an older game changes nothing
		page.call(current,done,content)
		focus_first(content)
		if not said.is_empty(): done.call(said))
	content.add_child(button)
