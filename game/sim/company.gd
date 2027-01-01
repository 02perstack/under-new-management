extends RefCounted
## #1303: the player's company, optional in business state: a name and a sign colour from a fixed set.
## Old saves have neither and stay unnamed.

const MAX_NAME=24
## Every colour keeps cream sign text at 4.5:1 or better (tests/company_name_tests.gd).
const SIGN_TEXT=Color("fff6e0")
const SIGNS=[["Teal",Color("1f5a55")],["Navy",Color("24406e")],["Brick",Color("8a3324")],["Forest",Color("2f5d2a")],["Plum",Color("5b2a5e")],["Charcoal",Color("333a3f")]]

static func name_of(state: Dictionary) -> String:
	return str(state.get("business",{}).get("company",""))

static func colour_of(state: Dictionary) -> Color:
	return SIGNS[int(state.get("site",{}).get("look",{}).get("colour",state.get("business",{}).get("sign",0)))][1]

## #1940: a builder chose the colour for this site, so signs, vehicles and clothing wear it.
static func chosen(state: Dictionary) -> bool: return state.get("site",{}).get("look",{}).has("colour")

## Trimmed, printable and short enough for the sign; an empty name leaves the business unnamed.
static func clean(text: String) -> String:
	var out: String=""
	for i in text.length():
		if text.unicode_at(i)>=32 and text.unicode_at(i)!=127: out+=text[i]
	return out.strip_edges().left(MAX_NAME).strip_edges()

static func set_company(state: Dictionary, text: String, sign: int) -> void:
	var named: String=clean(text)
	if named.is_empty() or not state.has("business"): return
	state.business.company=named
	state.business.sign=clampi(sign,0,SIGNS.size()-1)

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return false
	if not business.has("company") and not business.has("sign"): return true
	var named=business.get("company")
	var sign=business.get("sign")
	return named is String and not named.is_empty() and clean(named)==named and (sign is int or sign is float) and sign==floor(sign) and sign>=0 and sign<SIGNS.size()
