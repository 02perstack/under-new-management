extends "res://tests/test_case.gd"
## ACC-3470..3473 (#1303): a player names their company and picks a sign colour. Old saves stay unnamed,
## long names are cut to the sign, every colour is readable, and the name survives save and load.
const Model=preload("res://game/sim/simulation.gd")
const Company=preload("res://game/sim/company.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const ShiftSummary=preload("res://game/ui/shift_summary.gd")
const L=preload("res://game/ui/localization.gd")

func settle() -> void:
	for i in range(3): await process_frame

static func luminance(colour: Color) -> float:
	var linear: Color=colour.srgb_to_linear()
	return 0.2126*linear.r+0.7152*linear.g+0.0722*linear.b

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)

	# ACC-3470: optional state with save validation; an old save has no company and stays valid.
	var model=Model.new()
	model.start_business(1)
	check(Company.name_of(model.s)=="" and model.state_problem()=="","an old or unnamed business is valid")
	Company.set_company(model.s,"   ",2)
	check(not model.s.business.has("company") and not model.s.business.has("sign"),"a blank name leaves the business unnamed")
	Company.set_company(model.s,"  Harbour\n Works Cooperative of the Northern Quay ",99)
	check(model.s.business.company=="Harbour Works Cooperativ" and model.s.business.sign==Company.SIGNS.size()-1,"a long name is cut to %d characters and the colour kept in the set: %s" % [Company.MAX_NAME,model.s.business])
	check(model.state_problem()=="","a named business is valid")
	for bad in [{"company":"x".repeat(Company.MAX_NAME+1),"sign":0},{"company":"","sign":0},{"company":7,"sign":0},{"company":"Acme"},{"company":"Acme","sign":-1},{"company":"Acme","sign":Company.SIGNS.size()},{"company":"Acme","sign":1.5},{"sign":0}]:
		var broken=model.copy_model()
		broken.s.business.erase("company")
		broken.s.business.erase("sign")
		broken.s.business.merge(bad)
		check(broken.state_problem()=="The company record is invalid.","a save with %s is refused: %s" % [bad,broken.state_problem()])

	# ACC-3471: every sign colour is readable.
	for entry in Company.SIGNS:
		var ratio: float=(luminance(Company.SIGN_TEXT)+0.05)/(luminance(entry[1])+0.05)
		check(ratio>=4.5,"%s sign text contrast %.1f:1" % [entry[0],ratio])

	# ACC-3472: a new campaign asks for both, and the sandbox and unnamed starts stay as before.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for slot in range(4):
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	var shell=game.shell
	shell.open_campaign()
	await settle()
	var name_input: LineEdit=shell.menu_box.get_node("CompanyFields/CompanyName")
	var colour: OptionButton=shell.menu_box.get_node("CompanyFields/SignColour")
	check(name_input.max_length==Company.MAX_NAME and colour.item_count==Company.SIGNS.size(),"the campaign page asks for a name and a colour")
	check(name_input in shell.update_tab_order() and colour in shell.update_tab_order(),"both are reachable by keyboard")
	shell.select_campaign_site(3)
	check(not shell.menu_box.get_node("CompanyFields").visible,"the Rush Order case asks for no company")
	shell.select_campaign_site(1)
	name_input.text="Northern Quay 2"
	name_input.text_changed.emit(name_input.text)
	colour.select(2)
	colour.item_selected.emit(2)
	shell.launch_campaign_selection()
	await settle()
	check(Company.name_of(game.model.s)=="Northern Quay 2" and game.model.s.business.sign==2,"the new campaign carries the name and colour")

	# ACC-3473: floor, save slot, board pack and end-of-shift summary show it, and save and load keep it.
	game.queue_redraw()
	await settle()
	check(game.floor_painter.company_sign.has_area(),"the floor has the company sign")
	check(game.save_game(1,"Mine"),"the named campaign saves")
	var saved: Dictionary=game.read_slot(1)
	check(shell.save_description(saved).begins_with("Mine · Northern Quay 2 · Campaign"),"the save slot names the company: "+shell.save_description(saved))
	L.select_locale("es")
	check(shell.describe_save(saved).contains("Northern Quay 2"),"the name is not translated: "+shell.describe_save(saved))
	L.select_locale("en")
	game.open_save_panel(false)
	check(game.save_selector.get_item_text(1).contains("Northern Quay 2"),"the load list names the company: "+game.save_selector.get_item_text(1))
	game.save_panel.hide()
	check(BoardPack.pack(game.model,0).company=="Northern Quay 2","the board pack names the company")
	check(ShiftSummary.build(game.model,null)[0]=="Northern Quay 2","the end-of-shift summary opens with the name")
	game.model.s.business.erase("company")
	game.model.s.business.erase("sign")
	game.load_game(1)
	await settle()
	check(Company.name_of(game.model.s)=="Northern Quay 2" and int(game.model.s.business.sign)==2,"load restores the name and colour")
	shell.launch(1,true)
	await settle()
	check(Company.name_of(game.model.s)=="","the sandbox has no company")
	game.next_company=""
	shell.launch(1,false)
	await settle()
	game.queue_redraw()
	await settle()
	check(not game.model.s.business.has("company") and not game.floor_painter.company_sign.has_area(),"an unnamed campaign shows no sign")
	check(not BoardPack.pack(game.model,0).has("company") and ShiftSummary.build(game.model,null)[0]=="WHAT YOUR CHANGE ACHIEVED","an unnamed campaign's reports are unchanged")
	for slot in range(4):
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)

	if failures.is_empty(): print("PASS: company name %d checks: ACC-3470 ACC-3471 ACC-3472 ACC-3473" % checks)
	quit(0 if failures.is_empty() else 1)
