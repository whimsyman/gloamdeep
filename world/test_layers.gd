extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var level = preload("res://world/dungeon.gd").new()
	root.add_child(level)
	var types := {}
	for seed_value in 170:
		level.generate(23947+seed_value,seed_value%20+1)
		var count := 0
		for i in level.features.size():
			var f: Dictionary = level.features[i]
			types[f.kind] = true
			if f.kind in ["door","arch"]:
				var d:=Vector2i(roundi(-sin(f.yaw)),roundi(-cos(f.yaw)))
				var wide:=false
				for side: int in [-1,1]:
					var near: Vector2i=f.block+Vector2i(-d.y,d.x)*side
					if near in level.cells and near+d in level.cells: wide=true
				assert(wide==(f.kind=="arch"))
				if wide:
					level._set_block(i,true)
					assert(level.clear(level.center(f.block),level.center(f.block+d)))
			if f.has("chest"):
				count += 1
			if not f.has("other"):
				level._set_block(i,true)
		assert(count>=1)
		var connected: Dictionary = level._trace(level.cell(level.spawn))
		for p in level.rooms:
			assert(connected.has(level.cell(p)))
			for offset in [Vector3(1.6,0,-1.7),Vector3(-1.5,0,-1.5),Vector3(-1.8,0,0.45)]:
				assert(level.clear(p,p+offset))
	assert(types.has("arch") and types.has("door"))
	print("170 floor plans checked. Generated ",types.keys())
	level.free()
	for depth in [1,2,4]:
		level = preload("res://world/dungeon.gd").new()
		root.add_child(level)
		level.build(1134,depth)
		var states: Array = level.features.map(func(f):return f.hp)
		level.update_features(states,0.01)
		var player := CharacterBody3D.new()
		player.floor_snap_length = 0.28
		var shape := CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.shape.radius = 0.32
		shape.shape.height = 1.78
		shape.position.y = 0.89
		player.add_child(shape)
		level.add_child(player)
		await physics_frame
		await physics_frame
		for i in level.features.size():
			var f: Dictionary = level.features[i]
			if not f.has("other"):
				continue
			var a: Vector3 = level.center(f.block)
			var b: Vector3 = level.center(f.other)
			player.position = a + Vector3.UP * 0.06
			var hit := player.move_and_collide((b-a).slide(Vector3.UP))
			assert(hit)
			states[i]=0
			level.update_features(states,0.01)
			assert(level.clear(a,b))
			if f.has("chest"):
				assert(level._trace(level.cell(a)).has(level.cell(f.chest)))
			player.position = a+Vector3.UP*0.48
			var through := player.move_and_collide((b-a).slide(Vector3.UP)*0.54)
			assert(not through, "Unexpected collision at %s with %s" % [f.kind,through.get_collider() if through else ""])
		player.position = level.spawn
		for direction in [-1,1]:
			for j in 196:
				player.velocity.z = direction * 5.0
				player.velocity.y -= 0.26
				player.move_and_slide()
				level.update_features(states,0.016)
				assert(absf(player.position.y-level.floor_y(player.position))<0.2)
				if direction==-1 and player.position.z<-14:
					break
				if direction==1 and player.position.z>=0:
					break
			print("Floor ",depth," traversed, player at ",player.position," on ",level.surface(player.position))
			assert(player.position.z<-14 if direction==-1 else player.position.z>=0)
		level.free()
	quit()
