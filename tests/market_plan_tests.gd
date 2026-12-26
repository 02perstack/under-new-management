extends "res://tests/test_case.gd"
## #196, criteria 5 to 8: customer groups, marketing, an own product and its life.
const Model=preload("res://game/sim/simulation.gd")
const Plan=preload("res://game/sim/market_plan.gd")
const Pipeline=preload("res://game/sim/sales_pipeline.gd")
const Page=preload("res://game/ui/pipeline_page.gd")
const L=preload("res://game/ui/localization.gd")

func business(run_seed: int=1):
	var model=Model.new()
	model.start_business(1,1)
	model.s.cash=20000.0
	Pipeline.open(model).seed=run_seed
	return model

func said(message: String) -> String:
	L.select_locale("es")
	check(L.untranslated_parts(message).is_empty(),"Spanish: "+message)
	L.select_locale("en")
	return message

func shift(model) -> void:
	model.s.business.shift+=1
	Pipeline.next_shift(model)
	Plan.next_shift(model)

func run() -> void:
	L.select_locale("en")
	groups()
	marketing()
	product()
	saves()
	await page()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: market plan %d checks: ACC-5842 ACC-5843" % checks)
	quit(0 if failures.is_empty() else 1)

func groups() -> void:
	check(range(3).reduce(func(names, group): return names+Pipeline.GROUPS[group].customers,[]).size()==Pipeline.NAMES.size() and Pipeline.NAMES.all(func(name): return Pipeline.GROUPS.any(func(kind): return name in kind.customers)),"every customer belongs to one group")
	var untouched=business()
	shift(untouched)
	check(not untouched.s.business.has("market_plan"),"a company that never opens the page keeps its old books")
	for group in 3:
		var model=business()
		said(Plan.aim(model,group))
		var got: Array=[]
		for i in 30:
			Pipeline.search(model)
			model.s.business.pipeline.search=0
			got.append_array(model.s.business.pipeline.enquiries.slice(2 if i==0 else 0))
			model.s.business.pipeline.enquiries=[]
		var kind: Dictionary=Pipeline.GROUPS[group]
		check(got.size()>10 and got.all(func(entry): return entry.name in kind.customers and entry.units>=kind.units[0] and entry.units<=kind.units[1] and entry.term==kind.term),"a search finds only "+kind.name)
		said(kind.about)
	var each: Array=range(3).map(func(group): return Pipeline.add(Pipeline.open(business()),group))
	check(each[0].price/each[0].units>each[2].price/each[2].units and each[0].lead<each[2].lead and each[0].term<each[2].term,"no group is best in everything")

## Enquiries over 60 companies when each pays for the same plan of [group, level] in turn.
func brought(plan: Array) -> int:
	var total: int=0
	for run_seed in range(1,61):
		var model=business(run_seed)
		for step in plan:
			model.s.business.pipeline.enquiries=[]
			Plan.advertise(model,step[0],step[1])
			shift(model)
			total+=model.s.business.pipeline.enquiries.size()
	return total

func marketing() -> void:
	var model=business()
	var cash: float=model.s.cash
	check(said(Plan.advertise(model,1,0)).contains("paid") and model.s.cash==cash-120,"a campaign is paid at once")
	check(said(Plan.advertise(model,0,1)).contains("already") and model.s.cash==cash-120,"one campaign a shift")
	shift(model)
	check(model.s.business.market_plan.paid==0 and said(model.s.events[0]).contains("Marketing to Equipment makers brought"),"the next shift says what it brought: "+str(model.s.events[0]))
	model.s.cash=50.0
	check(said(Plan.advertise(model,0,0)).contains("Not enough cash") and model.s.cash==50.0,"no campaign on credit")
	var small: int=brought([[1,0]])
	var large: int=brought([[1,1]])
	check(large>small and large*120<small*300,"a large campaign brings more, and less for each dollar: %d and %d" % [small,large])
	var same: int=brought([[1,1],[1,1],[1,1]])
	var turns: int=brought([[1,1],[0,1],[2,1]])
	check(turns>same*1.2,"the same group tires of it: %d in turn, %d at one group" % [turns,same])

