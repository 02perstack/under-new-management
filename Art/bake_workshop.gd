extends SceneTree

func _initialize():
	call_deferred("render_sprites")

func render_sprites():
	var art=load("res://Art/workshop_sprite_source.gd").new()
	root.add_child(art)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for kind in range(3):
		for level in [1,2,3]:
			save_sprite(art.station_texture(kind,level),"machine-%d-%d" % [kind,level])
	for worker in art.workers.size():
		save_sprite(art.workers[worker],"crew-%d" % worker)
	for pose in art.crew_poses:
		for worker in art.crew_poses[pose].size():
			save_sprite(art.crew_poses[pose][worker],"crew-%d-%s" % [worker,pose])
	save_sprite(art.crate,"crate")
	save_sprite(art.pallet,"pallet")
	print("PASS: captured machine, cargo, and crew pose sprites")
	quit()

func save_sprite(texture: Texture2D, file: String):
	var sprite=texture.get_image()
	assert(not sprite.is_empty() and sprite.get_used_rect().has_area())
	assert(sprite.save_png("res://Art/Sprites/"+file+".png")==OK)

