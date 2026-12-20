extends "res://models/models.gd"
## Faceted miniatures for the pack, vendors and dropped loot. Reuse Models'
## indexed mesh builder and paint finish. Archery equipment separates the
## string and projectile so a held bow can replace them with live joints.

var _grade: int
var _tone: String
var _shade: String
var _trim: String
var _edge: String
var _metal: String
var _number: int

func model(item: Dictionary) -> Node3D:
	_number=item.get("id",-1)
	var shape := String(item.shape)
	_grade = clampi(int(item.tier), 1, 5)
	_tone = String(item.color)
	var id := "loot_%s_%s_%s" % [shape, _grade, _tone.trim_prefix("#")]
	if _number>=300: id+="_"+str(_number)
	if not _cache.has(id):
		_tone = Color(_tone).lerp(Color("64483c"),0.25).to_html(false)
		_shade = Color(_tone).darkened(0.48).to_html(false)
		_trim = [BRASS, "9b744b", "8f8981", "c29457", "c6ac72", "e2c59a"][_grade]
		_metal = [IRON, "877c71", "6f7d83", "788f8a", "837a8c", "b89561"][_grade]
		_edge = Color(_metal).lightened(0.65).to_html(false)
		if _number>=300:
			_tone=Color(item.color).lerp(Color("5a4032"),.12).to_html(false)
			_shade=Color(_tone).darkened(.59).to_html(false)
			_metal=Color(_tone).lerp(Color("918b83"),.56).to_html(false)
			_edge=Color(_metal).lightened(.68).to_html(false)
		_start()
		_part("body")
		match shape:
			"sword", "saber", "greatsword", "dagger", "kukri", "knife": _loot_blade(shape)
			"axe", "hatchet", "greataxe", "pickaxe", "hammer", "flail", "mace": _loot_hafted(shape)
			"torch": _torch_geometry(true,_grade,_tone)
			"staff", "scepter", "wand": _loot_focus(shape)
			"bow", "longbow", "crossbow": _loot_archery(shape)
			"helmet", "hood", "crown", "mask": _loot_headwear(shape)
			"cuirass", "robe", "vest", "boots", "gloves", "shield", "buckler": _loot_armor(shape)
			"apple", "bread", "cheese", "mushroom", "meat", "fish", "pear", "pie", "carrot", "stew": _loot_food(shape)
			"map", "scroll", "lantern", "key", "tome", "whetstone": _loot_tool(shape)
			"potion", "vial", "flask", "elixir", "bottle": _loot_potion(shape)
			_: _loot_relic(shape)
		if _number>=300 and shape not in ["bow","longbow","crossbow","tome"]: _vault_work(shape)
		_bake(id)
	var node := _spawn(id, shape)
	node.set_meta("base",item.get("base",shape))
	var body: MeshInstance3D = node.get_meta("rig").body
	var bounds := body.mesh.get_aabb()
	if node.get_meta("rig").has("tackle"):
		# Tackle inherits the whole stock transform. Center the union once.
		bounds = bounds.merge(node.get_meta("rig").tackle.mesh.get_aabb())
	body.position = -bounds.get_center()
	var span := maxf(bounds.size.y, Vector2(bounds.size.x, bounds.size.z).length())
	body.get_parent().scale = Vector3.ONE * (1.5 / span)
	node.set_meta("origin", body.position)
	return node

# Octagonal profiles keep edges readable when a model turns under the light.
# The blade uses the same cross-section with angled, polished cutting edges.
const _PROFILE := [
	Vector2(-0.30,0.5), Vector2(0.30,0.5), Vector2(0.5,0.30), Vector2(0.5,-0.30),
	Vector2(0.30,-0.5), Vector2(-0.30,-0.5), Vector2(-0.5,-0.30), Vector2(-0.5,0.30)
]
const _KEEL := [
	Vector2(-0.2,0.52), Vector2(0.17,0.52), Vector2(0.5,0.084), Vector2(0.5,-0.084),
	Vector2(0.17,-0.52), Vector2(-0.2,-0.52), Vector2(-0.5,-0.084), Vector2(-0.5,0.084)
]

func _box(x:float, y:float, z:float, w:float, h:float, d:float, hex:String, glow:float=0, angle:float=0, tilt:float=0):
	if minf(w,d) < 1.06 or h < 0.5 or angle != 0.0 or tilt != 0.0:
		super._box(x,y,z,w,h,d,hex,glow,angle,tilt)
		return
	_loot_cast_sections([[y-h*0.5,w,d,x,z], [y+h*0.5,w,d,x,z]], hex, glow)

# One ring per row (height, width, depth, center x, center z).
func _loot_cast_sections(rows: Array, hex: String, glow := 0.0, keen := false) -> void:
	var profile := _KEEL if keen else _PROFILE
	var tint := Color(_inlay.get(hex,hex))
	tint.a = glow
	var prev := PackedVector3Array()
	for j in rows.size():
		var row: Array = rows[j]
		var ring := PackedVector3Array()
		var x: float = row[3] if row.size() >= 4 else 0.0
		var z: float = row[4] if row.size() >= 5 else 0.0
		for p: Vector2 in profile:
			ring.append(Vector3(x+row[1]*p.x,row[0],z+row[2]*p.y))
		if j == 0 or j == rows.size()-1:
			var start := _vertices.size()
			_vertices.append_array(ring)
			for i in 8:
				_normals.append(Vector3.DOWN if j == 0 else Vector3.UP)
				_colors.append(tint)
			for i in range(1,7):
				if j == 0:
					_indices.append_array([start,start+i,start+i+1])
				else:
					_indices.append_array([start,start+i+1,start+i])
		if j > 0:
			for i in 8:
				var next := (i+1)%8
				var n := (prev[next]-prev[i]).cross(ring[i]-prev[i]).normalized()
				var color := tint
				if keen:
					match i:
						1, 3: color = Color(_metal).lerp(Color("afbbc6"),.47)
						2, 6: color = Color(_edge)
						5, 7: color = Color(_metal).lightened(0.29)
					color.a = .27 if i in [2,6] else (.115 if i in [1,3,5,7] else glow)
				var a := _vertices.size()
				_vertices.append_array([prev[i], prev[next], ring[next], ring[i]])
				_normals.append_array([n,n,n,n])
				_colors.append_array([color,color,color,color])
				_indices.append_array([a,a+2,a+1,a,a+3,a+2])
		prev = ring

