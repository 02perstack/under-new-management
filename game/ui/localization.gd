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
	"Accept an order to start the line. Follow the order to dispatch. Upgrade after delivery.":"Acepta un pedido y sigue su recorrido hasta el envío. Mejora después de la entrega.",
	"DISTRICT CONTRACT FULFILLED":"CONTRATO DEL DISTRITO CUMPLIDO",
	# #71: customer work is an order (pedido) on every screen.
	"Which order should I put first if the queue grows?":"Si crece la cola, ¿qué pedido hago primero?",
	"Order %02d":"Pedido %02d",
	"Staging is full (%d of %d). Load %s stays at packing.":"La zona de expedición está llena (%d de %d). La carga %s se queda en embalaje.",
	"Load %s is still being packed until minute %d.":"La carga %s se sigue embalando hasta el minuto %d.",
	"No floor position left for load %s: it needs %d, %d free.":"No queda sitio en el suelo para la carga %s: necesita %d y hay %d libres.",
	"Payload %d kg of %d kg: load %s adds %d kg.":"Carga útil %d kg de %d kg: la carga %s añade %d kg.",
	"Reorder it, or reserve a smaller quantity.":"Vuelve a pedirlo o reserva una cantidad menor.",
	"Ship a staged load, or add staging space.":"Expide una carga que ya esté en expedición o añade espacio allí.",
	"Move it to staging first.":"Llévala antes a expedición.",
	"Pick another load.":"Elige otra carga.",
	"Leave a load for the next shipment, or choose a larger vehicle.":"Deja una carga para el próximo envío o elige un vehículo mayor.",
	"Move a packed load to staging first.":"Lleva antes una carga embalada a expedición.",
	"Open the picking shift practice site to try them.":"Abre la planta de práctica de preparación de pedidos para probarlos.",
	"Start the next shift for new picks.":"Empieza el próximo turno para tener preparaciones nuevas.",
	"Pick the shift's orders first.":"Prepara antes los pedidos del turno.",
	"Choose Compare scanning with paper, then run the shift.":"Elige comparar el escaneo con el papel y haz correr el turno.",
	"Wait for one to finish their task.":"Espera a que alguien termine su tarea.",
	"Look into this late order first: %s.":"Revisa primero este pedido con retraso: %s.",
	"Every promise was kept. The shift report shows what to improve next.":"Se cumplieron todas las promesas. El informe del turno muestra qué mejorar ahora.",
	"Inspect the late order":"Inspeccionar el pedido con retraso",
	"Nothing is waiting in a queue. Orders in production: %d.":"No hay nada esperando en cola. Pedidos en producción: %d.",
	"ORDER TICKET":"FICHA DE PEDIDO",
	"Pick an order and watch the crew make it. You can pause to build.":"Elige un pedido y observa al equipo. Puedes pausar para construir.",
	"Deliver three orders and finish a Mk 2 upgrade.":"Entrega tres pedidos y completa una mejora Mk 2.",
	"Deliver eight orders and build a fourth machine.":"Entrega ocho pedidos e instala una cuarta máquina.",
	"Deliver on time from three sites and reach twenty on-time orders.":"Entrega a tiempo desde tres sedes y alcanza veinte entregas puntuales.",
	"Start more orders at every step, so that no machine or operator is left idle.":"Iniciar más pedidos en cada paso, para que ninguna máquina ni operario quede parado.",
	"Six days for an order that takes under an hour":"Seis días para un pedido que lleva menos de una hora",
	"Right: hands-on time is 54 of 2,880 minutes, so the order spends over 98% of its life waiting.":"Correcto: el tiempo de trabajo son 54 de 2.880 minutos, así que el pedido pasa más del 98% de su vida esperando.",
	"Follow some real orders through, timing each step and each queue.":"Seguir algunos pedidos reales, midiendo cada paso y cada cola.",
	"Observed process time, the orders waiting and who signals each move, at every step, are the raw material of a map.":"El tiempo de proceso observado, los pedidos en espera y quién da la señal de cada movimiento son la materia prima de un mapa.",
	"It treats one wait but not why orders arrive in a lump of 10.":"Trata una espera pero no por qué los pedidos llegan en bloques de 10.",
	"Time real orders again the same way and compare with 2,880 minutes.":"Volver a medir pedidos reales igual y compararlos con los 2.880 minutos.",
	"What you just did is Value Stream Mapping: follow one order from request to delivery, separating the time it is worked on from the time it waits. The Value stream page on the desk shows the same split for your own orders.":"Lo que acabas de hacer es el Mapa de Flujo de Valor: seguir un pedido desde la solicitud hasta la entrega, separando el tiempo en que se trabaja del tiempo en que espera. La página Flujo de valor del escritorio muestra la misma división para tus pedidos.",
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
const WorkplaceCatalogue=preload("res://game/sim/workplace_catalogue.gd")
const TABLES=[PILOT,Es.UI,Es.EVENTS,Es.HUD,Es.CREW,Es.CATALOGUE,Es.PLACE,Es.REPORT,Es.POLISH,Es.INVESTIGATION,Es.PLANNER,Es.PRODUCTION,Es.STATEMENTS,Es.RITUALS,Es.CLASSROOM,Learning.TEXT,Es.MODELS]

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

