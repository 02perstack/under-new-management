extends "res://tests/test_case.gd"
## Manual visual probe, not a test suite: harness/config.json does not run it. Images go to user://, not the project folder.
const M=preload("res://game/render/motion_art.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const L=preload("res://game/ui/localization.gd")
var g
var lang
func capture(tag):
	g.refresh()
	g.floor_backdrop.sync()
	g.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	check(pic.save_png("user://machine_"+lang+str(root.size.x)+"_"+tag+".png")==OK,"saved "+tag)
	var states=[]
	for i in g.model.s.stations.size(): states.append(g.model.station_activity(i))
	print(tag," minute ",g.model.s.minute," ",states," progress bars ",g.floor_painter.bar_rects.size())
func run():
	for k in 8:
		var a=M.pose(k,"Working",0.28,0.9999,true)
		var b=M.pose(k,"Working",0.28,1.0001,true)
		check(a.a.distance_to(b.a)<0.1 and a.b.distance_to(b.b)<0.1,"smooth second boundary "+str(k))
		check(M.pose(k,"Working",0.28,1.0,false)==M.pose(k,"Working",0.28,2.9,false),"still "+str(k))
		check(M.pose(k,"Reserved",0.28,1.0,true).is_empty(),"not processing "+str(k))
	for state in ["failed","serviced","blocked"]:
		check(Painter.signal_state("Reserved",state)==state,"override "+state)
	check(Painter.signal_state("Reserved","working")=="starved","reservation amber")
	check(Painter.signal_state("Working","working")=="working","working green")
	lang=OS.get_environment("PROBE_LANG")
	L.install()
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 4: await process_frame
	L.select_locale(lang)
	g.shell.close_menu()
	await process_frame
	g.shell.launch(1,false)
	for i in 4: await process_frame
	g.floor_camera.zoom_camera(1.0)
	g.floor_camera.centre_floor(Vector2i(4,4))
	g.floor_camera.centre_floor(g.model.cell_vec(g.model.s.stations[0].cell),Vector2(720,365))
	g.speed=1
	g.toggle_run()
	for i in 180:
		await process_frame
		await RenderingServer.frame_post_draw
		if i%15==0: print(i," minute ",g.model.s.minute," ",g.model.station_activity(0))
		check(root.get_texture().get_image().save_png("user://r5movie_frame%03d.png"%i)==OK,"write frame")
	g.running=false
	g.queue_free()
	for i in 5: await process_frame
	quit(0 if failures.is_empty() else 1)