func _loot_jewel(x: float,y: float,w: float,h: float,d: float,hex: String,glow := 0.0) -> void:
	var rows := []
	for i in range(-3,4):
		var r := maxf(0.17,cos(i*PI/6))
		rows.append([y + sin(i*PI/6)*h*0.5, w*r, d*r, x])
	_loot_cast_sections(rows,hex,glow)

func _loot_seal(x: float, y: float, z: float, k := 1.0) -> void:
	# Higher ranks gain a jewel mount, then enamel wings and a crown.
	_box(x,y,z,1.65*k,1.65*k,0.48*k,_trim,0,PI/4)
	_box(x,y,z+0.28*k,1.1*k,1.1*k,0.4*k,_tone,0.08*_grade,PI/4)
	if _grade >= 2:
		_box(x-0.19*k,y+0.18*k,z+0.53*k,0.42*k,0.42*k,0.17*k,LINEN,0.4)
	for s in [-1,1]:
		if _grade >= 3:
			_box(x+s*1.12*k,y,z,0.52*k,0.94*k,0.4*k,_trim)
		if _grade >= 4:
			_box(x+s*1.55*k,y+0.27*k,z,0.52*k,1.05*k,0.34*k,_trim)
	if _grade >= 5:
		_box(x,y+1.43*k,z,0.58*k,0.58*k,0.44*k,_tone,0.7,PI/4)
		_box(x,y-1.43*k,z,0.48*k,0.48*k,0.44*k,_trim,0.12,PI/4)

func _loot_grip(length: float) -> void:
	_tube(Vector3.ZERO,Vector3.DOWN*length,0.89,0.74,WALNUT,0,8)
	for i in int(length/0.78):
		var y := -0.27-i*0.78
		_orb(0,y,0,1.99-i*0.029,0.74,1.98-i*0.031,LEATHER if i%3 else _shade,0,-0.21)
	_orb(0,-length,0,2.53,1.74,2.43,_trim)
	_loot_jewel(0,-length-0.69,1.84,1.81,1.84,_tone,0.12)

func _loot_blade(shape: String) -> void:
	var length: int = {"sword":19,"saber":17,"greatsword":24,"knife":7,"dagger":10,"kukri":11}[shape]
	var w: float = {"sword":3.6,"saber":2.5,"greatsword":5.1,"knife":2.2,"dagger":3.1,"kukri":3.8}[shape]
	var guard := w + (_grade*0.26 if shape != "knife" else -0.7)
	_loot_grip(11.6 if shape == "greatsword" else 6)
	for s in [-1,1]:
		_tube(Vector3.ZERO,Vector3(guard*s,0.46,0),1.11,0.59,BRONZE,0,8)
		_tube(Vector3(0,0.44,0),Vector3(guard*s,0.73,0),0.79,0.43,_trim,0,7)
		_orb(guard*s,0.41,0,1.34,1.7+_grade*0.27,1.65,_trim)
		if _grade >= 4:
			_box(guard*s,1.87,0,0.81,1,1.97,_tone,0.45)
	if shape == "saber":
		for i in 5:
			_box(guard-i*0.38,-1.0-i,0,0.75,1.54,1.18,_trim)
		_box(1,-5.2,0,2.12,0.85,1.19,_trim)
	var rows: Array
	match shape:
		"saber":
			rows = [[0,w,1],[7,w,1],[11,w,1,0.5],[15,w*1.1,0.93,2],[17,w*0.8,0.76,3.26],[19,0.1,0.12,5.24]]
		"kukri":
			rows = [[0,w*0.62,1],[4,w*0.76,1,1.51],[7,w,1.04,0.3],[9,w*1.17,0.93,-1.4],[11,w*0.76,0.69,-2.61],[12.5,0.08,0.07,-3.37]]
		"knife":
			rows = [[0,w,1],[5,w,0.89],[6,w*0.87,0.78,0.16],[8,0.1,0.1,0.99]]
		_:
			rows = [[0,w,1],[length*0.62,w*0.91,0.94],[length-1,w*0.76,0.81],[length+1.97,0.09,0.08]]
	# A blade's silhouette should reveal its maker, even without colour.
	match _number:
		300: rows=[[0,4.7,1.39],[3,4,1.3],[3.55,2.64,1.16],[16,2.46,1.06],[22,.06,.1]]
		305: rows=[[0,2.24,1],[4.23,3,1,1.3],[7.25,4.67,.92,.5],[9.41,4.18,.9,-1.42],[12.6,.12,.09,-5.5]]
		308: rows=[[0,6.4,1.53],[5,6.1,1.3],[8,4.53,1.44],[18,5.75,1.18],[23,5.4,1.0],[26,.09,.13,-2.6]]
		312: rows=[[0,2.87,1],[7,2.4,.86,.94],[13,3.1,.89,2.8],[17,2.68,.89,5.75],[19,.09,.09,8.43]]
		314: rows=[[0,2.4,.81],[2,2.73,.94],[4,1.57,.74],[13,.05,.1]]
		316: rows=[[0,4.05,1.3],[5,3.8,1.26],[12,3.1,1.17],[15,4.6,1.01],[22,.06,.1]]
	_loot_cast_sections(rows,_metal,0,true)
	if shape in ["sword", "greatsword", "dagger"]:
		_box(0,0.4*length,0.51,0.37,0.61*length,0.09,_shade)
	for i in mini(_grade,3):
		var y := 1.89+i*1.2
		var x := 0.365*y if shape == "kukri" else 0.0
		_box(x,y,0.61,0.46,0.46,0.15,_tone,0.32,PI/4)
	_loot_seal(0,0,1.31,0.92)

