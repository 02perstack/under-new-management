extends SceneTree
## Probe (not part of verify): writes PNG contact sheets of the motion, crew, sector and screen art for
## owner review. Set all five profile roots per CONTRIBUTING.md. Needs a real renderer:
## godot --path . --script res://harness/probes/art_contact_sheet.gd -- <out dir>
const MachineArt=preload("res://game/render/machine_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const MotionArt=preload("res://game/render/motion_art.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const ScreenArt=preload("res://game/render/screen_art.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const STAGE_NAMES=["Cutting","Assembly","Inspection","Forming","Machining","Welding","Finishing","Electrical"]
var out_dir: String=""

class Sheet extends Control:
	var mode: String="motion"
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,size),Color("f3e8d6"))
		var font: Font=ThemeDB.fallback_font
		var P=preload("res://game/render/crew_look.gd")
		if mode=="motion":
			var M=preload("res://game/render/machine_art.gd")
			for kind in 8:
				var id: String=M.machine_id({"kind":kind})
				var rec: Dictionary=M.meta().machines.get(id,{})
				draw_string(font,Vector2(8,34+kind*92),preload("res://game/render/motion_art.gd").MOTIONS[kind],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("2b2622"))
				for col in 4:
					var at: Vector2=Vector2(150+col*160,60+kind*92)
					preload("res://game/render/sprite_art.gd").blit(self,M.texture(id),rec,at+Vector2(0,30),0.8,false)
					var animate: bool=col==3
					var progress: float=[0.1,0.4,0.8,0.4][col]
					var t: float=0.35 if animate else 0.0
					preload("res://game/render/motion_art.gd").draw(self,at+Vector2(0,36),1.6,kind,"Working",progress,t,animate,2)
					draw_string(font,at+Vector2(-40,44),("reduced · %d%%" % int(progress*100)) if not animate else "animated",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("6b6058"))
			draw_string(font,Vector2(560,18),"Stage motions: stills at 10/40/80% progress (reduced motion), then one animated frame. Idle stations draw none.",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("2b2622"))
		elif mode=="crew":
			var labels=["stand","step left","step right","pickup (low)","carrying","putdown","work"]
			var combos=[["stand",{}],["stand",{"swing":-1}],["stand",{"swing":1}],["carry",{"lift":0.0}],["carry",{"lift":1.0}],["carry",{"lift":0.5}],["work",{}]]
			var depts=[["fabrication",[0]],["assembly",[1]],["quality",[2]],["welding",[5]],["logistics",[0]]]
			for row in depts.size():
				for col in combos.size():
					var worker={"name":"Crew %d" % row,"skills":depts[row][1],"department":depts[row][0],"task":"Available"}
					P.draw_baked(self,P.cached_shapes(worker,combos[col][0],combos[col][1]),Vector2(90+col*120,120+row*130),2.2)
					if row==0: draw_string(font,Vector2(50+col*120,24),labels[col],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("2b2622"))
		elif mode=="screens":
			var S=preload("res://game/render/screen_art.gd")
			for i in 4:
				var area=Rect2(20+(i%2)*580,40+(i/2)*260,560,230)
				S.draw(self,area,S.KINDS[i])
				draw_string(font,area.position+Vector2(0,-8),S.KINDS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("2b2622"))

func _initialize():
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func shot(name: String):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image=root.get_texture().get_image()
	image.save_png(out_dir.path_join(name))
	print("WROTE ",name," ",image.get_size())

func run():
	var args=OS.get_cmdline_user_args()
	out_dir=args[0] if args.size()>0 else "user://review"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size=Vector2i(1440,900)
	for entry in [["motion","contact_stage_motion.png",Vector2(1000,780)],["crew","contact_crew_handoff.png",Vector2(900,700)],["screens","contact_screen_illustrations.png",Vector2(1200,560)]]:
		var sheet=Sheet.new()
		sheet.mode=entry[0]
		sheet.size=entry[2]
		root.size=Vector2i(entry[2])
		root.add_child(sheet)
		await shot(entry[1])
		sheet.queue_free()
		await process_frame
	root.size=Vector2i(1440,900)
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.restore_save_data({"current":parsed.model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	var model=game.model
	if not model.s.has("business"): model.start_business(0)
	game.running=true
	for i in 150:
		Balance.maintain(model)
		model.tick()
	game.zoom=0.65
	for sector in 3:
		model.s.business.sector=sector
		print("SECTOR ",sector," props ",preload("res://game/render/sector_art.gd").placements(model,sector).map(func(i): return "%s@%s" % [i.id,i.cell]))
		game.queue_redraw()
		await shot("floor_sector_%d_%s.png" % [sector,["fabrication","electrical","industrial"][sector]])
	quit(0)
