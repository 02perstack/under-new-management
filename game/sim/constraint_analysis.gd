extends RefCounted
## Theory of Constraints (#236): identify the constraint from measured flow, then exploit, subordinate, elevate and repeat.
## Pure functions over plain rows so every number is hand-checkable. Capacity bounds are oracles, never awarded output.

## rows: [{id, busy, starved, blocked, unstaffed, queue_ahead}] in route order, minutes over `window`.
## The constraint is the station with work queued ahead of it (highest load breaks ties); the busiest-looking station is
## reported separately because a busy station with no queue ahead is not limiting the system (the Wrong Bottleneck trap).
static func identify(rows: Array, window: int) -> Dictionary:
	if rows.is_empty() or window<1: return {"error":"Identify the constraint over at least one station and a positive window."}
	var constraint: int=-1
	var busiest: int=0
	for i in rows.size():
		var load: int=int(rows[i].busy)+int(rows[i].unstaffed)
		if load>int(rows[busiest].busy)+int(rows[busiest].unstaffed): busiest=i
		if float(rows[i].queue_ahead)<=0.0: continue
		if constraint<0 or float(rows[i].queue_ahead)>float(rows[constraint].queue_ahead) \
				or (float(rows[i].queue_ahead)==float(rows[constraint].queue_ahead) and load>int(rows[constraint].busy)+int(rows[constraint].unstaffed)):
			constraint=i
	var starved_after: int=0
	if constraint>=0:
		for i in range(constraint+1,rows.size()): starved_after+=int(rows[i].starved)
	var text: String="No station has work queued ahead of it: the limit is upstream of the floor (supply, release or demand), not a machine."
	if constraint>=0:
		text="%s is the constraint: %s queued ahead, busy %d of %d min, downstream starved %d station-min." % [rows[constraint].id,str(snappedf(float(rows[constraint].queue_ahead),0.1)),int(rows[constraint].busy),window,starved_after]
		if busiest!=constraint: text+=" %s looks busier (%d min) but has %s queued ahead; improving it will not raise system output." % [rows[busiest].id,int(rows[busiest].busy),str(snappedf(float(rows[busiest].queue_ahead),0.1))]
	return {"constraint":rows[constraint].id if constraint>=0 else "","busiest":rows[busiest].id,"misidentified":constraint>=0 and busiest!=constraint,"starved_after":starved_after,"text":text}

## Whole-cycle capacity of one resource: machines x floor(minutes / cycle).
static func capacity(machines: int, cycle: int, minutes: int) -> int:
	return machines*(minutes/cycle) if cycle>0 and machines>0 else 0

## resources: [{id, machines, cycle}]. The system can complete at most the smallest capacity.
static func bound(resources: Array, minutes: int) -> Dictionary:
	var limit: int=-1
	var who: String=""
	for r in resources:
		var c: int=capacity(int(r.machines),int(r.cycle),minutes)
		if limit<0 or c<limit:
			limit=c
			who=r.id
	return {"bound":maxi(limit,0),"limiting":who}

## Same resources with one changed (machines and/or cycle); the input is not modified.
static func improved(resources: Array, id: String, machines: int, cycle: int) -> Array:
	var out: Array=[]
	for r in resources:
		out.append({"id":r.id,"machines":machines,"cycle":cycle} if r.id==id else r.duplicate())
	return out

## Exploit: constraint minutes lost to starvation are recovered by protecting the constraint, not by buying capacity.
static func exploit(machines: int, cycle: int, minutes: int, lost: int) -> Dictionary:
	return {"before":capacity(machines,cycle,minutes-lost),"after":capacity(machines,cycle,minutes)}

## Five focusing steps for the learner's page; `plan` is the heuristic Constraint release plan (operation counts, not proof of capacity).
static func describe(found: Dictionary, release_summary: String) -> String:
	var lines: Array[String]=["THEORY OF CONSTRAINTS · five focusing steps (measured from this run)"]
	if found.has("error"): return "\n".join(lines+[found.error])
	lines.append("1 Identify: "+found.text)
	lines.append("2 Exploit: keep the constraint staffed and supplied before buying capacity; minutes it spends starved are lost for the whole system.")
	lines.append("3 Subordinate: "+release_summary+" (a pressure heuristic from operation counts, not proof of capacity).")
	lines.append("4 Elevate: add capacity only after 2 and 3; then measure again, because the constraint may move.")
	lines.append("5 Repeat: re-identify after every change. Improving a station that is not the constraint does not raise system throughput.")
	return "\n".join(lines)

## LE12: what each station can finish with some changes made, and which one is then the limit. stations: {id: {cycle, minutes,
## machines (1)}}; each change is {station id: {minutes: more or fewer, machines: more, cycle: the new one}}.
static func changed(stations: Dictionary, changes: Array) -> Dictionary:
	var can: Dictionary={}
	var limit: String=""
	for id in stations:
		var machines: int=int(stations[id].get("machines",1))
		var cycle: int=int(stations[id].cycle)
		var minutes: int=int(stations[id].minutes)
		for change in changes:
			var own: Dictionary=change.get(id,{})
			machines+=int(own.get("machines",0))
			minutes+=int(own.get("minutes",0))
			cycle=int(own.get("cycle",cycle))
		can[id]=capacity(machines,cycle,maxi(0,minutes))
		if limit=="" or can[id]<can[limit]: limit=id
	return {"can":can,"bound":can[limit],"limiting":limit}
