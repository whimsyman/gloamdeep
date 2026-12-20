extends Node3D
## A floor is a connected graph of chambers. All gameplay queries use the same
## integer grid as collision and rendering, independent of decorative randomness.

const Masonry = preload("res://world/masonry.gd")
const Strata = preload("res://world/strata.gd")
const Fittings = preload("res://world/fittings.gd")
const DIRS := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const REGIONS := [
	"Crypts", "Flooded Cistern", "Flooded Cistern", "Crypts",
	"Drowned Mire", "Fungal Caverns", "Fungal Caverns", "Drowned Mire",
	"Hollow Mines", "Frozen Halls", "Frozen Halls", "Hollow Mines",
	"Sand Labyrinth", "Clockwork Forge", "Clockwork Forge", "Sand Labyrinth",
	"Burning Deep", "Burning Deep", "Burning Deep", "Burning Deep",
]

var spawn := Vector3.ZERO
var exit := Vector3.ZERO
var yaw := 0.0
var tile := 2.0
var rooms: Array[Vector3] = []
var cells := {}
var region: String
var _room_at := {}
var _rng := RandomNumberGenerator.new()
var _paths := {}
var heights := {}
var ramps := {}
var liquids := {}
var floor_plan := {}
var belfry := {}
var wing := {}
var wing_start := Vector3.ZERO
var wing_end := Vector3.ZERO
var wing_name := ""
var legacy_features := 0
var trap_sites: Array[Vector3] = []
var dive_loot: Array[Vector3] = []
var diving_pool := {}
var vaults := {}
var ceilings := {}
var hall_centers := {}
var features: Array[Dictionary] = []
var _blocked := {}
var _panels := {}
var _fittings

func build(run_seed: int, depth: int) -> void:
	generate(run_seed, depth)
	_build_collision()
	var masonry = Masonry.new()
	add_child(masonry)
	masonry.build(self, _room_at, _rng.randi(), depth)
	_fittings = Fittings.new()
	add_child(_fittings)
	_fittings.install(self)
	for i in features.size():
		_set_block(i,true)

func update_features(states: Array, dt: float) -> void:
	if not _fittings:
		return
	_fittings.apply(self,states,dt)

func _set_block(i: int, enabled: bool) -> void:
	var f := features[i]
	if not f.has("block") or f.kind=="arch":
		return
	var a: Vector2i = f.block
	var b: Vector2i = f.get("other", a)
	for c in [a,b]:
		if not _blocked.has(c):
			_blocked[c] = {}
		if enabled:
			_blocked[c][i] = true
		else:
			_blocked[c].erase(i)
			if _blocked[c].is_empty():
				_blocked.erase(c)
	_paths.clear()

func _strikes(c: Vector2i, a: Vector3, b: Vector3, ignore: int) -> bool:
	for i in _blocked[c]:
		if i == ignore:
			continue
		var shape: AABB = features[i].bounds
		if shape.intersects_segment(Vector3(a.x,0,a.z),Vector3(b.x,0,b.z)) != null:
			return true
	return false

func floor_y(pos: Vector3) -> float:
	var c := cell(pos)
	var h: float = heights.get(c, 0.0)
	if ramps.has(c):
		var r: Vector3 = ramps[c]
		h += (pos.x - c.x*tile)*r.x + (pos.z - c.y*tile)*r.z
	return h

func water_depth(pos: Vector3) -> float:
	var c := cell(pos)
	if not liquids.has(c) or liquids[c] is String:
		return 0.0
	return maxf(0.0,liquids[c]-floor_y(pos))

func ceiling_y(c: Vector2i) -> float:
	if ceilings.has(c):
		return ceilings[c]
	var slope: Vector3 = ramps.get(c, Vector3.ZERO)
	return heights.get(c,0.0) + slope.length() + (5.0 if c in _room_at else 3.2)

func surface(pos: Vector3) -> String:
	if liquids.get(cell(pos)) is String:
		return "lava"
	return "water" if water_depth(pos)>0.01 else "stone"

func center(c: Vector2i) -> Vector3:
	return Vector3(c.x * tile, heights.get(c,0.0), c.y * tile)