## The language a first launch opens in: the computer's or browser's when the game ships it. A stored choice wins.
static func system_locale(language: String=OS.get_locale_language()) -> String:
	return "es" if language=="es" else "en"

static func spanish() -> bool:
	return TranslationServer.get_locale()=="es"

## #75: display preferences. Neither is ever written to a save or read by the simulation.
const CURRENCIES=["$","€","£"]
static var currency: String="$"
static var feet: bool=false
static var length_pattern: RegEx
static var amount_pattern: RegEx
static var order_pattern: RegEx
static var revision_pattern: RegEx

## The one formatter for composed text (#75): the chosen currency symbol, and metric lengths in feet or
## inches when asked. By default the text is returned unchanged. Safe to apply twice.
## shortcut: reads the measurements out of finished text, so a new unit spelling needs adding here.
static func show(text: String) -> String:
	if symbol()!="$": text=text.replace("$",symbol())
	# #71: scenario ledgers and saves key an order as "Job 1"; the player reads "Order 01", as everywhere else.
	if text.contains("Job "):
		if order_pattern==null: order_pattern=RegEx.create_from_string("\\bJob (\\d+)\\b")
		var refs: Array[RegExMatch]=order_pattern.search_all(text)
		for index in range(refs.size()-1,-1,-1):
			text=text.substr(0,refs[index].get_start())+raw("Order %02d") % refs[index].get_string(1).to_int()+text.substr(refs[index].get_end())
	if text.contains("1 "): text=one(text)
	if text.contains("@"): # an item and its revision are stored as SEALANT@1
		if revision_pattern==null: revision_pattern=RegEx.create_from_string("\\b([A-Z][A-Za-z0-9_-]*)@(\\d+)\\b")
		text=revision_pattern.sub(text,"$1 rev $2",true)
	if not feet: return text
	if length_pattern==null:
		length_pattern=RegEx.create_from_string("(?<![\\d.,])(\\d+(?:[.,]\\d+)*(?:\\s*[×–]\\s*\\d+(?:[.,]\\d+)*)*) (mm|cm|m)(?![A-Za-z0-9²³/])")
		amount_pattern=RegEx.create_from_string("\\d+(?:[.,]\\d+)*")
	var found: Array[RegExMatch]=[]
	found=length_pattern.search_all(text)
	for index in range(found.size()-1,-1,-1):
		text=text.substr(0,found[index].get_start())+imperial(found[index].get_string(1),found[index].get_string(2))+text.substr(found[index].get_end())
	return text

