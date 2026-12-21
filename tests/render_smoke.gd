extends SceneTree

func _initialize() -> void:
	call_deferred("smoke")

func smoke() -> void:
	var scene := preload("res://game/lagoon.tscn").instantiate()
	scene.no_save = true
	root.add_child(scene)
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty() or frame.get_width() < 640 or frame.get_pixel(20, 20).is_equal_approx(frame.get_pixel(frame.get_width() >> 1, frame.get_height() >> 1)):
		push_error("Expected a rendered lagoon frame.")
		quit(1)
	else:
		print("Rendered lagoon: %d × %d." % [frame.get_width(), frame.get_height()])
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--png="):
				var output := arg.trim_prefix("--png=")
				if frame.save_png(output) != OK:
					push_error("Could not write lagoon capture.")
					quit(1)
					return
		quit(0)