func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / tile + 0.5), floori(p.z / tile + 0.5))

# The left/right edge of an opening needs a jamb only where it meets a wall.
func open_flank(c: Vector2i, d: Vector2i, side: int) -> bool:
	var near := c+Vector2i(-d.y,d.x)*side
	return cells.has(near) and cells.has(near+d)

## Grid raycast. When crossing a corner exactly, neither flank may be solid.
func clear(a: Vector3, b: Vector3, ignore_feature := -1) -> bool:
	var c := cell(a)
	var dest := cell(b)
	if not cells.has(c) or not cells.has(dest):
		return false
	if _blocked.has(c) and _strikes(c,a,b,ignore_feature):
		return false
	var step := (dest - c).sign()
	var inv_x := tile / absf(b.x - a.x) if step.x else INF
	var inv_z := tile / absf(b.z - a.z) if step.y else INF
	var t_x := (0.5 + step.x * (c.x - a.x / tile)) * inv_x
	var t_z := (0.5 + step.y * (c.y - a.z / tile)) * inv_z
	while c != dest:
		if c.y == dest.y or (c.x != dest.x and t_x < t_z):
			c.x += step.x
			t_x += inv_x
		elif c.x == dest.x or t_z < t_x:
			c.y += step.y
			t_z += inv_z
		else:
			if not cells.has(c + Vector2i(step.x, 0)) or not cells.has(c + Vector2i(0, step.y)):
				return false
			c += step
			t_x += inv_x
			t_z += inv_z
		if not cells.has(c):
			return false
		if _blocked.has(c) and _strikes(c,a,b,ignore_feature):
			return false
	return true

func _fits(a: Vector3, b: Vector3) -> bool:
	var side := Vector3(a.z - b.z, 0.0, b.x - a.x).normalized() * 0.32
	return clear(a, b) and clear(a + side, b + side) and clear(a - side, b - side)

## Each target (including remote players) has one shared breadth-first field.
func next_step(a: Vector3, b: Vector3) -> Vector3:
	var from := cell(a)
	var target := cell(b)
	if not cells.has(from) or not cells.has(target):
		return a
	if _fits(a, b):
		return Vector3(b.x, floor_y(b), b.z)
	if from == target:
		return a
	if not _paths.has(target):
		if _paths.size() >= 12:
			_paths.erase(_paths.keys()[0])
		_paths[target] = _trace(target)
	var field: Dictionary = _paths[target]
	if not field.has(from):
		return a
	var next: Vector2i = field[from]
	var aim := center(next) if _fits(a, center(next)) else center(from)
	for i in 3:
		next = field[next]
		if not _fits(a, center(next)):
			break
		aim = center(next)
	return aim

func _trace(target: Vector2i) -> Dictionary:
	var field := {target: target}
	var queue := [target]
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d: Vector2i in DIRS:
			var n := c + d
			if cells.has(n) and not field.has(n):
				if (_blocked.has(c) or _blocked.has(n)) and not clear(center(c),center(n)):
					continue
				field[n] = c
				queue.push_back(n)
	return field

