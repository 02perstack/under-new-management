extends "res://tests/test_case.gd"
## ACC-1306 (#19): every wait minute the traffic study reports belongs to a record that names its order, minute and place
## and the recorded event or service failure behind it.

const Traffic=preload("res://game/sim/planner_traffic.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Editor=preload("res://game/planner/site_editor.gd")

func minutes(study: Dictionary, kind: String) -> int:
	return study.waits.filter(func(w): return w.kind==kind).reduce(func(sum,w): return sum+int(w.minutes),0)

func run() -> void:
	var source: String=FileAccess.get_file_as_string("res://Training/belt-clearance.json")
	var model=Scenario.parse(source).model
	var opening: Dictionary=model.s.duplicate(true)
	var study: Dictionary=Traffic.analyze(model,220)
	check(model.s==opening,"the study leaves the model unchanged")
	check(study.belt_buffer_minutes>0 and minutes(study,"belt")==study.belt_buffer_minutes,"ACC-1306 belt waits %d all recorded" % study.belt_buffer_minutes)
	check(minutes(study,"output")==study.station_block_minutes and minutes(study,"aisle")==study.aisle_wait_minutes,"ACC-1306 output and aisle minutes all recorded")
	check(study.waits.all(func(w): return int(w.order)>=0 and int(w.to)>=int(w.from) and not Traffic.wait_text(w).is_empty()),"each record names an order and minutes")
	check(study.waits.filter(func(w): return w.kind=="belt").all(func(w): return not str(w.event).is_empty()),"a belt wait opens the order's recorded handoff event")
	# A service failure: the first station is out for the whole study.
	var broken=model.copy_model()
	for station in broken.s.stations: station.outages=[[5,220]]
	for link in broken.s.links: link.outages=[[10,220]]
	var failed: Dictionary=Traffic.analyze(broken,220)
	var service: Array=failed.waits.filter(func(w): return w.kind=="service")
	check(failed.service_wait_minutes>0 and minutes(failed,"service")==failed.service_wait_minutes,"ACC-1306 service failures are counted and recorded: %d" % failed.service_wait_minutes)
	check(not service.is_empty() and service.all(func(w): return not str(w.failure).is_empty() and Traffic.wait_text(w).contains("Cause:")),"each names the failure")
	# The planner opens them.
	var input=TextEdit.new()
	root.add_child(input)
	input.text=source
	var editor=Editor.new()
	root.add_child(editor)
	editor.setup(input)
	editor.open_traffic_study()
	var picker: OptionButton=editor.find_child("OpenWait",true,false)
	if picker!=null:
		var options: Control=picker.get_parent().get_child(0)
		options.get_child(1).value=220
		options.get_child(2).pressed.emit()
	check(picker!=null and picker.item_count>1,"ACC-1306 the study lists its waits")
	if picker!=null and picker.item_count>1:
		picker.item_selected.emit(1)
		var dialog=picker.get_parent()
		check(dialog.get_children().any(func(node): return node is Label and node.text.begins_with("Minutes ")),"selecting one shows the record")
	if failures.is_empty(): print("PASS: every reported route wait opens its record.")
	quit(0 if failures.is_empty() else 1)
