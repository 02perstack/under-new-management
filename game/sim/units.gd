extends RefCounted

## HF-19 (sweep): one precise internal length and mass representation.
## Lengths are stored as whole tenths of a millimetre (int), masses as whole grams (int),
## so changing the display unit never rewrites the stored value.
## Accepted length input: metres, centimetres, millimetres, feet, decimal and fractional inches,
## mixed forms such as `10 ft 6 in`, `10' 6"`, `5 3/4 in` and `10 ft 6 1/2 in`.
## Accepted mass input: kg, g, t and lb (with oz).

const TENTHS_PER_MM := 10
const MM_PER := {"mm":1.0,"cm":10.0,"m":1000.0,"in":25.4,"ft":304.8}
const G_PER := {"g":1.0,"kg":1000.0,"t":1000000.0,"lb":453.59237,"oz":28.349523125}
const LENGTH_UNITS := ["mm","cm","m","in","ft"]
const MASS_UNITS := ["kg","lb"]
const MAX_TENTHS := 10000000000  # 1,000 km
const MAX_GRAMS := 1000000000000  # 1,000,000 t
const ALIASES := {
	"millimetre":"mm","millimetres":"mm","millimeter":"mm","millimeters":"mm",
	"centimetre":"cm","centimetres":"cm","centimeter":"cm","centimeters":"cm",
	"metre":"m","metres":"m","meter":"m","meters":"m",
	"inch":"in","inches":"in","\"":"in","''":"in",
	"foot":"ft","feet":"ft","'":"ft",
	"kilogram":"kg","kilograms":"kg","kgs":"kg","gram":"g","grams":"g",
	"tonne":"t","tonnes":"t","pound":"lb","pounds":"lb","lbs":"lb","ounce":"oz","ounces":"oz",
}

## Parse a length. Returns {"tenths":int,"mm":float} or {"error":String}.
static func parse_length(text: String) -> Dictionary:
	var parsed: Dictionary=parse_quantity(text,MM_PER)
	if parsed.has("error"): return parsed
	var tenths: int=int(round(parsed.value*TENTHS_PER_MM))
	if tenths<0 or tenths>MAX_TENTHS: return {"error":"Enter a length from 0 to 1,000 km."}
	return {"tenths":tenths,"mm":tenths/float(TENTHS_PER_MM),"units":parsed.units}

## Parse a mass. Returns {"grams":int,"kg":float} or {"error":String}.
static func parse_mass(text: String) -> Dictionary:
	var parsed: Dictionary=parse_quantity(text,G_PER)
	if parsed.has("error"): return parsed
	var grams: int=int(round(parsed.value))
	if grams<0 or grams>MAX_GRAMS: return {"error":"Enter a mass from 0 to 1,000,000 t."}
	return {"grams":grams,"kg":grams/1000.0,"units":parsed.units}

## Splits text into number/unit pairs and sums them in the base unit of `table`.
## Units must appear in descending size when mixed (ft before in, lb before oz) and only once.
static func parse_quantity(text: String, table: Dictionary) -> Dictionary:
	var source: String=text.strip_edges().to_lower().replace(",","")
	if source.is_empty() or source.length()>64: return {"error":"Enter a value with a unit, for example 10 ft 6 in or 3.2 m."}
	var tokens: Array=tokenize(source)
	if tokens.is_empty(): return {"error":"Enter a value with a unit, for example 10 ft 6 in or 3.2 m."}
	var total := 0.0
	var pending := 0.0
	var has_pending := false
	var used: Array=[]
	var last_size := INF
	for token in tokens:
		if token.kind=="number":
			if has_pending and token.fraction and pending==floor(pending):
				pending+=token.value  # whole number followed by a fraction: 6 1/2
				continue
			if has_pending: return {"error":"Give each number a unit."}
			pending=token.value
			has_pending=true
		else:
			var unit: String=ALIASES.get(token.text,token.text)
			if not table.has(unit): return {"error":"Unknown unit '%s'." % token.text}
			if not has_pending: return {"error":"Put a number before '%s'." % token.text}
			if unit in used or table[unit]>=last_size: return {"error":"Write mixed units once each, largest first."}
			used.append(unit)
			last_size=table[unit]
			total+=pending*table[unit]
			has_pending=false
	if has_pending: return {"error":"Give each number a unit."}
	return {"value":total,"units":used}

static func tokenize(source: String) -> Array:
	var tokens: Array=[]
	var i := 0
	while i<source.length():
		var c: String=source[i]
		if c==" " or c=="\t": i+=1; continue
		if c.is_valid_int() or c==".":
			var j: int=i
			while j<source.length() and (source[j].is_valid_int() or source[j] in [".","/"]): j+=1
			var number: String=source.substr(i,j-i)
			var value=number_value(number)
			if value==null: return []
			tokens.append({"kind":"number","value":value,"fraction":number.contains("/")})
			i=j
			continue
		if c=="'" or c=="\"":
			if c=="'" and i+1<source.length() and source[i+1]=="'":
				tokens.append({"kind":"unit","text":"''"})
				i+=2
				continue
			tokens.append({"kind":"unit","text":c})
			i+=1
			continue
		var k: int=i
		while k<source.length() and source[k]>="a" and source[k]<="z": k+=1
		if k==i: return []
		tokens.append({"kind":"unit","text":source.substr(i,k-i)})
		i=k
	return tokens

