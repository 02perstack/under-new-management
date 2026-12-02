extends RefCounted
## PX-073: deterministic equipment alternatives on copies of one saved opening.
const Balance=preload("res://game/sim/economy_balance.gd")
const Model=preload("res://game/sim/simulation.gd")
const HORIZON=240

static func compare(opening: Dictionary) -> Dictionary:
	if int(opening.get("minute",-1))!=0: return {"error":"The comparison needs the saved shift opening."}
	var rows: Array=[]
	for stage in [-1,0,1,2]:
		var model=Model.new()
		model.s=opening.duplicate(true)
		var index: int=-1
		for candidate in model.s.stations.size():
			if int(model.s.stations[candidate].kind)==stage:
				index=candidate
				break
		var cost: int=0
		if stage in [0,1]:
			if index<0: return {"error":"The comparison needs Cutting and Assembly stations."}
			cost=model.equipment_upgrade_cost(model.s.stations[index])
			var result: String=model.upgrade_equipment(index)
			if not result.contains("commissioning"): return {"error":result}
		if stage==2:
			var before: int=int(model.s.cash)
			for placement in [[1,Vector2i(5,3)],[2,Vector2i(6,4)]]:
				var result: String=model.place(placement[0],placement[1])
				if not result.begins_with("Layout updated"): return {"error":result}
			cost=before-int(model.s.cash)
		var cutting_minutes: int=model.station_processing_time(model.s.stations[0],model.s.jobs[0])
		Balance.staff_gaps(model)
		var event_log: Array=[]
		var queue: int=0
		var wip: int=0
		var low: int=int(model.s.cash)
		for minute in HORIZON:
			Balance.buy_shortfall(model,0,event_log)
			Balance.attend(model,event_log)
			model.tick()
			low=mini(low,int(model.s.cash))
			queue+=model.s.jobs.filter(func(j): return j.status=="Waiting").size()
			wip+=model.s.jobs.filter(func(j): return j.status in ["Waiting","Assigned","In progress","Blocked output","Working"]).size()
		var cutting_finished: int=model.s.jobs.filter(func(j): return int(j.stage)>0).size()
		rows.append({"stage":stage,"cost":cost,"cutting_minutes":cutting_minutes,"on_time":model.on_time(),"delivered":int(model.s.completed),
			"closing_cash":int(model.s.cash),"lowest_cash":low,"average_queue":float(queue)/HORIZON,
			"average_wip":float(wip)/HORIZON,"cutting_finished":cutting_finished,"valid":model.validate_state()})
	return {"format_version":1,"case":opening.get("workplace",{}).get("name",""),"minutes":HORIZON,
		"policy":"Standard purchasing; train missing stage cover; attend to material movement; only the stated equipment change.","rows":rows}