func _loot_hafted(shape: String) -> void:
	var reach := 16 if shape == "greataxe" else 8 if shape == "hatchet" else 12
	_loot_grip(11.6 if shape=="greataxe" else 7)
	_box(0,reach*0.5,0,1.76,reach,1.86,WOOD)
	for i in _grade:
		_box(0,reach-3.1-i*1.11,0,2.05,0.51,2.15,_trim)
	_box(0,reach,0,3.2,4.5,3.22,_metal)
	if shape in ["axe","hatchet","greataxe","pickaxe"]:
		for s in [-1,1]:
			_box(s*3.1,reach,0,3.5,2.91,2.17,_metal)
			if shape == "pickaxe" or (s == 1 and shape != "greataxe"):
				_box(s*5.7,reach-0.61,0,2.3,2.05,1.63,_metal)
				_box(s*6.8,reach-1.84,0,1.24,2.01,1.47,_edge)
				_box(s*7.3,reach-3,0,0.71,1.1,0.93,_edge)
			else:
				var h := 5 if shape == "hatchet" else 8
				_box(s*4.83,reach-0.74,0,2.1,h,2.28,_metal)
				_box(s*5.99,reach-0.74,0,1.1,h+1.5,2.08,_edge)
				_box(s*6.9,reach-0.74,0,0.9,h-0.43,1.44,LINEN)
				_box(s*5.11,reach-0.74,0,0.58,h-1.61,2.41,_shade)
	elif shape == "hammer":
		_box(0,reach,0,11,5.45,4.8,_metal)
		for s in [-1,1]:
			_box(5*s,reach,0,1.95,6.3,5.6,_trim)
			_box(6.1*s,reach,0,1,5.7,4.9,_edge)
	elif shape == "flail":
		for i in 7:
			_box(1+i*1.03,reach+0.7-i*0.63,0,1.86,0.75,0.82,IRON if i%2 else _trim,0,-0.55)
		_loot_jewel(8.5,reach-5,6.08,6.08,6.08,_metal)
		for i in 8:
			_box(8.5+cos(i*PI/4)*3,reach-5+sin(i*PI/4)*3,0,1.3,1.3,1.5,_edge,0,PI/4)
	else:
		_box(0,reach,0,4.6,7,4.4,_shade)
		for s in [-1,1]:
			_box(s*2.9,reach,0,1.6,5.6,2.7,_metal)
			_box(s*3.93,reach,0,0.78,4.4,2.06,_edge)
			_box(0,reach+s*3.8,0,3.72,1.17,3.89,_trim)
	_loot_seal(0,reach,2.6 if shape == "hammer" else 2.27 if shape == "mace" else 1.67,1.21)

func _loot_focus(shape: String) -> void:
	_loot_grip(7)
	var h := 17 if shape == "staff" else 12 if shape == "scepter" else 8
	_box(0,h*0.5,0,1.83,h,1.93,WOOD)
	for i in _grade:
		_box(0,h-1-i*1.18,0,2.36,0.76,2.44,_trim)
	var k := 0.64 if shape=="wand" else 1.02
	_tube(Vector3(0,h-2.7,0),Vector3(0,h+0.34,0),1.04,1.84*k,_trim)
	for s in [-1,1]:
		_tube(Vector3(0,h-0.68,0),Vector3(s*3.29*k,h+1.34*k,0),1.04*k,0.73*k,_trim)
		_tube(Vector3(s*3.29*k,h+1.34*k,0),Vector3(s*3.47*k,h+4.86*k,0),0.73*k,0.47*k,_metal)
		_tube(Vector3(s*3.47*k,h+4.86*k,0),Vector3(s*1.83*k,h+6.69*k,0),0.46*k,0.035*k,_trim)
	if shape=="scepter":
		_orb(0,h+6.88,0,6.76,0.86,1.7,_trim)
		_tube(Vector3(0,h+6.91,0),Vector3(0,h+9.03,0),1.03,0.04,_trim)
	_loft([[h+k,0.11,0.13],[h+3.26*k,4.33*k,4.33*k],[h+4.1*k,4.14*k,4.14*k],[h+6.11*k,0.13,0.12]],_tone,6,0.63)
	_loot_seal(0,h,1.43,k*0.99)

func _loot_archery(shape: String) -> void:
	if shape == "crossbow":
		# Local +Y is the flight line. Gripping the stock from underneath
		# leaves the bolt channel above the hand when mounted on the rig.
		_loft([[-6.2,3.96,3.1],[-2.19,2.57,2.44,0.12],[1,3.23,2.84],[8.87,3.62,2.66],[10.1,2.9,2.45]],WOOD)
		_tube(Vector3(0,-0.84,-1.3),Vector3(0,-0.84,-5.52),0.95,0.81,LEATHER,0,8)
		_tube(Vector3(0,-0.84,-5.21),Vector3(0,-0.84,-5.77),0.96,0.99,_trim)
		_tube(Vector3(0,-5.72,0),Vector3(0,-6.39,0),1.93,1.82,BRONZE,0,8)
		for s in [-1,1]:
			_tube(Vector3(s*0.71,0.41,1.31),Vector3(s*0.77,10.17,1.31),0.21,0.24,_metal)
			_tube(Vector3(0,8.51,0),Vector3(5.81*s,7.42,0),1.18,1.03,_metal)
			_tube(Vector3(5.81*s,7.42,0),Vector3(9.14*s,5.34,0),1.04,0.79,_metal)
			_tube(Vector3(9.14*s,5.34,0),Vector3(11.87*s,2.41,0),0.78,0.37,_trim)
			_orb(9.14*s,5.34,0,1.69,1.69,1.64,_trim)
			_orb(s*1.62,4.11,0,0.81,3.38,2.9,_trim)
		_loot_seal(0,-3.37,1.46,1.06)
		if _number>=300: _vault_work(shape)
		_part("tackle",0,0,0,"body")
		for s in [-1,1]:
			_tube(Vector3(11.87*s,2.41,0),Vector3(0,0.48,1.87),0.14,0.15,LINEN)
		_tube(Vector3(0,0.48,1.87),Vector3(0,11.87,1.87),0.33,0.32,WOOD)
		_tube(Vector3(0,11.43,1.87),Vector3(0,14.46,1.87),1.03,0.01,_edge,0,5)
	else:
		var h := 17.61 if shape=="longbow" else 14.68
		_tube(Vector3(0,-3.51,0),Vector3(0,3.51,0),0.94,0.89,LEATHER,0,8)
		for s in [-1,1]:
			var pts := [Vector3(0,3*s,0),Vector3(0.51,h*0.41*s,0),Vector3(1.65,h*0.65*s,0),Vector3(4.48,h*0.81*s,0),Vector3(6.22,h*0.95*s,0),Vector3(6.47,h*s,0)]
			for j in 5:
				_tube(pts[j],pts[j+1],0.93-j*0.12,0.835-j*0.12,WOOD if j<3 else _metal,0,8)
			for i in _grade: _orb(i*0.16,s*(3.33+i*0.85),0,2.03-i*0.077,0.48,2.11-i*0.08,_trim)
			_orb(6.47,h*s,0,1.18,1.17,1.11,_trim)
		if _number>=300: _vault_work(shape)
		_part("tackle",0,0,0,"body")
		for s in [-1,1]:
			_tube(Vector3(6.47,h*s,0),Vector3(6.47,1.11,1.09),0.09,0.1,LINEN,0,5)
		_tube(Vector3(6.47,1.11,1.09),Vector3(-12,1.11,1.09),0.24,0.22,WOOD)
		_tube(Vector3(-11.53,1.11,1.09),Vector3(-14.73,1.11,1.09),0.97,0.03,_edge,0,5)
		_orb(4.43,1.11,1.09,3.23,1.73,0.4,_tone)

