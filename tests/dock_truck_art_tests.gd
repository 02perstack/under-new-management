extends SceneTree
const Truck=preload("res://game/render/dock_truck_art.gd")
const Source=preload("res://game/sim/scenario_io.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var asset="res://Training/two-loads-staffed-loading.json"
	var parsed=Source.parse(FileAccess.get_file_as_string(asset))
	assert(parsed.has("model"),str(parsed))
	var config: Dictionary=parsed.model.s.shipping
	assert(Truck.outbound_pose(config,[],30.5).is_empty())
	assert(Truck.outbound_pose(config,[],33).label=="ARRIVING")
	assert(Truck.outbound_pose(config,[{"carrier_loading":{"departure":55,"finish":50}}],50).loads==1)
	assert(Truck.outbound_pose(config,[{"dispatched_at":55}],56).label=="DEPARTING")
	assert(Truck.outbound_pose(config,[{"dispatched_at":55}],60).is_empty())
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	assert(game.start_workplace_case(FileAccess.get_file_as_string(asset)).is_empty())
	game.model.s.minute=34
	game.queue_redraw()
	await process_frame
	await process_frame
	print("PASS: truck approach, docked manifest, departure, and rendered Workshop frame.")
	game.queue_free()
	await process_frame
	quit()
