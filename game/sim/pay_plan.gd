extends RefCounted
## #1638: what the owner agrees about pay for a year: the level of the wages and, if wanted, a bonus for each shift or a share in the
## year's profit. Nothing changes until the owner agrees something. Money goes the way of the wage tax: worked out when a shift closes, paid
## once as the next one opens, booked as wages. Invented figures: no real wage, and nothing about the law of a country.
## State: business.pay {percent, log, now?, next?} and worker.share, the shifts somebody has in the running year. The crew of a site out of
## view is paid too; its mood is not reviewed, as with everything else in crew_wellbeing.gd.
const Units=preload("res://game/sim/units.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")
const Chances=preload("res://game/sim/chances.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const YEAR=Chances.YEAR
const LEVELS=[90,100,110]
const TEAMS=["none","bonus","share"]
const BONUS=15  ## dollars for each person at work, for a shift with enough deliveries on time
const SHARE=10  ## percent of the year's profit
const MOOD=2    ## morale a shift, for the wage and for the bonus
const VOICE=3   ## what a shift with a bonus takes from the will to speak about problems; a share gives 1
const MAX_LOG=10
const COUNTS=["on_time","shipped","bonus","share"]

static func available(model) -> bool:
	return model.is_business() and model.s.has("finance") and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false)

static func book(model) -> Dictionary: return model.s.get("business",{}).get("pay",{})
static func current(model) -> Dictionary: return book(model).get("now",{})
static func percent(model) -> int: return int(book(model).get("percent",100))

## Every floor of the business, also those out of view.
static func crew(model) -> Array: return everybody(model.s).filter(func(worker): return not worker.has("temporary"))
static func everybody(state: Dictionary) -> Array:
	var all: Array=state.workers.duplicate()
	for one in state.get("sites",{}).get("parked",{}).values(): all.append_array(one.floor.get("workers",[]))
	return all

## The year ends with its last shift, and also with the shift that finishes the campaign, so that nobody waits for a share for ever.
static func ends(model) -> bool:
	var now: Dictionary=current(model)
	if now.is_empty(): return false
	var at: int=Chances.shift(model)
	return at>=int(now.from)+YEAR-1 or int(model.s.business.get("chapters",{}).get("finale_record",{}).get("shift",0))==at

## Whether this year ends, or has ended, before its sixteen shifts: only the last chapter does that.
static func cut_short(model, year: Dictionary) -> bool:
	return (year.has("to") or ends(model)) and int(year.get("to",Chances.shift(model)))<int(year.from)+YEAR-1

## No next shift opens, so nothing more is paid.
static func closed(model) -> bool: return model.shift_ended() and model.campaign_cash_blocker()=="closed"

## It begins with the next shift. Until then it can be changed; once it runs it holds for the year.
static func agree(model, level: int, team: String) -> String:
	if not available(model) or level not in LEVELS or team not in TEAMS: return "An agreement on pay is for a campaign or sandbox business."
	if not current(model).is_empty() and not ends(model): return "The agreement holds until the year is over."
	model.s.business.get_or_add("pay",{"percent":100,"log":[]}).next={"percent":level,"team":team}
	return "Pay is agreed. It begins with the next shift and holds for sixteen shifts."

## Profit in the accounts since the business opened, in cents: what is sold less what it cost. Wear of machines is not charged.
static func earned(model) -> int:
	return -(["revenue","cost_of_sales"]+Statements.EXPENSES).reduce(func(sum,account): return sum+Ledger.balance(model,account)+Ledger.whole_cents(int(model.s[Ledger.KEY].pending[account])),0)