func _loot_headwear(shape: String) -> void:
	if shape == "crown":
		for s in [-1,1]:
			_box(0,0,4*s,9.2,3,1.2,_metal)
			_box(4*s,0,0,1.2,3,7,_metal)
			_box(0,-1,4*s,9.6,0.64,1.46,_trim)
			for i in range(-2,3):
				var h := 4.6 if i % 2 == 0 else 2.7
				_box(i*2,1.34+h*0.5,4*s,1.38,h,1.16,_trim)
				_box(i*2,1.34+h,4*s,1.21,1.21,1.22,_tone,0.27,PI/4)
			_box(s*4,2.8,0,1.17,4,1.38,_trim)
		_loot_seal(0,0,4.91,1.32)
		return
	var cap := _tone if shape == "hood" else _metal
	var rim := _shade if shape == "hood" else _trim
	var d := 2 if shape == "mask" else 8
	_box(0,0,0,8,7,d,INK)
	_loot_cast_sections([[2.2,9.82,d+0.74],[3.6,9.46,d+0.5],[5.36,7.71,d*0.9],[6.12,4.75,d*0.6]],cap)
	_box(0,2.2,d*0.5,9.89,0.67,1.33,rim)
	for s in [-1,1]:
		_box(s*4.2,-1.01,0,1.7,6.55,d+0.6,cap)
		_box(s*3.54,-0.81,d*0.5,0.84,6.33,1,rim)
		if shape == "mask":
			_box(s*2,-1.4,1.12,2.4,3.14,0.83,_tone)
			_box(s*2,0.83,1.04,1.78,0.44,0.37,_edge,0.46,-s*0.21)
			_box(s*4.33,5,0,1.56,3.5,2.05,rim,0,-s*0.37)
	if shape == "helmet":
		_box(0,0,4.32,1.18,4.96,1.05,_trim)
		_loot_cast_sections([[4.5,1.54,8.2,0,-1.4],[6.71,1.52,7.53,0,-1.6],[8.23,1.46,5.21,0,-2.87]],_tone)
	elif shape == "hood":
		_box(0,-3.67,0,11.28,2.1,9.32,rim)
		_box(0,5.52,-2.76,4,2.33,4,cap)
	else:
		_box(0,-1.64,1.55,1.51,4.1,1.18,_trim)
	_loot_seal(0,3.24,d*0.5+0.62,1)

func _loot_armor(shape: String) -> void:
	if shape in ["shield","buckler"]:
		_inlay = {RED:_tone,WINE:_shade,STEEL:_metal,GILT:_trim}
		_shield(shape=="buckler",_tone,_grade)
		_inlay = {}

	elif shape in ["boots","gloves"]:
		for s in [-1,1]:
			var x: float = 3.44*s
			_box(x,0,0,4.78,6.8,4.16,LEATHER)
			_box(x,2.51,0,5.3,2.25,4.75,_tone)
			_box(x,3.55,0,5.47,0.55,4.94,_trim)
			if shape == "boots":
				_box(x,-3.53,1.15,4.91,2.93,6.43,BOOT)
				_box(x,-5,1.15,5.08,0.64,6.61,DARK)
				_box(x,-3.49,3.56,5,2.06,1.79,_metal)
				_box(x,-1.2,0,4.99,0.89,4.27,_shade)
			else:
				for i in 4:
					_box(x+(i-1.5)*1.18,-4.4,0,1.07,3.2-(i%3)*0.29,3.12,_metal)
				_box(x+s*2.53,-1.45,0,1.77,3.72,3.61,_metal,0,s*0.34)
			_loot_seal(x,1.89,2.4,1.01)
	else:
		var coat := _metal if shape == "cuirass" else _tone
		_loot_cast_sections([[-5,9.4,5.32],[-2,8.98,4.96],[4.61,9.41,5.32]],_shade)
		_loot_cast_sections([[-0.94,9.32,5.63],[2.21,10.52,6.28],[4.91,10.44,5.85]],coat)
		_box(0,4.88,0,5.64,1.16,5.4,DARK)
		for s in [-1,1]:
			_box(s*4.96,4.62,0,2.9,1.69,6.39,_trim)
			_box(s*5.65,3.77,0,2.24,1.78,6.6,coat)
			_box(s*1.49,2.63,3.13,0.65,5.53,0.55,_trim,0,-0.52*s)
			if shape == "cuirass":
				_box(s*6.62,3.62,0,3.01,2.61,6.64,_metal)
				_box(s*6.98,2.16,0,2.89,0.87,6.86,_trim)
			if shape == "robe":
				_box(s*6.4,0,0,2.63,7.01,4.59,_tone)
				_box(s*6.4,-3.24,0,2.97,1.07,4.96,_trim)
		_box(0,-2.41,0,9.94,1.61,5.86,WALNUT)
		_box(0,-2.41,3.09,2.11,1.41,0.47,_trim)
		if shape == "robe":
			_loot_cast_sections([[-9.68,11.17,6.4],[-3.55,9.46,5.66]],_tone)
			_box(0,-9.53,0,11.61,0.73,6.7,_trim)
			_box(0,-6.56,3.22,1.04,5.63,0.49,_shade)
		_loot_seal(0,1,3.55,1.13)