## #1004: "1 orders" reads "1 order", and "1 pedidos abiertos" "1 pedido abierto". A number that names something
## ("Shift 1 orders") or belongs to a pair ("0 of 1 orders", "2 × 1 tiles") keeps the plural.
## shortcut: works on finished text from these word lists, so a new counted noun needs adding here.
const ONE={"orders":"order","differences":"difference","batches":"batch","units":"unit","tiles":"tile","minutes":"minute","days":"day","deliveries":"delivery","machines":"machine","people":"person","workers":"worker","operators":"operator","lots":"lot","items":"item","kits":"kit","stations":"station","qualifications":"qualification","alerts":"alert","vehicles":"vehicle","hours":"hour","tasks":"task","learners":"learner","jobs":"job","pallets":"pallet","slots":"slot","steps":"step","gaps":"gap","seconds":"second","components":"component","promises":"promise","visits":"visit","trips":"trip","scenarios":"scenario","invoices":"invoice","customers":"customer","returns":"return","samples":"sample","defects":"defect","containers":"container","points":"point","incidents":"incident"}
const ONE_ES=["pedidos","diferencias","lotes","unidades","casillas","minutos","días","entregas","máquinas","personas","trabajadores","operarios","artículos","kits","estaciones","puestos","cualificaciones","alertas","vehículos","horas","tareas","alumnos","trabajos","palés","ranuras","huecos","pasos","segundos","componentes","promesas","visitas","viajes","escenarios","facturas","clientes","devoluciones","muestras","defectos","contenedores","puntos","incidentes","turnos","entregados","enviados","abiertos","libres","afectados","cualificados"]
static var one_pattern: RegEx
static var one_pattern_es: RegEx

static func one(text: String) -> String:
	if one_pattern==null:
		const APART="(?<![\\w.,:/#+–\\-]|× |by |of |to |de |por |[Ss]hift |[Tt]urno |[Dd]ay |[Ss]lot |[Ss]eed |[Tt]ier |[Ll]ot |[Ll]oad |[Oo]rder |[Mm]inute |[Mm]inuto |[Ww]eek |[Mm]onth |[Rr]evision |[Vv]ersion )1 "
		one_pattern=RegEx.create_from_string(APART+"((?:new |open |more |customer |late |delivered |unpaid |qualified |active )*)(%s)\\b( are\\b| were\\b| have\\b)?" % "|".join(ONE.keys()))
		one_pattern_es=RegEx.create_from_string(APART+"(%s)\\b((?: [a-záéíóúñ]+(?:[aeio]d[oa]s|iertos|iertas|istos|istas|ibles|ibres|uevos|uevas|ientes))*)" % "|".join(ONE_ES))
	var es: bool=spanish()
	var found: Array[RegExMatch]=(one_pattern_es if es else one_pattern).search_all(text)
	for index in range(found.size()-1,-1,-1):
		var counted: RegExMatch=found[index]
		var words: String
		if es:
			var noun: String=counted.get_string(1)
			noun=noun.trim_suffix("ones")+"ón" if noun.ends_with("ones") else noun.trim_suffix("es") if noun.ends_with("dades") or noun.ends_with("dores") else noun.trim_suffix("s")
			words=noun+"".join(Array(counted.get_string(2).split(" ",false)).map(func(word): return " "+word.trim_suffix("s")))
		else:
			words=counted.get_string(1)+ONE[counted.get_string(2)]+{" are":" is"," were":" was"," have":" has"}.get(counted.get_string(3),"")
		text=text.substr(0,counted.get_start())+"1 "+words+text.substr(counted.get_end())
	return text

## "2h 5m", "2h", "45m".
static func duration(minutes: int) -> String:
	if minutes<60: return "%dm" % minutes
	return "%dh %dm" % [minutes/60,minutes%60] if minutes%60>0 else "%dh" % (minutes/60)

static var long_pattern: RegEx
static var point_pattern: RegEx