## What closing this shift would pay: {"ends","earned" in cents,"bonus","profit" in cents,"share","rows": [[name, shifts, dollars]]}. Before
## the year ends the share is only what it would be today. Reads only.
static func owed(model) -> Dictionary:
	var now: Dictionary=current(model)
	var due: Dictionary={"ends":ends(model),"earned":earned(model),"bonus":0,"profit":0,"share":0,"rows":[]}
	if now.is_empty(): return due
	var people: Array=crew(model)
	if now.team=="bonus" and model.on_time()>=model.delivery_target(): due.bonus=BONUS*people.filter(func(worker): return not worker.has("departed") and not Chances.away(model,worker)).size()
	due.profit=int(due.earned)-int(now.open)-int(due.bonus)*100
	if now.team!="share": return due
	var pool: int=maxi(0,int(due.profit)*SHARE/10000)
	for worker in people:
		var shifts: int=int(worker.get("share",0))+int(not worker.has("departed"))
		if shifts>0: due.rows.append([str(worker.name),shifts,0])
	var total: int=due.rows.reduce(func(sum,row): return sum+row[1],0)
	for row in due.rows:
		row[2]=pool*row[1]/total
		due.share+=row[2]
	return due

## Before the number of the shift goes up. Returns what next_shift pays.
static func close_shift(model) -> Dictionary:
	var due: Dictionary=owed(model)
	var now: Dictionary=current(model)
	if now.is_empty(): return due
	for worker in crew(model): if not worker.has("departed"): worker.share=int(worker.get("share",0))+1
	now.on_time+=maxi(0,model.on_time())
	now.shipped+=int(model.s.completed)
	now.wages=snappedf(float(now.wages)+float(model.shift_finances().get("labor",0.0)),0.01) # a sum of cents, the same after a save
	now.bonus+=int(due.bonus)
	if not due.ends: return due
	for worker in crew(model): worker.erase("share")
	now.merge({"to":Chances.shift(model),"profit":due.profit,"share":due.share,"rows":due.rows},true)
	book(model).log.append(now)
	if book(model).log.size()>MAX_LOG: book(model).log.pop_front()
	book(model).erase("now")
	if now.team=="share": model.log_event("Share of the year: %s for the crew." % model.dollars(due.share) if due.profit>0 else "The year brought no profit, so there is no share. Nobody has to pay anything back.")
	return due

## After the books of the old shift are closed: pays, and begins what was agreed. Returns the dollars paid.
static func next_shift(model, due: Dictionary) -> int:
	var amounts: Dictionary={"bonus":int(due.bonus),"share":int(due.share) if due.ends else 0}
	for kind in amounts: if amounts[kind]>0: model.spend_to(amounts[kind],"wages","%s:%d" % [kind,Chances.shift(model)-1])
	if due.bonus>0: model.log_event("Paid %s of bonus for the last shift." % model.dollars(due.bonus))
	var pay: Dictionary=book(model)
	if pay.has("next") and not pay.has("now"):
		pay.percent=int(pay.next.percent)
		# A year that follows another begins where that one was counted, so money booked between the two shifts is in it.
		var open: int=int(due.earned)-(int(amounts.bonus)+int(amounts.share))*100 if due.ends else earned(model)
		pay.now={"percent":pay.percent,"team":pay.next.team,"from":Chances.shift(model),"open":open,"on_time":0,"shipped":0,"wages":0.0,"bonus":0,"share":0}
		pay.erase("next")
		model.log_event("The new agreement on pay begins.")
	return amounts.bonus+amounts.share

## The part of pay in the review of one person at the end of a shift: changes who helps whom and who speaks, and returns [morale, reason] pairs.
static func review(model, index: int) -> Array:
	var out: Array=[]
	if percent(model)!=100: out.append([MOOD if percent(model)>100 else -MOOD,"paid more than usual" if percent(model)>100 else "paid less than usual"])
	var team: String=current(model).get("team","none")
	if team=="none" or Chances.away(model,model.s.workers[index]): return out
	var won: bool=model.on_time()>=model.delivery_target()
	if team=="bonus": out.append([MOOD if won else -MOOD,"the bonus was earned" if won else "the bonus was missed"])
	var trust: Dictionary=Talk.state_for(model,index)
	trust.voice=clampi(int(trust.voice)+(1 if team=="share" else -VOICE),0,100)
	Talk.trust_map(model)[str(index)]=trust
	var bonds: Dictionary=model.s.get("crew_rapport",{})
	for other in range(index+1,model.s.workers.size()):
		var pair: String="%d:%d" % [index,other]
		if int(bonds.get(pair,0))>0 and not model.s.workers[other].has("departed"): bonds[pair]=clampi(int(bonds[pair])+(1 if team=="share" or won else -1),0,10)
	return out

