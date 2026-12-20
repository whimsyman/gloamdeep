extends RefCounted
## Keep the horizontal footprint and room order stable for old expeditions.
## Partition flat walkable space at straight stair bays, then give each connected
## landing one elevation. Adjacent rooms can never acquire a stray vertical seam.

const X := Vector2i.RIGHT
const Z := Vector2i.DOWN
const MYSTERIES := ["book","stone","sconce","wall"]
const THEMES := {
	"Crypts":["banquet","armory","chapel","library","barracks"],
	"Flooded Cistern":["bath","archives","barracks","chapel"],
	"Drowned Mire":["apothecary","grove","refuge","banquet"],
	"Fungal Caverns":["grove","apothecary","nursery","refuge"],
	"Hollow Mines":["foundry","barracks","workshop","banquet"],
	"Frozen Halls":["armory","banquet","chapel","archives"],
	"Sand Labyrinth":["archives","armory","observatory","chapel"],
	"Clockwork Forge":["workshop","foundry","armory","barracks"],
	"Burning Deep":["chapel","armory","foundry","throne"]
}
const DRESSING := {
	"banquet":["table","chair","bench","table","chair","urn"],
	"armory":["armor_stand","armor_stand","bench","shelf","urn"],
	"chapel":["bench","bench","urn","shelf"],
	"library":["shelf","table","chair","shelf","urn"],
	"archives":["shelf","shelf","chair","table"],
	"bath":["urn","bench","urn"],
	"barracks":["bench","armor_stand","table","chair"],
	"apothecary":["shelf","table","urn","chair"],
	"grove":["urn","bench","urn"],
	"refuge":["bench","table","chair","urn"],
	"nursery":["shelf","urn","table"],
	"foundry":["armor_stand","table","bench","urn"],
	"workshop":["table","shelf","chair","bench"],
	"observatory":["table","shelf","bench"],
	"throne":["chair","armor_stand","armor_stand","urn"],
}
const SIZES := {
	"skull":Vector3(2,3.19,0.57), "chain":Vector3(2,3.19,0.46),
	"door":Vector3(2,2.98,0.22), "wall":Vector3(2,3.19,0.31),
	"book":Vector3(2,3.19,0.81), "stone":Vector3(2,3.19,0.34),
	"sconce":Vector3(2,3.19,0.38), "table":Vector3(1.92,0.87,1.12),
	"chair":Vector3(0.66,1.23,0.67), "bench":Vector3(1.61,0.56,0.62),
	"armor_stand":Vector3(0.88,1.79,0.71), "shelf":Vector3(1.67,2.28,0.69),
	"urn":Vector3(0.71,0.95,0.71)
}
const HEALTH := {"wall":26,"table":18,"chair":7,"bench":11,"armor_stand":22,"shelf":19,"urn":6}

var _random := RandomNumberGenerator.new()
var _level
var _rooms: Array
var _wet := false
var _reserved := {}

func lay_out(level, positions: Array, depth: int, art_seed: int) -> void:
	_level = level
	_rooms = positions
	_random.seed = art_seed
	_wet = level.region in ["Flooded Cistern","Drowned Mire","Fungal Caverns"]
	var choices: Array = THEMES[level.region]
	var shift := _random.randi_range(0,choices.size()-1)
	for i in positions.size():
		level.floor_plan[i] = choices[(i+shift)%choices.size()] if i else "entry"
	if level.region=="Crypts":
		level.floor_plan[1] = "banquet"
		level.floor_plan[2] = "armory"
	if depth%4==0:
		level.floor_plan[level._room_at[level.cell(level.exit)]] = "throne"
	_elevate(depth)
	_hidden_rooms(depth)
	_doors()
	_furnish()
	# Grow an optional pilgrimage route after furnishing. Existing room IDs,
	# gates, ramps, secret panels and the main path to the exit stay intact.
	preload("res://world/pilgrimage.gd").new().carve(level,_reserved,art_seed)
	preload("res://world/annexes.gd").new().expand(self,art_seed)
	preload("res://world/belfry.gd").carve(level,_reserved,depth,art_seed)

