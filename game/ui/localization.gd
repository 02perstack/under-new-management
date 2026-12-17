extends RefCounted
## Localisation pilot: Spanish with English fallback. English source text is the message key, so
## anything without a Spanish entry shows in English. Catalogue rows are keyed by catalogue id at
## display time (ACC-022); simulation-composed messages are translated through EventText templates, then the remaining Es.PATTERNS.

const Es=preload("res://game/ui/localization_es.gd")
const PILOT={
	"Unlock next":"Próximo desbloqueo","Goal met":"Objetivo cumplido","Team overview":"Resumen del equipo",
	"Current site":"Planta actual","Awaiting payment":"Pendiente de cobro",
	"Hold Alt to show crew numbers":"Mantén Alt para ver los números del equipo",
	"Cash after purchase %s":"Caja tras la compra %s",
	"%s upfront · %s rent per shift":"%s iniciales · %s de alquiler por turno",
	"No changes made. Choose training from the crew sheet.":"Sin cambios. Elige la formación en la ficha del equipo.",
	"Accept a job to start the line. Follow the order to dispatch. Upgrade after delivery.":"Acepta un pedido y sigue su recorrido hasta el envío. Mejora después de la entrega.",
	"%d shipped  /  %d on time  /  %d late  /  %d still overdue":"%d enviados  /  %d a tiempo  /  %d tarde  /  %d pendientes con retraso",
	"DISTRICT CONTRACT FULFILLED":"CONTRATO DEL DISTRITO CUMPLIDO",
	"Continue":"Continuar","New game":"Nueva partida","Load game":"Cargar partida",
	"Settings":"Ajustes","Credits":"Créditos","Quit":"Salir","Back":"Volver",
	"Quit Under New Management?":"¿Salir de Under New Management?",
	"Under New Management: A Matter of Process\nBuilt with Godot Engine. See the accompanying licence and third-party notices.":"Under New Management: A Matter of Process\nCreado con Godot Engine. Consulta la licencia y los avisos de terceros adjuntos.",
	"Casual Factory":"Fábrica casual","Today's challenge":"Reto del día","Workshop":"Taller","Sandbox":"Modo libre",
	"SHIFT GOALS":"OBJETIVOS DEL TURNO","Shift goals":"Objetivos del turno","DONE · %s":"HECHO · %s","MISSED · %s":"FALLADO · %s",
	"New shift goal: %s":"Nuevo objetivo del turno: %s","Deliver %d orders before mid-shift":"Entrega %d pedidos antes de la mitad del turno",
	"No late deliveries for the rest of the shift":"Ninguna entrega tardía el resto del turno","Ship one more order before the shift ends":"Envía un pedido más antes del final del turno",
	"Display and accessibility":"Pantalla y accesibilidad","Audio":"Audio",
	"Controls and shortcuts":"Controles y atajos",
	"Resume":"Reanudar","Save game":"Guardar partida","Main menu":"Menú principal",
	"Start":"Comenzar","Back to floor":"Volver a la fábrica",
	"Export portable save…":"Exportar partida portátil…","Import portable save…":"Importar partida portátil…"
}
const Packs=preload("res://game/ui/translation_pack.gd")
const Learning=preload("res://game/ui/learning_es.gd")
const EventText=preload("res://game/sim/event_text.gd")
const TABLES=[PILOT,Es.UI,Es.EVENTS,Es.HUD,Es.CREW,Es.CATALOGUE,Es.PLACE,Es.REPORT,Es.POLISH,Es.INVESTIGATION,Es.PLANNER,Es.PRODUCTION,Es.STATEMENTS,Es.RITUALS,Es.CLASSROOM,Learning.TEXT]

static var installed: Translation
static var pack_translations: Array=[]
static var locale_packs: Dictionary={}

static func formats() -> Dictionary:
	return locale_packs.get(TranslationServer.get_locale(),{}).get("formats",{})

static func symbol() -> String:
	return formats().get("symbol",currency)

static func decimal_mark() -> String:
	return "," if spanish() else formats().get("decimal",".")

static func suffix_money() -> bool:
	return spanish() or formats().get("position","before")=="after"

static var compiled: Array=[]

static func install() -> void:
	if installed!=null: TranslationServer.remove_translation(installed)
	var translation=Translation.new()
	translation.locale="es"
	for table in TABLES:
		for key in table: translation.add_message(key,table[key])
	TranslationServer.add_translation(translation)
	installed=translation
	load_packs()

