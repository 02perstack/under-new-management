extends "res://game/planner/layout_study_dialog.gd"
## #1749: two plans in one table: the figures, and beside them what each of the crew likes and fears, with the place. Under it
## the price of the same change on the drawing and after the floor is built (#1746: day by day).
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Strain=preload("res://game/sim/layout_strain.gd")
const Voices=preload("res://game/sim/layout_voices.gd")
const Change=preload("res://game/sim/layout_change.gd")
var result: Dictionary
var before: Dictionary
var studies: Array=[]    # this version, then the last one when there is one
var remarks: Array=[]    # of this version, for the plan
var table=GridContainer.new()
var price=VBoxContainer.new()

func _init(owner_editor, from: Control, tested: Dictionary) -> void:
	super(owner_editor,from,"What the crew says",Vector2(960,580))
	name="Voices"
	result=tested
	before=editor.test.before
	studies=[Strain.study(result)]
	if not before.is_empty():
		before=LayoutTest.run(before.plan) # the version kept for the comparison has no frames
		studies.append(Strain.study(before))
	words("The crew of the game says this, worked out from the shift each of them had. It does not replace asking the people who will work there.")
	if before.is_empty(): words("Change something and test again: then the crew compares both versions here.")
	else: vote()
	table.name="Table"
	table.columns=1+studies.size()
	table.add_theme_constant_override("h_separation",18)
	table.add_theme_constant_override("v_separation",8)
	body.add_child(table)
	fill_table()
	editor.tool_button(body,"RemarksOnPlan","Show the comments on the plan").pressed.connect(func():
		close()
		editor.test.show_layer("")
		editor.grid.remarks=remarks
		editor.grid.queue_redraw())
	price.name="Price"
	body.add_child(price)
	if not before.is_empty():
		body.add_child(HSeparator.new())
		body.move_child(price,-1)
		words("What this change costs, now and later",price,true)
		words("Working out the days of the move…",price)

## The price needs a shift for every day of the move, so the window opens first.
func _ready() -> void:
	if before.is_empty(): return
	for frame in 2: await get_tree().process_frame
	if is_inside_tree() and visible: show_price(Change.price(before.plan,result.plan))

func vote() -> void:
	var count: Dictionary=Voices.votes(studies[0],studies[1])
	words(L.f("Easier for them: this version %d, the last version %d, no difference %d.",[count.first,count.second,count.same]),body,true).name="Votes"

func fill_table() -> void:
	words("",table)
	words("This version",table,true)
	if studies.size()>1: words("The last version",table,true)
	for measure in LayoutTest.compare(result,before):
		words(measure.caption,table)
		words(editor.test.worded(measure.key,measure.value),table)
		if studies.size()>1: words(editor.test.worded(measure.key,int(before[measure.key]),false,before),table)
	var names: Array=[]
	for study in studies: for person in study.people: if person.name not in names: names.append(person.name)
	for who in names:
		words(who,table,true)
		for index in studies.size():
			var person: Dictionary=Voices.named(studies[index],who)
			if person.is_empty():
				words("Not in this version.",table)
				continue
			var other: Dictionary=Voices.named(studies[1-index],who) if studies.size()>1 else {}
			var said: Dictionary=Voices.remark(studies[index],person,other)
			words(spoken("Likes: %s",said.like)+"\n"+spoken("Fears: %s",said.fear),table)
			if index>0: continue
			for part in [["like","%s likes this"],["fear","%s fears this"]]:
				if said[part[0]].cell.x>=0: remarks.append({"cell":said[part[0]].cell,"text":L.f(part[1],[who]),"fear":part[0]=="fear"})

func spoken(template: String, said: Dictionary) -> String:
	return L.f(template,[said.text])+(" (%d, %d)" % [said.cell.x,said.cell.y] if said.cell.x>=0 else "")

func show_price(cost: Dictionary) -> void:
	Nodes.clear_children(price)
	words("What this change costs, now and later",price,true)
	if cost.days.is_empty():
		words("The floor is the same in both versions, so there is nothing to move.",price)
		return
	words(L.f("Now, on the drawing: %s for new machines. Moving a machine on paper is free.",[L.money(cost.now)]),price).name="Now"
	words(L.f("Later, on the finished floor: %s. That is %s for new machines, %s for moving and fitting, and %s of orders that do not leave on time.",[L.money(cost.later),L.money(cost.buy),L.money(cost.move),L.money(cost.lost)]),price).name="Later"
	words("The move in steps, while the rest of the old floor keeps working:",price)
	for day in cost.days:
		words(L.f("Day %d · %s · %d of %d orders on time · lost work %s",[day.day,day.text,day.on_time,day.orders,L.money(day.lost)]),price).name="Day%d" % day.day
	words("Building work itself has no price here. The game assumes one day for each machine.",price)
