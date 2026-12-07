extends RefCounted

const PAGES = [
	["Your first shift", "Start in First Shift. Click an order and read its deadline.\nPress Run or Space and watch a worker collect and carry a batch.\nPause when the first waiting badge appears, then click it.\nWhat is the order waiting for: a qualified worker or capacity?"],
	["Try a layout change", "Restart and fork a baseline before changing anything.\nSelect Assembly, choose Move (the four-arrow icon), and preview a closer tile.\nPress R to turn access. Ctrl+Z undoes edits and Ctrl+Y redoes them.\nPress V to show dashed pickup routes and solid carrying routes."],
	["Read the result", "Run both timelines and open Report. Compare deliveries,\nlate orders, travel and cash at the same simulated minute.\nIf travel fell but delivery stayed the same, look at the queues.\nTest a different response, such as changing release or capacity."],
	["Run a business", "Business offers an empty site, a functioning shop or a turnaround.\nBuy materials before you need them. Deliveries take 28 minutes.\nUse station inspection to check wear and plan downtime.\nOpen orders and material deliveries carry into the next shift."],
	["Investigate quality", "Select an affected order and read its setup and inspection history.\nIn Business, compare coaching, a fixture or a quality hold and review.\nAfter trying a change, compare first-pass quality and rework time.\nCheck whether delivery and cash improved as well."],
	["Choose cover","Paid training: $300 and 30 minutes off the floor, a qualification from the next assignment.
Supervised practice: no fee, but it needs a supervisor and a sign-off window.
Defer: nothing now, but an absence later leaves that stage with no cover.
Which option fits depends on whether the worker is needed at the constraint today."],
	["Controls and saves", "Space pauses or runs. Escape closes a panel or cancels placement.\nArrow keys pan, the mouse wheel zooms, and Home resets the view.\nF enables owner walking. Click an open floor tile to move.\nSave has three manual slots. Load also offers the autosave."]
]

const TERMS = [
	["Baseline / Ghost","A copy of the factory at a chosen minute. Run both plans to the same minute before comparing results."],
	["Bottleneck / constraint","The resource or rule currently limiting delivery. Check the queue, staffing and downstream work before buying capacity."],
	["Changeover","Time added when a station switches product setups. A tooling trial compares a shorter setup with the cost and downtime of installing it."],
	["First-pass quality","The share of first checks that pass. Rework uses additional processing time and can delay later orders."],
	["Lot hold","A decision to stop using or dispatching material linked to a suspect lot until it has been reviewed."],
	["Output buffer","Space for finished batches to wait. A full buffer can keep a machine blocked after processing has finished."],
	["Release / pull","The rule that admits an order to production. It can limit work waiting in front of the current constraint."],
	["Tempting upgrade","An upgrade at a busy station that is not the constraint. Output there rises, but delivery and cash do not. Check where work waits before you buy."],
	["Work in progress / WIP","Released batches still in production. A WIP limit caps how many batches may compete for floor capacity."],
]

static func build() -> VBoxContainer:
	var content=VBoxContainer.new()
	var heading=Label.new()
	heading.add_theme_font_size_override("font_size",22)
	content.add_child(heading)
	var instructions=Label.new()
	instructions.add_theme_font_size_override("font_size",17)
	instructions.custom_minimum_size=Vector2(650,125)
	instructions.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(instructions)
	var navigation=HBoxContainer.new()
	content.add_child(navigation)
	var previous=Button.new()
	previous.text="Previous"
	navigation.add_child(previous)
	var next=Button.new()
	next.text="Next"
	navigation.add_child(next)
	var page={"index":0}
	var refresh=func():
		var index: int=page.index
		heading.text="%d / %d    %s" % [index+1,PAGES.size(),PAGES[index][0]]
		instructions.text=PAGES[index][1]
		previous.disabled=index==0
		next.disabled=index==PAGES.size()-1
	previous.pressed.connect(func(): page.index-=1; refresh.call())
	next.pressed.connect(func(): page.index+=1; refresh.call())
	var search=LineEdit.new()
	search.name="GlossarySearch"
	search.placeholder_text="Search the glossary"
	search.tooltip_text="Search operating terms or their definitions."
	content.add_child(search)
	var results=Label.new()
	results.name="GlossaryResults"
	results.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	results.custom_minimum_size.x=650
	content.add_child(results)
	search.text_changed.connect(func(query: String):
		query=query.strip_edges().to_lower()
		if query.is_empty():
			results.text=""
			return
		var matches: Array[String]=[]
		for entry in TERMS:
			if query in entry[0].to_lower() or query in entry[1].to_lower():
				matches.append("%s — %s" % [entry[0],entry[1]])
		results.text="No matching terms." if matches.is_empty() else "\n\n".join(matches.slice(0,3))
		if matches.size()>3: results.text+="\n\n%d more matches. Use a more specific search." % (matches.size()-3)
	)
	refresh.call()
	return content