## #154: installed translation packs, each in its own locale.
static func load_packs() -> void:
	for translation in pack_translations: TranslationServer.remove_translation(translation)
	pack_translations.clear()
	locale_packs.clear()
	for pack in Packs.installed():
		var translation=Translation.new()
		translation.locale=pack.locale
		locale_packs[translation.locale]=pack
		pack["numbered"]={}
		for key in pack.messages:
			var compiled_message=Packs.numbered(key,pack.messages[key])
			if compiled_message.is_empty():
				translation.add_message(key,pack.messages[key])
			else:
				pack.numbered[key]=compiled_message
		TranslationServer.add_translation(translation)
		pack_translations.append(translation)

## [locale, name] for every language the player can choose.
static func languages() -> Array:
	return [["en","English"],["es","Español"]]+Packs.installed().map(func(pack): return [pack.locale,pack.name])

static func select_locale(locale: String) -> bool:
	if not languages().any(func(row): return row[0]==locale): return false
	TranslationServer.set_locale(locale)
	return true

static func spanish() -> bool:
	return TranslationServer.get_locale()=="es"

## #75: display preferences. Neither is ever written to a save or read by the simulation.
const CURRENCIES=["$","€","£"]
static var currency: String="$"
static var feet: bool=false
static var length_pattern: RegEx
static var amount_pattern: RegEx

## The one formatter for composed text (#75): the chosen currency symbol, and metric lengths in feet or
## inches when asked. By default the text is returned unchanged. Safe to apply twice.
## shortcut: reads the measurements out of finished text, so a new unit spelling needs adding here.
static func show(text: String) -> String:
	if symbol()!="$": text=text.replace("$",symbol())
	if not feet: return text
	if length_pattern==null:
		length_pattern=RegEx.create_from_string("(?<![\\d.,])(\\d+(?:[.,]\\d+)*(?:\\s*[×–]\\s*\\d+(?:[.,]\\d+)*)*) (mm|cm|m)(?![A-Za-z0-9²³/])")
		amount_pattern=RegEx.create_from_string("\\d+(?:[.,]\\d+)*")
	var found: Array[RegExMatch]=[]
	found=length_pattern.search_all(text)
	for index in range(found.size()-1,-1,-1):
		text=text.substr(0,found[index].get_start())+imperial(found[index].get_string(1),found[index].get_string(2))+text.substr(found[index].get_end())
	return text

## "2h 5m", "45m".
static func duration(minutes: int) -> String:
	return "%dh %dm" % [minutes/60,minutes%60] if minutes>=60 else "%dm" % minutes

## "12 × 8", "m" -> "39.37 × 26.25 ft"; under a foot throughout, inches.
static func imperial(amounts: String, unit: String) -> String:
	var found: Array[RegExMatch]=amount_pattern.search_all(amounts)
	var inches: Array=found.map(func(match_): return metric_value(match_.get_string())*{"mm":1.0,"cm":10.0,"m":1000.0}[unit]/25.4)
	var small: bool=inches.all(func(value): return value<12.0)
	for index in range(found.size()-1,-1,-1):
		amounts=amounts.substr(0,found[index].get_start())+num(snappedf(inches[index] if small else inches[index]/12.0,0.01))+amounts.substr(found[index].get_end())
	return amounts+(" in" if small else " ft")

## A separator before exactly three digits groups thousands; otherwise it is the decimal sign.
static func metric_value(amount: String) -> float:
	var parts: PackedStringArray=amount.replace(",",".").split(".")
	if parts.size()>1 and parts[-1].length()==3 and parts[0]!="0": return float("".join(parts))
	if parts.size()>1: return float("".join(parts.slice(0,-1))+"."+parts[-1])
	return float(amount)

static func raw(english: String) -> String:
	if english.is_empty(): return english
	return String(TranslationServer.translate(english))

## Translates an English source string; English (the key itself) when no translation exists.
static func t(english: String) -> String:
	return show(raw(english))

## Translates a format template, then fills it. Spanish templates keep the placeholder order.
static func f(template: String, values) -> String:
	var entry=numbered_entry(template)
	return show(raw(template) % values if entry.is_empty() else fill_numbered(entry,values))