func _loot_food(shape: String) -> void:
	var herb := "639645"
	match shape:
		"apple", "pear":
			if shape == "apple":
				_loot_cast_sections([[-4,3.91,4.13],[-2,7.64,7.83],[1.3,8.3,8.06],[3.43,6.6,6.46],[4.14,4.37,4.39]],_tone)
			else:
				_loot_cast_sections([[-4,3.41,3.61],[-2,7.79,7.79],[-0.3,7.89,7.89],[2.4,5.41,5.41],[4.67,2.93,2.93]],_tone)
			_box(0,4.75,0,0.81,2.81,0.73,WOOD,0,-0.25)
			_box(-1.65,5.55,0,3.56,1.36,1.61,herb,0,-0.36)
			for i in _grade:
				_box(-2+i*0.7,1+sin(i*0.9)*0.73,3.71 if shape=="apple" else 2.71,0.58,0.62,0.83,LINEN,0.12)
		"bread":
			_orb(0,-1,0,13,4.26,6.43,_shade)
			_loot_cast_sections([[-1.97,13.12,7],[0.6,13.32,7.41],[2.71,11.8,6.42],[3.41,9.14,4.94]],_tone)
			for i in _grade+1:
				_orb((i-_grade*0.5)*1.81,2,0,0.76,3.16,6.13,LINEN,0,-0.24)
		"cheese":
			for i in 6:
				_box(-5+i*2,0,0,2,5,2+i*1.33,_tone)
				if i < _grade:
					_box(-3+i*2,(i%3-1)*1.37,1.81+i*0.665,1.16,1.24,0.52,_shade)
			_box(5.28,0,0,1.57,5.21,8.84,BRASS)
		"mushroom":
			_loot_cast_sections([[-5.43,3.06,3.39],[-4.31,4.3,4.4],[0,2.7,2.62]],LINEN)
			_box(0,0,0,8.9,1.12,8.9,BONE)
			_loot_cast_sections([[0.28,10.23,10.23],[1.64,10.54,10.54],[3.86,6.62,6.62],[4.61,3.11,3.11]],_tone)
			for i in _grade+1:
				_box(-3.9+i*1.57,1.61,5.23,0.93,1.17,0.36,LINEN)
		"meat":
			_box(0,-2.3,0,2.31,10.66,2.41,BONE)
			for s in [-1,1]:
				_box(0.94*s,-7.64,0,1.79,2.24,2.75,LINEN)
			_loot_cast_sections([[-3.57,3.5,3.6],[-1.54,7.16,6.3],[2,8.42,7.46],[5.91,6.38,5.52],[6.49,3.5,4.26]],_tone)
			for i in _grade:
				_box(-2.6+i*1.29,2,3.76,0.66,5,0.21,_shade,0,-0.31)
		"fish":
			_loot_jewel(0,0,12.6,6.11,3.61,_tone)
			_box(-3.79,0.36,0,1.12,1.16,3.65,INK)
			_box(0,-2.42,0,7,1.24,3.44,LINEN)
			for s in [-1,1]:
				_box(6.5,1.35*s,0,3.86,2.17,1.72,_shade,0,s*0.51)
			for i in _grade:
				_box(-2+i*1.08,0.89,1.76,0.66,2.15,0.23,_edge,0,0.26)
		"carrot":
			_loot_cast_sections([[-7.51,0.28,0.31],[-2.21,3.57,3.57],[2.8,4.95,4.95],[3.79,3.3,3.3]],_tone)
			for s in [-1,0,1]:
				_box(s*1.28,5.22,0,1.69,4.81,1.75,herb,0,-s*0.5)
			for i in _grade:
				_box((i%2-0.5)*2.8,2.7-i*0.87,2.39,1.8,0.31,0.19,_shade)
		"pie", "stew":
			var pie := shape == "pie"
			var outer := "c88940" if pie else IRON
			_box(0,-2,0,8,2.5,8,outer)
			_box(0,-0.59,0,10,2.71,10,outer)
			_box(0,0.87,0,11.06,1.19,11.06,LINEN if pie else _trim)
			_box(0,1.46,0,9.51,0.95,9.51,_tone)
			for i in _grade+1:
				_box(-4+i*1.59,2.06,0,0.64,0.58,9.46 if pie else 1.92,LINEN if pie else herb)
			if not pie:
				_box(2.82,3.39,-2.71,0.96,5.05,1.08,WOOD,0,-0.42)
				for s in [-1,1]:
					_box(6*s,-0.45,0,2.24,1.15,3.46,IRON)


