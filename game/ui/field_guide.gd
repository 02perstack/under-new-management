extends RefCounted

const PAGES = [
	["Your first shift", "Start in First Shift. Click an order and read its deadline.\nPress Run or Space and watch a worker collect and carry a batch.\nPause when the first waiting badge appears, then click it.\nWhat is the order waiting for: a qualified worker or capacity?"],
	["Try a layout change", "Restart and fork a baseline before changing anything.\nSelect Assembly, choose Move (the four-arrow icon), and preview a closer tile.\nPress R to turn access. Ctrl+Z undoes edits and Ctrl+Y redoes them.\nPress V to show dashed pickup routes and solid carrying routes."],
	["Read the result", "Run both timelines and open Report. Compare deliveries,\nlate orders, travel and cash at the same simulated minute.\nIf travel fell but delivery stayed the same, look at the queues.\nTest a different response, such as changing release or capacity."],
	["Run a business", "Business offers an empty site, a functioning shop or a turnaround.\nBuy materials before you need them. Deliveries take 28 minutes; what you order after closing is there in the morning.\nUse station inspection to check wear and plan downtime.\nOpen orders and material deliveries carry into the next shift."],
	["Investigate quality", "Select an affected order and read its setup and inspection history.\nIn Business, compare coaching, a fixture or a quality hold and review.\nAfter trying a change, compare first-pass quality and rework time.\nCheck whether delivery and cash improved as well."],
	["Choose cover","Paid training: $300 and 30 minutes off the floor, a qualification from the next assignment.
Supervised practice: no fee, but it needs a supervisor and a sign-off window.
Defer: nothing now, but an absence later leaves that stage with no cover.
Which option fits depends on whether the worker is needed at the constraint today."],
	["Controls and saves", "Space pauses or runs. Escape closes a panel or cancels placement.\nDrag the floor or use the arrow keys to pan, the mouse wheel zooms, and Home resets the view.\nF walks the floor in first person: W A S D to walk, drag to look, Escape to leave. By touch use the buttons on screen; on a controller, the two sticks.\nSave has three manual slots. Load also offers the autosave."]
]

const Glossary=preload("res://game/ui/glossary.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const L=preload("res://game/ui/localization.gd")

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
	var lookup=Glossary.lookup()
	content.add_child(lookup)
	var navigation=HBoxContainer.new()
	navigation.name="GuidePages"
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
		heading.text="%d / %d    %s" % [index+1,PAGES.size(),L.t(PAGES[index][0])]
		instructions.text=L.t(PAGES[index][1])
		Glossary.fill(lookup.get_node("Terms"),lookup.get_node("GlossaryDefinition"),PAGES[index][1])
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
		for entry in Glossary.entries():
			if query in entry.term.to_lower() or query in entry.definition.to_lower():
				matches.append("%s — %s" % [entry.term,entry.definition])
		results.text="No matching terms." if matches.is_empty() else "\n\n".join(matches.slice(0,3))
		if matches.size()>3: results.text+=L.f("\n\n%d more matches. Use a more specific search.",[matches.size()-3])
	)
	content.add_child(ConceptIndex.panel())
	refresh.call()
	# The guide is built once, before the player's language is known.
	var shown={"locale":TranslationServer.get_locale()}
	content.visibility_changed.connect(func():
		if not content.is_visible_in_tree() or shown.locale==TranslationServer.get_locale(): return
		shown.locale=TranslationServer.get_locale()
		refresh.call()
		content.get_child(-1).free()
		content.add_child(ConceptIndex.panel()))
	return content
