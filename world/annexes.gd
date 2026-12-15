extends RefCounted
## A second seed stream adds optional spaces behind the original perimeter.
## Legacy saves retain their cell heights, chest approaches and feature indices.
const DIRS := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]
const VAULT_THEMES := ["ossuary","treasury","sanctum","scriptorium","reliquary"]
const VAULT_PROPS := [
	["urn","bench","urn","armor_stand"],["armor_stand","table","shelf","urn"],
	["bench","urn","bench","chair"],["shelf","table","shelf","chair"],
	["table","shelf","armor_stand","urn"]
]
var rng := RandomNumberGenerator.new()
var level
var reserved: Dictionary

func expand(strata, art_seed: int) -> void:
	level=strata._level
	reserved=strata._reserved.duplicate()
	level.legacy_features=level.features.size()
	rng.seed=art_seed ^ 0x59937a
	for id in strata._rooms.size():
		var center: Vector2i=strata._rooms[id]
		level.hall_centers[id]=center
		var theme: String=level.floor_plan[id]
		var ceiling: float=level.heights[center]+5.0
		if id>0:
			if theme in ["throne","chapel","observatory"]: ceiling+=1.55
			elif theme in ["banquet","library","archives","foundry"]: ceiling+=0.66
			elif theme in ["refuge","nursery","grove","barracks"]: ceiling-=0.66
			ceiling+=rng.randi_range(-2,2)*.13
		for c: Vector2i in level._room_at:
			if level._room_at[c]==id and not level.wing.has(c): level.ceilings[c]=ceiling
	for i in level.legacy_features:
		var f: Dictionary=level.features[i]
		if f.has("chest"): _vault(strata,f,i)
	if strata._wet: _basin()
	_traps()

