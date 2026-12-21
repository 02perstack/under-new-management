extends RefCounted
## Release policy (ACC-302 kanban, ACC-303 heijunka): WHEN backlog work is released onto the floor.
##   push     every arrived order is released at once (the existing "release all").
##   kanban   at most `cards` orders hold a card; a card returns only when downstream consumes the
##            finished order (max(finish, due)), so the WIP cap is physical, not a rate.
##   heijunka one order per `pitch` minutes, the family furthest behind its share of the volume first.
##   paced    one order per `pitch` minutes in arrival order; paced_run reports each station's blocked and starved minutes (#1260).
## Stored as the optional "policy" entry of state.scheduling_rules; saves without it are push.

const KINDS=["push","kanban","heijunka","paced"]
const HOLDING=["queued","running","finished"]
const MAX_CARDS=1000
const MAX_STEPS=100000

static func default_policy() -> Dictionary:
	return {"kind":"push","cards":0,"pitch":0}

static func policy_issue(policy) -> String:
	if not policy is Dictionary or policy.size()!=3 or policy.get("kind") not in KINDS: return "Release policy is push, kanban, heijunka or paced with cards and pitch."
	if not Units.whole(policy.get("cards"),0,MAX_CARDS) or not Units.whole(policy.get("pitch"),0,MAX_CARDS): return "Cards and pitch are whole numbers of 0–1,000."
	if policy.kind=="kanban" and int(policy.cards)<1: return "Kanban needs at least one card per loop."
	if policy.kind=="heijunka" and int(policy.pitch)<1: return "Heijunka needs a pitch of at least 1 minute."
	if policy.kind=="paced" and int(policy.pitch)<1: return "Paced release needs a pitch of at least 1 minute."
	return ""

const Units=preload("res://game/sim/units.gd")

## Ids of the backlog orders (arrival order) the policy lets out at minute `now`.
## Order: {id, family, arrival, status, released_at (-1 never)}.
static func release_ids(backlog: Array, orders: Array, policy: Dictionary, now: int) -> Array:
	match policy.get("kind","push"):
		"kanban":
			var held: int=orders.filter(func(order): return order.status in HOLDING).size()
			return backlog.slice(0,maxi(0,int(policy.cards)-held)).map(func(order): return order.id)
		"heijunka", "paced":
			var last: int=-1
			for order in orders: last=maxi(last,int(order.get("released_at",-1)))
			if backlog.is_empty() or (last>=0 and now>=0 and now-last<int(policy.pitch)): return []
			if policy.kind=="paced": return [backlog[0].id]
			var total: Dictionary={}
			var out: Dictionary={}
			for order in orders:
				var family: String=str(order.get("family",""))
				total[family]=int(total.get(family,0))+1
				if order.status!="backlog": out[family]=int(out.get(family,0))+1
			var best: Dictionary={}
			for order in backlog:
				var family: String=str(order.get("family",""))
				# Smaller released/total share first; compared by cross-multiplication, ties by arrival.
				if best.is_empty() or int(out.get(family,0))*int(total[str(best.get("family",""))])<int(out.get(str(best.get("family","")),0))*int(total[family]): best=order
			return [best.id]
	return backlog.map(func(order): return order.id)