func product() -> void:
	var model=business()
	var cash: float=model.s.cash
	check(said(Plan.develop(model,0,8)).contains("do not ask") and model.s.cash==cash,"a group buys only what it asks for")
	check(said(Plan.develop(model,0,1)).contains("Development paid") and model.s.cash==cash-600,"development is paid first")
	check(said(Plan.develop(model,1,6)).contains("Withdraw"),"one product at a time")
	check(said(Plan.renew(model)).contains("renewed once"),"a product in development cannot be renewed")
	var seen: Array=[]
	var offers: Array=[]
	for i in 8:
		model.s.business.pipeline.enquiries=[]
		var before: float=model.s.cash
		shift(model)
		check(model.s.cash==before-60,"the product costs its support each shift")
		var product_now: Dictionary=model.s.business.market_plan.product
		if Plan.phase(product_now).name not in seen:
			seen.append(Plan.phase(product_now).name)
			said("Your product for Repair shops is now: %s." % seen.back())
		offers.append_array(model.s.business.pipeline.enquiries)
	check(seen==["New","Growing","Mature","Declining"],"it lives through its phases: "+str(seen))
	check(not offers.is_empty() and offers.all(func(entry): return entry.module==1 and entry.name in Pipeline.GROUPS[0].customers),"its enquiries come from its group")
	var offer: Dictionary=offers[0]
	var job: Dictionary=Pipeline.job_for(model,offer)
	check(job.price==offer.price and job.product.module==1 and job.route==[0,1,0,2] and job.bom[0]==2,"its order runs the product's own route and material at the offered price: "+str(job))
	check(said(Plan.renew(model)).contains("Renewal paid"),"a declining product can be renewed")
	shift(model)
	check(Plan.phase(model.s.business.market_plan.product).name=="Growing" and not Plan.can_renew(model.s.business.market_plan.product),"and then grows again, once")
	model.s.business.pipeline.enquiries=[offer]
	offer.stage=Pipeline.WON
	said(Plan.withdraw(model))
	var jobs: int=model.s.jobs.size()
	shift(model)
	check(model.s.jobs.size()==jobs+1 and model.s.jobs.back().product.module==1,"an accepted order outlives the product")
	check(said(Plan.withdraw(model)).contains("no product"),"nothing is left to withdraw")
	# The life of a product is worth less at its end: the same company, one phase after another.
	var prices: Array=Plan.PHASES.map(func(entry): return entry.price*entry.chance)
	check(prices[2]>prices[3] and prices[3]>prices[1] and prices[1]>prices[4],"growing pays best and declining least")

func saves() -> void:
	var model=Model.new() # its own opening cash: a save is refused when the cash does not follow from the books
	model.start_business(1,1)
	Plan.aim(model,2)
	Plan.advertise(model,2,1)
	Plan.develop(model,2,1)
	shift(model)
	shift(model)
	Pipeline.add(model.s.business.pipeline,2).merge({"module":1,"sector":0})
	check(model.validate_state(),"valid: "+model.state_problem())
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(preload("res://game/sim/save_validation.gd").check_state(saved) and saved.business.market_plan.size()==7,"a save keeps the plan")
	for harm in [func(book): book.aim=3,func(book): book.paid=9,func(book): book.spent=[1],func(book): book.product.module=4,func(book): book.product.erase("age"),func(book): book.erase("tired")]:
		var broken: Dictionary=saved.duplicate(true)
		harm.call(broken.business.market_plan)
		check(not Plan.valid(broken),"a damaged plan is refused")
	saved.business.pipeline.enquiries.back().sector=1
	check(not Pipeline.valid(saved),"and so is an enquiry for a product that cannot exist")

func page() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	game.model.s.cash=20000.0
	for locale in ["en","es"]:
		L.select_locale(locale)
		root.size=Vector2i(960,600) if locale=="es" else Vector2i(1440,900)
		await process_frame
		Page.open(game)
		await process_frame
		await press(game,L.t("Customer groups, marketing and your own product"))
		var words: String="\n".join(game.find_children("*","Label",true,false).map(func(label): return label.text))
		for kind in Pipeline.GROUPS: check(words.contains(L.t(kind.name)) and words.contains(L.t(kind.about)),"%s shows %s" % [locale,kind.name])
		var scroll: ScrollContainer=game.find_children("*","ScrollContainer",true,false).filter(func(part): return part.is_visible_in_tree() and part.get_window()!=root).back()
		check(scroll.get_child(0).size.x<=scroll.size.x+1,"%s: nothing runs out of the page sideways: %s in %s" % [locale,scroll.get_child(0).size,scroll.size])
		check(words.contains(L.money(Plan.SUPPORT_COST)+" "),"%s: amounts are written the way the language does" % locale)
		if locale=="en":
			await press(game,L.f("Search among them: %s",[L.t("Public buyers")]))
			await press(game,L.f("%s to them: %s",[L.t("Small campaign"),"$120"]))
			await press(game,L.f("Develop for them: %s",[L.t("Reinforcement")]))
		check(game.model.s.business.market_plan.aim==2 and game.model.s.business.market_plan.paid==1 and game.model.s.business.market_plan.product.module==1,"the buttons do what they say")
		var focused: Control=game.find_children("*","AcceptDialog",true,false).filter(func(d): return d.visible).back().gui_get_focus_owner()
		check(focused is Button,"the keyboard stays on the page")
		await press(game,L.t("Back to the enquiries"))
		check(game.find_children("*","Button",true,false).any(func(button): return button.text=="Find new enquiries (30m)" and button.is_visible_in_tree()),"and leads back")
		for dialog in game.find_children("*","AcceptDialog",true,false): if dialog.visible: dialog.free()

func press(game, caption: String) -> void:
	var found: Array=game.find_children("*","Button",true,false).filter(func(button): return button.is_visible_in_tree() and (button.text==caption or L.t(button.text)==caption))
	check(not found.is_empty(),"there is a button: "+caption)
	if not found.is_empty(): found[0].pressed.emit()
	await process_frame
	await process_frame