func _loot_tool(shape: String) -> void:
	match shape:
		"scroll":
			_box(0,0,0,4.85,14,4.77,LINEN)
			_box(0,0,0,5.42,2.79,5.35,_tone)
			for s in [-1,1]:
				_box(0,5.84*s,0,5.13,0.82,5.15,_trim)
				_box(0,7.34*s,0,4.01,0.84,4.01,BONE)
			_loot_seal(0,0,2.96,1.11)
		"map":
			_box(0,0,0,12,11,0.76,BONE)
			_box(0,0,0,10,9,1.06,LINEN)
			for s in [-1,1]:
				_box(0,5.73*s,0,13,1.83,1.86,SHADE)
				_box(1.9,1.3,0.78,3.41,0.6,0.38,RED,0,s*PI/4)
			for i in 5:
				_box(-4+i,-3.17+sin(i*0.96)*1.59,0.72,0.81,0.67,0.49,LEATHER)
			_loot_seal(-3.14,2.56,0.78,0.8)
		"lantern":
			_box(0,0,0,5.81,7.51,5.81,_tone,0.63)
			for s in [-1,1]:
				_box(0,4.09*s,0,8.47,1.42,8.47,IRON)
				_box(0,4.81*s,0,7.23,0.74,7.23,_trim)
				_box(0,1.04*s,0,6.73,0.32,6.73,IRON)
				_box(s*1.66,6.77,0,0.61,3.62,0.61,BRASS)
				for r in [-1,1]:
					_box(3.16*s,0,3.16*r,0.94,8,0.94,DARK)
			_box(0,8.44,0,3.76,0.65,0.61,BRASS)
			_loot_seal(0,-4,4.42,1.15)
		"key":
			_box(0,-3,0,1.53,11,1.57,_trim)
			for s in [-1,1]:
				_box(2.91*s,5,0,1.66,6,1.68,_metal)
				_box(0,5+2.91*s,0,6.94,1.66,1.73,_metal)
			_box(0,0.76,0,3.73,1.24,2.13,_trim)
			_box(1.31,-5.21,0,3.21,1.26,1.46,_trim)
			_box(1.79,-7.61,0,4.47,1.29,1.49,_trim)
			_loot_seal(0,1.62,1,1.31)
		"tome":
			if _number>=360:
				_volume(RULES.Book.KEYS[8+_number-360])
				return
			_box(0,0,0,10,13,3.51,LINEN)
			_box(-5.07,0,0,1.36,14,5.13,_shade)
			for s in [-1,1]:
				_box(0,0,2.2*s,11,14,1,_tone)
				_box(0,4.94*s,0,11.63,0.83,5.5,_trim)
				_box(4.52,5.88*s,0,2.05,2.52,5.86,BRASS)
			_box(0,0,2.91,5,5,0.67,_shade,0,PI/4)
			_box(2,-6.82,0,1.48,2.99,0.69,RED)
			_loot_seal(0,0,3.47,1.97)
		"whetstone":
			_box(0,0,0,12.55,4.69,6.32,_shade)
			_box(0,2.47,0,12.17,1.64,6.11,_metal)
			for s in [-1,1]:
				_box(s*5,-0.84,0,1.18,3.51,6.61,LEATHER)
			_loot_seal(0,-0.11,3.24,1.3)

func _loot_potion(shape: String) -> void:
	var w: float = {"vial":3.71,"potion":7.13,"flask":9.13,"elixir":6.4,"bottle":5.51}[shape]
	var h: float = {"vial":12.2,"potion":6.15,"flask":4.91,"elixir":7.23,"bottle":9.35}[shape]
	var d := w*0.76 if shape == "flask" else w
	var neck := h*0.5+1.68
	_loot_cast_sections([[-h*0.5-0.61,w*0.69,d*0.69],[-h*0.39,w,d],[h*0.32,w,d],[h*0.48,w*0.91,d*0.91],[neck-0.41,3.32,3.32]],_tone,0.16)
	_box(0,-h*0.5-0.48,0,w*0.79,0.39,d*0.79,_shade)
	_box(0,neck,0,3.32,2.16,3.32,RIM)
	_box(0,neck+1,0,4.19,1.07,4.19,_trim)
	_box(0,neck+2.04,0,2.98,1.27,2.98,WOOD)
	_box(-w*0.27,h*0.18,d*0.5,0.41,h*0.29,0.18,RIM,0.36)
	_box(0,-h*0.19,0,w+0.2,1.61,d+0.2,_shade)
	if shape == "elixir":
		for s in [-1,1]:
			_box(s*3.65,2,0,1.33,4.77,1.34,_trim,0,s*0.45)
			_box(s*4.44,4.42,0,1.68,1.68,1.68,_tone,0.62,PI/4)
	_loot_seal(0,-h*0.19,d*0.5+0.24,0.91 if shape=="vial" else 1.22)

func _loot_relic(shape: String) -> void:
	match shape:
		"amulet":
			for s in [-1,1]:
				for i in 8:
					_box((i*0.66+0.71)*s,i*1.06+2,0,1.11,1.35,0.77,_trim if i%2 else BRASS,0,0.54*s)
			_box(0,0,0,7,7,2.51,_metal,0,PI/4)
			_box(0,0,0,5.79,5.79,2.87,_shade,0,PI/4)
			_loot_seal(0,0,1.83,2.26)
		"ring":
			for i in 12:
				var a := i * PI / 6
				_box(sin(a)*4,cos(a)*4,0,2.39,1.33,2.21,_trim if i%2 else _metal,0,-a)
			_box(0,4.52,0,5.88,2.34,3.77,_metal)
			_box(0,5.73,0,3.87,3.05,3.72,_tone,0.51)
			_loot_seal(0,5.13,2.1,1.46)
		"bell":
			_loot_cast_sections([[-4,9.65,9.65],[-1.82,7.46,7.46],[2.43,6.86,6.86],[4.81,3.44,3.44]],BRONZE)
			_box(0,5.13,0,2.57,1.92,2.61,IRON)
			_box(0,-3.77,0,8.97,1.41,8.97,_metal)
			_box(0,-4.83,0,10.27,1.18,10.27,_trim)
			_box(0,-6,0,2.87,1.9,2.74,IRON)
			_loot_seal(0,-0.15,3.84,1.75)
		"skull":
			_inlay = {BONE:_edge, SHADE:_metal}
			_skull("hero",_grade)
			_inlay = {}
			_loot_seal(0,1.42,2.14,0.47)

		"feather":
			_box(0,0,0,0.94,19.5,1.18,LINEN,0,-0.33)
			for i in 10:
				for s in [-1,1]:
					var width := 1.39+sin(i*PI/10)*3.69
					var y := i*1.24-5
					_box(0.34*y+s*width*0.4,y,0,width,1.17,0.67,_tone if s==1 else _shade,0,s*0.55)
			_loot_seal(-2.04,-6,0.71,0.88)
		"orb":
			_loot_jewel(0,0,11,10.99,11,_tone,0.44)
			_box(-1.36,2.09,5.01,1.28,1.18,0.45,LINEN,0.75)
			_box(0,-4.73,0,10.76,1.4,10.76,_metal)
			_box(0,-5.94,0,7.63,1.31,7.63,_trim)
			_loot_seal(0,-4.73,5.56,1.46)
		"crystal":
			for s in [-1,0,1]:
				var h: int = 11 if s==0 else 7+s
				_loot_cast_sections([[0,3.02,3.02,s*3.22],[h,3.14,3.14,s*3.25],[h+3,0.16,0.16,s*3.4]],_tone if s==0 else _shade,0.34)
				_box(3.23*s-0.73,h*0.52,1.57,0.44,h*0.81,0.31,_edge,0.27)
			_box(0,0,0,10.06,1.84,5.02,_metal)
			_loot_seal(0,0,2.73,1.18)
		"hourglass":
			for s in [-1,1]:
				_box(0,6.32*s,0,10.2,1.63,8.49,_metal)
				_box(4.49*s,0,0,0.97,12.27,1.13,_trim)
			_loot_cast_sections([[-6,7.21,7.21],[-4.61,7.05,7.05],[0,0.81,0.81]],_tone,0.36)
			_loot_cast_sections([[0,0.81,0.81],[4.61,7.05,7.05],[6,7.21,7.21]],ICE,0.16)
			_loot_seal(0,6.27,4.51,1.07)

