extends RefCounted
## Build 16A (ACC-256, HF-13): manual handling checked against a selected site profile, not a
## universal kilograms-per-worker limit. Pure model functions; 17B surfaces them.
##
## The lift check follows the structure of the revised NIOSH lifting equation (Waters, Putz-Anderson,
## Garg and Fine, Ergonomics 36(7), 1993; NIOSH publication 94-110): a recommended weight limit is a
## load constant reduced by horizontal reach, vertical height, travel distance, asymmetry, frequency
## and grip. The frequency table is the published one rounded and simplified to two duration bands.
## The load constant and the carry and push limits are site policy, named per profile. Pushing and
## pulling are assessed separately from lifting, against initial and sustained force limits in the
## style of the UK HSE push/pull risk filter (INDG478). Tasks outside the method (one-handed, team,
## seated, unstable or unknown loads, very high frequency or reach) need a reviewed method instead.

const G=9.81
const PROFILES={
	"standard":{"label":"Standard site","load_constant_kg":23.0,"carry_m":10.0,"push_initial_n":200.0,"push_sustained_n":100.0,
		"source":"Revised NIOSH lifting equation load constant (23 kg); site carry limit 10 m; HSE push/pull risk filter values."},
	"cautious":{"label":"Mixed-workforce site","load_constant_kg":16.0,"carry_m":6.0,"push_initial_n":150.0,"push_sustained_n":70.0,
		"source":"Site policy: reduced load constant and HSE push/pull filter values for a mixed workforce, including new starters."},
}
## Simplified NIOSH frequency multipliers: lifts per minute -> [short (≤1 h), long (≤8 h)].
const FREQUENCY=[[0.2,1.00,0.85],[0.5,0.97,0.81],[1.0,0.94,0.75],[2.0,0.91,0.65],[3.0,0.88,0.55],[4.0,0.84,0.45],
	[5.0,0.80,0.35],[6.0,0.75,0.27],[7.0,0.70,0.22],[8.0,0.60,0.18],[9.0,0.52,0.15],[10.0,0.45,0.13],
	[11.0,0.41,0.00],[12.0,0.37,0.00],[13.0,0.34,0.00],[14.0,0.31,0.00],[15.0,0.28,0.00]]
const COUPLING={"good":1.0,"fair":0.95,"poor":0.90}
const ROLLING={"smooth":0.02,"normal":0.03,"rough":0.06,"wet":0.04}
const AIDS={"cart":{"label":"Platform cart","mass_kg":25.0,"deck_cm":75.0},"hoist":{"label":"Lift aid","mass_kg":0.0,"deck_cm":75.0}}
const ADVICE={
	"horizontal":"The load is held too far out: use a cart or bring it closer.",
	"vertical":"The pickup is far from waist height: raise or lower the pickup.",
	"distance":"The lift travels too far: reduce the lift distance.",
	"asymmetry":"The approach twists the back: re-site the pickup or drop point.",
	"frequency":"The pick rate is too high: rotate the task or slow the rate.",
	"coupling":"The grip is poor: use handles or a tote.",
	"mass":"The load is too heavy for this site: use a lift aid.",
}

static func number(task: Dictionary, key: String, fallback: float) -> float:
	var value=task.get(key,fallback)
	return float(value) if value is int or value is float else fallback

static func frequency_multiplier(per_minute: float, long_duration: bool) -> float:
	if per_minute<=0.2: return FREQUENCY[0][2 if long_duration else 1]
	for row in FREQUENCY:
		if per_minute<=row[0]: return row[2 if long_duration else 1]
	return 0.0

## Unsupported inputs: the equation does not apply and a reviewed method is required.
static func unsupported(task: Dictionary) -> Array:
	var reasons: Array=[]
	if not (task.get("mass_kg") is int or task.get("mass_kg") is float) or float(task.mass_kg)<=0.0: reasons.append("the load mass is unknown")
	for flag in ["one_handed","team","seated","unstable"]:
		if task.get(flag,false): reasons.append("a %s lift is outside the method" % flag.replace("_","-"))
	if number(task,"height_cm",75.0)>175.0: reasons.append("the pickup is above 175 cm")
	if number(task,"per_minute",0.2)>15.0: reasons.append("more than 15 lifts a minute")
	if number(task,"asymmetry_deg",0.0)>135.0: reasons.append("a twist beyond 135 degrees")
	if task.get("conditions","normal") in ["slope","confined"]: reasons.append("%s conditions" % task.conditions)
	return reasons

