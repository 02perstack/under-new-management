extends RefCounted
## #439: the jurisdiction a safety lesson rests on, and the source behind each legal or standards claim.
## Nothing here has been reviewed by a qualified person. Sources were read on the date shown for planning
## only (see the "Safety source register" on the issue). The game certifies no compliance, qualifies nobody
## for hazardous work and gives no hazardous task procedure.

const REVIEW="Not reviewed by a qualified person"
const SOURCE_TYPES=["legislation","regulation","enforceable standard","approved code of practice","regulator guidance","voluntary standard","organisation's own procedure","simulation simplification"]
const STOP_WORK_NOTE="A company's own stop-work policy is separate from any legal right or threshold. This lesson shows only the company's policy."
const UNSUPPORTED=["Victoria","Queensland","Western Australia","South Australia","Tasmania","Australian Capital Territory","Northern Territory","Commonwealth and Comcare","A US State Plan"]
const PROFILES={
	"generic":{"title":"Generic exercise","coverage":"Not based on any country's law.","version":1,"sources":[
		{"name":"Simulation simplification","type":"simulation simplification","url":"","version":"This game","checked":"2026-12-11","supports":"Exposure indices and stop-work rules are game rules for comparing choices"}]},
	"nsw":{"title":"New South Wales (model WHS laws)","coverage":"Work health and safety in NSW. Other Australian jurisdictions are not covered.","version":1,"sources":[
		{"name":"SafeWork NSW due diligence","type":"regulator guidance","url":"https://www.safework.nsw.gov.au/legal-obligations/employer-business-obligations/due-diligence","version":"Not stated","checked":"2026-12-11","supports":"Officers' due diligence duty, section 27 of the WHS Act 2011 (NSW), six areas"}]},
	"osha_federal":{"title":"United States federal OSHA, general industry","coverage":"Workplaces federal OSHA covers. State Plan states are not covered.","version":1,"sources":[
		{"name":"OSHA State Plans","type":"regulator guidance","url":"https://www.osha.gov/stateplans","version":"Not stated","checked":"2026-12-11","supports":"22 plans cover private and public workers, 7 only state and local government"},
		{"name":"OSHA recommended practices","type":"regulator guidance","url":"https://www.osha.gov/safety-management","version":"Not stated","checked":"2026-12-11","supports":"A programme approach; the page does not say whether it is mandatory"},
		{"name":"29 CFR 1910.147","type":"regulation","url":"https://www.osha.gov/laws-regs/regulations/standardnumber/1910/1910.147","version":"Last amendment listed 2011","checked":"2026-12-11","supports":"Hazardous energy control in servicing, with stated exclusions"}]},
}

static func profile(id: String) -> Dictionary:
	return PROFILES.get(id,{})

static func supported(id: String) -> bool:
	return PROFILES.has(id)

## One line for a lesson header: the jurisdiction, or that it is unsupported.
static func header(id: String) -> String:
	if not supported(id): return "Unsupported jurisdiction: no lesson rests on it."
	return "%s · %s" % [PROFILES[id].title,REVIEW]

static func source_lines(id: String) -> Array:
	var rows: Array=[]
	for source in profile(id).get("sources",[]):
		rows.append("%s · %s · %s · checked %s · %s" % [source.name,source.type,source.version,source.checked,REVIEW])
	return rows

## A published scenario records the version it was written against; a changed source asks for review.
static func needs_review(id: String, recorded_version: int) -> bool:
	return supported(id) and int(PROFILES[id].version)!=recorded_version

## A lesson records its sources' version and digest. An edited source no longer matches, so the lesson asks for review
## until someone checks the change and raises the version: the legal basis never changes silently.
static func digest(lesson: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for source in lesson.get("sources",[]):
		for key in ["jurisdiction","type","title","url","version","claim","checked"]: parts.append(str(source.get(key,"")))
	return "\n".join(parts).sha256_text().left(16)

static func version(lesson: Dictionary) -> int:
	return int(lesson.get("basis",{}).get("version",0))

static func unchanged(lesson: Dictionary) -> bool:
	return version(lesson)>0 and str(lesson.basis.get("digest",""))==digest(lesson)

static func valid() -> bool:
	for id in PROFILES:
		var entry: Dictionary=PROFILES[id]
		for source in entry.sources:
			if source.type not in SOURCE_TYPES or str(source.supports).is_empty(): return false
	return true
