extends SceneTree

func _initialize():
	var level=preload("res://world/dungeon.gd").new()
	var misses := []
	var start=Time.get_ticks_msec()
	var sizes={}
	var offsets=[Vector3(-2.4,0,2.2),Vector3(1.6,0,-1.7),Vector3(-1.5,0,-1.5),Vector3(-1.8,0,.45)]
	for i in 1200:
		var seed_id=1823123+i*719
		var depth=i%20+1
		level.generate(seed_id,depth)
		if level.wing_end==Vector3.ZERO:
			misses.append([seed_id,depth])
			continue
		var first=level.cell(level.wing_start)
		var goal=level.cell(level.wing_end)
		assert(level.surface(level.wing_end)=="stone")
		assert(level.wing_start!=level.spawn)
		assert(level.wing.has(goal))
		for key in level.wing:
			for d in level.DIRS:
				var n=key+d
				if not level.cells.has(n): continue
				assert(n==first or level.wing.has(n))
				var a:Vector3=level.center(key)
				var b:Vector3=level.center(n)
				assert(absf(level.floor_y(a.lerp(b,.499))-level.floor_y(a.lerp(b,.501)))<.02)
		for k in level.features.size():
			if level.features[k].kind!="door": level._set_block(k,true)
		for p in level.rooms:
			for offset in offsets:
				assert(level.clear(p,p+offset))
		var route=level._trace(first)
		assert(route.has(goal) and route.has(level.cell(level.spawn)))
		var dry={first:true}
		var steps=[first]
		for pt in steps:
			for d in level.DIRS:
				var n=pt+d
				if dry.has(n) or not level.wing.has(n) or level.liquids.get(n) is String: continue
				dry[n]=true
				steps.append(n)
		assert(goal in dry)
		if not sizes.has(level.region): sizes[level.region]=Vector2i(999,0)
		sizes[level.region]=Vector2i(mini(sizes[level.region].x,level.wing.size()),maxi(sizes[level.region].y,level.wing.size()))
	print("Wing sizes ",sizes)
	print("Missing wings ",misses.size()," ",misses.slice(0,6))
	print("1200 levels checked in ",Time.get_ticks_msec()-start,"ms")
	level.free()
	quit(0 if misses.is_empty() else 1)