func generate(run_seed: int, depth: int) -> void:
	region = REGIONS[clampi(depth - 1, 0, REGIONS.size() - 1)]
	_rng.seed = run_seed ^ (depth * 0x45d9f3b)
	rooms.clear()
	cells.clear()
	_room_at.clear()
	_paths.clear()
	heights.clear()
	ramps.clear()
	liquids.clear()
	floor_plan.clear()
	hall_centers.clear()
	ceilings.clear()
	diving_pool.clear()
	dive_loot.clear()
	trap_sites.clear()
	vaults.clear()
	legacy_features = 0
	belfry.clear()
	wing.clear()
	wing_start = Vector3.ZERO
	wing_end = Vector3.ZERO
	wing_name = ""
	features.clear()
	_panels.clear()
	_blocked.clear()
	# Keep an unobstructed view along the entry nave. Grow a random tree
	# from the next room out, then open shortcuts between nearby nodes.
	var slots := [Vector2i.ZERO, Vector2i.UP]
	var positions := [Vector2i.ZERO, Vector2i(0, -8)]
	var links := [Vector2i(0, 1)]
	var count := _rng.randi_range(9, 11) + mini(2, depth / 6)
	while slots.size() < count:
		var choices := []
		for i in range(1, slots.size()):
			for d: Vector2i in DIRS:
				var n: Vector2i = slots[i] + d
				if not n in slots and n.length_squared() > 1:
					choices.append([i, n])
		var pick: Array = choices[_rng.randi() % choices.size()]
		var idx := slots.size()
		slots.append(pick[1])
		positions.append(pick[1] * 9 + Vector2i(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1)))
		links.append(Vector2i(pick[0], idx))
		for j in range(1, idx):
			if j != pick[0] and slots[j].distance_squared_to(pick[1]) == 1 and _rng.randf() < 0.48:
				links.append(Vector2i(j, idx))
	for i in slots.size():
		var span := Vector2i(_rng.randi_range(1, 3), _rng.randi_range(1, 3))
		if i < 2:
			span = Vector2i(2, 2)
		elif i == slots.size() - 1 or span == Vector2i.ONE:
			span = Vector2i(3, 3)
		var shape := _rng.randi() % 5 if i > 1 else 0
		for x in range(-span.x, span.x + 1):
			for z in range(-span.y, span.y + 1):
				if shape > 0 and abs(x) == span.x and abs(z) == span.y:
					continue
				if shape == 2 and abs(x) >= 2 and abs(z) >= 2:
					continue
				if shape == 3 and span.x + span.y == 6 and abs(x) == 2 and abs(z) == 2:
					continue
				var c: Vector2i = positions[i] + Vector2i(x, z)
				cells[c] = true
				_room_at[c] = i
	for link: Vector2i in links:
		_link(positions[link.x], positions[link.y], slots[link.x].x == slots[link.y].x)
	# Put the destination in the farthest chamber by actual walking distance.
	var field := _trace(Vector2i.ZERO)
	var farthest := 0
	var last := 1
	for i in positions.size():
		rooms.append(center(positions[i]))
		var c: Vector2i = positions[i]
		var dist := 0
		while c != Vector2i.ZERO:
			c = field[c]
			dist += 1
		if dist > farthest:
			last = i
			farthest = dist
	spawn = rooms[0]
	exit = rooms[last]
	rooms[last] = rooms[-1]
	rooms[-1] = exit
	Strata.new().lay_out(self,positions,depth,_rng.randi())
	for i in rooms.size():
		rooms[i] = center(cell(rooms[i]))
	spawn = rooms[0]
	exit = rooms[-1]

func _link(a: Vector2i, b: Vector2i, vertical: bool) -> void:
	var mid := (a + b) / 2
	var p := a
	var bends := [Vector2i(a.x, mid.y), Vector2i(b.x, mid.y)] if vertical else [Vector2i(mid.x, a.y), Vector2i(mid.x, b.y)]
	bends.append(b)
	for end: Vector2i in bends:
		while p != end:
			p += (end - p).sign()
			cells[p] = true

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Stone"
	add_child(body)
	var faces := PackedVector3Array()
	var edge := tile * 0.5
	for c: Vector2i in cells:
		var p := center(c)
		var top := ceiling_y(c) - p.y
		var slope: Vector3 = ramps.get(c,Vector3.ZERO)
		var u := Vector3(edge,slope.x*edge,0)
		var v := Vector3(0,slope.z*edge,edge)
		faces.append_array([p-u-v,p+u-v,p+u+v,p-u-v,p+u+v,p-u+v])
		for d: Vector2i in DIRS:
			if cells.has(c + d):
				continue
			var side := p + Vector3(d.x,-1.0,d.y)*edge
			var ext := Vector3(d.y, 0, -d.x) * edge
			var h := Vector3.UP * (top+2.0)
			faces.append_array([side - ext, side + ext, side + ext + h, side - ext, side + ext + h, side - ext + h])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var walls := CollisionShape3D.new()
	walls.shape = shape
	body.add_child(walls)