func _elevate(depth: int) -> void:
	var bays := {}
	for c: Vector2i in _level.cells:
		if _level._room_at.has(c):
			continue
		if c.x==0 and c.y in [-3,-5]:
			continue
		for d in [X,Z]:
			var side := Vector2i(d.y,d.x)
			if not _level.cells.has(c+d) or not _level.cells.has(c-d):
				continue
			if _level.cells.has(c+side) or _level.cells.has(c-side):
				continue
			if not bays.has(c+d) and not bays.has(c-d):
				bays[c] = d
	var zones := {}
	var links := {}
	for c: Vector2i in _level.cells:
		if zones.has(c) or bays.has(c):
			continue
		var id := links.size()
		links[id] = []
		var work := [c]
		zones[c] = id
		while not work.is_empty():
			var p: Vector2i = work.pop_back()
			for d: Vector2i in _level.DIRS:
				var n := p+d
				if _level.cells.has(n) and not zones.has(n) and not bays.has(n):
					zones[n] = id
					work.append(n)
	for c: Vector2i in bays:
		var a: int = zones[c+bays[c]]
		var b: int = zones[c-bays[c]]
		links[a].append(b)
		links[b].append(a)
	var start: int = zones[Vector2i.ZERO]
	var queue := [start]
	var dist := {start:0}
	for id in queue:
		for other in links[id]:
			if not dist.has(other):
				dist[other] = dist[id]+1
				queue.append(other)
	var levels := {}
	for id in dist:
		var k: int = dist[id]
		var h := 0.0
		if _wet:
			h = -1.22 if k==1 or (k>1 and _random.randf()<0.47) else 0.0
		elif k>0:
			var ripple := _random.randi_range(-1,1)*0.18
			match depth%4:
				0: h = 0.83 * k + ripple
				1: h = -0.86 * k + ripple
				2: h = -0.85 * (k%2) + ripple
				3: h = 0.83 * (absi(k%6-3)-3) + ripple
		levels[id] = snappedf(h,0.01)
	for c: Vector2i in zones:
		var h: float = levels[zones[c]]
		_level.heights[c] = h
		if _wet and h < -0.5:
			_level.liquids[c] = -0.54
		if _level.region=="Burning Deep" and _level._room_at.get(c,0)>0:
			var away: Vector2i = c-_rooms[_level._room_at[c]]
			if away.length_squared()>=5 and _random.randf()<0.38:
				_level.liquids[c] = "lava"
	for c: Vector2i in bays:
		var d: Vector2i = bays[c]
		var a: float = _level.heights[c-d]
		var b: float = _level.heights[c+d]
		_level.heights[c] = (a+b)*0.5
		if not is_equal_approx(a,b):
			_level.ramps[c] = Vector3(d.x,0,d.y)*(b-a)*0.5
		if _wet and minf(a,b)<-0.5:
			_level.liquids[c] = -0.54

func _mix(values: Array) -> void:
	for i in range(values.size()-1,0,-1):
		var j := _random.randi_range(0,i)
		var tmp = values[i]
		values[i] = values[j]
		values[j] = tmp

