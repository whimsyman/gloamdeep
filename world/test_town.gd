extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var level = preload("res://world/town.gd").new()
	root.add_child(level)
	level.build(77,5)
	for p in level.rooms:
		assert(level.clear(level.spawn,p))
	print("Lowtown landmarks: ",level.rooms.size())
	if DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		cam.fov = 72
		root.add_child(cam)
		var player_light := OmniLight3D.new()
		player_light.omni_range = 4.5
		player_light.light_color = Color("ffbf78")
		cam.add_child(player_light)
		for i in 3:
			cam.position = [level.spawn,Vector3(1,0,4),Vector3(1,0,3)][i]+Vector3.UP*1.45
			cam.rotation.y = [0.0,1.57,-1.14][i]
			for j in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/town%d.png" % i)
	quit()