func _shuffle(list: Array) -> void:
	for i in range(list.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var value=list[i]
		list[i]=list[j]
		list[j]=value

func _vault(strata,f: Dictionary,index: int) -> void:
	var d: Vector2i=f.other-f.block
	var side:=Vector2i(-d.y,d.x)
	var old: Vector2i=level.cell(f.chest)
	var footprint: Dictionary={old:true,old+side:true,old-side:true}
	var length:=rng.randi_range(1,4)
	var left:=rng.randi_range(1,3)
	var right:=rng.randi_range(1,3)
	var round_corners:=rng.randf()<.5
	# First grow straight out, then expand sideways in both directions.
	# A one-cell buffer prevents a neighbouring corridor bypassing the puzzle.
	for z in range(0,length+1):
		for j in range(maxi(left,right)+1):
			for s: int in [-1,1]:
				if j==0 and s==1: continue
				if j>(left if s<0 else right): continue
				if round_corners and z==length and j>1: continue
				var pt:=old+d*z+side*s*j
				if level.cells.has(pt) or footprint.has(pt): continue
				var prev:=pt-side*s if j>0 else pt-d
				if not footprint.has(prev): continue
				var safe:=true
				for dir: Vector2i in DIRS:
					var n:=pt+dir
					if level.cells.has(n) and not footprint.has(n): safe=false
				if safe: footprint[pt]=true
	var theme_id:=rng.randi_range(0,VAULT_THEMES.size()-1)
	var theme: String=VAULT_THEMES[theme_id]
	var id: int=level.floor_plan.size()
	level.floor_plan[id]=theme
	level.hall_centers[id]=old
	f.theme=theme
	f.loot=[]
	f.room_size=footprint.size()
	# Keep cracked walls destructible, including their saved damage.
	if f.kind!="wall" and rng.randf()<.47:
		f.kind="skull" if rng.randf()<.5 else "chain"
		f.size=strata.SIZES[f.kind]
		f.pos=f.base+Vector3(-d.x*.42,1.51,-d.y*.42)
		var extent:=Vector3(2,8,f.size.z) if d.y else Vector3(f.size.z,8,2)
		f.bounds=AABB(Vector3(f.base.x,0,f.base.z)-extent*.5,extent)
	var choices: Array=[]
	var dressing: Array=[]
	var roof: float=level.heights[old]+rng.randf_range(4.15,5.8)
	for pt: Vector2i in footprint:
		level.cells[pt]=true
		level.heights[pt]=level.heights[old]
		level.ceilings[pt]=roof
		if old in level.liquids: level.liquids[pt]=level.liquids[old]
		level.vaults[pt]=index
		level._room_at[pt]=id
		var along: int=(pt-old).x*d.x+(pt-old).y*d.y
		var across: int=(pt-old).x*side.x+(pt-old).y*side.y
		# Central aisle stays unobstructed, including the old save's chest.
		if across==0:
			choices.append(pt)
		elif not footprint.has(pt+side*signi(across)):
			dressing.append([pt,side*signi(across)])
		elif absi(across)==1:
			choices.append(pt)
	if choices.size()>1: choices.erase(old)
	_shuffle(choices)
	var target: Vector2i=choices[0]
	f.chest=level.center(target)
	if choices.size()>=2 and footprint.size()>=7:
		f.loot.append(level.center(choices[1]))
	_shuffle(dressing)
	var props: Array=VAULT_PROPS[theme_id]
	var count:=mini(dressing.size(),mini(4,1+floori(footprint.size()/4.0)))
	for j in count:
		var fact: Dictionary=strata._place(props[j],dressing[j][0],dressing[j][1],false)
		fact.theme=theme
		reserved[fact.block]=true

func _basin() -> void:
	var candidates: Array=[]
	for c: Vector2i in level._room_at:
		if level._room_at[c]==0 or c in reserved or c in level.vaults or c in level.wing: continue
		for d: Vector2i in DIRS:
			if c+d in level.cells or not level._room_at.has(c-d): continue
			var priority:=rng.randf()
			if c not in level.liquids: priority+=1.0
			if level._room_at[c]==1: priority-=.45
			candidates.append([priority,c,d])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	for width: int in [2,1]:
		for candidate in candidates:
			var c: Vector2i=candidate[1]
			var d: Vector2i=candidate[2]
			var side:=Vector2i(-d.y,d.x)
			if not _pool_fits(c,d,side,width): continue
			_carve_pool(c,d,side,width)
			return

func _pool_fits(c: Vector2i,d: Vector2i,side: Vector2i,width: int) -> bool:
	for z in range(1,10):
		var margin:=width+1 if z>=4 else 1
		for x in range(-margin,margin+1):
			if level.cells.has(c+d*z+side*x): return false
	return true

func _carve_pool(c: Vector2i,d: Vector2i,side: Vector2i,width: int) -> void:
	# A dedicated side chamber keeps the critical path walkable. The surface
	# and ceiling remain level down three flights to the sunken reliquary.
	reserved[c]=true
	var h: float=level.heights[c]
	var line: float=level.liquids.get(c,h-.39)
	var id: int=level.floor_plan.size()
	level.floor_plan[id]="cistern"
	level.hall_centers[id]=c+d*6
	var descent: float=rng.randf_range(1.18,1.36)
	var cache:=c+d*7+side*rng.randi_range(1-width,width-1)
	var broken:=rng.randf()<.5
	for z in range(1,9):
		var half:=width if z>=5 else 0
		for x in range(-half,half+1):
			if broken and z in [5,8] and absi(x)==width: continue
			var key:=c+d*z+side*x
			level.cells[key]=true
			level.diving_pool[key]=true
			level.ceilings[key]=h+3.66
			if z>=5: level._room_at[key]=id
			var n:=clampf(z-1.5,0,3)
			level.heights[key]=h-n*descent
			if z in [2,3,4]:
				level.ramps[key]=Vector3(-d.x,0,-d.y)*descent*.5
			if line>h or z>=2: level.liquids[key]=line
	level.dive_loot.append(level.center(cache))

func _traps() -> void:
	# Favor approaches and crossroads. Leave clear space at every door and
	# around the vendors, party spawn, cache locations and boss arena.
	var options: Array=[]
	var exit_id: int=level._room_at[level.cell(level.exit)]
	for c: Vector2i in level.cells:
		if c in reserved or c in level.ramps or c in level.liquids or c in level.diving_pool: continue
		if c in level.wing or c in level.vaults or c in level._panels: continue
		if c.x==0 and c.y>=-9 and c.y<=3: continue
		var id: int=level._room_at.get(c,-1)
		if id==0 or id==exit_id or id==1: continue
		if id<0:
			var vault_neck:=false
			for d: Vector2i in DIRS:
				if c+d in level._panels: vault_neck=true
			if vault_neck: continue
		else:
			var offset: Vector2i=c-level.hall_centers[id]
			if offset.length_squared()<4 or (offset.x<0 and offset.y>0 and offset.length_squared()<=5): continue
		var exits:=0
		var entrance:=false
		var near_gate:=false
		for d: Vector2i in DIRS:
			if (c+d) in reserved: near_gate=true
			if (c+d) in level.cells:
				exits+=1
				if level._room_at.get(c+d,-1)!=id: entrance=true
		if exits<2: continue
		var priority:=rng.randf()*1.8
		if id<0 or entrance: priority+=1
		if near_gate: priority-=.6
		options.append([priority,c])
	options.sort_custom(func(a,b):return a[0]>b[0])
	for entry in options:
		var pos: Vector3=level.center(entry[1])
		var crowded:=false
		for p: Vector3 in level.trap_sites:
			if p.distance_squared_to(pos)<23.0:
				crowded=true
				break
		if not crowded: level.trap_sites.append(pos)
		if level.trap_sites.size()>=20: break
