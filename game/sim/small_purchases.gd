extends RefCounted
## #1744: a book of small purchases that the owner can open. One person orders, receives and pays, because the firm is
## small. The slips hold honest mistakes in both directions, and after a while one kind that is always too dear. Behind it
## is either a person under pressure or a supplier's new price list, so a difference is a question and never a proof.
## Nobody can take anything alone with fewer than two of the three duties. Nothing is paid before the book is opened.
## Invented figures, and a draft: nobody who does this work has checked it.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const DUTIES=["order","receive","pay"]
const ITEMS={"gloves":34,"tape":22,"oil":48,"fuel":56,"cleaning":27,"bits":41}
const HANDOVER=8     ## dollars a shift for each further person who shares the duties
const QUIET=2        ## ordinary shifts before the pattern starts
const TAKEN_CHANCE=0.6
const KEEP=10        ## shifts whose slips are kept
const ENOUGH=3       ## slips too dear, and none too cheap, before a kind counts as one-sided
const PARTS=3
const YEAR=16        ## shifts, as in insurance.gd
const CAUSES=["taken","list"]
const ENDS=["","told","credited","silent"]

static func available(model) -> bool:
	return model.is_business() and model.s.has("finance") and not model.s.business.has("authored_day")

static func book(model) -> Dictionary:
	return model.s.get("business",{}).get("purchases",{})

static func people(model) -> Array:
	return model.s.workers.filter(func(worker): return not Wellbeing.departed(worker)).map(func(worker): return str(worker.name))

static func start(model) -> String:
	if not available(model) or not book(model).is_empty() or people(model).is_empty(): return "A book of small purchases is for a campaign or sandbox business with a crew, and is opened once."
	var who: String=people(model)[0]
	var run: int=model.LatePayers.run_seed(model)
	model.s.business.purchases={"duties":{"order":who,"receive":who,"pay":who},"person":who,"since":int(model.s.business.shift),
		"cause":"taken" if Draws.chance(TAKEN_CHANCE,run,"purchase_cause","book",0) else "list","item":ITEMS.keys()[int(Draws.unit(run,"purchase_item","book",0)*ITEMS.size())],
		"rows":[],"extra":0,"compared":false,"asked":false,"accused":false,"end":"","ended":0,"owed":0,"part":0,"back":0,"held":0}
	return "%s orders, receives and pays the small purchases from the next shift on." % who

## Who has the duty now, "" for the owner, who also stands in for somebody who has left.
static func holder(model, duty: String) -> String:
	var who: String=book(model).duties[duty]
	return who if who in people(model) else ""

static func holders(model) -> Array:
	var found: Array=[]
	for duty in DUTIES: if holder(model,duty) not in found: found.append(holder(model,duty))
	return found

static func give(model, duty: String, who: String) -> String:
	if book(model).is_empty() or duty not in DUTIES or (who!="" and who not in people(model)): return "Choose a duty and somebody who works here."
	book(model).duties[duty]=who
	return "The duties change with the next shift."

static func duties_of(model, who: String) -> Array:
	return DUTIES.filter(func(duty): return holder(model,duty)==who)

static func handover(model) -> int:
	return HANDOVER*(holders(model).size()-1)

## What the book will cost `shifts` shifts from now, and what comes back then: [out, in]. Mistakes are left out: they even out.
static func expected(model, shifts: int) -> Array:
	var kept: Dictionary=book(model)
	if kept.is_empty() or not available(model): return [0,0]
	return [handover(model)+ITEMS.values().reduce(func(sum,price): return sum+price,0),clampi(int(kept.owed)-int(kept.part)*(shifts-1),0,int(kept.part))]

## Called once a shift: money that comes back, then the small purchases of the shift.
static func next_shift(model) -> void:
	var kept: Dictionary=book(model)
	if kept.is_empty() or not available(model): return
	var shift: int=int(model.s.business.shift)
	var run: int=model.LatePayers.run_seed(model)
	if int(kept.owed)>0:
		var part: int=mini(int(kept.owed),int(kept.part))
		kept.owed=int(kept.owed)-part
		kept.back=int(kept.back)+part
		model.spend(-part,"upkeep")
		model.log_event("%s came back for small purchases; %s is still open." % [model.dollars(part),model.dollars(int(kept.owed))])
	var total: int=handover(model)
	for item in ITEMS:
		var ordered: int=ITEMS[item]-4+int(Draws.unit(run,"purchase_price",item,shift)*9)
		var note: int=ordered
		var paid: int=ordered
		if item==kept.item and too_dear(model,shift):
			paid+=6+int(Draws.unit(run,"purchase_extra",item,shift)*9)
			# The supplier's own note names its new price. Somebody who takes money can change only the papers in their hands.
			if kept.cause=="list" or holder(model,"receive")==kept.person: note=paid
			kept.extra=int(kept.extra)+paid-ordered
			if not duties_of(model,kept.person).is_empty(): kept.held=shift # the last of these slips that went through their hands
		# Drawn for two shifts at a time, one up and one down, so chance alone never makes an honest kind look one-sided.
		elif item!=kept.item and Draws.chance(0.35,run,"purchase_mistake",item,shift/2): paid+=(2 if shift%2==0 else -2)+int(Draws.unit(run,"purchase_size",item,shift)*3)-1
		kept.rows.append([shift,item,ordered,note,paid,holder(model,"pay")])
		total+=paid
	kept.rows=kept.rows.slice(-KEEP*ITEMS.size())
	model.spend(total,"upkeep")

