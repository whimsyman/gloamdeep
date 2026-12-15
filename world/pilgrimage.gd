extends RefCounted
## The outer sanctuary only touches one flat room wall. Its own seed stream
## cannot change the main dungeon, and it never adjoins a hidden vault.
const NAMES := {
	"Crypts":"The Mourning Rows",
	"Flooded Cistern":"The Drowned Choir",
	"Drowned Mire":"Weeping Grotto",
	"Fungal Caverns":"The Violet Bloom",
	"Hollow Mines":"The Old Cuttings",
	"Frozen Halls":"The Winter Cloister",
	"Sand Labyrinth":"Asterion’s Knot",
	"Clockwork Forge":"The Winding House",
	"Burning Deep":"The Ember Causeway",
}
const X := Vector2i.RIGHT
const Z := Vector2i.DOWN
const DIRS := [X,-X,Z,-Z]
var rng := RandomNumberGenerator.new()
var tiles := {}
var half: int
var span: int

func carve(level, reserved: Dictionary, art_seed: int) -> void:
	rng.seed = art_seed ^ 0x47bdaa9
	var rims := []
	var exit_id: int = level._room_at[level.cell(level.exit)]
	for c: Vector2i in level._room_at:
		var id: int = level._room_at[c]
		if id==0 or reserved.has(c) or level.liquids.get(c) is String:
			continue
		for d: Vector2i in DIRS:
			if level.cells.has(c+d) or not level._room_at.has(c-d):
				continue
			var priority := rng.randf()
			if id==exit_id: priority += 4.0
			if id==1: priority += 1.5
			if level.liquids.has(c): priority += 0.65
			rims.append([priority,c,d])
	rims.sort_custom(func(a,b):return a[0]<b[0])
	var maze: bool = level.region=="Sand Labyrinth"
	for width in ([4,3,2] if maze else [3,2]):
		half=width
		span=half*2
		for rim in rims:
			var c: Vector2i = rim[1]
			var d: Vector2i = rim[2]
			var side := Vector2i(d.y,-d.x)
			if _vacant(level.cells,c,d,side):
				_build(level,c,d,side)
				return

func _vacant(cells: Dictionary,c: Vector2i,d: Vector2i,side: Vector2i) -> bool:
	for i in [-1,1]:
		if cells.has(c+d+side*i):
			return false
	# Check a one-cell perimeter so no side path can bypass an existing gate.
	for z in range(2,5+span):
		for x in range(-half-1,half+2):
			if cells.has(c+d*z+side*x):
				return false
	return true

func _build(level,c: Vector2i,d: Vector2i,side: Vector2i) -> void:
	level.wing_start=level.center(c)
	level.wing_name=NAMES[level.region]
	var landing := c+d*3
	var high := true
	var lava := false
	match level.region:
		"Sand Labyrinth":
			_maze()
			high=false
		"Drowned Mire","Fungal Caverns","Hollow Mines":
			_grotto()
		"Burning Deep":
			_causeway()
			lava=true
		_:
			_cloister(level.region)
	var endpoint := _distant(lava)
	var old_height: float = level.heights[c]
	var height := old_height+1.08
	if level.region in ["Hollow Mines","Burning Deep"] or (not level.liquids.has(c) and rng.randf()<0.5):
		height=old_height-1.08
	var rise := (height-old_height)*0.5
	for i: int in [1,2]:
		var key := c+d*i
		level.cells[key]=true
		level.wing[key]=true
		level.heights[key]=old_height+rise*(i-0.5)
		level.ramps[key]=Vector3(d.x,0,d.y)*rise*.5
		if level.liquids.has(c):
			level.liquids[key]=level.liquids[c]
	for point: Vector2i in tiles:
		var key := landing+side*point.x+d*point.y
		level.cells[key]=true
		level.wing[key]=true
		level.heights[key]=height
		if high: level._room_at[key]=level._room_at[c]
		if not tiles[point]: level.liquids[key]="lava"
	level.wing_end=level.center(landing+side*endpoint.x+d*endpoint.y)

func _maze() -> void:
	# Backtrack over every other cell. Keep one deliberate return loop.
	var stack := [Vector2i.ZERO]
	tiles[Vector2i.ZERO]=true
	while not stack.is_empty():
		var at: Vector2i=stack.back()
		var dirs := []
		for dir: Vector2i in DIRS:
			var next := at+dir*2
			if _inside(next) and not tiles.has(next): dirs.append(dir)
		if dirs.is_empty():
			stack.pop_back()
		else:
			var step: Vector2i=dirs[rng.randi()%dirs.size()]
			tiles[at+step]=true
			tiles[at+step*2]=true
			stack.append(at+step*2)
	for i in 30:
		var pt := Vector2i(rng.randi_range(-half,half),rng.randi_range(1,span-1))
		if not tiles.has(pt) and ((tiles.has(pt-X) and tiles.has(pt+X)) or (tiles.has(pt-Z) and tiles.has(pt+Z))):
			tiles[pt]=true
			break

func _inside(pt: Vector2i) -> bool:
	return absi(pt.x)<=half and pt.y>=0 and pt.y<=span

func _grotto() -> void:
	# Carve successive chambers along a winding fault, sometimes leaving a
	# projecting rib of rock or a little pocket behind a bend.
	var x := 0
	for z in span+1:
		var next := clampi(x+rng.randi_range(-1,1),1-half,half-1)
		var left := maxi(-half,mini(x,next)-rng.randi_range(0,2))
		var right := mini(half,maxi(x,next)+rng.randi_range(1,2))
		for i in range(left,right+1):
			tiles[Vector2i(i,z)]=true
		x=next
	for pass_index in 2:
		for pt: Vector2i in tiles.keys():
			if rng.randf()>.29: continue
			var next: Vector2i=pt+DIRS[rng.randi()%4]
			if _inside(next): tiles[next]=true

func _causeway() -> void:
	var x := 0
	for z in span+1:
		var next := 0 if z==span else clampi(x+rng.randi_range(-1,1),1-half,half-1)
		for i in range(-half,half+1):
			tiles[Vector2i(i,z)]=(i>=mini(x,next) and i<=maxi(x,next)) or (z in [0,span] and absi(i)<=1)
		x=next

func _cloister(region: String) -> void:
	var arcade := region in ["Clockwork Forge","Flooded Cistern"]
	var mirror := -1 if rng.randf()<.5 else 1
	for z in span+1:
		var column := rng.randi_range(1,half-1)
		for i in range(-half,half+1):
			if z%2==1:
				if arcade:
					if i!=mirror*column: continue
				elif absi(i)==column: continue
			tiles[Vector2i(i,z)]=true
		if z%2==1: mirror=-mirror

func _distant(lava: bool) -> Vector2i:
	var queue := [Vector2i.ZERO]
	var visited := {Vector2i.ZERO:true}
	for pt: Vector2i in queue:
		for d: Vector2i in DIRS:
			var n := pt+d
			if not visited.has(n) and tiles.get(n,false):
				visited[n]=true
				queue.append(n)
	return Z*span if lava else queue.back()
