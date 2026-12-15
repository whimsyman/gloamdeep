extends SceneTree
const Dungeon=preload("res://world/dungeon.gd")
const Masonry=preload("res://world/masonry.gd")
const Geometry=preload("res://world/geometry.gd")
const Fittings=preload("res://world/fittings.gd")

func _initialize():
	call_deferred("check")

func check():
	var level=Dungeon.new()
	root.add_child(level)
	_stairs(level)
	_carpet(level)
	var vault_sizes: Dictionary={}
	var triggers: Dictionary={}
	var count:=0
	var pools:=0
	var misses:=0
	var max_traps:=0
	var no_traps:=0
	for i in 520:
		var seed_id=i*23711+106027
		var depth=i%20+1
		level.generate(seed_id,depth)
		var wet=depth in [2,3,5,6,7,8]
		if wet and level.dive_loot.is_empty():
			misses+=1
			print("Missing pool ",seed_id," ",depth)
		if level.trap_sites.is_empty(): no_traps+=1
		max_traps=maxi(max_traps,level.trap_sites.size())
		for p in level.trap_sites:
			var c=level.cell(p)
			assert(not c in level.ramps and level.surface(p)=="stone")
			assert(not c in level.diving_pool and not c in level.wing and not c in level.vaults)
			assert(level.spawn.distance_to(p)>8)
		for j in level.features.size():
			var item=level.features[j]
			if item.kind!="door": level._set_block(j,true)
		var reachable=level._trace(level.cell(level.spawn))
		for item in level.features:
			if not item.has("chest"): continue
			count+=1
			vault_sizes[item.room_size]=true
			triggers[item.kind]=true
			assert(not level.cell(item.chest) in reachable)
			for p in item.loot: assert(not level.cell(p) in reachable)
		for p in level.dive_loot:
			pools+=1
			assert(wet and level.cell(p) in reachable)
			assert(level.water_depth(p)>3.0)
			for key in level.diving_pool:
				var at:Vector3=level.center(key)
				var line=level.floor_y(at)+level.water_depth(at)
				assert(level.ceiling_y(key)-line>2.2)
				for d in level.DIRS:
					if level.cells.has(key+d):
						var end=level.center(key+d)
						assert(absf(level.floor_y(at.lerp(end,.499))-level.floor_y(at.lerp(end,.501)))<.02)
		for j in level.features.size():
			var f=level.features[j]
			if f.has("chest"): level._set_block(j,false)
		reachable=level._trace(level.cell(level.spawn))
		assert(level.cell(level.exit) in reachable)
		for f in level.features:
			if not f.has("chest"): continue
			# A legacy table can block the outside approach until smashed.
			# The new interior must be traversable with all its furniture intact.
			var vault_route=reachable if f.block in reachable else level._trace(f.block)
			assert(level.cell(f.chest) in vault_route)
			for p in f.loot: assert(level.cell(p) in vault_route)
	assert(misses==0)
	print("520 levels, ",count," vaults, ",vault_sizes.size()," sizes and triggers ",triggers.keys())
	print("Pools ",pools,", max traps ",max_traps,", levels without dry traps ",no_traps)
	level.free()
	_doors()
	await _dive()
	quit()

func _stairs(level):
	# Explicitly test the full step profile, including the central reverse face
	# previously stripped by box optimization and the seam at the upper landing.
	var geometry=Geometry.new()
	var maker=Masonry.new()
	maker._level=level
	maker._wall=Color.WHITE
	maker._floor=Color.WHITE
	for steps in range(3,10):
		var rise:=steps*.075
		for dir: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
			geometry=Geometry.new()
			maker._tile(geometry,Vector3.ZERO,3.2+rise*2,false,-1,0,dir*rise,Vector2i.ZERO)
			for i in steps:
				var z:float=-1+2.0*i/steps
				var h:float=-rise+2.0*rise*i/steps
				var at:=Vector3(0,h+.075,0)+dir*z
				assert(_surface(geometry,at,-dir))
				at=Vector3(0,h+.15,0)+dir*(z+1.0/steps)
				assert(_surface(geometry,at,Vector3.UP))
	maker.free()
	print("All four staircase orientations sealed from 3 to 9 steps")

func _carpet(level):
	level.generate(23948,1)
	var cell:=Vector2i(0,-8)
	var p:Vector3=level.center(cell)
	var h:float=level.ceiling_y(cell)-p.y
	var geometry=Geometry.new()
	var maker=Masonry.new()
	maker._level=level
	maker._name="Crypts"
	var id:int=level._room_at[cell]
	maker._tile(geometry,p,h,true,id,0,Vector3.ZERO,cell)
	maker._dress(geometry,cell,p,h,id,true)
	var count:=0
	for i in range(0,geometry._verts.size(),4):
		if geometry._texture[i].x==Masonry.Tiles.CARPET: count+=1
	assert(count==1,"The entry runner and banquet carpet must not overlap")
	maker.free()

func _surface(g,pt,normal):
	for i in range(0,g._verts.size(),4):
		if not g._normals[i].is_equal_approx(normal): continue
		if g._verts[i].lerp(g._verts[i+2],.5).is_equal_approx(pt): return true
	return false

func _doors():
	var level=Dungeon.new()
	root.add_child(level)
	level.build(948,1)
	var state=level.features.map(func(f):return f.hp)
	level.update_features(state,0)
	var index=0
	for i in level.features.size():
		if level.features[i].kind=="door":
			index=i
			break
	var f=level.features[index]
	assert(f.kind=="door")
	var part=level._fittings._parts[index]
	var leaf=part.node
	var pivot=leaf.position
	assert(pivot.distance_to(f.base)>.9)
	state[index]=0
	level.update_features(state,Fittings.OPEN_TIME*.5)
	var angle=leaf.basis.x.angle_to(Vector3.RIGHT.rotated(Vector3.UP,f.yaw))
	assert(absf(angle-PI*.25)<.002)
	level.update_features(state,Fittings.OPEN_TIME)
	assert(absf(leaf.basis.x.angle_to(Vector3.RIGHT.rotated(Vector3.UP,f.yaw))-PI*.5)<.002)
	assert(leaf.position==pivot)
	assert(part.body.collision_layer==0)
	assert(level.clear(level.center(f.block),level.center(f.other)))
	level.free()
	print("Fixed hinge and half/full opening checks passed")

func _dive():
	var level=Dungeon.new()
	root.add_child(level)
	level.build(23949,2)
	var body:=CharacterBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=CapsuleShape3D.new()
	collider.shape.radius=.32
	collider.shape.height=1.78
	collider.position.y=.89
	body.add_child(collider)
	body.floor_snap_length=.28
	level.add_child(body)
	var keys=level.diving_pool.keys()
	var start=level.center(keys[0])
	var direction:Vector3=(level.center(keys[1])-start).slide(Vector3.UP).normalized()
	var cache=level.dive_loot[0]
	body.position=cache+Vector3.UP*.04
	await physics_frame
	await physics_frame
	var distance=level.water_depth(cache)-.96
	assert(not body.move_and_collide(Vector3.UP*distance))
	assert(not body.move_and_collide(Vector3.DOWN*distance))
	# Even without buoyancy the player can get out by walking up the steps.
	var foot=start+direction*8
	body.position=Vector3(foot.x,cache.y+.04,foot.z)
	for i in 170:
		body.velocity=-direction*4.5-Vector3.UP*.33
		body.move_and_slide()
		if body.position.distance_to(start)<.22: break
	assert(body.position.distance_to(start)<.22)
	print("Swim capsule clearance and walk-out staircase passed")
	level.free()