## #71: an hour or more reads "2h 5m" in every composed message. The English text says which numbers are lengths
## of time; the same numbers then change in the shown text. Clock minutes ("due 120m", "at 120m"), ranges and
## sums keep their minutes, so they still match the shift clock and add up, as do pairs that share one unit.
## shortcut: reads finished text, so a new way to write a clock minute needs adding to point_pattern.
static func hours(shown: String, english: String) -> String:
	if long_pattern==null:
		long_pattern=RegEx.create_from_string("(?<![\\w.,:$+\\-−–/×÷=])(\\d+)( ?min| minutes| minutos|m)(?![\\w²³/–\\-]| [/×÷=+−–])")
		point_pattern=RegEx.create_from_string("(?i)(?:\\b(?:at|due|until|since|from|to|finished|finishes|eta|paid|opened|same|under|waits) |\\d of (?:the )?|[+\\-−–/×÷=] +|\\b(?:order|report) \\d+ · )$")
	var tokens: Array[RegExMatch]=long_pattern.search_all(shown)
	var long: Callable=func(found: RegExMatch) -> bool: return found.get_string(1).to_int()>=60
	if not tokens.any(long): return shown
	var lengths: Dictionary={}
	var points: Dictionary={}
	for found in long_pattern.search_all(english):
		if not long.call(found): continue
		var before: String=english.substr(0,found.get_start()).get_slice("\n",english.substr(0,found.get_start()).count("\n"))
		var after: String=english.substr(found.get_end())
		if [" = "," ÷ "].any(func(sign): return (before+after.get_slice("\n",0)).contains(sign)): continue
		var stamp: bool=before.strip_edges().is_empty() and (after.begins_with(" ·") or after.begins_with("  "))
		var measured: bool=["ago","after delivery","earlier","into"].any(func(word): return after.begins_with(" "+word))
		# "100m to 200m" is two clock times. A number that is a clock time anywhere in the text stays in minutes.
		var ranged: bool=after.begins_with(" to ") and after.substr(4,1).is_valid_int()
		if not measured and (stamp or ranged or point_pattern.search(before)!=null): points[found.get_string(1)]=true
		else: lengths[found.get_string(1)]=true
	for index in range(tokens.size()-1,-1,-1):
		var found: RegExMatch=tokens[index]
		if lengths.has(found.get_string(1)) and not points.has(found.get_string(1)): shown=shown.substr(0,found.get_start())+duration(found.get_string(1).to_int())+shown.substr(found.get_end())
	return shown

## G-037: the calendar day on screen, set by main.gd. A time on another day names its weekday.
static var today: int=0
## Names in this shop that read like a moment, kept as typed; set by main.gd.
static var typed_names: Array=[]
static var moment_pattern: RegEx
static var moment_pattern_es: RegEx
static var number_pattern: RegEx

## The wall clock at a minute of the game: "11:10", or "08:00 (Tue)" when that is not today. The shift opens at 08:00, as in
## simulation.gd:OPENING_CLOCK_MINUTE, which cannot be loaded here: the simulation loads this file.
static func clock(minute: int) -> String:
	var at: int=minute+480
	var day: int=floori(at/1440.0)
	return clock_time(posmod(at,1440)/60,posmod(at,60))+("" if day==today else " (%s)" % weekday_short(SHORT_DAYS_ES.keys()[posmod(day,7)]))

## G-037: composed text writes a moment as "minute 190" or "due 190m"; the player reads it as a time on the shift clock.
## The English text says which numbers are moments: lengths, "minute 3 of 60" and the periods in the books keep their minutes.
## shortcut: reads finished text, so a new way to write a moment needs adding here, and a translation pack keeps its minutes.
## Names a player typed for this shop stay as typed (#1448).
static func clocks(shown: String, english: String) -> String:
	if not has_moment(english): return shown
	var held: Array=typed_names.filter(func(name): return english.contains(name))
	for index in held.size():
		shown=shown.replace(held[index],char(0xE000+index))
		english=english.replace(held[index],char(0xE000+index))
	shown=clock_times(shown,english)
	for index in held.size(): shown=shown.replace(char(0xE000+index),held[index])
	return shown

static func has_moment(text: String) -> bool:
	if moment_pattern==null:
		moment_pattern=RegEx.create_from_string("(?im)\\bminute (\\d+)\\b(?! of \\d)(?:(?: to |–|-)(?:minute )?(\\d+)\\b(?!%| ?min| ?m\\b))?"
			+"|(?:(?<!slows )\\bat|\\bdue|\\buntil|\\bsince|\\bETA|\\bfinishe[sd]|\\b(?:check|verify|service|scheduled|booked) from) (\\d+)m\\b(?! (?:into|earlier|after|before|late|later|per|of|ago)\\b)(?: to (\\d+)m\\b)?"
			+"|\\b(\\d+)m–(\\d+)m\\b|^(\\d+)m(?= {3}| ·)")
		moment_pattern_es=RegEx.create_from_string("(?i)\\b(en el min(?:uto)?|el min(?:uto)?|al min(?:uto)?|del min(?:uto)?|minuto) (\\d+)\\b(?! de \\d)(?:( al? |–|-)(?:minuto )?(\\d+)\\b(?!%| ?min| ?m\\b))?"
			+"|(?:\\b(para los|en los|a los|en|de|a|desde|hasta|para) )?\\b(\\d+) ?(?:min|m)\\b|(?:\\b(de) )?\\b(\\d+)(?=(?:–| a )\\d+ ?(?:min|m)\\b)")
	return moment_pattern.search(text)!=null

