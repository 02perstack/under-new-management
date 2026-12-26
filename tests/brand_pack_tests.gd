extends "res://tests/test_case.gd"
## ACC-1233 (#150): a synthetic provider name and logo appear on the title, and the default returns without them.

const Brand=preload("res://game/ui/brand_pack.gd")

func png(width: int, height: int) -> PackedByteArray:
	var image=Image.create(width,height,false,Image.FORMAT_RGBA8)
	image.fill(Color(0.2,0.4,0.8))
	return image.save_png_to_buffer()

func strips(game) -> Array:
	return game.shell.find_children("*","PanelContainer",true,false).filter(func(node): return node is Brand.Strip)

func run() -> void:
	Brand.remove(self)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_title()
	await process_frame
	check(strips(game).size()==2 and strips(game).all(func(strip): return not strip.visible),"no pack: the default title")
	var text: String=Brand.build("Example Training Co",png(200,80))
	check(Brand.install(text,self).is_empty(),"a valid pack installs")
	await process_frame
	var shown: Array=strips(game).filter(func(strip): return strip.is_visible_in_tree())
	check(shown.size()==1 and shown[0].caption.text=="Example Training Co" and shown[0].logo.texture.get_width()==200,"the title shows the provider's name and logo")
	check(game.shell.menu_logo.text.begins_with("Under New Management"),"the game keeps its own title")
	game.shell.open_settings()
	await process_frame
	check(strips(game).all(func(strip): return not strip.is_visible_in_tree()),"the strip belongs to the title only")

	var bad: Dictionary=JSON.parse_string(text)
	for change in [{"script":"x"},{"name":"see http://example.invalid"},{"name":""},{"logo":"not png"},{"logo":Marshalls.raw_to_base64("GIF89a".to_utf8_buffer())},
		{"logo":Marshalls.raw_to_base64(png(1025,10))},{"logo":Marshalls.raw_to_base64(png(10,513))},{"colour":"red"},{"version":2}]:
		var candidate: Dictionary=bad.duplicate()
		candidate.merge(change,true)
		check(not Brand.install(JSON.stringify(candidate),self).is_empty(),"refused: "+str(change.keys()))
	check(not Brand.install(" ".repeat(Brand.MAX_FILE_BYTES+1),self).is_empty(),"an oversized file is refused")
	check(Brand.current().name=="Example Training Co","a refused pack leaves the installed one")

	Brand.remove(self)
	game.shell.open_title()
	await process_frame
	check(Brand.current().is_empty() and strips(game).all(func(strip): return not strip.visible),"removing it restores the default")

	# #152: the provider's own page brings its pack along; a bad one shows nothing, and one installed by hand comes first.
	Brand.served=Brand.build("Page Training Co",png(100,40))
	call_group(Brand.GROUP,"show_brand")
	var page_strip: Array=strips(game).filter(func(strip): return strip.is_visible_in_tree())
	check(page_strip.size()==1 and page_strip[0].caption.text=="Page Training Co","the page's own brand shows without any step by the learner")
	check(Brand.install(text,self).is_empty() and Brand.current().name=="Example Training Co","a pack installed by hand comes first")
	Brand.remove(self)
	check(Brand.current().name=="Page Training Co","removing it returns to the page's brand")
	Brand.served="{}"
	check(Brand.current().is_empty(),"a damaged pack in the page shows the default")
	Brand.served=""
	if failures.is_empty(): print("PASS: a provider's name and logo appear on the title and the default returns without them.")
	quit(0 if failures.is_empty() else 1)