static func numbered_entry(template: String) -> Dictionary:
	if locale_packs.is_empty(): return {}
	return locale_packs.get(TranslationServer.get_locale(),{}).get("numbered",{}).get(template,{})

static func fill_numbered(entry: Dictionary, values) -> String:
	var args: Array=values if values is Array else [values]
	return entry.text % entry.order.map(func(index): return args[index])

## Whole number with the locale's digit grouping (ACC-031). English: comma groups of three
## (12,000). Spanish follows CLDR "es": a full stop groups thousands, but only from five digits
## (minimum grouping digits 2), so 9000 and 12.000. A minus sign leads in both.
static func number(value: int) -> String:
	var digits: String=str(absi(value))
	var separator: String="." if spanish() else formats().get("group",",")
	if not spanish() or digits.length()>4:
		var grouped: String=""
		while digits.length()>3:
			grouped=separator+digits.right(3)+grouped
			digits=digits.left(digits.length()-3)
		digits+=grouped
	return ("-" if value<0 else "")+digits

## Catalogue quantity for display (ACC-086): a whole value never shows ".0" ("8", not "8.0"); a fraction keeps
## its digits with the locale's decimal sign ("1.5" / "1,5"). Strings pass through unchanged.
static func num(value) -> String:
	if value is int: return number(value)
	if value is float:
		if is_finite(value) and value==floorf(value) and absf(value)<1.0e15: return number(int(value))
		var text: String=str(snappedf(value,0.001))
		return text.replace(".",decimal_mark())
	return str(value)

## Dollar amount for display (ACC-031). English keeps the existing "$12,000" form. Spanish puts the
## symbol after the amount with a non-breaking space, as Spanish style guides and CLDR "es" do for
## every currency: "12.000 $", "-1500 $". Saves and simulation text keep plain numbers.
static func money(value: int) -> String:
	if suffix_money(): return number(value)+" "+symbol()
	return symbol()+number(value)

## Signed difference (ACC-062): "+$1,200" / "-$300" in English, "+1200 $" / "-300 $" in Spanish.
static func signed_money(value: int) -> String:
	return ("-" if value<0 else "+")+money(absi(value))

## Amount with cents (ACC-062): "$12.50" / "$1,234.05" in English, "12,50 $" / "12.345,05 $" in Spanish.
static func money_cents(value: float) -> String:
	var cents: int=roundi(absf(value)*100.0)
	var whole: String=number(cents/100)
	var text: String=whole+decimal_mark()+"%02d" % (cents%100)
	return ("-" if value<0 else "")+(text+"\u00a0"+symbol() if suffix_money() else symbol()+text)

## Spanish text exists for this key in the shipped tables (used by coverage tests).
static func has_spanish(key: String) -> bool:
	for table in TABLES:
		if table.has(key) and not str(table[key]).is_empty(): return true
	return false

## Catalogue text keyed by id: catalogue.<id>.<field>. Falls back to the catalogue's English.
static func catalogue(key: String, english: String) -> String:
	var full: String="catalogue."+key
	var out: String=String(TranslationServer.translate(full))
	return english if out==full else out

static func machine_name(machine: Dictionary) -> String:
	return catalogue("%s.name" % str(machine.get("id","")),str(machine.get("name","")))

static func machine_capability(machine: Dictionary) -> String:
	return catalogue("%s.capability" % str(machine.get("id","")),str(machine.get("capability","")))

static func row_text(row: Dictionary, field: String) -> String:
	return catalogue("%s.%s" % [str(row.get("id","")),field],str(row.get(field,"")))

static func stage_name(index: int, stage: Dictionary) -> String:
	return catalogue("stage.%d.name" % index,str(stage.get("name","")))

static func stage_long(index: int, stage: Dictionary) -> String:
	return catalogue("stage.%d.long" % index,str(stage.get("long",stage.get("name",""))))

static func department_name(department: Dictionary) -> String:
	return catalogue("department.%s.name" % str(department.get("id","")),str(department.get("name","")))

## A room or site name typed into a scenario: translated when it matches a catalogue row name.
static func site_name(english: String, catalogue_data: Dictionary) -> String:
	if not spanish(): return english
	for section in ["rooms","storage","handling","packing","site"]:
		for row in catalogue_data.get(section,[]):
			if str(row.get("name",""))==english: return row_text(row,"name")
	return english