## The names a player typed for this shop. Hardly any holds a moment, so the list is nearly always empty.
static func keep_typed(names: Array) -> void:
	typed_names=names.filter(func(name): return has_moment(name) or moment_pattern_es.search(name)!=null)

static func clock_times(shown: String, english: String) -> String:
	var moments: Array[RegExMatch]=moment_pattern.search_all(english)
	if moments.is_empty(): return shown
	if TranslationServer.get_locale().begins_with("en"): # also "en_US", before a language is chosen
		for index in range(moments.size()-1,-1,-1):
			var found: RegExMatch=moments[index]
			for group in range(found.get_group_count(),0,-1):
				if found.get_start(group)<0: continue
				var from: int=found.get_start(group)-(7 if group<3 and shown.substr(found.get_start(group)-7,7).to_lower()=="minute " else 0)
				shown=shown.substr(0,from)+clock(found.get_string(group).to_int())+shown.substr(found.get_end(group)+(0 if group<3 else 1))
		return shown
	if not spanish(): return shown
	# A length and a moment can be the same number ("20m of work, ETA 20m"). Spanish texts keep the order of the English
	# ones, so the n-th 20 there is the n-th 20 here, as long as both texts hold as many.
	var numbers: Dictionary={}
	var there: Dictionary=number_spots(english)
	var here: Dictionary=number_spots(shown)
	for found in moments:
		for group in range(3,found.get_group_count()+1):
			var one: String=found.get_string(group)
			if not one.is_empty(): numbers.get_or_add(one,[]).append(there[one].find(found.get_start(group)))
	var places: Array[RegExMatch]=moment_pattern_es.search_all(shown)
	for index in range(places.size()-1,-1,-1):
		var found: RegExMatch=places[index]
		var named: bool=found.get_start(2)>=0
		var number: String=found.get_string(2)+found.get_string(6)+found.get_string(8)
		if not named and not numbers.has(number): continue
		if not named and here[number].size()==there[number].size() and not here[number].find(maxi(found.get_start(6),found.get_start(8))) in numbers[number]: continue
		var lead: String=(found.get_string(1)+found.get_string(5)+found.get_string(7)).to_lower().trim_suffix("uto").trim_suffix("min").strip_edges()
		var words: String=time_es(lead,number.to_int())
		if found.get_start(4)>=0: words+=" "+time_es("a",found.get_string(4).to_int()) if found.get_string(3).begins_with(" ") else "–"+clock(found.get_string(4).to_int())
		shown=shown.substr(0,found.get_start())+words+shown.substr(found.get_end())
	return shown

## Where each number stands in a text: {"20": [4, 31]}.
static func number_spots(text: String) -> Dictionary:
	if number_pattern==null: number_pattern=RegEx.create_from_string("\\d+")
	var out: Dictionary={}
	for found in number_pattern.search_all(text): out.get_or_add(found.get_string(),[]).append(found.get_start())
	return out

## "en el minuto 190" is "a las 11:10"; one o'clock takes "la".
static func time_es(lead: String, minute: int) -> String:
	const LEADS={"en el":"a","en los":"a","en":"a","a los":"a","al":"a","a":"a","el":"","del":"de","de":"de","desde":"desde","hasta":"hasta","para":"para","para los":"para"}
	var article: String="la " if posmod(minute+480,1440)/60==1 else "las "
	return (LEADS[lead]+" " if not LEADS.get(lead,"").is_empty() else "")+(article if LEADS.has(lead) else "")+clock(minute)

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
	var english: String=template % values
	return show(hours(clocks(raw(template) % values if entry.is_empty() else fill_numbered(entry,values),english),english))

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

