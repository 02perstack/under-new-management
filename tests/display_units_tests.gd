extends "res://tests/test_case.gd"
## ACC-1342: lengths and money follow the player's display choices (#75),
## and those choices never reach the save.

const L=preload("res://game/ui/localization.gd")
const Units=preload("res://game/sim/units.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	L.select_locale("en")

	# Fixtures from the issue.
	check(is_equal_approx(Units.parse_length("10 ft 6 in").mm,3200.4),"10 ft 6 in is exactly 3,200.4 mm")
	check(L.show("12,000 mm")=="12,000 mm","metres stay as written by default")
	L.feet=true
	check(L.show("12,000 mm")=="39.37 ft",L.show("12,000 mm"))
	check(L.show("12000 mm")=="39.37 ft",L.show("12000 mm"))
	check(L.show("110 × 80 × 15 cm")=="3.61 × 2.62 × 0.49 ft",L.show("110 × 80 × 15 cm"))
	check(L.show("25 cm")=="9.84 in",L.show("25 cm"))
	check(L.show("lift 1.6 m")=="lift 5.25 ft",L.show("lift 1.6 m"))
	check(L.show("45m packing, 125 min, minute 90")=="45m packing, 125 min, minute 90","times are not lengths")
	check(L.show(L.show("12 m · 125m"))==L.show("12 m · 125m"),"formatting twice changes nothing")

	L.currency="€"
	check(L.money(12000)=="€12,000" and L.show("costs $360")=="costs €360",L.money(12000))
	L.select_locale("es")
	check(L.money(12000)=="12.000 €",L.money(12000))
	check(L.show("3,5 m")=="11,48 ft",L.show("3,5 m"))
	L.select_locale("en")

	# The floor, an inspector and a report use the choices; the save does not.
	L.feet=false
	L.currency="$"
	# #71: an hour or more reads in hours and minutes; clock minutes, ranges and sums keep their minutes.
	for pair in [["Repair takes %dm.",125,"Repair takes 2h 5m."],["Due in %d min",90,"Due in 1h 30m"],["planned %d minutes",60,"planned 1h"],["wait %dm",59,"wait 59m"],["Due at %dm.",120,"Due at 10:00."],["paid %dm after delivery",120,"paid 2h after delivery"],["away %dm–200m",120,"away 10:00–11:20"],["minute %d",150,"10:30"],["the line stops from %dm to 200m",100,"the line stops from 100m to 200m"],["%dm to 540m",60,"60m to 540m"],["45 min + %d min",75,"45 min + 75 min"]]:
		check(L.f(pair[0],pair[1])==pair[2],"%s: %s" % [pair[0],L.f(pair[0],pair[1])])
	# #1463: a whole hour has no empty minutes.
	for pair in [[45,"45m"],[60,"1h"],[65,"1h 5m"],[120,"2h"]]: check(L.duration(pair[0])==pair[1],"%d minutes read %s" % [pair[0],L.duration(pair[0])])
	check(L.dynamic("Repair started. The machine will return in 95m.")=="Repair started. The machine will return in 1h 35m.",L.dynamic("Repair started. The machine will return in 95m."))
	check(L.f("%s: not started",["Job 3"])=="Order 03: not started",L.f("%s: not started",["Job 3"]))
	L.select_locale("es")
	check(L.dynamic("Repair started. The machine will return in 95m.").contains("1h 35m"),L.dynamic("Repair started. The machine will return in 95m."))
	check(L.show("Job 3")=="Pedido 03",L.show("Job 3"))
	check(L.duration(60)=="1h","Spanish reads %s" % L.duration(60))
	# A length keeps its minutes when the moment beside it is the same number.
	var timing: String=L.f("    Time profile used: %s (%s) · machine %dm · labour %dm · elapsed %dm · %s · ETA %dm",["x","y",20,20,20,"$30",20])
	check(timing.contains("máquina 20 min · mano de obra 20 min · transcurrido 20 min") and timing.ends_with("08:20"),"Spanish lengths beside an arrival: "+timing)
	L.select_locale("en")
	game.reset_shift(false)
	for minute in range(60): game.model.tick()
	var before: String=JSON.stringify(game.model.s)
	game.shell.settings.set_value("accessibility","feet",true)
	game.shell.settings.set_value("accessibility","currency","£")
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.apply_settings()
	check(L.feet and L.currency=="£" and L.spanish(),"settings apply the choices")
	game.refresh()
	game.show_report()
	check(game.report_text.text.contains("£") and not game.report_text.text.contains("$"),"the report shows the chosen symbol")
	game.set_status("Costs $100.")
	check(game.status.text=="Costs £100.",game.status.text)
	check(JSON.stringify(game.model.s)==before,"changing the display never changes the factory")
	game.shell.open_settings()
	var lists: Array=game.shell.menu_box.find_children("*","OptionButton",true,false).map(func(list): return list.get_item_text(list.selected))
	check(lists.has("£"),"the currency choice is on the Settings page: "+str(lists))
	game.shell.settings.set_value("accessibility","currency","XX")
	game.shell.apply_settings()
	check(L.currency=="$","an unknown symbol falls back")
	game.shell.settings.set_value("accessibility","feet",false)
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.apply_settings()
	# ACC-1346: the converted events log from templates and need no hand-written Spanish pattern.
	for line in ["Acme assigned to unload Steel Co.","Carrier reached the yard gate for the minute 90 collection.",
			"Report 3 evidence: photo taken","Report 3 correction verified by Sam: guard fitted","Report 3 escalated to the owner."]:
		check(L.untranslated_parts(line).filter(func(part): return part.begins_with("Report") or part.begins_with("Carrier")).is_empty(),"Spanish covers: "+line)

	# ACC-1347: the reflection dialog works with a bare node and two callbacks, no main scene.
	var said: Array=[]
	var holder:=Control.new()
	root.add_child(holder)
	var dialog=load("res://game/ui/reflection_prompt.gd").open(game.model,holder,func(): said.append("saved"),func(text: String): said.append(text))
	dialog.find_child("ReflectionText",true,false).text="Shorter walks helped."
	dialog.confirmed.emit()
	check(said.size()==2 and said[0]=="saved" and game.model.s.reflection.text=="Shorter walks helped.",str(said))
	holder.queue_free()
	game.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("PASS: display units %d checks: feet and currency symbol apply to shown text only." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d display unit checks failed." % [failures.size(),checks])
		quit(1)
