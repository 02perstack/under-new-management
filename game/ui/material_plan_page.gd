extends "res://game/ui/desk_page.gd"
## #195: the MATERIAL PLAN page, opened from Materials and purchasing. It shows game/sim/material_plan.gd and leads each
## shortage to the ordinary purchase with supplier and quantity filled in; the player places every order.

const Plan=preload("res://game/sim/material_plan.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

func material(key) -> String:
	return L.show(key) if key is String else L.t(model().MATERIALS[key])

func order_name(row: Dictionary) -> String:
	return L.f("Order %02d",[int(row.order)+1]) if int(row.order)>=0 else L.f("%s, agreed for next shift",[L.job(str(row.name))])

func open() -> void:
	begin("MATERIAL PLAN","material_plan")
	var rows: Array=Plan.plan(model())
	var lines: Array=[headline(rows),L.t("What your accepted orders still have to draw from stock. Nothing is bought until you place the order yourself.")]
	var any_held: bool=false
	for item in rows:
		any_held=any_held or int(item.held)>0
		lines.append("\n"+L.f("%s · needed %d, first by minute %d",[material(item.key).to_upper(),int(item.needed),int(item.first_need)]))
		lines.append("  "+L.f("On hand %d, of which %d reserved for these orders · held %d · on order %d",[int(item.on_hand),int(item.reserved),int(item.held),int(item.on_order)])
			+(L.f(", next at minute %d",[int(item.next_at)]) if int(item.next_at)>=0 else ""))
		if int(item.on_site)>0: lines.append("  "+L.f("%d more on site: check in, inspect or put away before use.",[int(item.on_site)]))
		lines.append("  "+advice(item))
		for order in item.orders: lines.append("    "+order_line(order))
		if not item.buy.is_empty():
			var key=item.key
			var values: Array=[int(item.buy.units),material(key),L.t(item.buy.name)]
			link(L.f("Buy %d %s from %s, already too late…",values) if item.buy.too_late else L.f("Buy %d %s from %s by minute %d…",values+[int(item.buy.buy_by)]),func(): open_purchase(key,int(item.buy.supplier),int(item.buy.lots)))
		elif item.contested:
			var extra_key=item.key
			link(L.f("Buy more %s…",[material(extra_key)]),func(): open_purchase(extra_key,0 if extra_key is String else model().supplier_for(extra_key),1))
	if any_held:
		lines.append("\n"+L.t("Held stock is not counted. Release a good lot and the shortage falls."))
		link("Review material lots",func(): main.report_dialogs.show_material_lots())
	if not rows.is_empty(): lines.append("\n"+L.t("The minute an order needs its material is its due time less the machine and setup minutes still to do. Walking, queues and waiting for a free machine take more, so order early."))
	link("Materials and purchasing",func(): main.hud_panels.open_inventory())
	finish(lines)

## The answer first: a small window folds the rest of the page away.
func headline(rows: Array) -> String:
	if rows.is_empty(): return L.t("No accepted order is waiting to start, so nothing has to be bought.")
	var troubled: Array=rows.filter(func(item): return int(item.short)+int(item.late)>0)
	if troubled.is_empty(): return L.t("Every accepted order has its material in stock or arriving in time.")
	var text: String=L.f("Materials short or late: %d of %d.",[troubled.size(),rows.size()])
	var to_buy: Array=troubled.filter(func(item): return not item.buy.is_empty())
	to_buy.sort_custom(func(a,b): return int(a.buy.buy_by)-(1 if a.buy.too_late else 0)<int(b.buy.buy_by)-(1 if b.buy.too_late else 0))
	if to_buy.is_empty(): return text
	return text+" "+(L.f("%s is already too late for an order.",[material(to_buy[0].key)]) if to_buy[0].buy.too_late else L.f("Buy first: %s, by minute %d.",[material(to_buy[0].key),int(to_buy[0].buy.buy_by)]))

## The one line a buyer acts on: short or late, how much to buy, from whom and by when.
func advice(item: Dictionary) -> String:
	var buy: Dictionary=item.buy
	if int(item.short)+int(item.late)==0: return L.t("Enough for every order.")
	var head: String=L.f("SHORT %d.",[int(item.short)]) if int(item.short)>0 else L.f("LATE: %d on order arrive after they are needed.",[int(item.late)])
	if buy.is_empty(): return head+" "+L.t("Another order is ready first and takes the stock. One more delivery may cover both." if item.contested else "No supplier can deliver sooner.")
	if not buy.too_late: head+=" "+L.f("Buy %d from %s by minute %d: %dm to arrive.",[int(buy.units),L.t(buy.name),int(buy.buy_by),int(buy.arrives)-int(model().s.minute)])
	return head+late_text(buy)

func late_text(buy: Dictionary) -> String:
	var text: String=""
	for row in buy.late: text+=" "+L.f("TOO LATE for %s: arrives %dm after it is needed.",[order_name(row),int(row.minutes)])
	return text

func order_line(row: Dictionary) -> String:
	var text: String=order_name(row)
	if int(row.order)>=0: text+=" · "+L.job(str(row.name))
	text+=" · "+L.f("%d by minute %d",[int(row.units),int(row.need_by)])+" · "
	match str(row.status):
		"short": return text+L.f("SHORT %d",[int(row.short)])
		"late": return text+L.f("LATE: arrives minute %d, %dm after it is needed",[int(row.at),int(row.at)-int(row.need_by)])
		"order": return text+L.f("on order, arrives minute %d",[int(row.at)])
		"parts": return text+L.t("in stock, waits for its own parts")
	return text+L.t("from stock")

## The purchase, filled in from the plan. The note says what this choice would do before any money moves.
func open_purchase(key, supplier: int, lots: int) -> ConfirmationDialog:
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("Buy %s",[material(key)])
	dialog.ok_button_text="Place order"
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var choices: Array=Plan.options(model(),key)
	var lot: int=int(choices[0].lot)
	var picker=OptionButton.new()
	picker.name="PlanSupplier"
	for option in choices: picker.add_item(L.f("Parts supplier · %s delivery",[L.duration(int(option.lead))]) if key is String else main.supplier_label(model().SUPPLIERS[int(option.supplier)]))
	picker.select(supplier)
	picker.accessibility_name=L.t("Supplier")
	body.add_child(picker)
	var caption=Label.new()
	caption.text=L.f("Deliveries of %d units",[lot]) if lot>1 else L.t("Units")
	body.add_child(caption)
	var amount=SpinBox.new()
	amount.name="PlanQuantity"
	amount.min_value=1
	amount.max_value=int(choices[supplier].most)
	amount.value=lots
	amount.get_line_edit().accessibility_name=caption.text
	body.add_child(amount)
	var note=Label.new()
	note.name="PlanNote"
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size=Vector2(420,96)
	body.add_child(note)
	var original=model()
	var update=func(): note.text=purchase_note(key,Plan.preview(original,key,picker.selected,int(amount.value)))
	picker.item_selected.connect(func(_index): update.call())
	amount.value_changed.connect(func(_value): update.call())
	update.call()
	var opener: Control=main.get_viewport().gui_get_focus_owner()
	dialog.canceled.connect(func(): if main.inspector_history.focusable(opener): opener.grab_focus.call_deferred())
	dialog.confirmed.connect(func():
		amount.apply() # a number still being typed counts
		dialog.queue_free()
		if model()==original: act(Plan.buy(original,key,picker.selected,int(amount.value)),open))
	Dialogs.present(main,dialog,Vector2i(460,220))
	picker.grab_focus()
	return dialog

func purchase_note(key, result: Dictionary) -> String:
	var text: String=L.f("%d units for %s. Ready at minute %d.",[int(result.units),L.money(int(result.total)),int(result.arrives)])
	var short: int=0
	for row in result.short: short+=int(row.units)
	if short>0: text+=" "+L.f("Still short by %d.",[short])
	elif result.late.is_empty(): text+=" "+L.t("Every order gets it in time.")
	text+=late_text(result)
	var seen: Dictionary=model().SupplierPerformance.observed(model(),key).get(result.name,{}) if not key is String else {}
	if int(seen.get("late",0))>0: text+="\n"+L.f("%s was late %d of %d times here; the slowest delivery took %dm.",[L.t(result.name),int(seen.late),int(seen.arrived),int(seen.worst_lead)])
	return text
