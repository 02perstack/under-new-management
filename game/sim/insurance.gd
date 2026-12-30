extends RefCounted
## #1741: rare losses and the cover against them. Nothing happens until the owner has decided once, to insure or to carry
## the risk alone; from then on each shift can bring a loss. A game year is sixteen shifts, four quarters of the board
## pack. The insurer pays what is above the firm's own share, up to a limit. Invented figures: no real insurer or terms.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const YEAR=16
const YEARS=10
const MAX_LOG=40
## kind -> what one loss costs, how likely it is in a year (percent), the premium for a shift, the firm's own share of a
## loss and the most the insurer pays.
const KINDS={
	"fire":{"loss":24000,"percent":4,"premium":75,"own":1000,"limit":20000},
	"claim":{"loss":9000,"percent":10,"premium":70,"own":500,"limit":8000},
	"machine":{"loss":2500,"percent":35,"premium":75,"own":300,"limit":3000},
	"theft":{"loss":900,"percent":50,"premium":45,"own":200,"limit":1000}}
const EVENTS={"fire":"A fire burned part of the store room","claim":"A customer was hurt by a faulty part and claims money","machine":"A machine is wrecked beyond repair","theft":"Tools and material were stolen"}

static func available(model) -> bool:
	return model.is_business() and model.s.has("finance") and not model.s.business.has("authored_day")

static func book(model) -> Dictionary:
	return model.s.get("business",{}).get("insurance",{})

static func pays(kind: String) -> int:
	return clampi(int(KINDS[kind].loss)-int(KINDS[kind].own),0,int(KINDS[kind].limit))

## The first decision; also "carry every risk alone".
static func open(model) -> String:
	if not available(model): return "Insurance is for a campaign or sandbox business."
	if book(model).is_empty(): model.s.business.insurance={"covers":[],"log":[]}
	return "Rare losses can happen from the next shift on."

static func toggle(model, kind: String) -> String:
	if kind not in KINDS or not available(model): return "Insurance is for a campaign or sandbox business."
	open(model)
	var covers: Array=book(model).covers
	if kind in covers:
		covers.erase(kind)
		return "This cover ends with the shift."
	covers.append(kind)
	return "This cover starts with the next shift."

static func happens(run_seed: int, kind: String, shift: int) -> bool:
	return Draws.chance(int(KINDS[kind].percent)/100.0/YEAR,run_seed,"insured_loss",kind,shift)

## Called once a shift: the premiums of the shift are paid, and then a loss may come.
static func next_shift(model) -> void:
	if book(model).is_empty() or not available(model): return
	var shift: int=int(model.s.business.shift)
	for kind in book(model).covers: model.spend_to(int(KINDS[kind].premium),"upkeep","premium:%s:%d" % [kind,shift])
	for kind in KINDS: if happens(model.LatePayers.run_seed(model),kind,shift): strike(model,kind)

static func strike(model, kind: String) -> void:
	var shift: int=int(model.s.business.shift)
	var loss: int=int(KINDS[kind].loss)
	var paid: int=pays(kind) if kind in book(model).covers else 0
	model.spend_to(loss,"upkeep","loss:%s:%d" % [kind,shift])
	if paid>0: model.spend_to(-paid,"upkeep","insurer:%s:%d" % [kind,shift])
	var log: Array=book(model).log
	log.append([shift,kind,loss,paid])
	if log.size()>MAX_LOG: log.pop_front()
	model.log_event("%s. It costs %s; the insurer pays %s." % [EVENTS[kind],model.dollars(loss),model.dollars(paid)])

## A loss the firm could not pay from its cash and what customers owe it.
static func ends_firm(model, kind: String, covered: bool) -> bool:
	return int(KINDS[kind].loss)-(pays(kind) if covered else 0)>int(model.s.cash)+int(model.s.finance.receivables)

## The same ten years with these covers and without any: {"with","without"} hold the cost of each year, "events" what
## happened as [year, kind], "quiet" the years without a loss.
static func ten_years(run_seed: int, covers: Array) -> Dictionary:
	var out: Dictionary={"with":[],"without":[],"events":[],"quiet":0}
	for year in YEARS:
		var alone: int=0
		var insured: int=covers.reduce(func(sum,kind): return sum+int(KINDS[kind].premium)*YEAR,0)
		for shift in YEAR:
			for kind in KINDS:
				if not happens(run_seed,kind,year*YEAR+shift): continue
				out.events.append([year,kind])
				alone+=int(KINDS[kind].loss)
				insured+=int(KINDS[kind].loss)-(pays(kind) if kind in covers else 0)
		if alone==0: out.quiet+=1
		out.with.append(insured)
		out.without.append(alone)
	return out

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has("insurance"): return true
	var kept=business.insurance
	if not kept is Dictionary or not state.has("finance") or not kept.get("covers") is Array or not kept.get("log") is Array or kept.log.size()>MAX_LOG: return false
	if not kept.covers.all(func(kind): return kind in KINDS and kept.covers.count(kind)==1): return false
	return kept.log.all(func(row): return row is Array and row.size()==4 and Units.whole(row[0],0,2147483647) and row[1] in KINDS and Units.whole(row[2],0,1000000) and Units.whole(row[3],0,1000000))
