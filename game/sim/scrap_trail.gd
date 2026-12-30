extends RefCounted
## #1758: where scrap comes from, and what else could be done with offcuts, packaging and returned products. The causes are
## read from the ledger's own scrap entries and the lots and orders they name. Every idea is worked out on what this
## business really has lying about, for one round of at most an hour of one person; many cost more than they bring.
## Carrying one out moves its money and takes the person from the work. Shares, trips and minutes are example values for
## teaching, not market prices. Draft, not reviewed.

const Recovery=preload("res://game/sim/safety_recovery.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Crisis=preload("res://game/sim/public_crisis.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="scrap_trail"
const ROUND_MINUTES=60
const BOX_KG=4 # of card and filling for one order, where no packing station weighs it
const BOX_CENTS_PER_KG=100
const EXAMPLE={"offcuts":40,"packaging":40,"returns":2} # compared on this much while there is none
const EXAMPLE_RETURN_CENTS=20000
const MAX_DONE=20
const STREAMS={"offcuts":"Offcuts and scrapped metal","packaging":"Packaging of delivered orders","returns":"Products that came back"}
## `percent` of what the thing was worth comes back; `trip` cents are paid once a round; `minutes` are for 100 kg, or for 100 products.
const IDEAS={
	"recut":{"stream":"offcuts","way":"reuse","text":"Cut small parts from the offcuts","percent":25,"trip":0,"minutes":50},
	"neighbour":{"stream":"offcuts","way":"sale","text":"Sell the offcuts to the small workshop next door, which makes shelf brackets from them","percent":15,"trip":3000,"minutes":10},
	"straighten":{"stream":"offcuts","way":"repair","text":"Straighten every doubtful piece by hand and check it","percent":60,"trip":0,"minutes":500},
	"fill":{"stream":"packaging","way":"reuse","text":"Shred used boxes and pack with them instead of buying filling","percent":30,"trip":0,"minutes":30},
	"cartons":{"stream":"packaging","way":"reuse","text":"Fetch the empty boxes from customers and use them again","percent":60,"trip":4500,"minutes":20},
	"bales":{"stream":"packaging","way":"sale","text":"Press used boxes into bales and sell them","percent":8,"trip":2500,"minutes":10},
	"mend":{"stream":"returns","way":"repair","text":"Repair it and sell it with a repair guide and a spare part","percent":30,"trip":0,"minutes":1200},
	"seconds":{"stream":"returns","way":"sale","text":"Sell it as it is, as second choice, and say what is wrong with it","percent":20,"trip":0,"minutes":200},
	"parts":{"stream":"returns","way":"reuse","text":"Take it apart and use the parts again","percent":8,"trip":0,"minutes":4000},
}

## One row for each cause: {cents, times, text, values, next}, dearest first. `next` says what would stop it.
static func causes(model) -> Array:
	var rows: Dictionary={}
	for entry in model.s.get(Ledger.KEY,{}).get("entries",[]):
		if entry.kind!="scrap": continue
		var cause: Array=cause_of(model,entry)
		var cents: int=entry.lines.filter(func(line): return line.account=="materials").reduce(func(sum,line): return sum+int(line.debit_cents)-int(line.credit_cents),0)
		var row: Dictionary=rows.get_or_add(str(cause),{"cents":0,"times":0,"text":cause[0],"values":cause[1],"next":cause[2]})
		row.cents+=cents
		row.times+=1
	var found: Array=rows.values()
	found.sort_custom(func(a,b): return a.cents>b.cents or (a.cents==b.cents and str(a.values)<str(b.values)))
	return found

static func cause_of(model, entry: Dictionary) -> Array:
	var ref: PackedStringArray=str(entry.ref).split(":")
	var id: int=int(ref[1]) if ref.size()>1 else -1
	var lots: Array=model.s.get("supply",{}).get("lots",[])
	match ref[0]:
		"lot": if id>=0 and id<lots.size(): return lot_cause(model,lots[id])
		"po": return ["A delivery came short, or part of it was refused at the door",[],"Agree with the supplier who pays for what does not arrive."]
		"order":
			if id>=0 and id<model.s.jobs.size():
				for batch in model.s.jobs[id].get("discarded_batches",[]):
					if int(batch.minute)!=int(entry.minute): continue
					for allocation in batch.allocations:
						var lot: Dictionary=lots[int(allocation.id)]
						if lot.get("held",false): return ["A batch was made again, because %s from %s was held after the work had begun",[model.MATERIALS[lot.kind],str(lot.supplier)],"Check the material before the first cut, not after the last."]
				return ["A finished batch was thrown away",[],"Ask at which machine the fault began, and check there."]
	return ["Stock was written down",[],"Order less, and more often."]

static func lot_cause(model, lot: Dictionary) -> Array:
	var values: Array=[model.MATERIALS[lot.kind],str(lot.supplier)]
	if lot.has("returned"): return ["%s from %s went back for less than it cost",values,"Agree on returns before you buy."]
	if int(lot.get("sample_review",{}).get("failures",0))>0: return ["%s from %s failed its check",values,"Show the supplier the measurements, and ask what changed."]
	return ["%s from %s was thrown out on a doubt that nobody checked",values,"Check one piece before anybody opens the bin."]

## {amount, cents}: what has gathered of a stream and has not been used yet, and what it was worth.
static func pile(model, stream: String) -> Dictionary:
	var out: Dictionary={"amount":0,"cents":0}
	match stream:
		"offcuts":
			out.amount=maxi(0,Recovery.stream_kg(model))
			out.cents=out.amount*Recovery.CENTS_PER_KG
		"packaging":
			var pack: Dictionary=model.s.get(Packaging.KEY,{})
			for unit_load in pack.get("loads",[]):
				if not Packaging.find(pack.profiles,unit_load.profile).get("returnable",false): out.amount+=int(unit_load.tare_kg)+int(unit_load.dunnage_kg)
			if pack.is_empty(): out.amount=BOX_KG*model.s.jobs.filter(func(job): return job.status=="Delivered" and not job.has("component_for")).size()
			out.cents=out.amount*BOX_CENTS_PER_KG
		"returns":
			for job in model.s.jobs:
				if not job.has("returned_at"): continue
				out.amount+=1
				out.cents+=int(job.price)*100
			var plan: Dictionary=model.s.get("outbound",{})
			for case in plan.get("returns",[]):
				if case.disposition.get("action","")!="scrap": continue
				out.amount+=int(case.qty)
				out.cents+=int(case.qty)*int(Packaging.find(plan.orders,case.order).get("price",0))*100
	var each: int=out.cents/maxi(1,out.amount)
	out.amount=maxi(0,out.amount-int(model.s.get(KEY,{}).get("used",{}).get(stream,0)))
	out.cents=out.amount*each
	return out

## Every idea worked out for one round: what it brings, what it costs, and from which amount it would pay (-1: never).
static func ideas(model, stream: String) -> Array:
	var there: Dictionary=pile(model,stream)
	var example: bool=there.amount==0
	var each: int={"offcuts":Recovery.CENTS_PER_KG,"packaging":BOX_CENTS_PER_KG,"returns":EXAMPLE_RETURN_CENTS}[stream] if example else int(there.cents)/int(there.amount)
	var person: int=Crisis.clerk(model)
	var wage: float=(model.worker_wage(model.s.workers[person]) if person>=0 else 0.5)*100.0
	var rows: Array=[]
	for id in IDEAS:
		var idea: Dictionary=IDEAS[id]
		if idea.stream!=stream: continue
		var most: int=ROUND_MINUTES*100/int(idea.minutes)
		var amount: int=mini(int(EXAMPLE[stream]) if example else int(there.amount),most)
		var gain: float=each*int(idea.percent)/100.0-wage*int(idea.minutes)/100.0 # on one kilogram or product more
		var from: int=-1 if gain<=0.0 else floori(int(idea.trip)/gain)+1
		var value: int=amount*each*int(idea.percent)/100
		var minutes: int=ceili(amount*int(idea.minutes)/100.0)
		var labour: int=roundi(minutes*wage)
		rows.append({"id":id,"way":idea.way,"text":idea.text,"example":example,"amount":amount,"value_cents":value,"trip_cents":int(idea.trip),
			"minutes":minutes,"labour_cents":labour,"net_cents":value-int(idea.trip)-labour,"from":from if from<=most else -1})
	rows.sort_custom(func(a,b): return a.net_cents>b.net_cents)
	return rows

static func issue(model, id: String, by: int) -> String:
	if not IDEAS.has(id): return "Choose one of the ideas."
	if pile(model,IDEAS[id].stream).amount==0: return "There is nothing of it here yet."
	if model.shift_ended(): return "Do this during a shift: somebody has to have the time."
	return "" if Safety.present(model,by) else "Choose someone who is on the floor."

## One round of an idea, good or bad: its money moves now and the person is away from the work.
static func carry_out(model, id: String, by: int) -> String:
	var refused: String=issue(model,id,by)
	if not refused.is_empty(): return refused
	var stream: String=IDEAS[id].stream
	var row: Dictionary=ideas(model,stream).filter(func(entry): return entry.id==id)[0]
	model.spend_to(roundi((int(row.trip_cents)-int(row.value_cents))/100.0),"materials","second_life:%s:" % id)
	var worker: Dictionary=model.s.workers[by]
	worker.get_or_add("incident_absences",[]).append([int(model.s.minute),int(model.s.minute)+int(row.minutes)])
	var book: Dictionary=model.s.get_or_add(KEY,{"used":{},"done":[]})
	book.used[stream]=int(book.used.get(stream,0))+int(row.amount)
	book.done.append({"idea":id,"minute":int(model.s.minute),"amount":int(row.amount),"net_cents":int(row.net_cents)})
	if book.done.size()>MAX_DONE: book.done.pop_front()
	model.log_event("%s gives scrap a second life for %d minutes." % [worker.name,int(row.minutes)])
	return ""

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=2 or not book.get("used") is Dictionary or not book.get("done") is Array or book.done.size()>MAX_DONE: return false
	if not book.used.keys().all(func(stream): return STREAMS.has(stream) and Units.whole(book.used[stream],0,2147483647)): return false
	return book.done.all(func(row): return row is Dictionary and row.size()==4 and IDEAS.has(row.get("idea")) and Units.whole(row.get("minute"),0,int(state.minute)) \
		and Units.whole(row.get("amount"),1,2147483647) and Units.whole(row.get("net_cents"),-2147483647,2147483647))
