extends "res://tests/test_case.gd"
## ACC-2704 (#1220): between shifts the recruit button is disabled and says when recruiting works.

const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.launch(1,false)
	await process_frame
	game.open_people()
	var button: Button=game.people_panel.find_child("Recruit",true,false)
	game.refresh()
	assert(not button.disabled and button.text.begins_with("Compare candidates and hire"),button.text)
	var minutes: int=0
	while not game.model.shift_ended() and minutes<3000:
		game.model.tick()
		minutes+=1
	game.open_people()
	assert(button.disabled,"recruiting is offered between shifts")
	assert(button.text=="Recruiting opens when the next shift starts",button.text)
	game.model.next_business_shift()
	assert(not game.model.shift_ended())
	game.open_people()
	assert(not button.disabled and button.text.begins_with("Compare candidates and hire"),button.text)
	for key in ["Recruiting is available in a business campaign","Recruiting opens when the next shift starts"]:
		assert(L.spanish_entry(key)!="","no Spanish for: "+key)
	print("PASS: hire between shifts")
	quit()