# Worked brass and incised signs are built into the mesh, including the
# equipped stock. The renderer never has to read the inventory atlas here.
func _wire(points:Array,radius:float,color:String,shine=0.0):
	for j in range(1,points.size()):
		_tube(points[j-1],points[j],radius,radius*.88,color,shine,6)

func _loop(at:Vector3,rx:float,ry:float,radius:float,color:String,tilt=0.0):
	var line=[]
	for i in 17:
		var phi=i*TAU/16
		line.append(at+Vector3(rx*cos(phi),ry*sin(phi),0).rotated(Vector3.RIGHT,tilt))
	_wire(line,radius,color)

func _inlay_rune(key:String,origin:Vector3,step:float,size:float,ink:String):
	for path in RULES.Book.STROKES[key]:
		var line=[]
		for i in range(0,path.size(),2):
			line.append(origin+Vector3(path[i]-7,7-path[i+1],0)*step)
		_wire(line,size,ink,.51)

func _volume(key:String):
	# Uneven vellum signatures, fore-edge ties, blind stamped boards and
	# a raised symbol which matches the sign learned from the book.
	var leather=Color(_tone).darkened(.54).to_html(false)
	var sewing=["b79461","9a7053","9c9986","b59f6d","bea47e"][_grade-1]
	for i in 5:
		_box(.07*i,0,-1.5+.75*i,10.4,13.6,.72,"cab793" if i%2==0 else "978368")
	_box(-5.26,0,0,1.55,14.6,5.14,leather)
	_box(2.66,-7.8,0,1.17,3.35,.23,_tone)
	for side in [-1,1]:
		_box(0,0,side*2.23,11.46,14.63,.9,leather)
		_box(side*4.71,0,2.73,.21,13.34,.24,sewing)
		_box(0,side*6.49,2.73,9.6,.19,.27,sewing)
		for y in [-1,1]:
			_box(side*4.93,y*6.38,2.81,1.65,1.77,.39,sewing)
			_orb(side*4.93,y*6.38,3.05,.68,.64,.52,_tone,.26)
			_box(-5.6,y*(5.94 if side==1 else 3.19),0,1.17,.72,5.37,sewing)
	for y in [-1,1]:
		_box(5.59,2.61*y,0,1.31,1.26,5.87,sewing)
		_orb(0,5.81*y,2.86,.72,.71,.29,_tone,.41)
	_loop(Vector3(0,0,2.79),4.29,4.72,.15,_shade)
	_inlay_rune(key,Vector3(0,0,2.96),.48,.33,_tone)

