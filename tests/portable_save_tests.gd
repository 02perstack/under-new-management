extends SceneTree
const SaveValidation=preload("res://game/sim/save_validation.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model.start_business(1)
	game.fork_baseline()
	for step in 40:
		game.model.tick()
		game.ghost.tick()
	game.tracked_order=0
	game.save_name.text="Portable trial"
	var text: String=game.portable_save_text()
	var expected: Dictionary=JSON.parse_string(text)
	var original=game.model
	assert(not game.parse_save_text(text).is_empty())
	assert(game.parse_save_text("{}").is_empty())
	assert(game.parse_save_text("invalid JSON").is_empty())
	var invalid: Dictionary=expected.duplicate(true)
	invalid.version=999
	assert(game.parse_save_text(JSON.stringify(invalid)).is_empty())
	invalid=expected.duplicate(true)
	invalid.current.cash="invalid"
	assert(game.parse_save_text(JSON.stringify(invalid)).is_empty())
	invalid=expected.duplicate(true)
	invalid.ghost.minute+=1
	assert(game.parse_save_text(JSON.stringify(invalid)).is_empty())
	assert(game.parse_save_text(text+" ".repeat(game.MAX_SAVE_BYTES)).is_empty())
	assert(game.model==original and game.model.s.minute==40)
	game.model.tick()
	game.restore_save_data(game.parse_save_text(text))
	assert(game.model!=original and game.model.s.minute==40 and game.ghost.s.minute==40)
	assert(game.model.validate_state() and game.ghost.validate_state())
	assert(game.tracked_order==0 and not game.running)
	assert(game.model.s==SaveValidation.normalize(expected.current))
	for step in 20:
		game.model.tick()
		game.ghost.tick()
	assert(game.model.validate_state() and game.ghost.validate_state())
	game.queue_free()
	await process_frame
	print("PASS: portable save preserves aligned timelines and tracked order; rejects malformed, incompatible, oversized and misaligned input before changing the live shift.")
	quit()