static func number_value(text: String):
	if text.contains("/"):
		var parts: PackedStringArray=text.split("/")
		if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or int(parts[1])==0: return null
		return float(parts[0])/float(parts[1])
	if text.count(".")>1 or text=="." or not text.is_valid_float(): return null
	return float(text)

## Display a stored length in a unit. "mm" shows one decimal with thousands separators:
## 32004 tenths -> "3,200.4 mm". "ft" shows feet and fractional inches to 1/16.
static func format_length(tenths: int, unit: String="mm") -> String:
	var mm: float=tenths/float(TENTHS_PER_MM)
	match unit:
		"mm": return "%s mm" % grouped(mm,1)
		"cm": return "%s cm" % grouped(mm/10.0,2)
		"m": return "%s m" % grouped(mm/1000.0,3)
		"in": return "%s in" % grouped(mm/25.4,2)
		"ft":
			var sixteenths: int=int(round(mm/25.4*16.0))
			var feet: int=sixteenths/(12*16)
			var rest: int=sixteenths%(12*16)
			var inches: int=rest/16
			var frac: int=rest%16
			var text="%d ft %d" % [feet,inches]
			if frac>0:
				var d := 16
				while frac%2==0:
					frac/=2
					d/=2
				text+=" %d/%d" % [frac,d]
			return text+" in"
	return "%s mm" % grouped(mm,1)

static func grouped(value: float, decimals: int) -> String:
	var negative: bool=value<0
	var text: String=("%."+str(decimals)+"f") % absf(value)
	var whole_entry: String=text.get_slice(".",0)
	var out := ""
	while whole_entry.length()>3:
		out=","+whole_entry.right(3)+out
		whole_entry=whole_entry.left(whole_entry.length()-3)
	out=whole_entry+out
	if decimals>0: out+="."+text.get_slice(".",1)
	return ("-" if negative else "")+out

## A dimensioned footprint record: stable origin and elevation (tenths of mm), width and depth,
## a quarter-turn rotation, a tolerance and a geometry revision. Display unit is metadata only.
static func footprint(origin: Array, width_tenths: int, depth_tenths: int, rotation: int=0, tolerance_tenths: int=0, elevation_tenths: int=0, display_unit: String="mm") -> Dictionary:
	return {"origin":[int(origin[0]),int(origin[1])],"elevation":elevation_tenths,"width":width_tenths,"depth":depth_tenths,
		"rotation":rotation,"tolerance":tolerance_tenths,"revision":1,"display_unit":display_unit}

## Change only the display unit; geometry and revision are untouched.
static func with_display_unit(record: Dictionary, unit: String) -> Dictionary:
	if unit not in LENGTH_UNITS: return record
	var copy: Dictionary=record.duplicate(true)
	copy.display_unit=unit
	return copy

## Change geometry: bumps the revision so later references can detect it.
static func revise(record: Dictionary, changes: Dictionary) -> Dictionary:
	var copy: Dictionary=record.duplicate(true)
	for key in changes:
		if key in ["origin","elevation","width","depth","rotation","tolerance"]: copy[key]=changes[key]
	copy.revision=int(record.revision)+1
	return copy

## Rotated extent in tenths of mm: quarter turns swap width and depth.
static func extent(record: Dictionary) -> Vector2i:
	return Vector2i(record.depth,record.width) if int(record.rotation)%2==1 else Vector2i(record.width,record.depth)

## Whether a measured size fits the record within its tolerance.
static func within_tolerance(record: Dictionary, measured_width: int, measured_depth: int) -> bool:
	var size: Vector2i=extent(record)
	return absi(size.x-measured_width)<=int(record.tolerance) and absi(size.y-measured_depth)<=int(record.tolerance)

static func valid_footprint(value) -> bool:
	if not value is Dictionary: return false
	var origin=value.get("origin")
	if not origin is Array or origin.size()!=2 or not origin.all(func(v): return whole(v,-MAX_TENTHS,MAX_TENTHS)): return false
	if not whole(value.get("elevation"),-MAX_TENTHS,MAX_TENTHS) or not whole(value.get("width"),1,MAX_TENTHS) or not whole(value.get("depth"),1,MAX_TENTHS): return false
	if not whole(value.get("rotation"),0,3) or not whole(value.get("tolerance"),0,MAX_TENTHS) or not whole(value.get("revision"),1,2147483647): return false
	return value.get("display_unit") in LENGTH_UNITS

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value