static func too_dear(model, shift: int) -> bool:
	var kept: Dictionary=book(model)
	if kept.end!="" or shift<=int(kept.since)+QUIET or not Draws.chance(0.8,model.LatePayers.run_seed(model),"purchase_day",kept.item,shift): return false
	return kept.cause=="list" or (kept.person in people(model) and duties_of(model,kept.person).size()>=2)

## The papers side by side, one row for each kind: slips, how many were too dear and too cheap, and the sum of it.
static func sums(model) -> Array:
	return ITEMS.keys().map(func(item):
		var gaps: Array=book(model).rows.filter(func(row): return row[1]==item).map(func(row): return int(row[4])-int(row[2]))
		return {"item":item,"slips":gaps.size(),"up":gaps.filter(func(gap): return gap>0).size(),"down":gaps.filter(func(gap): return gap<0).size(),"net":gaps.reduce(func(sum,gap): return sum+gap,0)})

static func one_sided(row: Dictionary) -> bool:
	return row.up>=ENOUGH and row.down==0

static func compare(model) -> String:
	if book(model).get("rows",[]).is_empty(): return "There are no slips yet."
	book(model).compared=true
	return "You lay order, delivery note and payment side by side."

## True while there is something to ask about: the papers were compared and one kind is always too dear.
static func open_question(model) -> bool:
	var kept: Dictionary=book(model)
	return not kept.is_empty() and kept.compared and kept.end=="" and sums(model).any(func(row): return row.item==kept.item and one_sided(row))

static func close(model, end: String, parts: int) -> void:
	var kept: Dictionary=book(model)
	kept.end=end
	kept.ended=int(model.s.business.shift)
	if parts==0: return
	kept.owed=int(kept.extra)
	kept.part=ceili(int(kept.extra)/float(parts))

static func ask_supplier(model) -> String:
	if not open_question(model) or book(model).asked: return "Compare the papers first. Then there may be something to ask."
	book(model).asked=true
	if book(model).cause=="taken": return "The supplier's copy shows the price of the order. The difference arose in the firm."
	close(model,"credited",1)
	return "The supplier used a new price list and never told you. It pays the difference back. Nobody in the firm did anything wrong."

## Only somebody who had a duty on one of the slips that were too dear, and are still there, can be asked about them.
static func can_talk(model) -> bool:
	return open_question(model) and int(book(model).held)>=int(book(model).rows[0][0]) and not book(model).accused and book(model).person in people(model)

static func morale(model, who: String, change: int) -> void:
	Wellbeing.ensure(model)
	for worker in model.s.workers:
		if who in ["",str(worker.name)] and not Wellbeing.departed(worker): worker.wellbeing.morale=clampi(int(worker.wellbeing.morale)+change,0,100)

## "ask": alone, the papers on the table and an open question. "accuse": in front of the crew.
static func talk(model, way: String) -> String:
	if not can_talk(model) or way not in ["ask","accuse"]: return "Compare the papers first. Then there may be something to ask."
	var kept: Dictionary=book(model)
	var taken: bool=kept.cause=="taken"
	if way=="accuse":
		kept.accused=true
		morale(model,"",-4)
		morale(model,kept.person,-6 if taken else -16)
		if taken: close(model,"silent",0)
		return "%s says nothing. The crew has heard it, and everybody wonders who is next." % kept.person
	if not taken:
		close(model,"credited",1)
		return "%s fetches the supplier's letter: a new price list that nobody passed on to you. The supplier pays the difference back." % kept.person
	close(model,"told",PARTS)
	return "%s is silent for a while. \"My wage came nine days late in the spring, and the rent did not wait. I meant to put it back.\"" % kept.person

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has("purchases"): return true
	var kept=business.purchases
	if not kept is Dictionary or not state.has("finance") or not kept.get("duties") is Dictionary or kept.duties.size()!=DUTIES.size() or not kept.get("rows") is Array or kept.rows.size()>KEEP*ITEMS.size(): return false
	if not DUTIES.all(func(duty): return kept.duties.get(duty) is String) or not kept.get("person") is String or kept.get("cause") not in CAUSES or kept.get("item") not in ITEMS or kept.get("end") not in ENDS: return false
	if not ["compared","asked","accused"].all(func(key): return kept.get(key) is bool) or not ["since","extra","ended","owed","part","back","held"].all(func(key): return Units.whole(kept.get(key),0,2147483647)): return false
	if int(kept.owed)>0 and int(kept.part)==0: return false
	return kept.rows.all(func(row): return row is Array and row.size()==6 and row[1] in ITEMS and row[5] is String and [0,2,3,4].all(func(at): return Units.whole(row[at],0,2147483647)))