## Deterministic paired run of one single-machine line under `policy`. Orders:
## {id, family, arrival, work, due}; orders are consumed downstream at max(finish, due).
## Returns the measures per minute-stepped run: wip (average), lead (mean finish-release),
## service (share finished by due), changeovers, makespan, max_held and the wip trace.
static func simulate(orders: Array, policy: Dictionary, setup: int, first_family: String="") -> Dictionary:
	var Sched=load("res://game/sim/scheduling.gd")
	var rules: Dictionary=Sched.default_rules()
	rules.policy=policy
	var rows: Array=orders.map(func(order): return order.merged({"status":"future","released_at":-1,"finish":-1}))
	var queue: Array=[]
	var current: Dictionary={}
	var busy_until: int=0
	var family: String=first_family
	var changes: int=0
	var held_minutes: int=0
	var max_held: int=0
	var trace: Array=[]
	var t: int=0
	while t<MAX_STEPS and not rows.all(func(row): return row.status=="done"):
		for row in rows:
			if row.status=="future" and int(row.arrival)<=t: row.status="backlog"
		if not current.is_empty() and t==busy_until:
			current.status="finished"
			current.finish=t
			current={}
		for row in rows:
			if row.status=="finished" and t>=maxi(int(row.finish),int(row.due)): row.status="done"
		for id in Sched.release(rows,rules.release,t,rules):
			for row in rows:
				if row.id==id:
					row.status="queued"
					row.released_at=t
					queue.append(row)
		if current.is_empty() and not queue.is_empty():
			current=queue.pop_front()
			var change: int=setup if str(current.family)!=family else 0
			if change>0: changes+=1
			family=str(current.family)
			current.status="running"
			busy_until=t+change+int(current.work)
		var held: int=rows.filter(func(row): return row.status in HOLDING).size()
		trace.append(held)
		held_minutes+=held
		max_held=maxi(max_held,held)
		t+=1
	var lead: int=0
	var on_time: int=0
	for row in rows:
		lead+=int(row.finish)-int(row.released_at)
		if int(row.finish)<=int(row.due): on_time+=1
	var n: int=maxi(1,rows.size())
	return {"wip":float(held_minutes)/maxi(1,t-1),"wip_minutes":held_minutes,"lead":float(lead)/n,"service":float(on_time)/n,"changeovers":changes,
		"makespan":t-1,"releases":rows.map(func(row): return int(row.released_at)),"max_held":max_held,"trace":trace,"finishes":rows.map(func(row): return int(row.finish))}

## The same order book under each policy: the paired comparison shown on the rules page.
static func compare(orders: Array, policies: Array, setup: int, first_family: String="") -> Array:
	return policies.map(func(policy): return simulate(orders,policy,setup,first_family).merged({"policy":policy}))

static func label(policy: Dictionary) -> String:
	match policy.get("kind","push"):
		"kanban": return "kanban %d cards" % int(policy.cards)
		"heijunka": return "heijunka pitch %d" % int(policy.pitch)
		"paced": return "paced pitch %d" % int(policy.pitch)
	return "push"

## A line of stations with no buffer between them, fed one order per `pitch` minutes. A finished order waits in its station
## until the next one is free (blocked); a station with nothing to work on is starved. Orders that cannot start at the first
## station when released wait at the release point (head_wait). Stations: {name, minutes}. A pitch under the slowest
## station is too_fast: the first station blocks, the later ones starve and the head wait grows without limit (#1260).
static func paced_run(stations: Array, count: int, pitch: int) -> Dictionary:
	var n: int=stations.size()
	if n<1 or count<1 or pitch<1: return {"error":"A paced run needs stations, orders and a pitch of at least 1 minute."}
	var rows: Array=stations.map(func(station): return {"name":station.name,"minutes":int(station.minutes),"blocked":0,"starved":0})
	var departed: Array=[]
	for _i in n: departed.append(0)
	var head_wait: int=0
	var slowest: int=0
	for row in rows: slowest=maxi(slowest,int(row.minutes))
	for k in count:
		var arrive: int=k*pitch
		var previous: Array=departed.duplicate()
		for i in n:
			var start: int=maxi(arrive,int(previous[i]))
			if i==0: head_wait+=start-arrive
			rows[i].starved+=maxi(0,start-int(previous[i]))
			var finish: int=start+int(rows[i].minutes)
			var leave: int=finish if i==n-1 else maxi(finish,int(previous[i+1]))
			rows[i].blocked+=leave-finish
			departed[i]=leave
			arrive=leave
	return {"pitch":pitch,"slowest":slowest,"too_fast":pitch<slowest,"stations":rows,"makespan":int(departed[n-1]),"head_wait":head_wait,"orders":count}

## Teaching fixture shown on the rules page: six A then six B, 4 min each, 2 min changeover, all on hand at minute 0.
const DEMO_SETUP=2
static func demo_orders() -> Array:
	var rows: Array=[]
	for i in 12: rows.append({"id":"%s%d" % ["A" if i<6 else "B",i%6+1],"family":"A" if i<6 else "B","arrival":0,"work":4,"due":0})
	return rows

const DEMO_LINE=[{"name":"Cut","minutes":3},{"name":"Bend","minutes":6},{"name":"Pack","minutes":4}]
const DEMO_COUNT=8

static func demo_policies(current: Dictionary) -> Array:
	return [default_policy(),{"kind":"kanban","cards":maxi(1,int(current.get("cards",2))),"pitch":0},{"kind":"heijunka","cards":0,"pitch":maxi(1,int(current.get("pitch",4)))}]
