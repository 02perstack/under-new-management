extends RefCounted

const Scenario=preload("res://game/sim/scenario_io.gd")
const Units=preload("res://game/sim/units.gd")
const FORMAT="work-in-motion-layout"
const VERSION=1
const FileVersion=preload("res://game/sim/file_version.gd")
const SITE_FIELDS=["width","height","tile_cm","tile_tenths","mask","receiving","dispatch","zones","aisle_capacity","aisle_rules","structure","rooms","windows","look","terrain"]
const STATION_FIELDS=["name","kind","x","y","rotation","footprint","process_minutes","max_workpiece","tool_pool","output_buffer"]
const LINK_FIELDS=["from","to","minutes","capacity","route","buffer"]
const DOCUMENT_FIELDS=["format","version","site","stations","links"]

static func export_layout(draft: Dictionary) -> Dictionary:
	var parsed=Scenario.parse(JSON.stringify(draft))
	if parsed.has("error"): return parsed
	var model=parsed.model
	var site: Dictionary=pick_fields(draft.get("site",{}),SITE_FIELDS)
	site.width=model.site_width()
	site.height=model.site_height()
	if not site.has("receiving"):
		var entry: Vector2i=model.receiving_cell()
		site.receiving=[entry.x,entry.y]
	if not site.has("mask"):
		site.mask=[]
		for row in model.site_height(): site.mask.append(".".repeat(model.site_width()))
	var layout={"format":FORMAT,"version":VERSION,"site":site,
		"stations":draft.stations.map(func(station): return pick_fields(station,STATION_FIELDS)),
		"links":draft.get("links",[]).map(func(link): return pick_fields(link,LINK_FIELDS))}
	var text=JSON.stringify(layout,"\t")
	if text.to_utf8_buffer().size()>Scenario.MAX_TEXT:
		text=JSON.stringify(layout)
	if text.to_utf8_buffer().size()>Scenario.MAX_TEXT:
		return {"error":"Layout exceeds the 64 KiB export limit."}
	return {"text":text}

static func pick_fields(source: Dictionary, keys: Array) -> Dictionary:
	var fields: Dictionary={}
	for key in keys:
		if source.has(key): fields[key]=source[key]
	return fields

static func decode(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>Scenario.MAX_TEXT: return {"error":"Layout exceeds the 64 KiB import limit."}
	var json=JSON.new()
	if json.parse(text)!=OK: return {"error":"Invalid layout JSON near line %d." % json.get_error_line()}
	var layout=json.data
	var wrong_version: String=FileVersion.refusal(layout.get("version"),VERSION,VERSION) if layout is Dictionary and str(layout.get("format"))==FORMAT else ""
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not layout is Dictionary or str(layout.get("format"))!=FORMAT or not Units.whole(layout.get("version"),VERSION,VERSION):
		return {"error":"Choose a version 1 Under New Management layout file."}
	if not valid_document(layout):
		return {"error":"The layout file contains unsupported or missing layout records."}
	return {"layout":layout}

static func valid_document(layout: Dictionary) -> bool:
	return (str(layout.get("format"))==FORMAT and Units.whole(layout.get("version"),VERSION,VERSION) and only_fields(layout,DOCUMENT_FIELDS)
		and only_fields(layout.get("site"),SITE_FIELDS) and valid_records(layout.get("stations"),3,32,STATION_FIELDS)
		and valid_records(layout.get("links"),0,32,LINK_FIELDS))

static func only_fields(record, allowed: Array) -> bool:
	return record is Dictionary and record.keys().all(func(key): return key in allowed)

static func valid_records(records, minimum: int, maximum: int, allowed: Array) -> bool:
	return records is Array and records.size()>=minimum and records.size()<=maximum and records.all(
		func(record): return only_fields(record,allowed))

static func apply_layout(draft: Dictionary, layout: Dictionary) -> Dictionary:
	if not valid_document(layout): return {"error":"The layout file contains unsupported or missing layout records."}
	var candidate=draft.duplicate(true)
	candidate.site=layout.site.duplicate(true)
	candidate.stations=layout.stations.duplicate(true)
	candidate.links=layout.links.duplicate(true)
	var station_error=carry_station_events(draft,candidate)
	if not station_error.is_empty(): return {"error":station_error}
	var link_error=carry_link_events(draft.get("links",[]),candidate.links)
	if not link_error.is_empty(): return {"error":link_error}
	if candidate.get("input_sources") is Dictionary:
		for key in ["site","stations","links"]:
			if candidate.input_sources.has(key): candidate.input_sources[key]="assumption"
	var result=Scenario.parse(JSON.stringify(candidate))
	if result.has("error"): return result
	return {"draft":candidate,"model":result.model}

static func carry_station_events(draft: Dictionary, candidate: Dictionary) -> String:
	var original=draft.get("stations")
	var incidents=candidate.get("safety_incidents",[])
	if not original is Array or not incidents is Array: return "Correct the scenario's machines and safety incidents first."
	var targets: Dictionary={}
	for index in original.size():
		var station=original[index]
		if not station is Dictionary: return "Correct the scenario's machine records first."
		if station.has("outages") and station.outages!=[]: targets[index]=true
	for incident in incidents:
		if not incident is Dictionary or not Units.whole(incident.get("station"),0,original.size()-1):
			return "Correct the scenario's safety incident machine references first."
		targets[int(incident.station)]=true
	var matched: Dictionary={}
	for index in targets:
		var station: Dictionary=original[index]
		var matches: Array=[]
		for next in candidate.stations.size():
			if same_machine(station,candidate.stations[next]): matches.append(next)
		if matches.size()!=1 or matches[0] in matched.values():
			return "Could not match the scheduled machine %s in this layout. Review its outages or safety incidents before importing." % machine_label(station)
		matched[index]=matches[0]
		if station.has("outages"): candidate.stations[matches[0]].outages=station.outages.duplicate(true) if station.outages is Array else station.outages
	for incident in incidents: incident.station=matched[int(incident.station)]
	return ""

static func machine_label(station: Dictionary) -> String:
	return str(station.get("name","at (%s, %s)" % [str(station.get("x","?")),str(station.get("y","?"))]))

static func same_machine(previous: Dictionary, next: Dictionary) -> bool:
	if previous.get("kind")!=next.get("kind"): return false
	var name=str(previous.get("name","")).strip_edges()
	var next_name=str(next.get("name","")).strip_edges()
	if not name.is_empty(): return name.nocasecmp_to(next_name)==0
	return next_name.is_empty() and previous.get("x")==next.get("x") and previous.get("y")==next.get("y")

static func carry_link_events(original, links: Array) -> String:
	if not original is Array: return "Correct the scenario's handoff records first."
	for previous in original:
		if not previous is Dictionary: return "Correct the scenario's handoff records first."
		if not previous.has("outages") or previous.outages==[]: continue
		var match_index=links.find_custom(func(link):
			return same_tile(link.get("from"),previous.get("from")) and same_tile(link.get("to"),previous.get("to")))
		if match_index<0:
			return "A handoff with a scheduled outage has no matching endpoints in this layout."
		links[match_index].outages=previous.outages.duplicate(true) if previous.outages is Array else previous.outages
	return ""

static func same_tile(first, second) -> bool:
	return first is Array and second is Array and first.size()==2 and second.size()==2 and first[0]==second[0] and first[1]==second[1]
