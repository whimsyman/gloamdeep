extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var level = preload("res://world/dungeon.gd").new()
	root.add_child(level)
	var t := Time.get_ticks_msec()
	for i in 100:
		level.generate(i + 39, i % 20 + 1)
		var field = level._trace(level.cell(level.spawn))
		assert(field.size() == level.cells.size())
		assert(level.rooms.size() >= 9)
		assert(level.rooms[0] == level.spawn)
		assert(level.rooms[-1] == level.exit)
		assert(not level.ramps.is_empty())
		for c in level.cells:
			var p: Vector3 = level.center(c)
			assert(is_equal_approx(p.y,level.floor_y(p)))
			for d in level.DIRS:
				if level.cells.has(c+d):
					var next: Vector3 = level.center(c+d)
					assert(absf(level.floor_y(p.lerp(next,.499))-level.floor_y(p.lerp(next,.501))) < .02)
		for p in level.rooms:
			for offset in [Vector3(1.6,0,-1.7),Vector3(-1.5,0,-1.5),Vector3(-1.8,0,0.45)]:
				assert(level.clear(p, p+offset))
		var start: Vector3 = level.spawn
		for j in 600:
			var target: Vector3 = level.next_step(start, level.exit)
			assert(level.clear(start, target))
			start = start.move_toward(target, 0.45)
			assert(level.cells.has(level.cell(start)))
			if start == level.exit:
				break
		assert(start == level.exit)
		var initial: Array = level.cells.keys()
		level.generate(i + 39, i % 20 + 1)
		assert(level.cells.keys() == initial)
	print("100 layouts, routing and deterministic replay passed in %d ms" % (Time.get_ticks_msec() - t))
	t = Time.get_ticks_msec()
	level.free()
	for depth in range(1,21):
		level = preload("res://world/dungeon.gd").new()
		root.add_child(level)
		level.build(89, depth)
		var states: Array = level.features.map(func(f): return f.hp)
		level.update_features(states,0.016)
		var secrets := 0
		var torches := 0
		for i in level.features.size():
			var f: Dictionary = level.features[i]
			if f.kind=="torch":
				torches += 1
			if f.has("chest"):
				secrets += 1
			if f.has("other"):
				assert(not level.clear(level.center(f.block),level.center(f.other)))
				assert(level.clear(level.center(f.block),level.center(f.other),i))
		print("Floor ",depth," • ",level.ramps.size()," flights, ",secrets," secrets, ",torches," torches, ",level.features.size()," objects")
		assert(secrets>=1)
		assert(torches>=1)
		states.fill(0)
		level.update_features(states,0.016)
		assert(level._trace(level.cell(level.spawn)).size()==level.cells.size())
		var player := CharacterBody3D.new()
		var capsule := CollisionShape3D.new()
		capsule.shape = CapsuleShape3D.new()
		capsule.shape.radius = 0.32
		capsule.shape.height = 1.78
		capsule.position.y = 0.89
		player.add_child(capsule)
		level.add_child(player)
		await physics_frame
		await physics_frame
		assert(player.move_and_collide(Vector3.RIGHT * 8))
		assert(player.position.x < 4.7 and player.position.x > 4.5)
		player.position = level.spawn
		assert(not player.move_and_collide(Vector3.FORWARD * 6))
		assert(player.move_and_collide(Vector3.DOWN))
		level.free()
	print("20 floors and collision checks passed in %d ms" % (Time.get_ticks_msec() - t))
	quit()
