extends "res://tests/test_case.gd"
const L=preload("res://game/ui/localization.gd")
const Ticket=preload("res://game/ui/job_ticket.gd")
func run():
	var lang=OS.get_environment("PROBE_LANG")
	L.install()
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 4: await process_frame
	L.select_locale(lang)
	g.shell.close_menu()
	g.shell.launch(1,false)
	for i in 5: await process_frame
	var h=g.hud
	var folded=h.compact
	check(h.ticket_open!=folded,"Initial ticket state")
	if not folded: h.ticket_toggle.pressed.emit()
	h.sync_notice(Time.get_ticks_msec())
	check(not h.next_goal.visible,"Opening status has priority")
	h.notice_until=0
	for i in 3: await process_frame
	var goal=h.next_goal
	print("Objective ",goal.text," ",goal.get_global_rect())
	check(goal.visible and goal.text.contains("0/2"),"Live progress after opening notice")
	check(goal.text.begins_with("Entrega" if lang=="es" else "Deliver"),"Language")
	check(goal.get_visible_line_count()==1 and goal.get_line_count()==1,"Single line")
	check(goal.get_theme_font("font").get_string_size(goal.text,HORIZONTAL_ALIGNMENT_LEFT,-1,goal.get_theme_font_size("font_size")).x<=goal.size.x-24,"Full text fits")
	for other in [h.goals_box,h.crew_box,h.camera_box,h.minimap,g.alerts_button]:
		check(not goal.get_global_rect().intersects(other.get_global_rect()),"Clear of "+other.name)
	await RenderingServer.frame_post_draw
	var tag=lang+str(root.size.x)
	check(root.get_texture().get_image().save_png("res://objective_"+tag+".png")==OK,"Capture")
	g.set_status("Check notice")
	h.sync_notice(20)
	check(not goal.visible and g.status.modulate.a==1.0,"Interrupt")
	h.sync_notice(21+h.NOTICE_MS)
	check(goal.visible and g.status.text=="Check notice","Restore without changing status")
	g.reduced_motion=true
	g.set_status("Second notice")
	h.sync_notice(40)
	h.sync_notice(39+h.NOTICE_MS)
	check(not goal.visible and g.status.modulate.a==1.0,"Reduced motion holds notice")
	h.sync_notice(40+h.NOTICE_MS)
	check(goal.visible,"Reduced motion restore")
	h.ticket_toggle.pressed.emit()
	h.sync_notice(80+h.NOTICE_MS)
	check(not goal.visible and h.goals_label.visible,"Expanded ticket never duplicates")
	h.ticket_toggle.pressed.emit()
	h.sync_notice(81+h.NOTICE_MS)
	check(goal.visible,"Manual fold restores")
	g.build_mode=true
	h.sync_goals()
	h.sync_notice(90+h.NOTICE_MS)
	check(not goal.visible,"Build mode suppresses folded goal")
	var done=Ticket.goal("one","Done",[],1,1,"met")
	var missed=Ticket.goal("two","Late",[],0,1,"missed")
	var live=Ticket.goal("three","Process",[],1,3,"active")
	check(h.first_active_line([done,missed,live])==L.dynamic("Process")+" · 1/3","Skip inactive goals")
	check(h.first_active_line([done,missed])=="" and h.first_active_line([])=="","No fabricated target")
	print(checks," checks, ",failures.size()," failures")
	g.queue_free()
	for i in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