## Translates simulation-composed English text line by line (crew events, customer memory).
## B8: an order's product name on a Spanish page. Generated campaign products have entries; names a
## scenario author typed stay as written.
static func job(name: String) -> String:
	return t(name)

static func dynamic(text: String) -> String:
	if text.is_empty() or TranslationServer.get_locale()=="en": return show(text)
	var lines: PackedStringArray=text.split("\n")
	for index in lines.size(): lines[index]=line(lines[index])
	return show("\n".join(lines))


const SHORT_DAYS_ES={"Monday":"Lun","Tuesday":"Mar","Wednesday":"Mié","Thursday":"Jue","Friday":"Vie","Saturday":"Sáb","Sunday":"Dom"}

## Weekday name from the simulation calendar (English source), full or three-letter (ACC-080).
static func weekday(name: String) -> String:
	return t(name)

static func weekday_short(name: String) -> String:
	if spanish() and SHORT_DAYS_ES.has(name): return SHORT_DAYS_ES[name]
	return locale_packs.get(TranslationServer.get_locale(),{}).get("messages",{}).get(name.left(3),name.left(3))

## Weekday and day of the shift calendar: "Monday, day 3" / "lunes, día 3" (Spanish weekdays are lower case).
static func date_label(snapshot: Dictionary) -> String:
	var name: String=weekday(str(snapshot.get("weekday","")))
	return f("%s, day %d",[name.to_lower() if spanish() else name,int(snapshot.get("day",1))])

## Clock time: 24-hour in both languages.
static func clock_time(hour: int, minute: int) -> String:
	return "%02d:%02d" % [hour,minute]

## Parts of a simulation message that no Spanish entry or pattern covers (coverage tests).
static func untranslated_parts(text: String) -> Array[String]:
	var misses: Array[String]=[]
	for part in text.split("\n"): line(part,0,misses)
	return misses

## One line of simulation text. With `misses`, looks only at the Spanish tables (any locale) and
## records each fragment that has no entry or pattern.
static func line(text: String, depth: int=0, misses=null) -> String:
	if text.is_empty() or depth>6: return text
	var exact: String=spanish_entry(text) if misses!=null else raw(text)
	if not exact.is_empty() and exact!=text: return exact
	var event: Array=EventText.parse(text)
	if not event.is_empty():
		var spanish: String=spanish_entry(event[0]) if misses!=null else raw(event[0])
		var entry: Dictionary=numbered_entry(event[0]) if misses==null else {}
		if not entry.is_empty() or (not spanish.is_empty() and spanish!=event[0]):
			var values: Array=[]
			for index in event[1].size():
				var value: String=event[1][index]
				if event[2][index]=="t": value=line(value,depth+1,misses)
				elif event[2][index]=="l": value=", ".join(Array(value.split(", ")).map(func(item): return line(item,depth+1,misses)))
				values.append(value)
			if not entry.is_empty(): entry={"text":EventText.text_form(entry.text),"order":entry.order}
			return EventText.text_form(spanish) % values if entry.is_empty() else fill_numbered(entry,values)
	# The composed-message patterns are Spanish; another language keeps the English line.
	if misses==null and not spanish(): return text
	if compiled.is_empty():
		for pattern in Es.PATTERNS: compiled.append([RegEx.create_from_string(pattern[0]),pattern[1]])
	for pattern in compiled:
		var found: RegExMatch=pattern[0].search(text)
		if found==null: continue
		var out: String=pattern[1]
		for group in range(found.get_group_count(),0,-1):
			var value: String=found.get_string(group)
			if out.contains("{l%d}" % group):
				var items: PackedStringArray=value.split(", ")
				for item in items.size(): items[item]=line(items[item],depth+1,misses)
				out=out.replace("{l%d}" % group,", ".join(items))
			if out.contains("{t%d}" % group): out=out.replace("{t%d}" % group,line(value,depth+1,misses))
			out=out.replace("{%d}" % group,value)
		return out
	if text.contains(" · "):
		var parts: PackedStringArray=text.split(" · ")
		for part in parts.size(): parts[part]=line(parts[part],depth+1,misses) if not parts[part].is_empty() else ""
		return " · ".join(parts)
	if misses!=null: misses.append(text)
	return text

static func spanish_entry(text: String) -> String:
	for table in TABLES:
		if table.has(text): return str(table[text])
	return ""
