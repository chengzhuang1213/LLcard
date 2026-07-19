extends SceneTree

const OUTPUT_PATH := "res://design-qa-deck-builder.png"

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var main := preload("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._choose_hero("yoshiko")
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	var error := image.save_png(OUTPUT_PATH)
	if error != OK:
		push_error("Failed to save deck-builder capture: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURED: %s" % OUTPUT_PATH)
	quit(0)
