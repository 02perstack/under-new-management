extends RefCounted

## HF-19: one precise internal length and mass representation.
## Lengths are stored as whole tenths of a millimetre (int), masses as whole grams (int),
## so changing the display unit never rewrites the stored value.
## Accepted length input: metres, centimetres, millimetres, feet, decimal and fractional inches,
## mixed forms such as `10 ft 6 in`, `10' 6"`, `5 3/4 in` and `10 ft 6 1/2 in`.
## Accepted mass input: kg, g, t and lb (with oz).

const TENTHS_PER_MM := 10
const MM_PER := {"mm":1.0,"cm":10.0,"m":1000.0,"in":25.4,"ft":304.8}
const MAX_TENTHS := 10000000000  # 1,000 km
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

## Splits text into number/unit pairs and sums them in the base unit of `table`.
## Units must appear in descending size when mixed (ft before in, lb before oz) and only once.
static func parse_quantity(text: String, table: Dictionary) -> Dictionary:
	var source: String=text.strip_edges().to_lower()
	# #1044: a comma only groups thousands (1,500 mm). "1,5 m" is refused, not read as 15 m; no locale guess.
	if source.count(",")!=RegEx.create_from_string("(?<=\\d),(?=\\d{3}(?!\\d))").search_all(source).size():
		return {"error":"Use a point for decimals, for example 1.5 m."}
	source=source.replace(",","")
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

## HF-19: a site may keep the exact typed tile length (tenths of a mm) beside the whole-cm tile the
## simulation uses; the two must agree, so the exact entry survives saving and reopening.
static func valid_tile_tenths(site: Dictionary) -> bool:
	if not site.has("tile_tenths"): return true
	return whole(site.tile_tenths,2500,50000) and whole(site.get("tile_cm"),25,500) and roundi(float(site.tile_tenths)/100.0)==int(site.tile_cm)

## #16: the plan image calibration saved with a scaled site: file name only, real size, tile offset and quarter turns.
static func valid_underlay(site: Dictionary) -> bool:
	if not site.has("underlay"): return true
	var u=site.underlay
	return whole(site.get("tile_cm"),25,500) and u is Dictionary and u.get("image") is String and not u.image.is_empty() and u.image.length()<=120 \
		and u.image==u.image.get_file() and whole(u.get("width_tenths"),1,MAX_TENTHS) and whole(u.get("depth_tenths"),1,MAX_TENTHS) \
		and u.get("offset") is Array and u.offset.size()==2 and u.offset.all(func(v): return whole(v,-24,24)) and whole(u.get("turns"),0,3)

## 32004 -> "3,200.4 mm"
static func format_mm(tenths: int) -> String:
	var whole_mm: String=str(tenths/TENTHS_PER_MM)
	var grouped: String=""
	for i in whole_mm.length():
		if i>0 and (whole_mm.length()-i)%3==0: grouped+=","
		grouped+=whole_mm[i]
	return "%s.%d mm" % [grouped,tenths%TENTHS_PER_MM]

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value