## A number typed by a player, or null when it is none or can mean two. Thousands marks count only in the language's own
## style and in whole groups of three ("8,000", in Spanish "8.000"); any other comma or full stop is the decimal mark.
static func typed_number(text: String) -> Variant:
	var clean: String=text.strip_edges().replace("−","-")
	if two_meanings(clean): return null
	var mark: String="." if decimal_mark()=="," else ","
	if RegEx.create_from_string("^-?[1-9]\\d{0,2}(\\%s\\d{3})+(\\%s\\d+)?$" % [mark,decimal_mark()]).search(clean)!=null: clean=clean.replace(mark,"")
	clean=clean.replace(",",".")
	return float(clean) if clean.is_valid_float() else null

## "8.000" typed in an English game: 8, or 8,000 as other languages write it? "1.125" is a plain decimal, for nobody groups so.
static func two_meanings(clean: String) -> bool:
	return RegEx.create_from_string("^-?[1-9]\\d{0,2}\\%s\\d\\d0$" % decimal_mark()).search(clean)!=null

## A whole number typed by a player, or null. No decimals are expected here, so a mark or space before three digits groups thousands.
static func typed_whole(text: String) -> Variant:
	var clean: String=text.strip_edges().replace("−","-")
	if RegEx.create_from_string("^-?[1-9]\\d{0,2}([., ])\\d{3}(\\1\\d{3})*$").search(clean)!=null: clean=clean.replace(",","").replace(".","").replace(" ","")
	return clean.to_int() if clean.is_valid_int() else null

## What to tell a player whose entry typed_number refused: the right form, with their own figures where they can be guessed.
static func number_help(text: String) -> String:
	var clean: String=text.strip_edges().replace("−","-")
	if two_meanings(clean): return f("%s can mean two numbers. Write %s or %s.",[clean,num(float(clean.replace(",","."))),number(typed_whole(clean))])
	return f("Enter a number like %s.",[number(12345)+decimal_mark()+"5"])

## A read number as its box shows it again: typed_number reads it back unchanged.
static func typed_text(value) -> String:
	return str(value).trim_suffix(".0").replace(".",decimal_mark())

## Dollar amount for display (ACC-031). English keeps the existing "$12,000" form. Spanish puts the
## symbol after the amount with a non-breaking space, as Spanish style guides and CLDR "es" do for
## every currency: "12.000 $", "-1500 $". Saves and simulation text keep plain numbers.
static func money(value: int) -> String:
	if value<0: return "-"+money(-value)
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

## The name of a room, rack, dock door, vehicle, yard or machine, for display only: saves keep the English one. A name the
## game gives (a catalogue row, a name in Es.PLACES, or either with a number or rack letter after it) is
## translated; any other name was typed by somebody and stays as written.
static func site_name(english: String) -> String:
	if not spanish(): return english
	var base: String=english
	var tail: String=""
	for attempt in 2:
		if Es.PLACES.has(base): return str(Es.PLACES[base])+tail
		for section in ["rooms","storage","handling","packing","site","machines"]:
			for row in WorkplaceCatalogue.data().get(section,[]):
				if str(row.get("name",""))==base: return row_text(row,"name")+tail
		var space: int=english.rfind(" ")
		if space<1 or space==english.length()-1: break
		tail=english.substr(space)
		var number: String=tail.substr(2) if tail.unicode_at(1)>=65 and tail.unicode_at(1)<=90 else tail.substr(1)
		if not number.is_empty() and not number.is_valid_int(): break
		base=english.left(space)
	return english

## Translates simulation-composed English text line by line (crew events, customer memory).
## B8: an order's product name on a Spanish page. Generated campaign products and the orders of the shipped cases have
## entries, with or without a number after them; names a scenario author typed stay as written.
static func job(name: String) -> String:
	var out: String=raw(name)
	return show(out if out!=name else site_name(name))

## `own_minutes` is for a lesson that counts minutes from its own start: they are not times on the shift clock.
static func dynamic(text: String, own_minutes: bool=false) -> String:
	if text.is_empty() or TranslationServer.get_locale()=="en": return show(hours(text if own_minutes else clocks(text,text),text))
	var lines: PackedStringArray=text.split("\n")
	for index in lines.size(): lines[index]=line(lines[index])
	return show(hours("\n".join(lines) if own_minutes else clocks("\n".join(lines),text),text))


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
				elif event[2][index]=="o" and misses==null: value=site_name(value)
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
	return text if misses!=null else site_name(text)

static func spanish_entry(text: String) -> String:
	for table in TABLES:
		if table.has(text): return str(table[text])
	return ""