func _vault_work(shape:String):
	match _number:
		300,308,314,316:
			var long_blade=_number==308
			var scale=1.23 if long_blade else (.64 if _number==314 else 1.0)
			for side in [-1,1]:
				_wire([Vector3(1.36*side,.4,0),Vector3(3.48*side,-.94,0)*scale,
					Vector3(5.46*side,1.42,0)*scale,Vector3(5.76*side,3.45,0)*scale],.47*scale,_trim)
				var height={300:13.0,308:16.0,314:6.0,316:14.2}[_number]
				_tube(Vector3(.41*side,.68,.61),Vector3(.13*side,height,.66),.16,.066,_tone,.46)
			if _number==316:
				for i in 5: _box(0,6.3+i*1.93,.72,1.54,.29,.18,_tone,.57,.43*(-1 if i%2 else 1))
			elif long_blade:
				for i in 4: _box(0,6.1+i*3.65,.74,1.37,1.4,.22,_tone,.4,PI*.25)
			else: _loop(Vector3(0,-7.55,0),1.11,1.64,.29,_trim)
		301:
			_loft([[10.1,8,7.6],[10.7,7.1,6.3],[13.72,5.6,5.23],[15.73,3,3.38]],_metal,9)
			_loft([[9.87,8.4,8.2],[10.48,8.1,7.9]],_trim,9)
			_inlay_rune("peal",Vector3(0,12.2,3.75),.26,.18,_tone)
		302,307,318:
			var height=14.68 if shape=="bow" else 17.61
			for s in [-1,1]:
				var root=Vector3(.47,height*.39*s,.05)
				var end=Vector3(4.48,height*.81*s,.05)
				var mid=Vector3(1.65,height*.65*s,.05)
				_wire([root,mid+Vector3(-.44,0,.55),end],.25,_tone,.39)
				for i in (_grade+1):
					var a=root.lerp(mid,(i+1.0)/(_grade+2.0))
					var tip=a+Vector3(-2.57-.43*i,s*(1.34+.27*i),0)
					_tube(a,tip,.75,.04,_edge if i%2==0 else _tone,.13)
				if _number==318: _loop(mid,1.44,1.68,.26,_trim,.66)
		303,306,311,317:
			var h={303:20.4,306:10.23,311:15.14,317:10.37}[_number]
			var radius=3.65 if shape=="wand" else 5.1
			_loop(Vector3(0,h,0),radius,radius,.24,_trim,.54 if _number==317 else .0)
			if _number==317: _loop(Vector3(0,h,0),radius,radius,.21,_tone,-.77)
			for j in 5+_grade:
				var d=Vector3.UP.rotated(Vector3.BACK,TAU*j/(5+_grade))
				var end=d*(radius+(1.62 if j%2==0 else .74))+Vector3.UP*h
				_tube(d*(radius-.16)+Vector3.UP*h,end,.46,.03,_edge,.21)
		304,315,319:
			var h=16 if _number==315 else (8 if _number==319 else 12)
			for j in (2 if _number==315 else 1):
				var side=1 if j==1 else -1
				_loot_cast_sections([[h-6.48,.15,.43,side*8.7],[h-2.05,4.33,1.04,side*6.5],
					[h+2.17,4.21,1.01,side*6.4],[h+5.52,.07,.13,side*7.79]],_metal,0,true)
				_wire([Vector3(side*8.6,h-6.42,0),Vector3(side*8.7,h-2,0),Vector3(side*8.4,h+2,0),Vector3(side*7.8,h+5.46,0)],.29,_edge)
				_loop(Vector3(side*5,h,1.3),1.24,2.7,.24,_tone)
		305,312:
			_loop(Vector3(-.53,-2.87,.0),3.23,3.42,.35,_trim)
			if _number==312: _wire([Vector3(.24,1,.57),Vector3(1.79,10,.56),Vector3(4.63,15,.49)],.17,_tone,.69)
			else:
				for j in 4: _tube(Vector3(-.72,6+j,0),Vector3(-2.43-.5*j,5.34+j,0),.59,.033,_edge)
		309:
			for j in 3: _box((j-1)*2.76,12,2.49,.59,5.12,.23,_tone,.4,.37)
			for s in [-1,1]:
				_tube(Vector3(0,14.22,0),Vector3(s*3.64,17.4,0),1.22,.015,_metal)
		310:
			_loop(Vector3(0,9,1.46),2.8,4.92,.28,_trim)
			for s in [-1,1]:
				_wire([Vector3(1.5*s,5,.78),Vector3(6.5*s,4.72,.42),Vector3(10.81*s,3.29,.17)],.35,_tone,.22)
		313:
			_loop(Vector3(8.5,7,0),3.9,3.9,.29,_tone,.56)
			for n in 5:
				var a=Vector3(8.5,7,0)+Vector3.UP.rotated(Vector3.BACK,TAU*n/5)*2.2
				_tube(a,Vector3(8.5,7,0)+(a-Vector3(8.5,7,0))*2.2,.71,.06,_tone,.7)
		320,325,328,332,336:
			for s in [-1,1]:
				_wire([Vector3(4.19*s,4.39,3.22),Vector3(s*1.77,1.62,3.58),Vector3(0,1.12,3.68)],.33,_trim)
				for i in 1+_grade:
					_tube(Vector3(4.36*s,4.24,.84-i*.17),Vector3((5.72+.33*i)*s,6.38+.29*i,.64-i*.14),.69,.03,_edge)
			_inlay_rune(["peal","water","glass","clock","fire"][_grade-1],Vector3(0,2.8,3.85),.19,.14,_tone)
		321,324,329,331,334,337:
			for s in [-1,1]:
				for j in 2+_grade:
					_box(3.46*s,1.21-.61*j,2.2,3.3-.15*j,.31,.57,_trim if j%2==0 else _tone,.13,s*.32)
				_tube(Vector3(4.99*s,2.66,0),Vector3(6.45*s,5.7+.44*_grade,0),1.06,.02,_edge)
		322,326,330,335,338,347,354:
			for s in [-1,1]:
				var z=1.67 if shape=="mask" else 2.88
				var tip=Vector3((5.48+_grade*.21)*s,7.6+(_number%4)*.51,z-.44)
				_tube(Vector3(3.75*s,2.34,z),tip,1.06,.12,_trim)
				_orb(3.98*s,2.53,z+.75,1.67,1.59,1.43,_tone,.44)
				_tube(tip,tip+Vector3(-.86*s,1.46,.18),.36,.01,_edge)
		323,327,333,339:
			for i in 5+_grade:
				var a=TAU*i/(5+_grade)
				var from=Vector3(sin(a)*3.76,cos(a)*3.76,1.57)
				_tube(from,Vector3(sin(a)*1.1,cos(a)*1.1,2.85),.18,.29,_edge)
		_:
			_filigree(shape)

func _filigree(shape):
	var n=_number
	var count=3+(n%5)
	if shape in ["orb","bell","skull","hourglass","amulet","ring","crystal"]:
		var z=5.31 if shape in ["orb","bell"] else (3.31 if shape=="crystal" else 1.66)
		var radius=5.36 if shape in ["orb","bell","crystal"] else 4.04
		if shape in ["orb","bell"]: _loop(Vector3(0,-.42,0),radius+.57,radius+.59,.23,_trim,-.98)
		for i in count:
			var dir=Vector3.UP.rotated(Vector3.BACK,TAU*i/count)
			_tube(dir*(radius-1.09)+Vector3.BACK*z,dir*(radius+1.33)+Vector3.BACK*(z*.68),.52,.02,_tone,.34)
			var point=dir*radius+Vector3.BACK*z
			_orb(point.x,point.y,point.z,.81,.81,.65,_trim,.35)
	elif shape=="feather":
		for i in count:
			var y=-3+i*1.72
			_tube(Vector3(y*.34,y,.39),Vector3(y*.34+3.1,y+2,.31),.38,.08,_trim)
	elif shape in ["potion","bottle","flask","elixir","vial"]:
		var h={"potion":4.95,"bottle":6.16,"flask":4.1,"vial":7.6,"elixir":5.29}[shape]
		_loop(Vector3(2.36,h-.76,0),1.46,1.43,.27,BRONZE)
		var tip=Vector3(4,.5,.53)
		_tube(Vector3(3.72,h-1,.0),tip,.13,.13,_trim)
		_orb(tip.x,tip.y,tip.z,1.76,2.37+n%3*.54,1.45,_tone,.48)
	elif shape in ["scroll","key","whetstone"]:
		var y=4 if shape=="key" else 0
		_loop(Vector3(0,y,0),4.3,4.6,.22,_trim)
		_inlay_rune({379:"thread",380:"briar",385:"well",390:"watch",395:"starfall"}[n],Vector3(0,y,2.44),.39,.22,_tone)
	else:
		# Wrapped in a sprig of sweetbay from the hillside.
		for i in count:
			var tip=Vector3(-4.4+i*.55,1.29+i*.49,2.7)
			_tube(tip-Vector3.UP*1.4,tip,.13,.11,"888346")
			_orb(tip.x,tip.y,tip.z,2.09,1.02,.31,"989958" if i%2 else "517047",0,.58 if i%2 else -.73)