func _hidden_rooms(depth: int) -> void:
	var candidates := []
	for c: Vector2i in _level._room_at:
		if _level._room_at[c]==0:
			continue
		for d in _level.DIRS:
			if not _level.cells.has(c+d):
				candidates.append([c,d])
	_mix(candidates)
	var count := 0
	var offset := _random.randi_range(0,3)
	for slot in candidates:
		var c: Vector2i = slot[0]
		var d: Vector2i = slot[1]
		if _reserved.has(c) or _level.liquids.get(c) is String:
			continue
		var side := Vector2i(d.y,-d.x)
		var spaces := [c+d,c+d*2,c+d*3,c+d*3+side,c+d*3-side]
		var vacant := true
		for space: Vector2i in spaces:
			if _level.cells.has(space):
				vacant = false
			for dir in _level.DIRS:
				if space+dir!=c and _level.cells.has(space+dir):
					vacant = false
		if not vacant:
			continue
		for space in spaces:
			_level.cells[space] = true
			_level.heights[space] = _level.heights[c]
			if _level.liquids.has(c):
				_level.liquids[space] = _level.liquids[c]
		var kind: String = MYSTERIES[(offset+count)%4]
		var f := _place(kind,c,d,true)
		f.chest = _level.center(c+d*3)
		_level._panels[c+d] = true
		count += 1
		if count >= (3 if depth%4==0 else 2):
			break

func _doors() -> void:
	var chances := []
	for c: Vector2i in _level._room_at:
		if _level._room_at[c]==0 or _reserved.has(c):
			continue
		for d: Vector2i in _level.DIRS:
			var n := c+d
			if n.x==0 and n.y >= -5 and n.y <= 0:
				continue
			if not _level.cells.has(n) or _level._room_at.has(n) or _level._panels.has(n):
				continue
			if _level.liquids.has(c):
				continue
			chances.append([c,d])
	_mix(chances)
	for entry in chances:
		var c: Vector2i = entry[0]
		var d: Vector2i = entry[1]
		if _reserved.has(c) or _reserved.has(c+d):
			continue
		# Preserve the seeded shuffle, occupancy and save slot for every old
		# doorway. A wider opening receives a static, unobstructed arch.
		var feature := _place("door",c,d,true)
		if _level.open_flank(c,d,1) or _level.open_flank(c,d,-1):
			feature.kind="arch"
			feature.erase("other")
			feature.erase("bounds")
		if _reserved.size()>=_rooms.size()*2:
			break

func _furnish() -> void:
	for id in range(1,_rooms.size()):
		var spots := []
		var center: Vector2i = _rooms[id]
		for c: Vector2i in _level._room_at:
			if _level._room_at[c]!=id or _reserved.has(c) or _level.liquids.has(c):
				continue
			if (c-center).length_squared() < 4:
				continue
			var normal := Vector2i.ZERO
			var passage := false
			for d: Vector2i in _level.DIRS:
				if not _level.cells.has(c+d):
					normal = d
				# A pair of large chambers can touch without a corridor.
				# Keep those direct connections clear of tables as well.
				elif _level._room_at.get(c+d,-1)!=id:
					passage = true
			if not passage and normal!=Vector2i.ZERO:
				spots.append([c,normal])
		_mix(spots)
		var theme: String = _level.floor_plan[id]
		var set_list: Array = DRESSING[theme]
		for j in mini(spots.size(),set_list.size()):
			var f := _place(set_list[j],spots[j][0],spots[j][1],false)
			f.theme = theme

func _place(kind: String, c: Vector2i, d: Vector2i, gate: bool) -> Dictionary:
	var front := Vector3(-d.x,0,-d.y)
	var size: Vector3 = SIZES[kind]
	var p: Vector3 = _level.center(c) - front
	if not gate:
		p += front*(size.z*0.5+0.21)
	var interaction := p
	if gate:
		interaction += front * (size.z*0.5+0.08)
		if kind in ["stone","book","sconce"]:
			interaction.y += 1.62
		if kind=="sconce":
			interaction += front * 0.28
	var extent := Vector3(size.x,8,size.z) if d.y else Vector3(size.z,8,size.x)
	var box := AABB(Vector3(p.x,0,p.z)-extent*0.5,extent)
	var f := {"kind":kind,"pos":interaction,"base":p,"yaw":atan2(front.x,front.z),
		"hp":HEALTH.get(kind,1),"block":c,"bounds":box,"size":size}
	_reserved[c] = true
	if gate:
		f.other = c+d
		_reserved[c+d] = true
	_level.features.append(f)
	return f