## Who left in a year, and at the opening after it: they gave notice within it.
static func left(model, year: Dictionary) -> int:
	return crew(model).filter(func(worker): return worker.get("departed") is Dictionary and int(worker.departed.shift)>int(year.from) and int(worker.departed.shift)<=int(year.get("to",Chances.shift(model)))+1).size()

## Every year on record and the running one, this shift included, as the page shows them.
static func years(model) -> Array:
	var all: Array=book(model).get("log",[]).duplicate()
	var now: Dictionary=current(model).duplicate()
	if not now.is_empty():
		var due: Dictionary=owed(model)
		now.on_time+=maxi(0,model.on_time())
		now.shipped+=int(model.s.completed)
		now.wages+=float(model.shift_finances().get("labor",0.0))
		now.bonus+=due.bonus
		now.merge({"profit":due.profit,"share":due.share,"rows":due.rows},true)
		all.append(now)
	return all

## For the calendar: what each coming day pays. Every bonus is counted as earned; the share is a tenth of the profit so far.
static func expected(model, days: int) -> Array:
	var out: Array=[]
	out.resize(days)
	out.fill(0)
	var now: Dictionary=current(model)
	var next: Dictionary=book(model).get("next",{})
	var each: int=BONUS*crew(model).filter(func(worker): return not worker.has("departed")).size()
	var due: Dictionary=owed(model)
	var last: int=0 if now.is_empty() else 1 if due.ends else int(now.from)+YEAR-Chances.shift(model)
	for day in range(1,days):
		if day<=last and now.team=="bonus": out[day]+=int(due.bonus) if day==1 and model.shift_ended() else each
		if day==last: out[day]+=int(due.share)
		if day>last+int(last==0) and day<=maxi(last,1)+YEAR and next.get("team","")=="bonus": out[day]+=each
	return out

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return true
	var running: bool=business.has("pay") and business.pay is Dictionary and business.pay.has("now")
	for worker in everybody(state): if worker.has("share") and (not running or not Units.whole(worker.share,1,YEAR)): return false
	if not business.has("pay"): return true
	var pay=business.pay
	if not pay is Dictionary or not state.has("finance") or not pay.get("log") is Array or pay.log.size()>MAX_LOG or not terms({"percent":pay.get("percent"),"team":"none"}): return false
	if pay.has("next") and not terms(pay.next): return false
	return (not running or valid_year(pay.now,false)) and pay.log.all(func(year): return valid_year(year,true))

static func terms(row) -> bool:
	return row is Dictionary and Units.whole(row.get("percent"),0,1000) and int(row.percent) in LEVELS and row.get("team") in TEAMS

static func valid_year(year, over: bool) -> bool:
	if not terms(year) or not Units.whole(year.get("from"),1,1000000) or not Units.whole(year.get("open"),-Ledger.MAX_CENTS,Ledger.MAX_CENTS) or not (year.get("wages") is float or year.get("wages") is int): return false
	if not COUNTS.all(func(key): return Units.whole(year.get(key),0,2147483647)): return false
	if not over: return true
	return Units.whole(year.get("to"),int(year.from),int(year.from)+YEAR-1) and Units.whole(year.get("profit"),-Ledger.MAX_CENTS,Ledger.MAX_CENTS) and year.get("rows") is Array \
		and year.rows.all(func(row): return row is Array and row.size()==3 and row[0] is String and Units.whole(row[1],1,YEAR) and Units.whole(row[2],0,2147483647))
