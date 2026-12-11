extends RefCounted
## PX-019: a small floor plan drawn from the save about to be resumed. Nothing is stored in the save, so the picture
## cannot disagree with what Continue (or a recovered backup) opens.
const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")
const SCALE=6

static func image(state: Dictionary) -> Image:
	var model=Model.new()
	model.s=state
	var picture: Image=Image.create(model.site_width()*SCALE,model.site_height()*SCALE,false,Image.FORMAT_RGB8)
	picture.fill(Color("1b3037"))
	var dot=func(cell, size: int, colour: Color):
		var at: Vector2i=model.cell_vec(cell)
		picture.fill_rect(Rect2i(at*SCALE+Vector2i.ONE*((SCALE-size)/2),Vector2i.ONE*size),colour)
	for station in state.get("stations",[]): dot.call(station.cell,SCALE-1,Color(str(Model.WorkplaceCatalogue.STAGES[clampi(int(station.kind),0,Model.WorkplaceCatalogue.STAGES.size()-1)].color)))
	for worker in state.get("workers",[]): dot.call(worker.cell,SCALE/2,Color("f2e6c9"))
	return picture

static func node(state: Dictionary) -> TextureRect:
	var picture=TextureRect.new()
	picture.name="SaveThumbnail"
	picture.texture=ImageTexture.create_from_image(image(state))
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size=Vector2(0,72)
	picture.tooltip_text=L.t("The floor as saved: machines in stage colours, people in white.")
	return picture
