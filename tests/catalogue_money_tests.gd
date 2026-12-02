extends SceneTree
## Build 9 integration: the Build catalogue shows budgets, price chips, the detail price and the Place
## action in the locale's money format (ACC-031 L.money), in English and in Spanish.

const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)


func run() -> void:
	root.size=Vector2i(1280,800)
	for locale in ["en","es"]:
		await catalogue_prices(locale)
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: Build catalogue budget, price chips, detail price and Place action use $12,000 in English and 12.000 $ in Spanish, never a leading $ in Spanish.")
	quit(1 if not failures.is_empty() else 0)


func money_texts(node: Node, out: Array) -> void:
	if (node is Label or node is Button) and str(node.text).contains("$") and node.is_visible_in_tree():
		out.append(str(node.text))
	for child in node.get_children():
		money_texts(child,out)


func catalogue_prices(locale: String) -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# The shell applies the saved settings (English by default) on load, so choose the locale after it.
	check(L.select_locale(locale),"%s: locale selected" % locale)
	game.reset_shift(false)
	game.shell.enter_session()
	game.open_build_catalogue()
	for i in 3: await process_frame
	var screen=game.build_catalogue
	check(screen.visible and not screen.cards.is_empty(),"%s: catalogue shows cards" % locale)
	var cash: int=int(game.model.s.cash)
	check(screen.budget_value.text==L.money(cash),"%s: budget is %s, got %s" % [locale,L.money(cash),screen.budget_value.text])
	var texts: Array=[]
	money_texts(screen,texts)
	check(texts.size()>=3,"%s: price chips, detail price and Place action are on screen (%d found)" % [locale,texts.size()])
	var leading: RegEx=RegEx.create_from_string("\\$-?\\d")
	var trailing: RegEx=RegEx.create_from_string("\\d \\$")
	var comma: RegEx=RegEx.create_from_string("\\d,\\d{3}")
	for text in texts:
		if locale=="es":
			check(leading.search(text)==null,"es: no leading $ before an amount: "+text)
			check(comma.search(text)==null,"es: no English comma grouping: "+text)
		else:
			check(trailing.search(text)==null,"en: no $ after an amount: "+text)
	var place: String=screen.place_button.text
	if locale=="es":
		check(place.begins_with("Colocar · ") and place.ends_with(" $"),"es: Place action reads 'Colocar · <amount> $': "+place)
	else:
		check(place.begins_with("Place · $"),"en: Place action reads 'Place · $<amount>': "+place)
	game.queue_free()
	await process_frame