## Lift assessment. task: mass_kg, size_cm [length, depth, height], height_cm (hands at origin),
## reach_cm, lift_cm (vertical travel), asymmetry_deg, per_minute, long_duration, grip, carry_m.
static func assess_lift(task: Dictionary, profile_id: String="standard") -> Dictionary:
	var profile: Dictionary=PROFILES.get(profile_id,PROFILES.standard)
	var reasons: Array=unsupported(task)
	if not reasons.is_empty():
		return {"method":"reviewed_method","index":-1.0,"limit_kg":0.0,"factors":{},"reasons":reasons,"profile":profile.label,"advice":"Write and review a method before this task is assigned."}
	var size: Array=task.get("size_cm",[30,30,30])
	var depth: float=float(size[1]) if size.size()>1 else 30.0
	var longest: float=0.0
	for value in size: longest=maxf(longest,float(value))
	# A bulky load pushes the hands out: half its depth (and any length beyond 75 cm) adds to the reach.
	var horizontal: float=maxf(25.0,number(task,"reach_cm",25.0)+depth/2.0+maxf(0.0,longest-75.0)/2.0)
	var factors: Dictionary={
		"horizontal":0.0 if horizontal>63.0 else 25.0/horizontal,
		"vertical":maxf(0.0,1.0-0.003*absf(number(task,"height_cm",75.0)-75.0)),
		"distance":1.0 if number(task,"lift_cm",25.0)<=25.0 else 0.82+4.5/number(task,"lift_cm",25.0),
		"asymmetry":1.0-0.0032*number(task,"asymmetry_deg",0.0),
		"frequency":frequency_multiplier(number(task,"per_minute",0.2),task.get("long_duration",false)),
		"coupling":COUPLING.get(task.get("grip","fair"),0.95),
	}
	var limit: float=float(profile.load_constant_kg)
	for key in factors: limit*=float(factors[key])
	var mass: float=float(task.mass_kg)
	var index: float=mass/limit if limit>0.0 else INF
	var dominant: String="mass"
	var lowest: float=1.0
	for key in factors:
		if float(factors[key])<lowest:
			lowest=float(factors[key])
			dominant=key
	var method: String="manual"
	if index>1.0:
		match dominant:
			"horizontal": method="cart"
			"frequency": method="rotate"
			"mass": method="lift_aid"
			_: method="redesign"
		if lowest>0.85: method="lift_aid"
	var carry: float=number(task,"carry_m",0.0)
	if method=="manual" and carry>float(profile.carry_m):
		method="cart"
		reasons.append("carrying %.0f m exceeds the site's %.0f m carry limit" % [carry,float(profile.carry_m)])
	if index>1.0: reasons.append(ADVICE[dominant if lowest<=0.85 else "mass"])
	return {"method":method,"index":snappedf(index,0.01) if is_finite(index) else -1.0,"limit_kg":snappedf(limit,0.1),"factors":factors,
		"dominant":dominant,"reasons":reasons,"profile":profile.label,"advice":"Lift by hand." if method=="manual" else str(reasons.back())}

## Push/pull assessment, separate from the lift: initial (starting) and sustained force against the
## site profile. task: mass_kg, aid, floor, slope_percent, push_m.
static func assess_push(task: Dictionary, profile_id: String="standard") -> Dictionary:
	var profile: Dictionary=PROFILES.get(profile_id,PROFILES.standard)
	var aid: Dictionary=AIDS.get(task.get("aid","cart"),AIDS.cart)
	var total: float=number(task,"mass_kg",0.0)+float(aid.mass_kg)
	var rolling: float=ROLLING.get(task.get("floor","normal"),0.03)
	var slope: float=number(task,"slope_percent",0.0)/100.0
	var sustained: float=total*G*(rolling+slope)
	var initial: float=sustained*2.0+total*G*0.01
	var reasons: Array=[]
	if initial>float(profile.push_initial_n): reasons.append("starting force %.0f N exceeds %.0f N" % [initial,float(profile.push_initial_n)])
	if sustained>float(profile.push_sustained_n): reasons.append("keeping it moving takes %.0f N, over %.0f N" % [sustained,float(profile.push_sustained_n)])
	return {"ok":reasons.is_empty(),"initial_n":snappedf(initial,1.0),"sustained_n":snappedf(sustained,1.0),"reasons":reasons,"profile":profile.label}

## The plan for a task: the lift as given, or with an aid the lift becomes a slide onto the deck at
## waist height and the carry becomes a push, assessed separately.
static func plan(task: Dictionary, profile_id: String="standard", aid: String="") -> Dictionary:
	if aid.is_empty():
		var lift: Dictionary=assess_lift(task,profile_id)
		return {"aid":"","lift":lift,"push":{},"method":lift.method,"ok":lift.method=="manual"}
	var loading: Dictionary=task.duplicate(true)
	var deck: Dictionary=AIDS.get(aid,AIDS.cart)
	loading.height_cm=deck.deck_cm
	loading.lift_cm=0
	loading.carry_m=0
	loading.reach_cm=mini(int(number(task,"reach_cm",25.0)),25)
	loading.size_cm=[30,30,30] if aid=="hoist" else [mini(int(task.get("size_cm",[30,30,30])[0]),75),30,30]
	var lift_check: Dictionary=assess_lift(loading,profile_id)
	var push: Dictionary=assess_push({"mass_kg":number(task,"mass_kg",0.0),"aid":aid,"floor":task.get("floor","normal"),
		"slope_percent":number(task,"slope_percent",0.0)},profile_id)
	var ok: bool=lift_check.method=="manual" and push.ok
	return {"aid":aid,"lift":lift_check,"push":push,"method":"%s with %s" % [lift_check.method,AIDS[aid].label.to_lower()] if aid in AIDS else lift_check.method,"ok":ok}
