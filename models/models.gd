extends RefCounted
## Procedural models. Each moving piece is one indexed mesh, shared across
## instances. Coordinates are in voxels. Figures face +Z, the camera faces -Z.

const INK = "211a28"
const LEATHER = "74422e"
const BOOT = "412735"
const WOOD = "8a4f31"
const WALNUT = "532e28"
const LINEN = "f9e1b4"
const BONE = "dfd2ae"
const SHADE = "ae946f"
const GILT = "ecb657"
const BRASS = "a76938"
const BRONZE = "704336"
const STEEL = "8ba5bb"
const IRON = "4d607a"
const RIM = "d6ebed"
const DARK = "2c3347"
const RED = "af313b"
const WINE = "681f38"
const BLUE = "34539a"
const TEAL = "55ffe2"
const ICE = "7ee5ff"
const EMBER = "ff5627"
const HONEY = "ffc25c"
const FACES = [Vector3.UP,Vector3.DOWN,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]
const PAINT = preload("res://models/paint.gdshader")
const MODEL_CATALOG = preload("res://game/catalog.gd")
const RULES = preload("res://game/rules.gd")
const MOTION = preload("res://models/kinematics.gd")
const TWO_HANDS = ["greatsword","greataxe","bow","longbow","crossbow"]
const EYES = ["f19c54","a9ead1","d34238","e1c589","a49ad3","719baf"]
const DYED_CLOTH = ["9e7565","933a33","275660","4c5044","533955","6c5842"]
const SKIN_TONES = {
	"human":"be8561", "dwarf":"b37450", "elf":"c69777", "goblin":"7d9359",
	"skeleton":BONE, "revenant":"968b79", "orc":"748065", "shade":"463950",
	"ratkin":"7b6552", "ashen":"a89d91", "husk":"988168", "plague":"859066",
	"crawler":"956d60", "flesh":"884739"
}
const UNDEAD = ["husk","plague","crawler","flesh"]
const LIMBS = {"head":"head","left_arm":"arm1","right_arm":"arm-1","left_leg":"leg1","right_leg":"leg-1"}
var _cache := {}
var _recipe := {}
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _current := ""
var _inlay:Dictionary = {}
var _natural := false
var _ground:PlaneMesh
const FINISHES = [
	{},
	{STEEL:"d29467",IRON:"a05b42",GILT:"ffcb79",WOOD:"9e5737",TEAL:HONEY,EMBER:HONEY},
	{STEEL:"569abc",IRON:"32579c",BRASS:"516a96",GILT:ICE,WOOD:"475889",EMBER:TEAL,HONEY:ICE},
	{STEEL:"91dfcc",IRON:"418588",BRASS:"4b735c",GILT:"d7ffb3",WOOD:"3b6e5a",EMBER:"7eff82",HONEY:TEAL},
	{STEEL:"bc95f3",IRON:"7443ab",BRASS:"8d438e",GILT:"f5a9ff",WOOD:"5e326f",EMBER:"ee74ff",HONEY:"ffadfa",TEAL:"ef98ff"},
	{STEEL:"ffd976",IRON:"b67239",BRASS:"ce6c2f",GILT:"ffefb0",WOOD:"893344",EMBER:"ff5a38",TEAL:"ff8647"}
]

func variant_count(kind:String) -> int:
	if kind in ["skeleton","goblin","husk","plague","crawler","flesh","spider"]: return 6
	if kind in ["rat","slime","crystalspider","troll","imp","hellhound","wraith","bat","harrow"]: return 3
	return 1

func make(kind:String,variant:int=0) -> Node3D:
	variant = posmod(variant,variant_count(kind))
	var id := kind+"_"+str(variant)
	if not _cache.has(id):
		_start()
		_natural = kind in ["minotaur","foreman","troll","ogre","rat","slime","spider","imp","bogqueen","bat","toad","crystalspider","scarab","hellhound","jackal","leech","wraith","cinderlord"]
		match kind:
			"chest","mimic": _chest(kind == "mimic")
			"barrel": _barrel()
			"shrine": _shrine()
			"portal": _portal()
			"coin","potion","lore","trap": _treasure(kind)
			"harrow": _harrow(variant)
			"spider","crystalspider": _spider(kind=="crystalspider",variant)
			"rat","slime","imp","bogqueen","bat","toad","scarab": _creature(kind,variant)
			"minotaur","foreman","troll","ogre": _brute(kind)
			"wraith","cinderlord": _specter(kind=="cinderlord")
			"leech": _leech()
			"hellhound","jackal": _hound(kind=="hellhound")
			"merchant": _person("elf","merchant")
			"king": _person("skeleton","king")
			"boneking": _person("skeleton","boneking")
			"torch": _wall_torch()
			"goblin": _person("goblin","raider",["dagger","axe","mace","sword","dagger","axe"][variant],0,{"face":variant%5,"palette":variant})
			"husk","plague","crawler","flesh": _person(kind,"cadaver","",0,{"face":variant%5,"palette":variant,"variant":variant})
			_: _person("skeleton","risen",["sword","mace","axe","dagger","sword","axe"][variant],0,{"variant":variant})
		_natural = false
		_bake(id)
	var result := _spawn(id,kind)
	result.set_meta("variant",variant)
	if variant>0:
		var colors := [Color.WHITE,Color("dfd5bd"),Color("c3beba"),Color("c6d2b4"),Color("cdb9cc"),Color("c5ccd4")]
		result.get_meta("paint").set_shader_parameter("dye",colors[variant])
		var rig:Dictionary = result.get_meta("rig")
		var factor := 1.0 + sin(variant*2.73)*0.085
		rig.root.scale *= Vector3(factor,factor,factor)
	return result

func _look(options:Dictionary) -> Dictionary:
	var o := {"face":clampi(int(options.get("face",0)),0,4),"palette":clampi(int(options.get("palette",0)),0,5),
		"unarmed":bool(options.get("unarmed",false)),
		"guard":bool(options.get("guard",false)),"offhand":str(options.get("offhand","")).to_lower(),
		"race":str(options.get("race","human")),"dyed":options.has("palette")}
	for value in options.get("worn",{}).values():
		var item:Dictionary = value if value is Dictionary else MODEL_CATALOG.item(int(value))
		if item.is_empty(): continue
		var shape:String = item.get("shape","")
		var slot := ""
		if shape in ["helmet","hood","mask","crown"]: slot = "headgear"
		if shape in ["cuirass","robe","vest"]: slot = "bodygear"
		if shape in ["gloves","boots"]: slot = shape
		if shape in ["torch","lantern"]:
			o.light_grade=int(item.get("tier",1))
			o.light_tint=str(item.get("color",BRASS))
		if shape in ["shield","buckler"]:
			o.shield_grade=int(item.get("tier",1))
			slot = "shield"
			if o.offhand.is_empty(): o.offhand = shape
		if not slot.is_empty():
			o[slot] = shape
			o[slot+"_tint"] = str(item.get("color",LEATHER))
	if o.offhand=="" and o.guard: o.offhand = "shield"
	return o

func _dye(model:Node3D,look:Dictionary):
	if not look.dyed: return
	var tint := Color(RULES.DYES[look.palette])
	model.get_meta("paint").set_shader_parameter("pigment",Vector3(tint.r,tint.g,tint.b))
	model.set_meta("pigment",tint)

# During a replicated equipment switch the selected family and the inventory
# record may arrive on different ticks. Use the selected stock until both
# agree, so a bow cannot ever mount to a dagger rig without string joints.
func _mount_for(gear:String,preview:Node3D) -> Node3D:
	if not preview or gear=="" or preview.get_meta("base",gear)==gear: return preview
	preview.free()
	return null

func hero(race:String, job:String, gear:String="", tier:int=0,loot_preview:Node3D=null,options:Dictionary={}) -> Node3D:
	tier = clampi(tier,0,FINISHES.size()-1)
	var look := _look(options)
	loot_preview = _mount_for(gear,loot_preview)
	if gear=="" and loot_preview: gear=loot_preview.get_meta("base","")
	look.shape = str(loot_preview.get_meta("kind")) if loot_preview else gear
	if look.unarmed:
		if loot_preview: loot_preview.free()
		loot_preview = null
		gear = "unarmed"
		look.shape = "unarmed"
	var id := "%s_%s_%s_%s_%s" % [race,job,gear,tier,look.hash()]
	if not _cache.has(id):
		_start()
		_person(race,job,gear,tier,look)
		_bake(id)
	var model := _spawn(id,"hero")
	_dye(model,look)
	if loot_preview: _hold(model,loot_preview,false)
	model.set_meta("paired",model.get_meta("rig").has("fist1"))
	model.set_meta("gear",gear if gear!="" else CLOTH.get(job,CLOTH.warrior)[3])
	model.set_meta("offhand",look.offhand)
	model.set_meta("spell",str(options.get("spell","bolt")))
	animate(model,0,0,0,0)
	return model

func hands(kind:String,tier:int=0,loot_preview:Node3D=null,options:Dictionary={}) -> Node3D:
	tier = clampi(tier,0,FINISHES.size()-1)
	var look := _look(options)
	loot_preview = _mount_for(kind,loot_preview)
	if look.unarmed:
		if loot_preview: loot_preview.free()
		loot_preview = null
		kind = "unarmed"
	var shape:String = loot_preview.get_meta("kind") if loot_preview else kind
	look.bow_left = shape in ["bow","longbow"]
	if look.offhand=="": look.offhand = "torch"
	if shape in TWO_HANDS: look.offhand = "none"
	var id := "hands_%s_%s_%s" % [kind,tier,look.hash()]
	if not _cache.has(id):
		_start()
		_first_person(kind,tier,look)
		_bake(id)
	var model := _spawn(id,kind,true)
	_dye(model,look)
	if loot_preview: _hold(model,loot_preview,true)
	model.set_meta("paired",shape in TWO_HANDS)
	model.set_meta("has_guard",look.guard or look.has("shield") or look.offhand in ["shield","buckler"])
	model.set_meta("offhand",look.offhand)
	model.set_meta("spell",str(options.get("spell","bolt")))
	pose(model,0,0,0,0,0)
	return model

# The inventory displays the broad face in XY. Spin the mesh at the
# palm, under the animated joint. The camera faces -Z, actors face +Z.
# Local -X leads on asymmetric axe heads. The flail hangs toward +X.
func _grip_turn(shape:String,first_person:bool) -> float:
	var direction := -1.0 if first_person else 1.0
	match shape:
		"bow","longbow","crossbow": return 0.0
		"flail": return 1.12 if first_person else -2.02
		"staff","scepter","wand","mace": return direction*1.24
		_: return direction*PI*0.5

## Use the pack item's original geometry, discarding only the preview's
## centering and scale. The supplied preview is consumed by this operation.
func _hold(model:Node3D,preview:Node3D,first_person:bool):
	var shape:String = preview.get_meta("kind")
	var mesh:Mesh = preview.get_meta("rig").body.mesh
	preview.free()
	var pivot:Node3D = model.get_meta("rig").item
	model.get_meta("rig").stock.mesh = null
	var item := MeshInstance3D.new()
	item.name = "Equipped"
	item.mesh = mesh
	item.material_override = model.get_meta("paint")
	pivot.add_child(item)
	item.rotation.y = _grip_turn(shape,first_person)
	model.set_meta("shape",shape)
	if first_person:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.extra_cull_margin = 1
	match shape:
		"bow","longbow":
			# The miniature faces left. Bring its string to the wrist.
			item.rotation.y = -PI/2
		"crossbow":
			item.rotation.x = -PI/2
			item.position = Vector3(0,3.11,-0.84)
		"greatsword","greataxe":
			item.position.y = 3.14
		_:
			item.position.y = 3.1 if shape in ["sword","saber","dagger","kukri","knife"] else 3.5
	# Keep the full-size grip even on short blades. The long variants use
	# the same fist center, so the pommel stays clear of the wrist.
	var grip := Vector3.ZERO
	if shape=="crossbow": grip = Vector3(0,-0.84,-3.11)
	elif shape not in ["bow","longbow"]: grip = Vector3(0,-item.position.y,0)
	model.set_meta("grip",grip)

func _start():
	_recipe = {}
	_current = ""

func _part(id:String,x:float=0,y:float=0,z:float=0,parent:String="root",rotation:Vector3=Vector3.ZERO,scale:Vector3=Vector3.ONE):
	_flush()
	_current = id
	_recipe[id] = {"p":parent,"t":Transform3D(Basis.from_euler(rotation).scaled_local(scale), Vector3(x,y,z))}

func _bake(id:String):
	_flush()
	if _cache.size()>144 and not id.begins_with("loot_"):
		_cache.erase(_cache.keys()[0])
	_cache[id] = _recipe

func _flush():
	if _vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_recipe[_current].mesh = result
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()

func _spawn(id:String,kind:String,first_person:=false) -> Node3D:
	var model := Node3D.new()
	model.name = id.capitalize().replace(" ","")
	var material := ShaderMaterial.new()
	material.shader = PAINT
	material.set_shader_parameter("foreground",first_person)
	var rig := {"root":model}
	var unit := 0.05
	if kind=="toad": unit = 0.023
	if kind=="hellhound": unit = 0.058
	if kind=="bat": unit = 0.04
	if kind=="scarab": unit = 0.043
	if first_person:
		unit = 0.01
	var skeleton := Node3D.new()
	skeleton.name = "Rig"
	skeleton.scale = Vector3.ONE * unit
	model.add_child(skeleton)
	rig.root = skeleton
	for key in _cache[id]:
		var spec:Dictionary = _cache[id][key]
		var node:Node3D
		if spec.has("mesh"):
			var mesh := MeshInstance3D.new()
			mesh.mesh = spec.mesh
			mesh.material_override = material
			if first_person:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mesh.extra_cull_margin = 1
			node = mesh
		else:
			node = Node3D.new()
		node.name = key
		node.transform = spec.t
		rig[spec.p].add_child(node)
		rig[key] = node
	model.set_meta("rig",rig)
	model.set_meta("kind",kind)
	model.set_meta("paint",material)
	model.set_meta("origin",rig.body.position)
	if not first_person and not id.begins_with("loot_") and kind not in ["coin","potion","trap","torch"]:
		_contact(model,kind)
	if rig.has("head"):
		model.set_meta("neck",rig.head.position.y)
		model.set_meta("bow",rig.has("item") and rig.item.rotation.y < -2.0)
		animate(model,0,0,0,0)
	return model

func _contact(model:Node3D,kind:String):
	if not _ground:
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://models/contact.gdshader")
		_ground = PlaneMesh.new()
		_ground.material = surface
		_ground.size = Vector2.ONE
	var shadow := MeshInstance3D.new()
	shadow.mesh = _ground
	shadow.name = "Contact"
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := 1.53
	if kind in ["minotaur","foreman","troll","bogqueen","ogre","portal","harrow","spider","crystalspider"]: size = 2.52
	if kind in ["lore","imp","bat","leech","rat","goblin"]: size = 1.04
	shadow.scale = Vector3(size,1,size*0.83)
	model.add_child(shadow)

# Alpha stores the emissive strength. Rotations happen about the box center.
func _box(x:float,y:float,z:float,w:float,h:float,d:float,hex:String,glow:float=0,angle:float=0,tilt:float=0):
	if _natural:
		_orb(x,y,z,w,h,d,hex,glow,angle,tilt)
		return
	var color := Color(_inlay.get(hex,hex))
	color.a = glow
	var pos := Vector3(x,y,z)
	var extent := Vector3(w,h,d) * 0.5
	var rot := Basis.from_euler(Vector3(tilt,0,angle))
	for n:Vector3 in FACES:
		var a := Vector3.RIGHT if n.y != 0 else Vector3.UP
		var b := n.cross(a)
		var center := pos + rot * (n * extent)
		var u := rot * (a * extent)
		var v := rot * (b * extent)
		var index := _vertices.size()
		_vertices.append(center-u-v)
		_vertices.append(center+u-v)
		_vertices.append(center+u+v)
		_vertices.append(center-u+v)
		var normal := rot*n
		for j in 4:
			_normals.append(normal)
			_colors.append(color)
		_indices.append(index)
		_indices.append(index+2)
		_indices.append(index+1)
		_indices.append(index+2)
		_indices.append(index)
		_indices.append(index+3)

func _plane(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	var index := _vertices.size()
	var n := (c-a).cross(d-b).normalized()
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	_vertices.append(d)
	for j in 4:
		_normals.append(n)
		_colors.append(color)
	_indices.append(index)
	_indices.append(index+2)
	_indices.append(index+1)
	_indices.append(index+2)
	_indices.append(index)
	_indices.append(index+3)

## A faceted horizontal cross-section loft. Each ring is given from bottom
## to top as height, width, depth, and optionally forward and lateral shift.
func _loft(rings:Array,c:String,sides:int=8,glow:float=0,transform:=Transform3D.IDENTITY):
	var color := Color(_inlay.get(c,c))
	color.a = glow
	var previous := PackedVector3Array()
	var offsets := PackedVector3Array()
	for j in sides:
		var theta := TAU*(j+0.5)/sides
		offsets.append(Vector3(sin(theta),0,cos(theta))*(0.5/cos(PI/sides)))
	for i in rings.size():
		var ring:Array = rings[i]
		var center := Vector3(ring[4] if ring.size()>4 else 0,ring[0],ring[3] if ring.size()>3 else 0)
		var radius := Vector3(ring[1],0,ring[2])
		var current := PackedVector3Array()
		for offset in offsets: current.append(transform*(center+offset*radius))
		var pivot := transform*center
		for j in sides:
			var k := (j+1)%sides
			if i>0: _plane(previous[j],previous[k],current[k],current[j],color)
			if i==0: _plane(current[k],current[j],pivot,pivot,color)
			elif i==rings.size()-1: _plane(current[j],current[k],pivot,pivot,color)
		previous = current

func _orb(x:float,y:float,z:float,w:float,h:float,d:float,hex:String,glow:float=0,angle:float=0,tilt:float=0):
	var frame := Transform3D(Basis.from_euler(Vector3(tilt,0,angle)),Vector3(x,y,z))
	_loft([[-h*0.5,w*0.53,d*0.56],[-h*0.22,w,d],[h*0.21,w,d],[h*0.5,w*0.51,d*0.57]],hex,8,glow,frame)

func _tube(a:Vector3,b:Vector3,r1:float,r2:float,hex:String,glow:float=0,sides:int=6):
	var axis := b-a
	if axis.length_squared()<0.000001: return
	var frame := Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())),a)
	_loft([[0,r1*2,r1*2],[axis.length(),r2*2,r2*2]],hex,sides,glow,frame)

func _gem(x:float,y:float,z:float,c:String,size:=1.0):
	_box(x,y,z,size*1.5,size*1.5,size,GILT,0,PI/4)
	_box(x,y,z+size*0.4,size,size,size*0.6,c,0.7,PI/4)
	_box(x-size*0.12,y+size*0.14,z+size*0.73,size*0.3,size*0.3,size*0.1,"fffacd",1)

func _shield(buckler:=false,tone:="7d3230",grade:int=1):
	# Local +Z is always the outer, bossed face. The forearm loop and
	# handgrip sit on the concave timber back and rotate with the shield.
	var face := tone if tone!="" else "7d3230"
	if buckler:
		_tube(Vector3(0,0,-1.22),Vector3(0,0,0.96),5.47,5.72,IRON,0,14)
		_tube(Vector3(0,0,0.88),Vector3(0,0,1.3),5.16,5.02,face,0,14)
		_tube(Vector3(0,0,1.16),Vector3(0,0,1.41),4.11,3.73,BRASS,0,14)
		for n in 12:
			var a := TAU*n/12
			_orb(4.55*sin(a),4.55*cos(a),1.39,0.48,0.48,0.49,GILT)
	else:
		_loft([[-8,1.7,1.4],[-4,8.45,2.01],[1,11.7,2.6],[6.2,12.7,2.62],[6.69,1.36,1.9]],IRON)
		_loft([[-7.35,1.33,1,0.61],[-3.94,7.94,1.57,0.66],[1,11,1.9,0.67],[5.57,12,2,0.67]],BRASS)
		_loft([[-6.75,1.2,0.7,0.94],[-3.73,7.25,1.37,1],[1.34,10,1.75,1],[5.04,11.2,1.8,1]],face)
		_tube(Vector3(0,-6.38,1.41),Vector3(0,5.31,1.86),0.24,0.43,BRASS)
		_tube(Vector3(-5,1.24,1.52),Vector3(5,1.24,1.52),0.35,0.35,BRASS)
		for s in [-1,1]:
			for j in 4:
				_orb(s*(2.62+j*0.86),j*2.8-3.98,1.53,0.5,0.5,0.53,GILT)
	var center := 0.0 if buckler else 1.24
	# Guild insignia. The interior tally sits above the grip so the wearer
	# can see the same rank as the person looking at the front of the shield.
	if grade>=2:
		for index in grade:
			var x=(index-(grade-1)*.5)*.97
			_box(x,3.47,-1.94,.39,.41,.22,GILT,.12,PI*.25)
		for index in grade*2:
			var angle=TAU*index/(grade*2)
			var d=Vector3(cos(angle),sin(angle),0)
			var point=Vector3(0,center,2.19)
			_tube(point+d*2.35,point+d*(3.88 if index%2==0 else 3.37),.47,.055,GILT,0,5)
	if grade>=3:
		for side in [-1,1]:
			_orb(side*3.34,center,2.15,1.22,1.37,1.04,IRON)
			_orb(side*3.34,center,2.51,.83,.84,.66,face,.29)
	if grade>=4:
		for side in [-1,1]:
			var base=Vector3(side*3.2,3.65 if buckler else 5.28,0)
			_tube(base,base+Vector3(side*.82,1.7,0),.76,.43,IRON,0,5)
			_tube(base+Vector3(side*.82,1.7,0),base+Vector3(side*.71,2.28,0),.47,.07,GILT,0,5)
	if grade>=5:
		_orb(0,center,3.95,1.86,1.76,1.1,face,.42)
	_orb(0,center,1.82,4.84,4.84,2.37,GILT)
	_orb(0,center,2.03,4.26,4.26,3,IRON)
	_orb(0,center,2.55,2.8,2.8,2.75,STEEL)
	for i in 10: _orb(2.28*cos(i*PI/5),center+2.28*sin(i*PI/5),2.51,0.46,0.46,0.52,BRASS)
	for i in range(-3,4):
		var x := i*1.34
		var upper := sqrt(24.1-x*x) if buckler else 5.63
		var lower := -upper if buckler else (-6.74+0.98*absf(x))
		var z := -1.38+0.011*x*x
		_box(x,(upper+lower)/2.0,z,1.32,upper-lower,0.41,"68442e" if i%2==0 else "543622")
		_box(x-0.36,(upper+lower)/2.0,z-0.22,0.053,0.73*(upper-lower),0.04,BOOT)
	for s in [-1,1]:
		var y:float = (3.36 if buckler else 3.55)*s
		_box(0,y,-1.59,7 if buckler else 8.1,0.78,0.47,"4f443b")
		for x in [-2.9,0.0,2.9]: _orb(x,y,-1.86,0.43,0.43,0.38,BRASS)
		_tube(Vector3(0,s*2.52,-1.59),Vector3(0,s*2.18,-3.71),0.45,0.39,IRON)
		_tube(Vector3(s*2.45,1.8,-1.51),Vector3(s*2.91,0.72,-2.38),0.56,0.44,WALNUT)
		_tube(Vector3(s*2.91,0.72,-2.38),Vector3(s*2.52,-1.66,-1.41),0.44,0.62,LEATHER)
	_tube(Vector3(0,2.24,-3.73),Vector3(0,-2.24,-3.73),0.52,0.52,WOOD)
	for j in 6: _orb(0,1.6-j*0.63,-3.73,1.1,0.45,1.12,LEATHER)

func _equipment(kind:String,tier:int=0,first_person:=false):
	_part("stock",0,0,0,"item",Vector3(0,_grip_turn(kind,first_person),0))
	_inlay = FINISHES[tier]
	var reach := 6 if kind in ["staff","axe","mace","pick"] else 0
	_tube(Vector3(0,-3.5-reach,0),Vector3(0,4.21,0),0.8,0.83,WOOD)
	for i in 7:
		_orb(0,(i-3)*0.84,0,1.84,1.14,1.94,BOOT if i%2 else LEATHER,0,0.19)
	_orb(0,-3.6-reach,0,2.6,2.18,2.68,BRASS)
	_orb(0,-4.46-reach,0,1.78,1.0,1.86,GILT)
	_orb(0,3.4,0,2.53,1.18,2.48,BRASS)
	match kind:
		"sword","dagger":
			var short := kind=="dagger"
			var length := 8 if short else 17
			var guard := 3.5 if short else 5.2
			for s in [-1,1]:
				_tube(Vector3(0,4.5,0),Vector3(guard*s,4.98,0),1.21,0.54,BRASS)
				_tube(Vector3(guard*s,4.98,0),Vector3((guard+0.53)*s,6.26,0),0.69,0.25,GILT)
				_orb(guard*s,4.95,0,1.4,1.4,1.67,GILT)
			_loft([[5,3.43,0.84],[6.5,3.62,0.88],[5.3+length,2.31,0.6],[8.3+length,0.08,0.07]],STEEL,6)
			_loft([[5.5,1.96,0.65,0.31],[5.26+length,1.12,0.4,0.27],[7.91+length,0.07,0.07,0.09]],IRON,6)
			_loft([[5.5,0.33,0.21,0.61],[5.55+length,0.15,0.18,0.45],[7.83+length,0.06,0.08,0.09]],RIM,6)
			_gem(0,4.62,1.08,TEAL if short else EMBER,1.24)
		"axe","pick":
			_tube(Vector3(0,3,0),Vector3(0,17,0),0.81,0.98,WOOD)
			for i in 4: _orb(0,7+i*1.3,0,2,0.8,2.14,BRASS)
			_loft([[11.63,2.46,2.81],[15.26,3.12,3.31],[16.37,2.8,3.19]],IRON)
			for s in [-1,1]:
				_tube(Vector3(0,14,0),Vector3(s*5.1,13.78,0),1.58,1.14,IRON)
				if kind=="pick" or s==1:
					_tube(Vector3(s*4.4,14.23,0),Vector3(s*7.74,11.83,0),1.1,0.06,STEEL)
				else:
					_loft([[8.31,0.3,0.5,0,-4.9],[10.4,3.65,1.33,0,-5],[14,5.1,1.92,0,-4.96],[17.72,2.71,1.45,0,-5.2],[18.3,0.54,0.63,0,-5.94]],STEEL)
					_tube(Vector3(-6.44,10,0),Vector3(-7.13,14,0),0.34,0.52,RIM)
					_tube(Vector3(-7.13,14,0),Vector3(-6.1,18.24,0),0.48,0.19,RIM)
			_gem(0,14.3,1.75,EMBER,1.18)
		"mace":
			_tube(Vector3(0,3,0),Vector3(0,16,0),0.81,0.84,STEEL)
			for i in 4: _orb(0,5.8+i*1.4,0,1.85,0.55,1.85,BRASS)
			_orb(0,14,0,5.2,7.3,5.3,IRON)
			for i in 7:
				var axis := Vector3(cos(i*TAU/7),0,sin(i*TAU/7))
				_tube(axis*1.6+Vector3.UP*14,axis*4.93+Vector3.UP*14,1.43,0.05,STEEL)
			for s in [-1,1]: _orb(0,14+s*3.72,0,3.92,1.56,3.92,BRASS)
			_tube(Vector3(0,18,0),Vector3(0,20,0),1.21,0.12,RIM)
		"staff":
			_tube(Vector3(0,3,0),Vector3(0,18,0),0.83,1.16,WOOD)
			for i in 4: _orb(0,11+i*1.5,0,2.4+i*0.14,0.72,2.4+i*0.14,BRASS)
			_orb(0,17,0,3.64,3.11,3.67,GILT)
			for s in [-1,1]:
				_tube(Vector3(0,17,0),Vector3(s*3.41,19.38,0),1.11,0.91,BRASS)
				_tube(Vector3(s*3.41,19.38,0),Vector3(s*3.62,23.7,0),0.91,0.43,GILT)
				_tube(Vector3(s*3.62,23.7,0),Vector3(s*1.8,26,0),0.43,0.04,BRASS)
			_loft([[18.5,0.2,0.21],[21.98,4.47,4.63],[22.5,4.58,4.63],[25.4,0.2,0.2]],TEAL,6,0.73)
		"bow":
			for s in [-1,1]:
				_tube(Vector3(0,3.1*s,0),Vector3(0,9*s,1),0.88,0.76,WOOD)
				_tube(Vector3(0,9*s,1),Vector3(0,14*s,3.63),0.76,0.66,WOOD)
				_tube(Vector3(0,14*s,3.63),Vector3(0,17*s,7),0.66,0.44,GILT)
				_orb(0,17*s,7,1.3,1.5,1.5,BOOT)
			for s in [-1,1]:
				_part("cord"+str(s),0,0,0,"item")
				_tube(Vector3.ZERO,Vector3.UP,0.092,0.092,LINEN,0,5)
			_part("arrow",0,0,0,"item")
			_tube(Vector3.ZERO,Vector3(0,0,-20.5),0.22,0.22,WOOD)
			_tube(Vector3(0,0,-20),Vector3(0,0,-23),0.96,0.04,RIM,0,5)
			for s in [-1,1]: _orb(0,s*0.44,-2.04,0.37,1.09,3.39,RED,0,0,-0.17*s)
	_inlay = {}

func _glove(side:int,look:Dictionary,open:=false):
	var leather:String = look.get("gloves_tint","79513a")
	var bare := not look.has("gloves")
	var skin:String = SKIN_TONES.get(look.race,"be8561")
	var fingers := skin if bare else leather
	var bone:bool = look.race=="skeleton" and bare
	var seam := Color(leather).darkened(0.31).to_html(false)
	var tip := Color(fingers).lightened(0.09).to_html(false)
	var ridge := Color(fingers).darkened(0.17).to_html(false)
	_tube(Vector3(side*1.57,-1.37,2.24),Vector3(side*2.01,-2.15,4.16),2.14,2.37,BOOT)
	_tube(Vector3(side*1.92,-1.96,3.76),Vector3(side*2,-2.26,4.42),2.49,2.52,BRASS)
	_orb(side*1.22,-0.17,1.61,3.39,5.21,3.61,leather)
	_orb(side*1.89,0.08,0.01,1.83,4.74,3.72,seam)
	for j in 4:
		if open: _part("finger"+str(j),0,0,0,"palm")
		var y := 1.69-1.13*j
		var span:float = [1.02,1.12,1,0.82][j]
		var base := Vector3(side*2.1,y,0.93)
		var knuckle := Vector3(side*1.74,y,-1.21)
		var joint := Vector3(-side*0.48,y,-1.59)
		var nail := Vector3(-side*1.57,y,0.24)
		if open:
			knuckle += Vector3(-side*0.73,(1.5-j)*0.31,-0.7)
			joint = knuckle+Vector3(-side*1.17,(1.5-j)*0.42,-span*2.07)
			nail = joint+Vector3(-side*1.28,(1.5-j)*0.31,-span*1.39)
		var radius := (0.34 if bone else 0.53)*span
		_tube(base,knuckle,0.63*span,0.52*span,leather)
		_orb(knuckle.x,knuckle.y,knuckle.z,1.35*span,1.23*span,1.19*span,ridge)
		_tube(knuckle,joint,radius,radius*0.9,fingers)
		_orb(joint.x,joint.y,joint.z,1.09*span,1.07*span,1.08*span,tip)
		_tube(joint,nail,radius*0.91,radius*0.79,fingers)
		_orb(nail.x,nail.y,nail.z,0.91*span,0.96*span,0.91*span,tip)
		_orb(side*2.78,y,-0.11,0.46,0.89,1.91,IRON if not bare else LEATHER)
	if open: _part("thumb",0,0,0,"palm")
	var thumb := Vector3(-0.77*side,1.2,1.89)
	var pad := Vector3(-1.74*side,0.34,0.72)
	if open:
		thumb = Vector3(-side*1.51,2.49,1.38)
		pad = Vector3(-side*3.45,3.51,0.32)
	_tube(Vector3(1.11*side,-0.12,2.14),thumb,1.27,0.84,leather)
	_tube(thumb,pad,0.84,0.68,fingers)
	_orb(pad.x,pad.y,pad.z,1.3,1.24,1.32,tip)
	_orb(1.63*side,0.32,2.97,1.71,2.92,0.37,BRONZE)

func _sleeve(look:Dictionary):
	var dyed:bool = look.get("dyed",false)
	var cloth:String = RULES.DYES[look.palette] if dyed else DARK
	var tint:String = look.get("gloves_tint",cloth)
	_loft([[0.0,5.03,4.97],[0.26,5.47,5.36],[0.61,6.65,6.31],[1,6.87,6.98]],tint)
	if dyed:
		_loft([[0.31,5.89,5.57],[0.52,6.55,6.28]],cloth)
	for i in 3:
		var y := 0.13+i*0.26
		_loft([[y,5.76+i*0.58,5.73+i*0.55],[y+0.07,5.86+i*0.58,5.9+i*0.55]],BOOT)
	_tube(Vector3(0,0.01,0),Vector3(0,0.065,0),2.65,2.81,IRON,0,8)

func _lantern():
	_tube(Vector3(-3.4,-3.7,0),Vector3(3.4,-3.7,0),0.43,0.43,BRASS)
	for s in [-1,1]:
		_tube(Vector3(0,1.67,0),Vector3(s*3.41,-3.7,0),0.47,0.37,BRASS)
	_loft([[-11.8,6.54,6.54],[-5,5.34,5.34]],"f9ab4a",7,0.72)
	_loft([[-5.6,7.37,7.37],[-4,4.18,4.18],[-3.27,2.84,2.84]],IRON,7)
	_tube(Vector3(0,-12,0),Vector3(0,-11.21,0),3.44,3.74,BRASS,0,7)
	for i in 7:
		var a := TAU*i/7
		var v := Vector3(sin(a),0,cos(a))
		_tube(v*3.46+Vector3.DOWN*11.8,v*3.04+Vector3.DOWN*5.43,0.26,0.17,DARK)
	_tube(Vector3.UP*1.78,Vector3.DOWN*3.31,0.83,0.73,WOOD)

func _magic(parent:String):
	_part("spell",0,0,0,parent)
	_loft([[-1.6,0.18,0.16],[-0.21,2.73,2.74],[0.21,2.84,2.83],[1.7,0.14,0.13]],"ffffff",6,1)
	for i in 11:
		var a := TAU*i/11
		_orb(sin(a)*3.12,cos(a)*3.12,sin(a*3),0.36,0.92,0.47,"f3fff8",1,-a)
		if i%2==0:
			_orb(sin(a)*4.23,cos(a)*4.23,sin(a*2.6),0.4,0.48,0.56,"ffffff",1)

func _first_person(kind:String,tier:int,look:Dictionary):
	_part("body")
	_part("main",0,0,0,"body")
	_glove(1,look)
	_part("off",0,0,0,"body")
	_glove(-1,look)
	_part("item",0,0,0,"off" if look.bow_left else "main")
	if kind!="unarmed": _equipment(kind,tier,true)
	_part("held",0,0,0,"off")
	if look.offhand=="torch":
		_torch_geometry(false,look.get("light_grade",1),look.get("light_tint",BRASS))
		_torch_flame("held")
	elif look.offhand=="lantern":
		_lantern()
	_part("palm",0,0,0,"body")
	_glove(-1,look,true)
	_magic("palm")
	for side in [-1,1]:
		_part("sleeve"+str(side),0,0,0,"body")
		_sleeve(look)
	var small:bool = look.offhand=="buckler" or look.get("shield","")=="buckler"
	_part("guard",0,0,0,"body",Vector3.ZERO,Vector3.ONE*(1.89 if small else 2.05))
	_shield(small,look.get("shield_tint","723831"),look.get("shield_grade",1))

func _aim_sleeve(joint:Node3D,hand:Node3D,side:int):
	var wrist := hand.transform*Vector3(2.04*side*signf(hand.basis.determinant()),-2.19,4.0)
	var elbow := Vector3(side*29,-34,-9)
	var direction := elbow-wrist
	joint.transform = Transform3D(Basis(Quaternion(Vector3.UP,direction.normalized())).scaled_local(Vector3(1.26,direction.length(),1.26)),wrist)

const SPELL_COLORS = RULES.Book.COLORS
const SPELL_DIGITS = {
	"bolt":[0.0,0.03,1.31,1.41],"fire":[0.53,0.77,0.83,0.71],
	"frost":[0.0,0.03,0.09,0.0],"thunder":[0.0,1.3,1.31,0.0],
	"heal":[0.37,0.38,0.47,0.56],"drain":[0.51,0.65,0.87,1.19],
	"shadow":[1.3,0.04,0.01,1.2],"water":[0.05,0.29,0.63,0.93],
	"briar":[.1,.52,.11,1.08],"peal":[.92,.96,.94,.92],
	"moths":[.04,.88,.91,.24],"glass":[.17,.06,.02,.56],
	"lance":[.0,1.1,1.26,1.32],"hook":[.57,1.14,1.31,1.18],
	"gale":[.12,.02,.57,.74],"well":[.45,.22,.19,.27],
	"watch":[.07,.24,1.22,.87],"starfall":[.85,.05,.8,1.18],
	"clock":[.0,.73,.92,1.16],"blight":[.23,.71,.42,.68],
	"tithe":[1.21,.16,.28,.94],"brand":[.06,.06,.89,.22],
	"thread":[.64,.12,1.32,1.27],"eclipse":[.98,.69,.66,1.18]
}

func _spell_mesh(key:String) -> Mesh:
	var id := "glyph_"+key
	if _cache.has(id): return _cache[id].glyph.mesh
	_start()
	_part("glyph")
	var white := "ffffff"
	if RULES.Book.STROKES.has(key) and key not in RULES.SPELLS.slice(0,8):
		for stroke in RULES.Book.STROKES[key]:
			for k in range(2,stroke.size(),2):
				var a:=Vector3(stroke[k-2]-7,7-stroke[k-1],0)*.49
				var b:=Vector3(stroke[k]-7,7-stroke[k+1],0)*.49
				_tube(a,b,.235,.17,white,1.0)
				_orb(a.x,a.y,0,.24,.24,.21,white,1.0)
		_bake(id)
		return _cache[id].glyph.mesh
	match key:
		"fire":
			for i in range(-2,3):
				var base := Vector3(i*0.74,-1.49+absf(i)*0.25,0)
				var mid := base+Vector3(0.64,1.64+sin(i*3.67),sin(i)*0.71)
				_tube(base,mid,0.64,0.71,white,0.89)
				_tube(mid,Vector3(i*1.07-0.65,3.93-absf(i)*0.46,0),0.72,0.018,white,0.93)
		"frost":
			for i in 6:
				var axis := Vector3(sin(i*PI/3),cos(i*PI/3),0)
				_tube(Vector3.ZERO,axis*1.7,0.16,0.39,white,1.0)
				_tube(axis*1.7,axis*3.91,0.41,0.01,white,1.0)
				for s in [-1,1]:
					_tube(axis*1.81,axis*1.81+axis.rotated(Vector3.BACK,s*1.01)*1.38,0.22,0.02,white,0.95)
		"water":
			# A single drop suspended over a foreshortened ripple.
			_loft([[-1.5,0.8,0.7],[-1.03,2.68,2.31],[-0.12,3.27,2.83],[0.9,2.32,2.07],[2.4,0.68,0.61],[3.84,0.04,0.04]],white,8,0.94)
			var point := Vector3(3.87,-2.11,0)
			for i in range(1,21):
				var a := TAU*i/20
				var next := Vector3(cos(a)*3.87,-2.11+sin(a)*0.89,sin(a)*1.71)
				_tube(point,next,0.16,0.16,white,1)
				point = next
			for s in [-1,1]:
				_orb(s*2.72,0.34+s*0.56,0.22,0.59,1.12,0.59,white,1,-s*0.51)
		"thunder":
			for i in 4:
				var arc := Vector3.ZERO
				for j in 5:
					var a := i*PI/2+sin(i+j*3.61)*0.28
					var p := Vector3(sin(a),cos(a),0)*(j+0.63)
					_tube(arc,p,0.27-j*0.035,0.21-j*0.04,white,1.0,4)
					arc = p
		"heal":
			for i in 16:
				var a := Vector3(sin(i*PI/8),cos(i*PI/8),0)
				var b := a.rotated(Vector3.BACK,PI/8)
				_tube(a*2.3,b*2.3,0.14,0.14,white,0.88)
				_tube(a*2.74,a*(4.29 if i%4==0 else 3.51),0.24,0.016,white,1.0)
			_box(0,0,0,0.76,3.29,0.76,white,1.0)
			_box(0,0.37,0,2.43,0.61,0.75,white,1.0)
		"drain":
			for i in 5:
				var a := Vector3(sin(i*TAU/5),cos(i*TAU/5),0)
				var b := a.rotated(Vector3.BACK,0.79)
				_tube(a*3.91,b*2.8,0.03,0.43,white,0.99)
				_tube(b*2.8,a*0.66,0.42,0.04,white,0.91)
			_orb(0,0,0,1.51,1.98,1.61,white,1.0)
		"shadow":
			_orb(0,0,0,0.54,2.36,0.54,white,1)
			for s in [-1,1]:
				for i in 8:
					_tube(Vector3(i-4,sin(i*PI/8)*1.95*s,0),Vector3(i-3,sin((i+1)*PI/8)*1.95*s,0),0.23,0.22,white,1)
		_:
			_loft([[-1.6,0.18,0.16],[-0.21,2.73,2.74],[0.21,2.84,2.83],[1.7,0.14,0.13]],white,6,1)
			for i in 11:
				var a := TAU*i/11
				_orb(sin(a)*3.12,cos(a)*3.12,sin(a*3),0.36,0.92,0.47,white,1,-a)
	_bake(id)
	return _cache[id].glyph.mesh

func _color_spell(model:Node3D,spell:String):
	if spell!=model.get_meta("spell",""): model.set_meta("spell",spell)
	if spell==model.get_meta("shown_spell",""): return
	var source:MeshInstance3D = model.get_meta("rig").spell
	if not model.has_meta("shown_spell"):
		source.material_override = source.material_override.duplicate()
	var paint:ShaderMaterial = source.material_override
	var key := spell.to_lower()
	paint.set_shader_parameter("dye",Color(SPELL_COLORS.get(key,"699fff")))
	source.mesh = _spell_mesh(key)
	model.set_meta("shown_spell",spell)

func _gesture(r:Dictionary,key:String,time:float,charge:float,push:float):
	var curls:Array = SPELL_DIGITS.get(key,SPELL_DIGITS.bolt)
	for i in 4:
		var angle:float = curls[i]+0.12*sin(time*4.13+i*0.6)
		if key=="drain": angle += push*0.37
		elif key=="fire": angle *= 1-push*0.85
		elif key=="water": angle += charge*0.15*sin(time*9.0-i*1.17)
		elif key in ["briar","moths","blight","thread"]: angle+=charge*.32*sin(time*9.7+i*1.4)
		elif key in ["hook","eclipse","tithe"]: angle=lerpf(angle,1.49,push*.72)
		elif key in ["peal","lance","starfall","glass"]: angle*=1.0-push*.83
		var hinge := Vector3(-2.1,1.69-1.13*i,0.93)
		var curl := Basis(Vector3.UP,-angle)
		r["finger"+str(i)].transform = Transform3D(curl,hinge-curl*hinge)
	var tilt := 0.2*sin(time*2.44)
	match key:
		"fire":
			r.palm.rotation += Vector3(-0.31+push*0.52,-0.29,-0.6)
			r.palm.position.y += push*3.48
		"frost": r.palm.rotation.z -= 0.83
		"water":
			var flow := sin(time*6.1)
			r.palm.rotation += Vector3(-0.21,0.21,-1.17+flow*0.1)
			r.palm.position += Vector3(0.62*flow,-1.22,-1.31+cos(time*6.1)*0.57)*charge
			tilt = flow*0.08
		"thunder":
			r.palm.position.x += sin(time*35.0)*charge*0.93
			tilt = sin(time*27.3)*0.52
		"heal":
			r.palm.position += Vector3(2.2*sin(time*5),1.4,4.6)*charge
			r.palm.rotation += Vector3(-0.26,0.34,-1.14)
		"drain":
			r.palm.position += Vector3(-3.1,-2.2,8.2)*push
			r.palm.rotation.y -= 0.84*push
			tilt = -time*3.03
		"shadow": r.palm.rotation += Vector3(0.32,-0.67,-0.31)
		"briar":
			r.palm.position+=Vector3(-2.3,4.7*push-2.3,1.9)*charge
			r.palm.rotation+=Vector3(.37,-.18,-.81)
		"peal":
			r.palm.position.z-=7.5*push
			r.palm.rotation.y+=.7*push
			tilt=sin(time*19)*.21
		"moths":
			r.palm.position.y+=charge*(2.65+sin(time*8.4))
			r.palm.rotation.z-=1.35
			tilt=cos(time*9.2)*.3
		"glass":
			r.palm.position+=Vector3(3.1,1.7,1.6)*charge
			r.palm.rotation+=Vector3(.21,-.44,-1.33*push)
		"lance":
			r.palm.position+=Vector3(3.2,.77,-9.0)*push
			r.palm.rotation+=Vector3(.23,.19,-.06)
			tilt=-.36
		"hook":
			r.palm.position+=Vector3(-1.52,-2.45,10.9)*push
			r.palm.rotation+=Vector3(.74*push,-.27,.21)
			tilt=-push*1.1
		"gale":
			r.palm.position.x+=charge*4.3-7.5*push
			r.palm.rotation.z-=.86+.3*push
			tilt=-.46+push*.74
		"well":
			r.palm.position.y+=6.2*push-3.4*charge
			r.palm.rotation+=Vector3(-.86,.34,-.37)
		"watch":
			r.palm.rotation+=Vector3(.45,-.34,.71)
			r.palm.position.z-=4.4*push
		"starfall":
			r.palm.position.y+=5.34*charge-8.22*push
			r.palm.rotation.x-=.52*push
			tilt=.7*push
		"clock":
			tilt=roundf(time*5)*TAU/12.0
			r.palm.rotation.y-=.15
			r.palm.position+=Vector3(cos(tilt),sin(tilt),.7)*charge*1.22
		"blight":
			r.palm.position+=Vector3(-2.7,-3.4,-2.7)*charge
			r.palm.rotation+=Vector3(-.27,.44,-1.17)
		"tithe":
			r.palm.position+=Vector3(4.4,-1.72,6.4)*push
			r.palm.rotation+=Vector3(.15,-.63,-1.67)
			tilt=.04*sin(time*25.0)
		"brand":
			r.palm.position+=Vector3(3.7,2.5,-6.2)*push
			r.palm.rotation+=Vector3(.63,.52,-1.0)
			tilt=PI*.5*push
		"thread":
			r.palm.rotation+=Vector3(.35,.65,-.47)
			r.palm.position.x+=sin(time*4.8)*3.72*charge
			tilt=cos(time*4.8)*.34
		"eclipse":
			r.palm.position+=Vector3(2.3,3.6,4.1)*push
			r.palm.rotation+=Vector3(-.59,-.74,-.69)*charge
			tilt=time*1.53
		_: tilt = time*2.9
	var radius := 0.66+0.08*cos(time*2.74)+charge*0.84
	var offset := Vector3(2.26,7.72+push*1.93,-8.51-8.21*push)
	if key=="drain": offset.z += push*6.11
	r.spell.position = r.palm.basis.inverse()*offset
	r.spell.basis = r.palm.basis.inverse()*Basis(Vector3.BACK,tilt).scaled_local(Vector3.ONE*radius)

# Tidal hose refreshes every 0.22 s. Keep the hand extended between pulses.
func _stream_charge(model:Node3D,time:float,cast:float) -> float:
	if cast<=0:
		if model.has_meta("stream_start"): model.remove_meta("stream_start")
		return 0.0
	if not model.has_meta("stream_start"):
		model.set_meta("stream_start",time-(1.0-cast)*0.43)
	var elapsed:float = time-model.get_meta("stream_start")
	return smoothstep(0,0.13,elapsed)*smoothstep(0,0.36,cast)

func pose(viewmodel:Node3D,time:float,move:float,attack:float,block:float,cast:float,spell:String="",draw:float=0.0,swim:float=0.0):
	var rig:Dictionary = viewmodel.get_meta("rig")
	var kind:String = viewmodel.get_meta("kind")
	var shape:String = viewmodel.get_meta("shape",kind)
	var paired:bool = viewmodel.get_meta("paired",false)
	var offhand:String = viewmodel.get_meta("offhand","torch")
	var shield := offhand in ["shield","buckler"]
	var p := 1.0 - clampf(attack,0,1)
	var cast_t := 1-clampf(cast,0.0,1.0)
	var cast_wave := smoothstep(0.0,0.18,cast_t)*(1-smoothstep(0.54,1,cast_t))
	var cast_push := smoothstep(0.11,0.43,cast_t)*(1-smoothstep(0.46,0.98,cast_t))
	var active:String = spell if spell!="" else viewmodel.get_meta("spell","bolt")
	if active=="water":
		cast_wave = _stream_charge(viewmodel,time,cast)
		cast_push = cast_wave*cast_wave
	elif viewmodel.has_meta("stream_start"):
		viewmodel.remove_meta("stream_start")
	var guard := smoothstep(0,1,block)*(1-cast_wave)
	var wind := smoothstep(0,0.23,p)*(1-smoothstep(0.23,0.43,p))
	var swing := smoothstep(0.21,0.49,p)*(1-smoothstep(0.51,1,p))
	var impact := smoothstep(0.26,0.48,p)*(1-smoothstep(0.5,0.79,p))
	var wave := sin(time*8.4)*move
	var drift := cos(time*1.98)
	var rise := (cos(time*16.8)*0.69-0.39)*move+sin(time*2.34)*0.4
	var pos := Vector3(22.1+wave+0.42*drift,-18.9+rise-guard*3.9-cast_wave*4.4,-37.3+0.54*wave)
	var rot := Vector3(-0.22+0.024*drift,-0.19,0.165+wave*0.043)
	var size := 1.35
	match kind:
		"unarmed":
			pos = Vector3(18.7+wave,-14.03+rise,-33.15)
			pos += Vector3(3.4,-2.26,4.6)*wind+Vector3(-16.3,11.2,-24.71)*swing
			rot = Vector3(0.19,-0.31,-0.51-0.44*swing)
			size = 1.49
		"dagger":
			pos += Vector3(4,-1,6)*wind+Vector3(-10.8,8.1,-21)*swing
			rot += Vector3(0.11,0.42,-0.37)*wind+Vector3(-0.71,0.61,0.34)*swing
			size = 1.38
		"axe","mace":
			pos += Vector3(3,11.36,3.8)*wind+Vector3(-14.2,-1.8,-9.4)*swing
			rot += Vector3(0.77,0.31,-0.64)*wind+Vector3(-1.24,0.73,0.65)*swing
			rot.z += 0.16*impact
			size = 1.28 if shape=="greataxe" else 1.33
		"staff":
			pos += Vector3(5,1.6,4.4)*wind+Vector3(-13.5,6.1,-10.2)*swing
			rot += Vector3(0.22,0.16,-0.74)*wind+Vector3(-0.54,0.28,1.26)*swing
			pos += Vector3(-7.7,5.34,-6.9)*cast_push
			rot += Vector3(-0.62,0.37,0.12)*cast_push
		"bow":
			size = 1.26
		_:
			pos += Vector3(6.44,8.21,3.6)*wind+Vector3(-22.92,1.66,-8.37)*swing+Vector3(0,3.82,0)*impact
			rot += Vector3(0.28,0.21,-0.73)*wind+Vector3(-0.81,0.58,1.27)*swing
			if shape=="greatsword": size = 1.19
	rig.main.position = pos
	rig.main.rotation = rot
	rig.main.scale = Vector3.ONE*size
	if not paired and not viewmodel.get_meta("has_guard",false): guard=0.0
	var right_cast:bool=cast_wave>.22 and viewmodel.get_meta("cast_hand","L")=="R"
	var lower_left:=0.0 if right_cast else cast_wave
	var shield_amt := clampf((0.51 if shield else 0.0)+(0.49 if shield else 1.0)*guard,0,1)*(1-lower_left)
	rig.guard.visible = shield_amt>0.01
	rig.guard.position = Vector3(-27.6+10.4*shield_amt+wave*0.52,-43.5+33.05*shield_amt+rise,-36.9-2.81*shield_amt)
	rig.guard.rotation = Vector3(-0.16,PI+0.59-0.31*shield_amt,0.17+wave*0.04)
	rig.off.position = Vector3(-26.4+wave*0.81-0.48*drift,-18.4+rise*0.76,-37.6)
	rig.off.rotation = Vector3(-0.21,0.2,-0.18+wave*0.036)
	rig.off.scale = Vector3.ONE*1.2
	if offhand=="lantern":
		rig.off.position.y += 10.9
		rig.held.rotation.z = wave*0.16+0.14
	if shield or guard>0.42:
		rig.off.position = rig.guard.transform*Vector3(0,0,-3.73)
		rig.off.rotation = Vector3(-0.11,0.48,-0.06)
		rig.held.visible = false
	else:
		rig.off.position.y -= smoothstep(0,0.43,guard)*22.5+lower_left*20
		rig.held.visible = true
	var casting := (offhand=="magic" and guard<0.42 and not paired) or cast_wave>0.22
	rig.off.visible = not casting and (offhand!="none" or shield_amt>0.42)
	rig.palm.visible = casting
	rig.palm.position = Vector3(-20.9+wave*0.76+cast_push*12.3,-16.1+rise+cast_wave*6.1,-34.5-cast_push*8.7)
	if offhand!="magic":
		rig.palm.position.y -= 20.6*(1-smoothstep(0.21,0.72,cast_wave))
	else:
		rig.palm.position.y -= 20.6*smoothstep(0,0.42,guard)
	rig.palm.basis=Basis.IDENTITY
	rig.palm.rotation = Vector3(0.58+0.37*cast_push,0.37+cast_push*0.18,-0.51+cast_wave*0.62)
	rig.palm.scale = Vector3.ONE*1.29
	if casting:
		_color_spell(viewmodel,active)
		_gesture(rig,active,time,cast_wave,cast_push)
	if paired:
		MOTION.camera(viewmodel,shape,draw,attack,guard,casting,wind,swing,rise,wave)
	elif kind=="unarmed" and offhand=="none":
		rig.off.position = Vector3(-18.7+wave,-15.31+rise,-33)
		rig.off.rotation = Vector3(0.16,0.31,0.52)
		rig.off.scale = Vector3.ONE*1.49
		rig.off.visible = not casting
	if swim>0.001:
		var stroke := time*(3.5+2.2*move)
		var dip := Vector3(2.1*cos(stroke),-4.1+sin(stroke*2)*3.2,2.4*cos(stroke))*swim
		rig.main.position += dip
		if paired: rig.off.position += dip
		else:
			var sweep := Vector3(-3.71*cos(stroke),-2.91+sin(stroke)*4,-4.11*sin(stroke))*swim
			rig.off.position += sweep
			rig.guard.position += sweep
			if not casting and offhand in ["none","torch","lantern"] and guard<0.2:
				rig.palm.visible = true
				rig.off.visible = false
				for i in 4: rig["finger"+str(i)].transform = Transform3D.IDENTITY
				rig.palm.position = Vector3(-15.24+5.11*cos(stroke),-16.51,-36.8)+sweep
				rig.palm.rotation = Vector3(0.18,0.31+sin(stroke)*0.51,-1.44)
	rig.spell.visible = casting
	if rig.has("flame0"): _flicker(rig,time,wave*0.13)
	rig.main.visible=not right_cast
	if right_cast:
		# Reflect the hand at the camera plane. Reflect the glyph again in
		# its own plane so its inscription stays legible from either hand.
		var mirror=Basis.FLIP_X
		rig.palm.position.x*=-1.0
		rig.palm.basis=mirror*rig.palm.basis
		rig.spell.basis=rig.spell.basis*mirror
		rig.off.visible=not paired and offhand in ["torch","lantern","shield","buckler"]
		_aim_sleeve(rig.sleeve1,rig.palm,1)
	else: _aim_sleeve(rig.sleeve1,rig.main,1)
	rig["sleeve-1"].visible = (rig.palm.visible and not right_cast) or rig.off.visible
	_aim_sleeve(rig["sleeve-1"],rig.palm if rig.palm.visible and not right_cast else rig.off,-1)
	if viewmodel.has_meta("hidden_limbs"):
		var hidden:Dictionary = viewmodel.get_meta("hidden_limbs")
		if hidden.get("arm1",false):
			rig["sleeve-1"].visible = false
			rig.off.visible = false
			rig.guard.visible = false
			rig.palm.visible = false

const CLOTH = {
	"warrior":[STEEL, IRON, RED, "sword"],
	"cleric":[LINEN,"ac977a",WINE,"mace"],
	"wizard":["4553aa","312e61","715eb6","staff"],
	"ranger":["52643d","394533","7b4b32","bow"],
	"duelist":["874539","3c2734","b59152","sword"],
	"occultist":["482e48","25182d","784157","staff"],
	"warden":["6e7778","4a5150","294f40","axe"],
	"alchemist":["5c704f","373730","9b6436","dagger"],
	"cadaver":["816351","322527","5a2920",""],
	"barbarian":["ac5734",WALNUT,"74302b","axe"],
	"rogue":["385253","25273a","39755d","dagger"],
	"merchant":["52928b",WALNUT,WINE,""],
	"raider":[LEATHER,BOOT,"ff7335","dagger"],
	"risen":[BONE,SHADE,WINE,"sword"],
	"boneking":[IRON,DARK,"993149","sword"],
	"king":["342a58",INK,"2c635f","staff"]
}

func _person(race:String,job:String,gear:String="",tier:int=0,look:Dictionary={}):
	var skull := race=="skeleton"
	var dwarf := race=="dwarf"
	var greenskin := race=="goblin"
	var royal := job in ["king","boneking"]
	var plate := job in ["warrior","boneking","cleric","warden"]
	var robes := job in ["cleric","wizard","king","merchant","occultist","alchemist"]
	var zombie := race in UNDEAD
	var bony := job=="risen" or zombie
	var face:int = look.get("face",0)
	var fabric:int = look.get("palette",0)
	var variant:int = look.get("variant",face)
	var skin:String = SKIN_TONES.get(race,"be8561")
	if not bony and not skull:
		skin = Color(skin).darkened([0.0,0.18,0.36,0.05,0.25][face]).to_html(false)
	var hair:String = {"elf":"c69861","dwarf":"834528","goblin":"392d21","ashen":"c3b490","revenant":"352f2d"}.get(race,"462d21")
	if face>0: hair = ["462d21","261e1a","3d342d","ae926f","6f6057"][face]
	var palette:Array = CLOTH.get(job,CLOTH.warrior)
	var primary:String = palette[0]
	var secondary:String = palette[1]
	var accent:String = palette[2]
	if fabric>0:
		accent = DYED_CLOTH[fabric]
		primary = Color(primary).lerp(Color(accent),0.22 if plate else 0.54).to_html(false)
	if look.has("bodygear"):
		primary = look.bodygear_tint
		plate = look.bodygear=="cuirass"
		robes = look.bodygear=="robe"
		secondary = Color(primary).darkened(0.39).to_html(false)
	var dyed:bool = look.get("dyed",false)
	if dyed:
		# Metal, buckles and boots retain their material. The swatch is the
		# cloth itself, including under equipped coats and hoods.
		accent = RULES.DYES[fabric]
		if plate and not robes:
			primary = Color(primary).lerp(Color(accent),0.32).to_html(false)
			secondary = Color(accent).darkened(0.23).to_html(false)
		else:
			primary = accent
			secondary = Color(accent).darkened(0.19).to_html(false)
	var hand_item:String = look.get("offhand","")
	if hand_item=="": hand_item = "shield" if plate else "none"
	var item:String = palette[3] if gear.is_empty() else gear
	if item=="unarmed": item=""
	var paired:bool = item=="bow" or look.get("shape","") in TWO_HANDS
	var bow_left:bool = item=="bow" and look.get("shape","")!="crossbow"
	if paired: hand_item = "none"
	var size := Vector3(0.91,1.01,0.94)
	if dwarf: size = Vector3(1.1,0.83,1.1)
	if greenskin: size = Vector3(0.89,0.82,0.9)
	if royal: size = Vector3(1.3,1.22,1.25)
	if bony: size = Vector3(0.94,1.0,0.95)
	if race=="orc": size = Vector3(1.18,1.09,1.08)
	if race=="ratkin": size = Vector3(0.83,0.83,0.89)
	if race=="shade": size = Vector3(0.81,1.04,0.85)
	if race=="flesh": size = Vector3(1.32,1.09,1.22)
	if race=="crawler": size = Vector3(0.89,0.92,1.01)
	if job in ["wizard","rogue","merchant"]: size.x *= 0.94
	if job=="barbarian": size.x *= 1.1
	_part("body",0,16*size.y,0,"root",Vector3.ZERO,size)
	if bony:
		_rib_cage()
		if zombie: _decay(race,variant,skin)
		elif variant>0:
			if variant%2==0:
				_loft([[7.02,8.87,5.96],[9.4,9.28,6.47],[11.76,7.82,5.28]],"563e32",9)
				_tube(Vector3(-2.75,10,2.45),Vector3(2.44,7.43,2.65),0.4,0.3,IRON)
			else:
				_tube(Vector3(2.46,11.31,0),Vector3(5.61,10.43,0),1.41,1.85,IRON)
			_loft([[-2.31,8.42,5.1],[1.26,7.63,4.59]],DYED_CLOTH[variant])
	else:
		_tube(Vector3(0,10,0),Vector3(0,14,0.6),1.94,1.42,skin)
		var cloth := primary if job!="barbarian" or look.has("bodygear") else skin
		_loft([[-1,8.6,5.77],[2,6.98,4.84],[5,7.18,5.06],[9,9.35,5.85],[10.94,10.09,5.26],[12.3,4.76,4.6]],cloth,10)
		_loft([[-3.2,9.8,6.13],[0.4,8.85,5.89],[2,7.4,5.03]],secondary,10)
		if robes:
			_loft([[-13.8,13.6,10.81,-0.78],[-8,11.5,8.62,-0.5],[-3,10.2,7.28],[0.3,9.05,6.13]],accent if dyed else secondary,12)
			_loft([[-13.7,13.8,10.99,-0.75],[-13.15,13.61,10.87,-0.74]],BRASS,12)
			_loft([[-13.75,4.7,0.48,4.57],[-5.2,4.1,0.57,3.62],[1.22,2.7,0.57,2.92]],primary)
			for s in [-1,1]:
				_tube(Vector3(1.15*s,0.5,3),Vector3(2.15*s,-13.69,4.62),0.16,0.2,GILT)
		if plate:
			# Hammered plackart, overlapping lames and greaves.
			for n in 3:
				_loft([[2.2+n*1.24,7.78+n*0.32,5.61+n*0.18],[3.13+n*1.24,7.65+n*0.26,5.39+n*0.22]],secondary,10)
			_loft([[5.2,7.21,5.73],[7.53,9.49,6.64],[9.6,10,6.52],[11.32,9.95,5.84],[12.08,5.71,5.17]],primary,10)
			_loft([[-6.48,4.43,0.72,3.21],[0,3.55,0.78,3.03]],accent)
			_box(0,-5.98,3.28,4.45,0.4,0.75,BRASS)
			for s in [-1,1]:
				_tube(Vector3(0,5.47,2.88),Vector3(4.2*s,8.79,2.15),0.16,0.21,BRASS)
				_tube(Vector3(1.89*s,9.55,3.17),Vector3(3.62*s,10.98,2.37),0.19,0.14,GILT)
				_tube(Vector3(2.83*s,0,1.33),Vector3(3.72*s,-3.65,1.97),1.74,1.53,IRON)
				for i in 3: _orb(s*(3+i*0.21),-i*1.31,2.54,3.48,1.7,2.1,primary)
			_tube(Vector3(0,5.4,3.05),Vector3(0,10,3.4),0.17,0.23,GILT)
		else:
			if job=="barbarian":
				for s in [-1,1]:
					_orb(s*2.27,9,2.22,4.31,3.3,2.3,skin)
					for n in 3: _orb(1.03*s,3.42+1.42*n,2,2.24,1.62,1.8,skin)
			_tube(Vector3(-3.6,2,1.8),Vector3(-0.4,6.45,3.58),0.81,0.92,BOOT)
			_tube(Vector3(-0.4,6.45,3.58),Vector3(4,11.5,2.6),0.92,0.89,BOOT)
			for n in 3: _orb(-0.55+n,6+n*1.12,4.44-n*0.2,0.41,0.42,0.4,BRASS)
		_loft([[0.25,8.72,5.98],[2.24,8.09,5.52]],BOOT,10)
		_box(-0.35,1.19,3.1,2.38,1.92,0.88,BRASS)
		_box(-0.35,1.19,3.54,1.45,1,0.33,LEATHER)
		_orb(3.24,0.42,2.41,2.65,3.46,2.16,WOOD)
		_orb(3.22,1.1,2.98,2.86,1.65,1.72,LEATHER)
		_orb(3.32,0.82,3.94,0.43,0.4,0.34,GILT)
		# Folded cloak hangs from the neck and flares into uneven gores.
		if job!="barbarian":
			var cape := -13.5 if royal or robes else -8.23
			for j in range(-3,4):
				var end := Vector3(j*1.92,cape+sin(j*5),-4.5+sin(j*2.4)*0.68)
				_tube(Vector3(j*1.34,11,-2.2),end,1.21,1.31,accent)
			_loft([[9.7,8.42,6.4],[11.24,12.6,7],[12.3,8.07,5.62],[13,4.55,4.68]],accent,10)
			_gem(0,10.1,3.56,TEAL if item=="staff" else HONEY,1.01)
		else:
			for i in 9:
				_orb(i*1.42-5.68,11.78+sin(i)*0.44,-0.23,2.85,2.48,5.95,"857055" if i%2 else SHADE)
			if dyed:
				_loft([[-5.21,5.3,0.81,3.38],[1.1,4.37,0.85,3.13]],accent)
				_tube(Vector3(-3.41,2.42,2.18),Vector3(3.41,11.1,2.86),0.94,1.1,accent)
	_kit(job,accent)
	if job=="merchant":
		_box(0,5,-5.2,11,15,6,LEATHER)
		_tube(Vector3(-7.23,12,-5.6),Vector3(7.2,12,-5.6),2.65,2.65,"ab7a51")
		for s in [-1,1]: _box(s*4.5,12,-5.6,1.17,5.6,5.6,BOOT)
		_orb(0,6,2.37,6.9,7.84,3.45,LEATHER)
		for i in 3:
			_orb(1.38*i-1.38,5,4.11,1.26,1.84,1.38,[TEAL,GILT,EMBER][i],0.18)
			_orb(1.38*i-1.38,6,4.08,0.71,0.81,0.75,BRASS)
	for s in [-1,1]:
		_part("leg"+str(s),s*2.31,0,0,"body")
		if bony:
			_bone(Vector3.ZERO,Vector3(0,-7.9,0.5),0.5)
			if zombie:
				_tube(Vector3.ZERO,Vector3(0,-7.64,0.46),1.73,1.13,skin)
				_orb(0,-7.88,0.21,2.31,2.53,2.67,"792320")
			_part("shin"+str(s),0,0,0,"leg"+str(s))
			_bone(Vector3(0,-7.9,0.5),Vector3(0,-14.8,-0.6),0.4)
			_tube(Vector3(s*0.57,-8.5,0.44),Vector3(s*0.58,-14.81,-0.5),0.21,0.2,SHADE)
			_orb(0,-8,1.1,1.17,1.53,0.83,BONE)
			_orb(0,-15,-0.3,1.65,1.68,2.23,SHADE)
			if zombie and s==1: _tube(Vector3(0,-8,0.5),Vector3(0,-14.28,-0.37),1.12,0.59,skin)
			for j in 4:
				_tube(Vector3(0,-14.6,-0.47),Vector3(j*0.47-0.72,-15.67,3.63),0.3,0.19,BONE)
		else:
			_loft([[-9,2.76,3.31,0.41],[-7.2,3.3,3.6,0.61],[-2,4.18,5.44],[0,4.11,5.26]],DARK if plate else BOOT)
			_part("shin"+str(s),0,0,0,"leg"+str(s))
			_loft([[-14.9,2.3,2.64],[-12,3,3.55,-0.41],[-9.55,3.48,4.01,-0.1],[-8.21,3.02,3.58,0.54]],secondary if plate else LEATHER)
			_orb(0,-8,0.37,3.42,3.59,4.7,primary if plate else BOOT)
			_orb(0,-14.63,0.89,3.4,2.48,6.11,secondary if plate else BOOT)
			_orb(0,-15.61,1,3.52,0.78,6.25,INK)
			if look.has("boots"):
				_loft([[-14.16,3.2,3.41],[-9,3.83,4.55]],look.boots_tint)
				_orb(0,-14.67,2.23,3.61,2.21,4.22,look.boots_tint)
			for j in [-10,-13]:
				_orb(0,j,-0.28,3.74 if j==-10 else 3.28,0.76,4.1,BRASS if plate else WALNUT)
			if plate:
				_loft([[-14,1.5,1,1.16],[-10,2.81,1.25,1.76],[-8,2.51,1.4,1.89]],primary)
				_orb(0,-14.74,2.61,3.56,1.81,3.03,primary)
		_part("arm"+str(s),s*5.46,10.37,0,"body")
		if bony:
			_bone(Vector3.ZERO,Vector3(0,-5.67,-0.42),0.34)
			if zombie:
				_orb(0,0,0,4.08,4.52,4.11,skin)
				_tube(Vector3.ZERO,Vector3(0,-5.54,-0.42),1.44,0.91,skin)
			_part("elbow"+str(s),0,0,0,"arm"+str(s))
			for r in [-1,1]: _bone(Vector3(0.36*r,-5.67,-0.39),Vector3(-r*0.34,-9.9,1.71),0.22)
			for j in 3: _tube(Vector3(0,-9.54,1.65),Vector3(j*0.44-0.43,-10.4,2.96),0.25,0.2,BONE)
			if zombie:
				_tube(Vector3(0,-5.72,-0.36),Vector3(0,-10.16,1.57),1.49,0.94,skin)
				for j in 4:
					var tip := Vector3((j-1.5)*0.88,-14.11+(j%2),3.63)
					_tube(Vector3(j*0.46-0.64,-11,2.51),tip,0.46,0.28,skin)
					_tube(tip,tip+Vector3(0,-0.71,1.84),0.26,0.02,SHADE)
		else:
			_tube(Vector3.ZERO,Vector3(s*0.31,-5.99,-0.41),1.69,1.24,skin if job=="barbarian" else secondary)
			_orb(s*0.31,-5.92,-0.41,2.96,3.24,3.01,skin if job=="barbarian" else secondary)
			_orb(0,-0.36,0,4.79,4.73,5.3,skin if job=="barbarian" else primary)
			if plate:
				_loft([[-1.75,5.15,6.13],[0.22,5.51,6.56],[1.35,4.21,5.81],[2.19,1.97,3.06]],primary)
				_loft([[-1.89,5.31,6.3],[-1.28,5.52,6.52]],BRASS)
				if dyed: _loft([[-1.09,5.39,6.47],[-0.16,5.64,6.73]],accent)
				for j in 3: _orb((j-1)*1.47,-0.77,3.2-absf(j-1)*0.48,0.5,0.5,0.42,GILT)
				_orb(s*1.1,-5.1,-0.39,2.06,3.76,3.65,primary)
			_part("elbow"+str(s),0,0,0,"arm"+str(s))
			_tube(Vector3(s*0.31,-5.49,-0.19),Vector3(0,-9.86,1.59),1.57,1.03,IRON if plate else LEATHER)
			_tube(Vector3(0,-8.55,1.14),Vector3(0,-9.28,1.45),1.28,1.21,BRASS)
		if paired: _part("fist"+str(s),0,0,0,"elbow"+str(s))
		var hand:String = look.get("gloves_tint",skin if skull or robes or zombie else BOOT)
		var digit:String = look.get("gloves_tint",skin if skull or zombie else LEATHER)
		_orb(0,-10.57,1.71,2.26,2.61,1.76,hand)
		for i in 4:
			var row:float = -9.77-i*0.52
			_tube(Vector3(s*0.98,row,1.88),Vector3(s*0.86,row,3.11),0.31,0.28,digit)
			_tube(Vector3(s*0.86,row,3.11),Vector3(-s*0.74,row-0.1,3.39),0.29,0.27,digit)
			_orb(s*0.86,row,3.1,0.62,0.61,0.64,digit)
		_orb(-s*0.85,-10.16,2.57,1.21,1.32,1.45,hand)
		if s==(1 if bow_left else -1) and item!="":
			var angle := Vector3(0.34,-0.28,0.15)
			if item=="bow": angle = Vector3(0.16,-2.40,0.0)
			_part("item",0,-10.5,2.48,"elbow"+str(s),angle,Vector3.ONE*0.76)
			_equipment(item,tier)
		if s>0 and hand_item in ["shield","buckler"] and item!="bow":
			_part("shield",0,-10.5,5.65,"elbow1",Vector3(0.18,0.21,-0.06),Vector3.ONE*0.84)
			_shield(hand_item=="buckler",look.get("shield_tint","723831"),look.get("shield_grade",1))
		if s>0 and hand_item in ["torch","lantern"] and item!="bow":
			_part("lamp",0,-10.45,2.46,"elbow1",Vector3(0.41,0,-0.29),Vector3.ONE*0.67)
			if hand_item=="torch":
				_torch_geometry(false,look.get("light_grade",1),look.get("light_tint",BRASS))
				_torch_flame("lamp")
			else: _lantern()
	if race=="ratkin":
		_part("tail",0,0,-3,"body")
		_tube(Vector3.ZERO,Vector3(0,-4,-5),0.69,0.52,"9c6558")
		_tube(Vector3(0,-4,-5),Vector3(3,-9,-7),0.51,0.41,"9c6558")
		_tube(Vector3(3,-9,-7),Vector3(5,-13,-11),0.42,0.29,"80504a")
		_tube(Vector3(5,-13,-11),Vector3(7,-11,-15),0.3,0.06,"80504a")
	var head_size := Vector3(1.0+face*0.012,1-face*0.016,1)
	_part("head",0,15.58,1.31 if bony else 0.61,"body",Vector3.ZERO,head_size)
	if zombie: _dead_face(race,skin,variant)
	elif skull: _skull(job,variant)
	else: _face(race,job,skin,hair)
	if not zombie and job!="risen": _features(race,job,skin,hair,face,fabric)
	var hat:String = {"ranger":"merchant","warden":"warrior","occultist":"king","alchemist":"merchant"}.get(job,job)
	if look.has("headgear"):
		hat = {"helmet":"warrior","hood":"merchant","mask":"rogue","crown":"none"}[look.headgear]
		primary = look.headgear_tint
	if dyed and hat in ["rogue","merchant","cleric","king","wizard"]:
		primary = accent
		secondary = Color(accent).darkened(0.21).to_html(false)
	if job=="risen" and variant in [2,5]: hat="warrior"
	if dyed and hat=="warrior": _inlay = {WINE:accent,RED:accent}
	_headwear(hat,primary,secondary)
	_inlay = {}
	if royal or look.get("headgear","")=="crown":
		_part("crown",0,2.73,-0.3,"head",Vector3.ZERO,Vector3.ONE*0.57)
		_crown(0,TEAL if job=="king" else EMBER)
	if not bony and job!="merchant": _magic("elbow1")


func _bone(a:Vector3,b:Vector3,r:float):
	_tube(a,b,r*0.91,r*0.78,BONE)
	for p in [a,b]:
		_orb(p.x,p.y,p.z,r*3.75,r*2.83,r*2.92,SHADE)
		_tube(p,p.lerp(a if p==b else b,0.28),r*1.33,r*0.82,BONE)

func _rib_cage():
	_tube(Vector3(0,0.28,0),Vector3(0,5.1,-1.53),0.43,0.49,SHADE)
	_tube(Vector3(0,5.1,-1.53),Vector3(0,10.27,-1.09),0.52,0.44,SHADE)
	_tube(Vector3(0,10.27,-1.09),Vector3(0,14.83,1.44),0.43,0.49,SHADE)
	for n in 17:
		var z := -1.6*sin(n*0.224)+maxf(0,(n-11)*0.46)
		_orb(0,n*0.91,z,1.38 if n<12 else 1.03,1,1.1,BONE)
		_tube(Vector3(0,n*0.91,z),Vector3(0,n*0.91+0.48,z-1.14),0.38,0.09,SHADE)
	_tube(Vector3(0,11,1.88),Vector3(0,5.6,2.32),0.61,0.28,SHADE)
	for s in [-1,1]:
		_loft([[-1.26,1.81,2.56,-0.21,1.75*s],[0.19,2.86,3.77,0.18,2*s],[2.47,1.97,3.06,-0.65,2.84*s],[2.88,1.22,2.52,-0.87,3*s]],BONE)
		_tube(Vector3(2*s,-1,0.26),Vector3(0,-0.47,1.61),0.54,0.34,BONE)
		_tube(Vector3(3*s,1.31,0.65),Vector3(0,-0.47,1.61),0.48,0.34,BONE)
		_tube(Vector3(0,0,-0.65),Vector3(s*2.67,1.63,-1.3),0.97,0.58,SHADE)
		_bone(Vector3(0,10.85,1.86),Vector3(s*5.35,10.74,-0.34),0.36)
		_loft([[6.79,0.82,0.71,-1.66,2.86*s],[10.39,3.23,1.05,-1.82,2.94*s],[11.26,2.75,0.91,-1.27,3.06*s]],SHADE)
		for i in 7:
			var y := 10.43-i*1.02
			var w:float = [2.81,3.38,3.83,4.01,4.05,3.85,3.47][i]
			var path := [Vector3(0,y+0.52,-1.56), Vector3(w*0.68*s,y+0.15,-2.37), Vector3(w*s,y-0.29,-0.74),Vector3(w*0.94*s,y-0.74,0.9), Vector3(w*0.68*s,y-1.04,1.98),Vector3(s*maxf(0.11,(i-3)*0.76),y-0.86+maxf(0,i-2)*0.45,2.42)]
			for j in (4 if i==6 else 5):
				_tube(path[j],path[j+1],0.253,0.254 if j<4 else 0.176,BONE if j>0 else SHADE,0,5)
	_orb(-4.84,10.95,-0.91,2.1,2.08,4.89,BRONZE)
	_tube(Vector3(-3.81,11.46,1.48),Vector3(2.65,4.27,2.18),0.3,0.27,LEATHER)

func _skull(job:String,variant:int=0):
	# Recessed sockets behind the brow and maxilla, with a free lower jaw.
	var black := "130f0e"
	_loft([[-1.28,2.67,2.76,-0.15],[-0.35,4.12,4.07,-0.65],[0.86,4.65,5.19,-0.27],[1.88,4.39,4.49,-0.39],[2.58,3.17,3.41,-0.48],[2.88,1.36,1.67,-0.42]],BONE,10)
	_orb(0,-1.06,1.49,2.82,1.16,1.79,BONE)
	_orb(0,-1.93,1.39,2.8,1.1,1.73,black)
	_orb(0,-2.68,1.53,2.53,0.79,1.84,SHADE)
	_tube(Vector3(0,-1.1,2.37),Vector3(0,-0.12,2.25),0.39,0.13,black,0,5)
	for s in [-1,1]:
		_orb(s*1.05,0.01,1.84,1.84,1.4,1.27,black,0,0.14*s)
		_tube(Vector3(0.12*s,0.54,2.23),Vector3(s*1.69,0.85,2.06),0.24,0.21,BONE)
		_tube(Vector3(s*1.69,0.85,2.06),Vector3(s*2.2,-0.4,1.19),0.3,0.26,SHADE)
		_tube(Vector3(s*1.93,-0.61,1.55),Vector3(1.04*s,-0.98,2.08),0.43,0.33,BONE)
		_tube(Vector3(s*1.99,-0.59,1.14),Vector3(s*1.71,-0.54,0),0.32,0.23,SHADE)
		_tube(Vector3(s*1.74,-0.46,0.01),Vector3(s*1.43,-2.23,0.52),0.34,0.28,SHADE)
		_tube(Vector3(s*1.43,-2.23,0.52),Vector3(s*0.86,-2.75,1.92),0.3,0.24,BONE)
		_tube(Vector3(s*0.36,-0.21,2.19),Vector3(s*0.83,-1.11,2.3),0.18,0.33,BONE)
		if job!="risen" or variant>0:
			var eye:String = EYES[variant] if variant>0 else (TEAL if job=="king" else EMBER)
			_orb(s*0.95,-0.1,2.43,0.43,0.3,0.29,eye,0.87)
		if variant>0 and s==-1:
			_tube(Vector3(-0.09,2.91,-0.63),Vector3(-1.17,2.36,1.7),0.15,0.09,INK)
			_tube(Vector3(-1.17,2.36,1.7),Vector3(-1.51,0.91,2.11),0.1,0.06,INK)
		for j in 4:
			var x:float = s*(j*0.31+0.16)
			var z := 2.4-j*j*0.047
			_orb(x,-1.56,z,0.29,0.58-(j%2)*0.09,0.48,LINEN)
			if not (job=="risen" and j==1 and s<0):
				_orb(x,-2.28,z-0.07,0.26,0.46,0.52,BONE)

func _face(race:String,job:String,skin:String,hair:String):
	var dwarf := race=="dwarf"
	var gob := race=="goblin"
	var lips := "734031" if not gob else "3d3a1f"
	var dark := Color(skin).darkened(0.33).to_html(false)
	_loft([[-2.5,1.61,2.06,1.04],[-2.12,2.65,2.97,0.58],[-1.29,3.45,3.86,0.31],[-0.55,4.23,4.36,0.13],[0.56,4.32,4.44,-0.11],[1.88,4.13,4.5,-0.24],[2.58,3.06,3.78,-0.31],[2.94,1.51,1.87,-0.52]],skin,10)
	_orb(0,-1.64,2.17,1.82,0.25,0.49,lips)
	_orb(0,-1.87,2.04,1.46,0.24,0.58,dark)
	_loft([[-1.21,0.45,0.49,2.03],[-0.94,1.07 if dwarf else 0.83,0.94,2.43],[-0.52,0.55,0.87,2.21],[0.57,0.56,0.57,1.98]],skin)
	_orb(0,2.01,-0.42,4.62,2.61,5.11,hair)
	_orb(0,0.55,-1.57,4.51,4.41,2.8,hair)
	for s in [-1,1]:
		_orb(s*0.96,0.01,2,1.64,0.85,0.67,dark,0,0.13*s)
		_orb(s*0.96,0.04,2.2,1.03,0.35,0.39,HONEY if gob else "d4c7a9",0.46 if gob else 0.01,0.11*s)
		_orb(s*0.91,0.04,2.4,0.38,0.34,0.11,"261c19")
		_tube(Vector3(0.25*s,0.38,2.23),Vector3(1.75*s,0.67,1.86),0.19,0.09,hair)
		_orb(0.32*s,-1.02,2.52,0.27,0.18,0.48,dark)
		_orb(s*1.76,0.97,-0.28,1.37,3.64,3.31,hair)
		_orb(s*2.13,-0.11,0,0.75,1.56,0.98,skin)
		if gob or race=="elf":
			var lobe := Vector3(3.54*s,-0.17,0.48)
			var tip := Vector3((6.11 if gob else 5.22)*s,0.59 if gob else 2.12,-0.46)
			_tube(Vector3(s*1.94,0,0),lobe,0.72,0.84 if gob else 0.61,skin)
			_tube(lobe,tip,0.84 if gob else 0.61,0.015,skin)
			_tube(lobe+Vector3(0,0,0.59),tip.lerp(lobe,0.21)+Vector3(0,0,0.2),0.32,0.06,dark)
			_orb(s*3.69,-0.73,0.65,0.44,0.65,0.43,BRASS)
			if not gob:
				_tube(Vector3(s*2.01,0.51,-0.7),Vector3(s*2.8,-6.08,2.31),0.51,0.21,hair)
				_orb(s*2.74,-5.36,1.97,0.74,0.71,0.66,GILT)
		if gob: _tube(Vector3(s*0.77,-1.9,2.11),Vector3(s*1.08,-1.14,2.64),0.18,0.025,LINEN)
	if dwarf or (race=="human" and job in ["warrior","barbarian","wizard"]):
		var length := 6.84 if dwarf else (4.8 if job=="wizard" else 2.86)
		_loft([[-length,1.44,1.72,2.38],[-2.77,3.33,2.29,1.78],[-2,3.67,1.92,1.4]],hair)
		for s in [-1,1]:
			_tube(Vector3(s*1.67,-0.56,1.34),Vector3(s*1.26,-2.34,1.88),0.32,0.72,hair)
			_tube(Vector3(s*0.1,-1.28,2.58),Vector3(s*1.57,-2.13,2.58),0.3,0.46,hair)
			if dwarf:
				_tube(Vector3(s*1.34,-2.3,2.58),Vector3(s*0.98,-6.41,3.2),0.73,0.49,hair)
				for braid in 4:
					_orb(s*(1.26-braid*0.09),-2.85-braid*0.89,3.23,1.14,1.43,1.11,hair,0,s*0.49)
				_orb(s*1.02,-5.67,3.28,1.21,0.56,1.38,BRASS)

func _headwear(job:String,primary:String,secondary:String):
	if job=="raider":
		_loft([[0.91,5.09,5.43],[2.01,5.16,5.75]],WINE)
	elif job in ["cleric","rogue","merchant","king"]:
		_loft([[1.14,6.67,7.42],[2.74,5.63,6.76,-0.58],[4.23,2.41,4.76,-1.14],[4.53,0.34,1.57,-1.77]],primary)
		_orb(0,-0.56,-2.11,7.24,7.24,3.39,primary)
		for s in [-1,1]:
			_tube(Vector3(s*2.41,1.54,0.33),Vector3(s*3.36,-4,0.21),1.02,1.35,primary)
			_tube(Vector3(s*2.15,1.21,2.28),Vector3(s*3.24,-3.36,2.41),0.49,1.07,primary)
			_tube(Vector3(s*2.17,1.46,2.74),Vector3(s*2.92,-3.34,3.12),0.19,0.25,secondary)
		if job=="rogue":
			_loft([[-3.41,5.7,5.98,0.52],[-2.45,5.45,6.5,0.52],[-0.63,4.74,5.97,0.4]],DARK)
		if job=="cleric": _gem(0,1.96,3.49,EMBER,0.72)
	elif job in ["warrior","barbarian"]:
		_loft([[0.9,5.31,5.96,-0.05],[2.49,5.02,5.76,-0.27],[3.31,3.65,4.26,-0.36],[3.78,1.43,1.89,-0.44]],IRON,10)
		_loft([[0.8,5.64,6.37],[1.32,5.76,6.35]],STEEL,10)
		_loft([[1.31,5.41,6.11],[1.64,5.44,6.17]],BRASS,10)
		_tube(Vector3(0,-0.78,3.12),Vector3(0,1.36,3.17),0.24,0.32,STEEL)
		for s in [-1,1]:
			_tube(Vector3(s*2.19,1.15,0.34),Vector3(s*2.07,-2.07,0.62),0.91,0.64,IRON)
			_tube(Vector3(s*2.21,1.32,1.41),Vector3(s*1.63,-2.04,1.98),0.62,0.41,STEEL)
			_orb(s*1.78,1.05,2.73,0.43,0.4,0.47,GILT)
			if job=="barbarian":
				_tube(Vector3(s*2,1.55,-0.73),Vector3(s*3.23,1.79,-0.77),1,0.86,BRASS)
				_tube(Vector3(s*3.23,1.79,-0.77),Vector3(s*4.52,3.12,-0.78),0.8,0.57,BONE)
				_tube(Vector3(s*4.52,3.12,-0.78),Vector3(s*4.38,5.36,0.48),0.57,0.03,LINEN)
		if job=="warrior":
			_tube(Vector3(0,2.88,1.54),Vector3(0,4.24,-1.31),0.56,0.63,BRASS)
			for i in 4:
				_tube(Vector3(0,4,-0.58),Vector3(0.32*i,5.17+i*0.32,-2.22-i*0.48),0.55,0.81,WINE)
				_tube(Vector3(0.32*i,5.17+i*0.32,-2.22-i*0.48),Vector3(0.21*i,2,-4.48-i*0.57),0.82,0.09,RED)
	elif job=="wizard":
		_loft([[0.87,9.2,8.41,-0.32],[1.74,5.78,5.67,-0.12]],secondary,10)
		_loft([[1.38,6.13,6.25,-0.24],[3.85,4.81,5.51,-0.52],[5.86,3.46,4.57,-0.82,-0.5],[7.12,1.61,1.89,-2,-1.79],[6.59,0.21,0.26,-2.87,-4.11]],primary,9)
		_loft([[1.64,6.37,6.64,-0.34],[2.63,5.86,6.13,-0.42]],BRASS,10)
		_gem(0,2.07,2.94,TEAL,0.81)


func _crown(y:float,c:String):
	_box(0,y,0,11.77,3.3,10.83,BRASS)
	_box(0,y-1,0,12.27,1.28,11.5,GILT)
	for i in range(-2,3):
		var h := 5 if i==0 else 2+absi(i)
		_box(i*2.54,y+1+h*0.5,4.6,1.62,h,2,GILT)
		_box(i*2.54,y+1+h,4.6,1.24,1.45,1.78,LINEN,0,PI/4)
		_box(i*2.54,y+1+h*0.5,-4.6,1.62,h,2,BRASS)
	_gem(0,y+1,5.7,c,1.65)


func _brute(kind:String):
	var bull := kind=="minotaur"
	var boss := kind=="foreman"
	var ogre := kind=="ogre"
	var hue := "7d402b" if bull else ("448067" if boss else "5d8c52")
	var shadow := "462736" if bull else "345443"
	var fur := "a85f34" if bull else "9eb574"
	var size := 1.12 if boss else 1.0
	if ogre:
		hue = "98675e"
		shadow = "72453e"
		fur = "bf8e72"
		size = 0.92
	_part("body",0,13*size,0,"root",Vector3.ZERO,Vector3(0.87,1.04,0.92)*size)
	_box(0,7,0,17,16,10,hue)
	_box(0,11,0,22,10,12,hue)
	_box(0,13,-3,18,9,11,shadow)
	_box(0,4,3,14,9,7,fur)
	_box(0,-1,0,18,4.5,13,WALNUT)
	_box(0,-2,0,18.5,1.1,13.5,BRASS)
	_box(0,0,6.8,5.3,4,1.5,GILT)
	_box(0,0,7.4,3.8,2.5,1,BRONZE)
	_box(0,-4,4,7,5,4,RED if bull else LEATHER)
	if ogre:
		_box(0,8,7.8,4,23,1.7,WALNUT,0,-0.87)
		for i in 5:
			_box(-6+i*3,3+i*2.52,8.85,1.25,1.25,0.52,STEEL,0,PI/4)
		_box(11,14,0,10,6,12,DARK)
		_box(11,16,0,10.5,2,12.4,IRON)
		for i in 3: _box(11,18,4-i*4,2,5.4,2,STEEL)
	for s in [-1,1]:
		_box(s*4,10.5,4.9,7.8,6,4.8,hue)
		_box(s*4,10.7,7.4,1.3,13,1.1,BOOT,0,-s*0.62)
		if boss or bull:
			_box(s*8,15,0,8,4,14,IRON)
			_box(s*8,16,0,8.5,3,14.5,STEEL)
			_box(s*8,17.5,0,6.5,1.25,12.5,IRON)
			for j in 3:
				_box(s*(8+j),17.5,-4+j*4,1.8,4,1.8,RIM)
				_box(s*(8+j),19.7,-4+j*4,1,1.5,1,RIM)
	if bull:
		_box(0,7,8.2,4,4,1.2,BRASS,0,PI/4)
		_box(0,7,8.6,2.2,2.2,1,"684037",0,PI/4)
		_box(0,4.5,8,1.6,4,1.5,GILT)
	_part("head",0,18,4.5,"body")
	_box(0,0,0,13,11,10,fur)
	_box(0,-3.5,2.5,12,7,10,hue)
	_box(0,-4,6,11,1.5,4,INK)
	_box(0,-5.5,4,12.5,3,8,hue)
	_box(0,-2,6,8,3.4,5.2,shadow)
	for s in [-1,1]:
		_box(s*1.6,-1.8,8.5,1.5,1.4,1,INK)
		_box(s*3,1,4.8,4.3,2.8,1.5,INK)
		_box(s*2.35,1,5.6,1.21,0.67,0.64,EMBER if bull else HONEY,0.87,s*0.23)
		_box(s*3.3,2.5,5.3,6.6,1.85,2.4,shadow,0,s*0.25)
		_tube(Vector3(s*4.22,-5.48,6.51),Vector3(s*4.71,-3,7.41),1.1,0.71,BONE)
		_tube(Vector3(s*4.71,-3,7.41),Vector3(s*4.33,-0.73,8.21),0.73,0.03,LINEN)
		for j in 4:
			_tube(Vector3(s*(0.54+j),-5.08,7.31),Vector3(s*(0.51+j),-3.73,7.84),0.45,0.12,SHADE)
			_tube(Vector3(s*(0.54+j),-3.1,7.42),Vector3(s*(0.48+j),-4.38,7.83),0.39,0.11,BONE)
		_box(s*7.2,0,1,4,2.4,3,hue,0,s*0.4)
		if bull:
			_tube(Vector3(s*4,3,0),Vector3(s*7.5,4,0),2.9,2.5,BRONZE)
			_tube(Vector3(s*7.5,4,0),Vector3(s*11.68,5.5,0),2.53,1.98,SHADE)
			_tube(Vector3(s*11.68,5.5,0),Vector3(s*13.15,8.9,1.63),2.02,1.42,BONE)
			_tube(Vector3(s*13.15,8.9,1.63),Vector3(s*11.28,12,4.71),1.49,0.02,LINEN)
			_box(s,-3.7,8.8,0.72,2.5,1.1,GILT)
	if bull: _box(0,-4.8,8.8,2.68,0.72,1.25,GILT)
	if ogre:
		_box(0,2,6,12,3.5,1,BOOT,0,-0.24)
		_box(0,2,6.9,7,4,1.1,INK)
		_box(0,2,7.4,4.6,3.4,1.35,HONEY,0.75)
		_box(0,2,8,1.9,2.7,1.33,INK)
		for i in 4: _box(0,7,-4+i*2.4,2.8,6.4,2.34,WINE)
	if boss:
		_box(0,5.6,0,14.5,3.5,12.4,IRON)
		_box(0,4.1,0,15,1.45,13.8,BRASS)
		_gem(0,5.75,6.6,HONEY,2.45)
	if not boss:
		for i in 4: _box(-4.5+i*3,6,0,3,2+(i%3),9.5,shadow)
	for s in [-1,1]:
		_part("leg"+str(s),s*5.2,0,0,"body")
		_box(0,-5,0,7.3,10,8,shadow)
		_box(0,-8,0,6.8,6,7.66,hue)
		_box(0,-7,0,7.1,2,8.2,LEATHER)
		_box(0,-11,1.3,7.4,4,9.6,DARK if bull else shadow)
		for j in 3: _box(j*2.4-2.4,-12,6,2,2,2,BONE)
		_part("arm"+str(s),s*12.5,12,0,"body")
		_box(0,-4,0,7.5,14,8,hue)
		_box(0,-12,1.5,7.2,9,7.6,shadow)
		for j in 2: _box(0,-9-j*5,1.5,7.7,1.85,8.25,BRASS if boss or bull else BOOT)
		_box(0,-17,3,7.7,6,8,hue)
		for j in 3: _box(-2.5+j*2.5,-18.5,6,2.15,4,3,fur)
		if s==-1 and (boss or bull or ogre):
			_part("item",0,-16,4.3,"arm-1",Vector3(0.34,-0.27,0.15),Vector3.ONE*1.45)
			_equipment("pick" if boss else ("mace" if ogre else "axe"))

## The Harrow is a pursuer with a long bowed spine, weighted wrists and an
## eye line held level while its shoulders twist. The jaw opens on pursuit.
func _harrow(variant:int):
	var skin:String = ["d3c6ad","b5b9ad","cbb49e"][variant]
	var bruise := "89776a"
	var soot := "221d1c"
	var scar := "5b2b29"
	_part("body",0,22.87,0)
	_loft([[-2.1,8.43,6.1],[1.9,10.41,6.4],[4.7,6.48,5.01,-1.1],[8,6.43,4.43,-1.68],[13.18,11.11,6.3,-2.2],[16.2,16.38,7.74,-1.6],[19.31,12.71,6.48,-1],[20.5,5.81,5.43,0.1]],skin,10)
	_loft([[-5.1,11.73,8.11,-0.46],[-1.3,11.52,7.34],[2.23,10.87,6.95],[3.1,8.63,5.91]],"483930",10)
	_tube(Vector3(0,17.2,-1.8),Vector3(0,22.16,2.81),2.78,1.69,skin)
	_tube(Vector3(0,21.33,1.81),Vector3(0,24.31,6.44),1.73,1.62,skin)
	_tube(Vector3(0.15,4.81,1.61),Vector3(-0.14,15.18,2.12),0.22,0.11,scar)
	for i in 13:
		var top := Vector3(0,4.1+i*1.46,-3.74-1.87*sin(i*0.27))
		_orb(top.x,top.y,top.z,2.4,1.68,2.17,bruise)
		_tube(top,top+Vector3(0,1.7,-1.8-(i%3)),0.61,0.05,BONE)
	for s in [-1,1]:
		_orb(s*7.27,17.43,-0.6,6.43,5.92,7.13,skin)
		_tube(Vector3(0.39*s,15.67,2.36),Vector3(7.4*s,18.72,1.74),0.47,0.85,bruise)
		for i in 7:
			var rib := Vector3(s*(3.49+i*0.56),8+i*1.32,0.93+0.34*sin(i))
			_tube(Vector3(s*0.39,7.18+i*1.31,1.37+i*0.15),rib,0.31,0.46,skin)
			_tube(rib,rib+Vector3(0.47*s,0.37,-3.36),0.43,0.29,bruise)
			_tube(Vector3(s*0.5,7.11+i*1.06,1.89),Vector3(-0.45*s,7.36+i*1.06,1.93),0.105,0.12,soot)
		for i in 4:
			var hanging := Vector3(s*(0.79+i*1.25),0.13,2.87-i*0.29)
			_tube(hanging,hanging+Vector3(s*(0.24+i*0.68),-6.31-sin(i+s)*3.4,-i),1.42,0.08,"493632" if i%2 else "302726")
	for s in [-1,1]:
		_part("leg"+str(s),s*2.64,0,0,"body")
		_tube(Vector3.ZERO,Vector3(s*0.79,-10.43,1.74),2.54,1.33,skin)
		_tube(Vector3(0,-0.51,-1.14),Vector3(s*0.61,-8.93,0.91),1.81,0.87,bruise)
		_orb(s*0.79,-10.51,1.77,3.13,3.51,3.43,skin)
		_part("shin"+str(s),s*0.79,-10.51,1.77,"leg"+str(s))
		_tube(Vector3.ZERO,Vector3(s*0.69,-6.54,-3.51),1.18,0.92,skin)
		_tube(Vector3(s*0.69,-6.54,-3.51),Vector3(-0.47*s,-11.07,-2.04),0.86,1.18,bruise)
		_orb(-0.47*s,-11.1,-0.58,3.24,1.88,4.69,skin)
		for i in 5:
			var base := Vector3(s*(i*0.62-1.72),-11.39,0.91)
			_tube(base,base+Vector3(0,-0.55,2.1-i*0.14),0.37,0.12,bruise)
		_part("arm"+str(s),s*7.89,17.46,0,"body")
		_tube(Vector3.ZERO,Vector3(2.47*s,-12.87,-1.87),2.21,1.12,skin)
		_tube(Vector3(0,-1.92,-0.77),Vector3(2.42*s,-11.57,-2.79),1.61,0.74,bruise)
		_orb(2.47*s,-12.87,-1.87,3.13,3.82,3.66,skin)
		_part("elbow"+str(s),2.47*s,-12.87,-1.87,"arm"+str(s))
		_tube(Vector3.ZERO,Vector3(-1.1*s,-13.31,3.07),1.81,0.85,skin)
		_tube(Vector3(s*0.69,-0.86,0),Vector3(-0.26*s,-12.56,2.89),1.07,0.46,bruise)
		for i in 4:
			_orb(-s*0.88,-10.22-i*0.72,2.43+i*0.14,2.37,0.74,2.38,soot if i%2 else scar)
		_orb(-s*1.15,-15.19,3.72,3.79,4.94,2.34,skin)
		for i in 5:
			var p := Vector3(s*(i-3)*0.84,-16.31,3.91)
			var knuckle := p+Vector3((i-2)*0.41*s,-4.51+absf(i-2)*0.67,1.74)
			var tip := knuckle+Vector3(-0.49*s,-2.51,1.67)
			_tube(p,knuckle,0.53,0.39,skin)
			_orb(knuckle.x,knuckle.y,knuckle.z,0.95,1.1,0.94,bruise)
			_tube(knuckle,tip,0.36,0.27,bruise)
			_tube(tip,tip+Vector3(-0.54*s,-0.9,-1.75),0.32,0.025,soot)
	_part("head",0,24.57,6.19,"body")
	_loft([[-2.32,4.91,4.31,0.42],[-0.75,6.23,6.74],[1.16,6.88,7.49,-0.61],[3.61,6.21,6.44,-1.23],[4.73,3.74,5.33,-1.49],[5.08,1.44,2.18,-1.8]],skin,10)
	_orb(0,-2.21,2.11,5.14,4.23,2.46,"220d0d")
	_tube(Vector3(0,1.22,2.84),Vector3(0,-0.89,3.82),0.32,0.45,bruise)
	for s in [-1,1]:
		_orb(s*1.56,0.61,2.87,2.63,1.84,1.64,"150e0e",0,-s*0.32)
		_orb(s*1.49,0.53,3.69,0.4,0.39,0.42,"ffeeb9",0.93)
		_tube(Vector3(s*0.29,1.66,3.14),Vector3(s*2.72,1.03,2.36),0.46,0.34,skin)
		_tube(Vector3(s*1.87,0.09,3.43),Vector3(s*2.27,-1.93,2.77),0.14,0.21,scar)
		_tube(Vector3(s*2.9,-0.13,1.51),Vector3(s*1.83,-2.55,2.49),0.53,0.28,skin)
		for i in 4:
			var pos := Vector3(s*(0.31+i*0.57),-0.92,3.39-i*0.11)
			_tube(pos,pos+Vector3(-0.12*s,-1.08+0.41*sin(i),0.37),0.36,0.07,BONE)
		for i in range(3+variant):
			var tuft := Vector3(s*(1.21+i*0.47),4.16-i*0.42,-2.19)
			_tube(tuft,tuft+Vector3(s*1.31,-6.7+sin(i),-2.4),0.37,0.11,soot)
	_part("jaw",0,-0.53,-0.23,"head")
	_orb(0,-3.61,2.24,4.71,1.31,3.16,skin)
	for s in [-1,1]:
		_tube(Vector3(s*2.46,-0.23,0),Vector3(s*1.81,-3.49,2.61),0.48,0.71,bruise)
		for i in 4:
			var p := Vector3(s*(0.26+i*0.51),-3.32,3.5-i*0.16)
			_tube(p,p+Vector3(-0.1*s,1.19+0.38*sin(i),0.29),0.31,0.05,BONE)

func _spider(crystal:bool,variant:int):
	var shell:String = ["36282c","726452","35393b","502325","776b52","262837"][variant]
	var seam:String = ["8e4838","463531","8f927b","7e6b58","726348","533349"][variant]
	var eye:String = ["fb572a","a6f48e","ffb435","f42e1d","c5f599","d1499e"][variant]
	var foot := "20191e"
	if crystal:
		shell = ["344558","4f385f","325355"][variant]
		seam = ["508893","9c697b","6fb171"][variant]
		eye = ["8ff8ff","da97ff","7bffb1"][variant]
	_part("body",0,8.35,0)
	_orb(0,0,1.42,12.21,8.94,13.51,shell)
	_loft([[-4.17,6.11,8,6],[-1.43,10.64,10.56,6.66],[1.41,11.71,10.66,6.67],[4.24,8.77,6.93,5.34]],shell,9)
	for side in [-1,1]:
		for i in 4:
			var p := Vector3(side*(1.49+i*0.93),0.46+(i%2)*1.64,11.98-i*0.54)
			var d := 2.37-i*0.29
			_orb(p.x,p.y,p.z,d,d,d,foot)
			_orb(p.x,p.y,p.z+d*0.38,d*0.71,d*0.68,d*0.5,eye,0.84)
			_orb(p.x-0.15,p.y+0.21,p.z+d*0.63,d*0.19,d*0.17,d*0.12,LINEN,1.0)
		_tube(Vector3(0.31*side,2.63,10.4),Vector3(3.88*side,3.74,8.56),0.59,0.55,seam)
		for i in 4:
			_tube(Vector3((3.21+i*0.42)*side,1.31,8.32),Vector3((5.26+i*0.67)*side,1.89+i*0.95,8.81),0.44,0.02,foot)
	for side in [-1,1]:
		_part("fang"+str(side),side*2.61,-1.47,10.74,"body")
		_orb(0,0,0,4.27,4.15,4.38,seam)
		_tube(Vector3.ZERO,Vector3(side*1.12,-2.11,3.81),1.72,0.93,foot)
		_tube(Vector3(side*1.12,-2.11,3.81),Vector3(-side*0.76,-4.54,4.09),1.01,0.51,SHADE)
		_tube(Vector3(-side*0.76,-4.54,4.09),Vector3(-side*2.21,-4.81,2.84),0.54,0.015,BONE)
		_tube(Vector3(1.3*side,0.18,0),Vector3(4.08*side,-0.81,2.72),0.93,0.73,shell)
		_tube(Vector3(4.08*side,-0.81,2.72),Vector3(3.1*side,-3.98,5.41),0.74,0.021,seam)
	_part("abdomen",0,1.43,-4.21,"body")
	_loft([[-5.36,6.1,8.3,-4.71],[-2.84,11.9,15.6,-5.55],[1.21,14.79,18.6,-5.57],[5.39,13.2,15.6,-6.08],[8.76,7.31,8.7,-6.52],[9.24,4.13,4.51,-6.48]],shell,10)
	for side in [-1,1]:
		for i in 5:
			var top := Vector3(side*(3.04+i*0.58),8.41-i*1.21,-10.78+i*2.71)
			_tube(top,top+Vector3(side*1.27,-1.76,0.91),0.58,0.32,seam)
			if crystal or variant in [2,3,5]:
				var end := top+Vector3(side*3.87,5.2+sin(i)*2,-3.7)
				_tube(top,end,1.62 if crystal else 0.89,0.02,eye if crystal else seam,0.54 if crystal else 0.0,5)
			elif variant in [1,4]:
				for j in 3:
					_orb(top.x+sin(j)*1.7,top.y-0.42*j,top.z+0.83*j,2.73,2.64,2.79,"b0a98a" if j%2 else "8e895c")
	for i in 5:
		_orb(0,9.01-absf(i-2)*0.42,-10.3+i*1.8,4.45-absf(i-2)*1.39,1.1,2.2,seam if i%2 else eye,0.29)
	for side in [-1,1]:
		for i in 4:
			var key := "%s%s"%[side,i]
			_part("leg"+key,side*4.41,0.4,5.57-3.41*i,"body")
			var knee := Vector3(side*(9.71+sin(i)*1.47),6.73+1.21*cos(i),0)
			_tube(Vector3.ZERO,knee*0.37,1.37,1.04,foot)
			_tube(knee*0.31,knee,1.25,0.81,shell)
			_tube(knee*0.64,knee*0.72,1.19,1.14,seam)
			for j in 4:
				var p := knee*(0.3+j*0.16)
				_tube(p,p+Vector3(side*0.71,2.16+j*0.31,0.39),0.32,0.018,seam)
			_part("joint"+key,knee.x,knee.y,0,"leg"+key)
			var bend := Vector3(side*5.31,-7.26,0)
			var point := Vector3(side*6.31,-8.75-knee.y,0)
			_orb(0,0,0,2.46,2.78,2.52,seam)
			_tube(Vector3.ZERO,bend,1.11,0.73,shell)
			_tube(bend,point,0.79,0.22,foot)
			_tube(point+Vector3(-side*0.23,1.59,0),point+Vector3(-side*0.7,-0.25,0.38),0.39,0.035,SHADE)
			for j in 4:
				var p := bend*(0.47+j*0.14)
				_tube(p,p+Vector3(side*1.4,0.26+j*0.31,0.29),0.25,0.027,foot)

func _creature(kind:String,variant:int=0):
	match kind:
		"imp","bat":
			_part("body",0,21,0)
			var bat := kind=="bat"
			if variant==1: _inlay = {DARK:"5a3b2e",RED:"852825",EMBER:"9ddffe",HONEY:"a4d4fa"}
			if variant==2: _inlay = {DARK:"655c61",RED:"464048",EMBER:"c76ae3",HONEY:"ca6cdd"}
			_box(0,0,0,7,10,6,DARK if bat else RED)
			_box(0,6.5,1,11,9,9,DARK if bat else "cd4232")
			_box(0,4.5,5,8,2,2,INK)
			for i in 7: _tube(Vector3((i-3),5.21,5.89),Vector3((i-3)*0.93,4.09,6.17),0.37,0.04,BONE)
			for s in [-1,1]:
				_box(s*2.3,7.2,5.21,4.1,2.1,1.54,INK,0,s*0.26)
				_box(s*2.25,7.2,6,2.13,0.74,0.67,HONEY,0.86,s*0.28)
				_tube(Vector3(s*3.8,9.67,0),Vector3(s*5.62,12.31,-0.6),1.55,0.96,INK)
				_tube(Vector3(s*5.62,12.31,-0.6),Vector3(s*5.11,15.3,2.41),0.99,0.04,INK)
				if bat:
					_box(s*4.7,11,1,4,5,3,"51375b",0,-s*0.25)
					_box(s*2.6,3.6,6.4,1.15,3.67,1.65,LINEN)
					_box(s*2,-5.5,1,1.3,3.5,1.7,SHADE)
					_box(0,6,6,3,1.7,2.4,"dc6e88")
				else:
					_box(s*5,-1,2,3,7.3,3.6,RED,0,0,-0.6)
					_box(s*5,-3,4.2,3.4,3.4,3.4,EMBER,0.87)
					_box(s*2.2,-6,0,2.6,6,3,RED)
					_box(s*2.2,-9,0.5,2.8,2.7,4,INK)
			for s in [-1,1]:
				_part("wing"+str(s),s*3.5,2,-2,"body")
				var joint := Vector3(8*s,9,1)
				var tips := [Vector3(0,-5,0),Vector3(s*5,-7,-3),Vector3(s*13,-4,-4),Vector3(s*18,0,-5),Vector3(s*13,6,-3)]
				var cloth := Color("51354d" if bat else WINE)
				cloth.a = 0
				_tube(Vector3.ZERO,joint,0.99,0.62,INK)
				_tube(joint,Vector3(9*s,11,3),0.58,0.06,BONE)
				for j in 4:
					var fold:Vector3 = (tips[j]+tips[j+1])*0.5 + Vector3(0,1.92,1)
					_plane(joint,tips[j],fold,tips[j+1],cloth)
					_plane(joint,tips[j+1],fold,tips[j],cloth)
					_tube(joint,tips[j+1],0.48,0.07,INK)
				if variant>0:
					for j in 3:
						_tube(joint,Vector3((6+j*2)*s,10+j*variant,2.3),0.57,0.03,SHADE)
			_inlay = {}
		"slime":
			_part("body")
			if variant==1: _inlay = {"258c6d":"704120","58ce64":"bb7126","b1eb58":"e8863c","dbff9a":"ffd265","289354":"933d21"}
			if variant==2: _inlay = {"258c6d":"252735","58ce64":"662d56","b1eb58":"974e6d","dbff9a":"da546e","289354":"551b31"}
			_box(0,2,0,18,4,16,"258c6d",0.24)
			_box(0,5,0,15,5,14,"58ce64",0.32)
			_box(-1,8,0,10,4,11,"b1eb58",0.32)
			for i in 4:
				_box(i*2.4-3,10,1.45*i-2,2,1.1+float(i%3),2,"dbff9a",0.47)
			for s in [-1,1]:
				_box(s*3,5.25,7.11,2.8,2.5,1,INK,0,s*0.27)
				_box(s*2.7,5.4,7.5,1.3,1.36,1,HONEY,1)
				_box(s*7,2,s*6,6,3.8,5,"289354",0.29)
			if variant==2:
				for i in 8:
					var a := TAU*i/8
					_orb(sin(a)*5.4,5.5+cos(a)*3.35,7.09,1.93,1.77,0.89,INK)
					_orb(sin(a)*5.4,5.5+cos(a)*3.35,7.67,0.71,0.74,0.55,EMBER,0.77)
			_inlay = {}
		"scarab":
			_part("body",0,6,0)
			_inlay = {RED:GILT,INK:"234048",DARK:"3a7360",EMBER:TEAL,"613a53":BRASS}
			_box(0,2.6,-4,12,10,13,"332237")
			_box(0,7,-5,9.5,4,9,INK)
			_box(0,9,-5,3,1.24,6,RED)
			_box(0,0,5,10,7,8,DARK)
			for s in [-1,1]:
				_box(s*1.4,0.5,9,1.85,1.76,1.35,EMBER,0.88)
				_box(s*3.28,1.1,8.33,1.12,1.1,1.25,EMBER,1)
				_box(s*2.2,2.64,8,0.86,0.87,1,EMBER,0.79)
				_tube(Vector3(s*3.4,-0.76,7.91),Vector3(s*2.84,-3.1,10.38),1.25,0.83,BONE)
				_tube(Vector3(s*2.84,-3.1,10.38),Vector3(s*1.31,-4.75,10.71),0.84,0.03,SHADE)
				_box(s*4,3,-2,7.2,12,18,"379783")
				for j in 4: _box(s*4,4,-8+j*4,7.7,11,0.8,GILT)
				_box(s*3.85,3,11.1,2,7,2.4,GILT,0,s*0.22)
				_box(s*2.45,6.35,10.9,1.68,3.6,2.2,GILT,0,s*0.72)
			for s in [-1,1]:
				for j in 4:
					_part("leg%s%s"%[s,j],s*4.5,0.5,6-4*j,"body")
					_box(4*s,1.6,0,9,1.8,1.98,"613a53",0,s*0.39)
					_box(8.3*s,3,0,2.6,2.69,2.69,RED)
					_box(10*s,-1,0,1.95,10.4,2.1,INK,0,s*0.36)
					_box(11.8*s,-5.5,0,1.2,2.4,1.45,SHADE,0,s*0.36)
			_inlay = {}
		"rat":
			_part("body",0,5,0)
			if variant==1: _inlay = {LEATHER:"676361","805049":"76716b","8c6553":"645952",EMBER:"f9c258"}
			if variant==2: _inlay = {LEATHER:"42332a","805049":"614e43","8c6553":"4a2725",EMBER:"91efa0"}
			_box(0,1,-2,11,9,15,LEATHER)
			_box(0,4,-3,9,5,11,"8c6553")
			_box(0,0,6,9.7,8,8,"805049")
			_box(0,-1,11,6,4,5,"a46d56")
			_box(0,-0.3,13.1,3,2,2.5,"db727c")
			for i in 5: _box(sin(i*1.47)*1.7,-3.2,-10-i*2.3,2.9-i*0.31,1.6,3.2,"c07476")
			for s in [-1,1]:
				_box(s*4,4,5,4.2,4.75,2.1,LEATHER,0,-s*0.2)
				_box(s*4,4,5.9,3,3.5,1.3,"d8837c",0,-s*0.2)
				_box(s*3.3,1.42,9.8,2.4,2.2,1.8,INK)
				_box(s*3.1,1.42,10.61,1.26,1.37,0.72,EMBER,1)
				_box(s*0.86,-3.35,12,1.23,2.43,1.82,BONE)
				if variant>0:
					for i in 6:
						var p := Vector3(2.06*s,4.56,-7+2*i)
						_tube(p,p+Vector3(0.82*s,variant*1.8+sin(i),-3.34),0.73,0.01,INK)
				if variant==2:
					_tube(Vector3(2.12*s,-1.47,11.3),Vector3(2.72*s,-3.56,14.15),0.81,0.08,SHADE)
				for j in 2:
					_box(s*5,-1.56+j,11.93,6.5,0.4,0.5,SHADE,0,s*(j-0.5)*0.55)
					_box(s*4.4,-4,6-j*11,3.3,2,4.8,"b36969")
			_inlay = {}
		"bogqueen","toad":
			_part("body")
			if kind=="toad": _inlay = {"3a7752":"826348","73ac58":"b47a4e","a9b660":"ffbf71","8bbb46":"c88757","6b964b":"a6653c","4c7842":"895939","79a94c":"ecac60","437648":"a36a35","557e40":"69412e","b6d954":"d7a048","c7ef60":"ffd56a","aef951":"ffc05e"}
			_box(0,10,-3,28,20,24,"3a7752")
			_box(0,15,1,31,15,24,"73ac58")
			_box(0,7,2,23,11,22,"a9b660")
			_box(0,12.7,10,28,3,8,INK)
			_box(0,18,11,28,7,8,"8bbb46")
			_box(0,22,4,19,6,12,"6b964b")
			_box(0,10,14,6,3,6,"c83c65")
			_box(0,8.5,16,5,4,3.5,"e96879")
			for s in [-1,1]:
				_box(s*10,23,6,9,9,11,"4c7842")
				_box(s*10,23,11.8,7,6,4,INK)
				_box(s*10,23,13.2,3.91,3.11,2.33,"aef951",0.62)
				_box(s*10,23,14.65,0.88,3.15,1,INK)
				_box(s*10,26.3,11,9,2.5,5,"79a94c",0,s*0.2)
				for j in 8:
					var x:float = s*(0.77+j*1.51)
					_tube(Vector3(x,15.27,13.81),Vector3(x*0.93,12.35-(j%3),14.51),0.62,0.04,BONE)
				_box(s*13,6,6,7,12,9,"437648")
				_box(s*15,7,-6,9,14,14,"557e40")
				_box(s*15,2,8,10,4,13,"8bbb46")
				for i in 3:
					_box(s*(11+3.5*i),1.5,15,2.3,3,5,"b6d954")
					_tube(Vector3(s*(5+i*3),10.3,12.19),Vector3(s*(5+i*3.13),13.74,14.44),0.87,0.1,LINEN)
					_box(s*16,14+i*3,3-i*5,3,3,3,"c7ef60",0.4)
			_inlay = {}
			if kind=="bogqueen":
				_part("crown",0,26,3,"body",Vector3.ZERO,Vector3.ONE*1.3)
				_crown(0,"c5ff6a")


func _chest(mimic:bool):
	_part("body")
	_box(0,1,0,21.8,2,15.4,BRONZE)
	_box(0,2.12,0,20.26,1.24,13,WALNUT)
	for s in [-1,1]:
		for i in 3:
			_box(0,2.44+i*2.76,s*6.6,20.4,2.68,1,WOOD if i%2==0 else "95623b")
			_box(10*s,2.44+i*2.76,0,1,2.68,13,WOOD)
		_box(0,9.36,s*6.64,21.8,1.31,1.66,BRONZE)
		_box(s*10,9.36,0,1.85,1.3,14.92,BRONZE)
		_box(s*7,0.93,0,2.7,1.79,15.71,IRON)
		_tube(Vector3(s*7-1.44,10,-7),Vector3(s*7+1.44,10,-7),0.88,0.88,BRASS)
		for r in [-1,1]:
			_box(s*7,5.32,7.1*r,2.4,9.4,0.98,IRON)
			_box(s*7,5.32,7.58*r,1.5,9.4,0.42,BRASS)
			for j in 2: _orb(s*7,2.66+j*4.75,7.88*r,0.86,0.86,0.91,GILT)
	_orb(0,8,7.6,5.66,5,1.77,BRASS)
	_orb(0,8,8.35,4.13,4.27,1.15,GILT)
	_orb(0,8.53,8.86,1.61,1.53,0.45,INK)
	_box(0,7.53,8.88,0.74,1.12,0.19,INK)
	if mimic:
		_orb(0,9,0,21,3.42,14,WINE)
		for i in 8:
			_tube(Vector3(-7.61+i*2.17,9.16,5.63),Vector3(-7.53+i*2.17,12.47+(i%2),6.23),1.02,0.03,LINEN)
		_tube(Vector3(0,9.76,0),Vector3(0,12.83,7.65),3.36,2.71,"832133")
		_tube(Vector3(0,12.83,7.65),Vector3(1.3,10.47,13.52),2.73,2.23,RED)
		_tube(Vector3(1.3,10.47,13.52),Vector3(3.52,6.17,14.14),2.28,0.86,"922634")
	else:
		_orb(0,3.5,0,19,6,12,"40271e")
		for j in 24:
			var p := Vector3(-6.7+(j%6)*2.66,5.55+sin(j*2.62)*0.72,-4.01+(j/6)*2.51)
			_tube(p,p+Vector3(0,0.42,0),1.38,1.46,GILT if j%2 else BRASS,0.09,9)
		_orb(-3.67,6.28,0,2.76,3.62,3.14,"772731")
		_orb(-3.67,7.21,0,1.66,1.28,1.31,"fe6b42",0.21)
	_part("lid",0,10,-7,"body",Vector3(-0.48 if mimic else 0.0,0,0))
	_box(0,0.61,7,21.6,1.29,15.4,BRONZE)
	_box(0,0.12,7,19.87,0.48,13.87,WALNUT)
	_loft([[1,20.84,14.56,7],[3.34,20.55,13.55,7],[5.57,20.51,10.9,7],[6.74,20.36,5.14,7]],WOOD,8)
	for s in [-1,1]:
		_loft([[1,2.46,15.12,7,7*s],[3.34,2.47,14.33,7,7*s],[5.8,2.45,11.61,7,7*s],[7.14,2.41,5.62,7,7*s]],IRON,8)
		_loft([[1,1.45,15.64,7,7*s],[3.34,1.42,14.79,7,7*s],[5.8,1.36,12.05,7,7*s],[7.32,1.27,5.91,7,7*s]],BRASS,8)
		_orb(s*7,4.1,13.87,1.11,1.11,1.14,GILT)
	_box(0,0.68,14.87,2.36,3.69,0.84,BRASS)
	if mimic:
		_orb(0,3.3,13.21,11.7,3.71,2.18,WINE)
		for s in [-1,1]: _orb(s*3,3.72,14.37,3.3,1.38,1.11,HONEY,0.78,s*0.26)
		for i in 9: _tube(Vector3(-8.42+i*2.1,0.3,12),Vector3(-8.24+i*2.1,-3.12-i%3,12.26),1.02,0.035,BONE)

func _barrel():
	_part("body")
	_loft([[0,13.21,13.21],[3.3,14.65,14.65],[10.12,16.31,16.31],[17.4,14.38,14.38],[20,13.32,13.32]],WOOD,12)
	for j in 12:
		var a := TAU*j/12
		var n := Vector3(sin(a),0,cos(a))
		_tube(n*6.71,n*8.26+Vector3.UP*10.14,0.16,0.12,WALNUT)
		_tube(n*8.26+Vector3.UP*10.14,n*6.75+Vector3.UP*20.02,0.13,0.15,WALNUT)
		for h in [3.1,16.91]:
			_orb(n.x*7.52,h,n.z*7.52,0.61,0.57,0.58,BRASS)
	for h in [2.84,10.12,17.3]:
		var r := 7.54 if h!=10.12 else 8.45
		_tube(Vector3.UP*(h-0.73),Vector3.UP*(h+0.64),r,r,IRON,0,12)
		_tube(Vector3.UP*(h+0.52),Vector3.UP*(h+0.73),r+0.06,r+0.05,STEEL,0,12)
	for i in range(-3,4):
		var x := i*1.76
		var half := sqrt(36.41-x*x)
		_box(x,20.01,0,1.71,0.24,half*2,"935538" if i%2 else "76412c")
	_orb(1.92,20.12,-1.47,2.45,0.69,2.45,WALNUT)

func _treasure(kind:String):
	_part("body")
	match kind:
		"lore":
			_box(0,1,0,13,2,10,RED)
			_box(0,2,0,12.5,1.42,9.5,SHADE)
			_box(0,2.75,0,12,0.7,9,LINEN,0.19)
			_box(0,2,0,1.25,2.5,11,WALNUT)
			for s in [-1,1]:
				for j in 4: _box(s*3.13,3.2,j*1.45-2.7,3.11+j%2,0.38,0.34,LEATHER)
			_box(3,3.4,3,2,0.46,2,RED)
			_part("sign",0,9,0,"body")
			_box(0,0,0,2,2,2,HONEY,1,PI/4)
		"coin":
			for i in 3:
				var x := [-3.3,3.0,0.3][i] as float
				var z := [-2.7,-2.6,3.0][i] as float
				for j in (4-i):
					_tube(Vector3(x,j,z),Vector3(x,j+0.83,z),2.72,2.72,BRASS,0,11)
					_tube(Vector3(x,j+0.67,z),Vector3(x,j+1,z),2.77,2.77,GILT,0.19,11)
				_orb(x,4.1-i,z,2.8,0.39,2.86,BRASS)
		"potion":
			_loft([[0,5.46,5.46],[1.41,7.44,7.44],[4.1,8.25,8.25],[6.36,6.66,6.66],[7.61,3.21,3.21],[9,3,3]],"b72a38",10,0.31)
			_orb(0,9.21,0,4.57,1.4,4.59,GILT)
			_tube(Vector3.UP*9.8,Vector3.UP*11.31,1.57,1.83,WOOD)
			_tube(Vector3.UP*3.39,Vector3.UP*4.55,4.26,4.28,BRASS,0,10)
			for i in [-1,1]: _orb(0,4,4.21*i,1.05,4.19,0.5,LINEN)
		"trap":
			_box(0,0.38,0,24,0.8,24,DARK)
			for s in [-1,1]:
				_box(0,0.8,11*s,24,0.84,1.6,BRONZE)
				_box(11*s,0.84,0,1.6,0.84,24,BRONZE)
				_box(0,1,11*s,7,0.7,0.55,EMBER,0.55)
				_box(11*s,1,0,0.55,0.7,7,EMBER,0.55)
			for x in range(-1,2):
				for z in range(-1,2):
					_box(x*6.55,0.8,z*6.55,4,0.51,4,INK)
			_part("spikes",0,0.8,0,"body")
			for x in range(-1,2):
				for z in range(-1,2):
					var p := Vector3(x*6.55,0,z*6.55)
					_tube(p,p+Vector3.UP*5.66,1.54,0.96,IRON,0,6)
					_tube(p+Vector3.UP*5.56,p+Vector3.UP*9.21,0.97,0.47,STEEL,0,6)
					_tube(p+Vector3.UP*9.21,p+Vector3.UP*12.34,0.47,0.025,"8a4841",0,6)

func _shrine():
	_part("body")
	for i in 3: _box(0,i*2+1,0,22-i*3,2,22-i*3,[DARK,IRON,STEEL][i])
	_box(0,13,0,11,17,11,IRON)
	_box(0,13,0,6,16,11.5,DARK)
	_box(0,13,0,11.5,16,6,DARK)
	for i in 2:
		_box(0,7+i*12,0,13,2.1,13,BRASS)
		_box(0,7.5+i*12,0,13.2,0.5,13.2,GILT)
		_box(0,13,0,1.5,7,12.3,TEAL,0.84)
	_box(0,13,0,12.4,7,1.5,TEAL,0.84)
	_box(0,14,0,5.1,1.5,12.3,TEAL,0.84)
	_box(0,14,0,12.4,1.5,5.1,TEAL,0.84)
	_box(0,21,0,19,3,19,STEEL)
	_box(0,22,0,17,2,17,GILT)
	_box(0,23,0,15,0.45,15,"228688",0.65)
	for x in [-1,1]:
		for z in [-1,1]:
			_box(x*7,24,z*7,2,5,2,LINEN)
			_box(x*7,27,z*7,1.45,2.7,1.45,HONEY,1)
	_part("sign",0,32,0,"body")
	_box(0,0,0,7,7,6,"288695",0.65,PI/4)
	_box(0,0,0,5.8,5.8,6.32,TEAL,0.93,PI/4)
	_box(0,0,0,4,4,6.52,"c9fff8",1,PI/4)
	_box(0,7,0,1.7,1.7,1.7,TEAL,1,PI/4)

func _portal():
	_part("body")
	_box(0,1,0,37,2,15,IRON)
	_box(0,2.6,0,33,1.51,12,STEEL)
	for s in [-1,1]:
		_box(s*14.5,16,0,6.4,28,8,DARK)
		for i in 6:
			_box(s*14.5,5+i*4.5,0,7.1,4.3,8.6,IRON if i%2 else STEEL)
			_box(s*14.5,5+i*4.5,0,3,4.5,9.2,DARK)
			_box(s*14.5,5+i*4.5,0,1.64,1.64,9.7,TEAL,0.75,PI/4)
		for h in [5,28]:
			_box(s*14.5,h,0,8.75,2.4,10.31,BRASS)
			_box(s*14.5,h+0.55,0,9,0.76,10.7,GILT)
		for j in 4:
			_box(s*(14.5-j*2.5),31+j*2.64,0,7.31,4.8,8.3,IRON if j%2 else STEEL)
			_box(s*(14.5-j*2.5),32+j*2.64,0,7.48,1.1,8.56,DARK)
		_box(s*10.85,15,0,1.44,25,4,TEAL,1)
	_box(0,40,0,11,8,10,BRASS)
	_box(0,40,0,6,6,10.6,GILT,0,PI/4)
	_box(0,40,0,4,4,11.1,TEAL,1,PI/4)
	_box(0,16,0,22.3,27,1.4,"266e8c",0.87)
	_box(0,31,0,18.5,6,1.35,"2f859c",0.87)
	_box(0,34,0,13,6,1.26,"36cbbb",0.87)
	for i in 4:
		_box(0,16.5,0,20-i*2,24+i,1.55+i*0.1,["235874","1b3e66","162953","14193e"][i],0.77)
	_part("sigil",0,17,0,"body")
	for i in 12:
		_box(7.5*cos(i*PI/6),7.5*sin(i*PI/6),0,1.18,2.4,2.3,TEAL,0.86,i*PI/6)
	_part("sign",0,17,0,"body")
	_box(0,0,0,4.6,4.6,2.45,ICE,1,PI/4)
	_box(0,0,0,3.4,3.4,2.6,"2a5788",0.63,PI/4)
	_box(0,0,0,1.4,1.4,2.8,TEAL,1,PI/4)


func animate(model:Node3D,time:float,move:float,attack:float,hurt:float,block:float=0,cast:float=0,draw:float=0.0,swim:float=0.0):
	var rig:Dictionary = model.get_meta("rig")
	var kind:String = model.get_meta("kind")
	var origin:Vector3 = model.get_meta("origin")
	var body:Node3D = rig.body
	if hurt>0 or model.get_meta("flashing",false):
		model.get_meta("paint").set_shader_parameter("hurt",hurt)
		model.set_meta("flashing",hurt>0)
	var walk := clampf(move,0,1)
	var stride := sin(time*9)*walk
	var breathe := sin(time*2.7)
	var pulse := sin(PI*clampf(attack,0,1))
	var lunge := smoothstep(0.53,0.80,attack)*(1-smoothstep(0.80,1.0,attack))
	var strike := smoothstep(0.07,0.4,attack)*(1-smoothstep(0.43,0.73,attack))
	var guarding := smoothstep(0,1,block)
	var casting := sin(PI*clampf(cast,0,1))
	if rig.has("lamp") and rig.has("flame0"): _flicker(rig,time,stride*0.13)
	if rig.has("tail"): rig.tail.rotation.y = sin(time*3.01)*0.36+stride*0.26
	if rig.has("spell"):
		var active:String = model.get_meta("spell","bolt")
		if active=="water":
			casting = _stream_charge(model,time,cast)
		elif model.has_meta("stream_start"):
			model.remove_meta("stream_start")
		rig.spell.visible = casting>0.02
		if rig.spell.visible:
			_color_spell(model,active)
			rig.spell.position = Vector3(0,-13.96,3.63)
			rig.spell.rotation = Vector3(time*3.14,time*1.83,time*4.11)
			if active=="water": rig.spell.rotation = Vector3(PI/2,0,sin(time*6.1)*0.08)
			rig.spell.scale = Vector3.ONE*(0.29+casting*0.6)
	body.position = origin
	match kind:
		"torch":
			_flicker(rig,time)
		"portal":
			rig.sigil.rotation.z = time*0.85
			rig.sign.scale = Vector3.ONE*(1.0+0.13*breathe)
		"shrine","lore":
			rig.sign.position.y = (32 if kind=="shrine" else 9)+breathe*1.3
			rig.sign.rotation.y = time
		"coin","potion":
			body.rotation.y = time*1.1
			body.position.y = 1+0.8*breathe
		"trap":
			if not model.get_meta("manual_spikes",false):
				rig.spikes.scale.y = 0.56+0.24*breathe
		"mimic":
			body.position.y = absf(stride)*2.2+pulse*2
			body.rotation.z = 0.1*stride
			rig.lid.rotation.x = -0.42-0.16*breathe-0.46*lunge+0.29*strike
		"imp","bat":
			body.position.y += 2.1*breathe+2*stride
			body.rotation.x = walk*0.22+strike*0.34
			body.position.z = pulse*6
			for s in [-1,1]: rig["wing"+str(s)].rotation.z = s*sin(time*14.0)*0.69
		"wraith","cinderlord":
			body.position.y += 1.6*breathe+stride
			body.rotation.x = 0.33*strike - 0.14*lunge
			body.position.z = strike*5
			for s in [-1,1]:
				var hand:Node3D = rig["hand"+str(s)]
				hand.rotation.x = -0.13 - 0.68*lunge + sin(time*3+s)*0.16
				hand.position.z = 1.0+5*strike
		"leech":
			for i in 6:
				var joint:Node3D = rig["link"+str(i)]
				joint.position.y = 3+i*0.45+sin(i+time*5)*(0.31+walk)+i*lunge
				joint.position.x = sin(time*6+i)*(0.35+walk*1.64)
				joint.position.z = i*4-10+strike*i*1.7
		"jackal","hellhound":
			body.position.y += 0.32*breathe+0.76*absf(stride)+pulse*2.5
			body.position.z += 6.3*strike
			body.rotation.x = 0.23*strike-0.28*lunge
			for s in [-1,1]:
				for j in [-1,1]:
					rig["paw%s%s"%[s,j]].rotation.x = s*j*stride*0.62 - j*pulse*0.37
		"harrow":
			var flinch := sin(time*13.3)*pow(maxf(0.0,cos(time*2.19)),13)
			body.position += Vector3(1.43*stride,0.42*breathe-1.4*absf(stride),strike*6.5)
			body.rotation = Vector3(0.15+walk*0.16+strike*0.36-lunge*0.19,-0.21*stride,0.07*stride)
			rig.head.rotation = Vector3(-body.rotation.x+0.11*breathe,0.13*stride+0.21*flinch,0.29+0.22*flinch-0.19*walk)
			rig.jaw.rotation.x = 0.16+0.16*breathe+0.49*walk+0.36*pulse
			for side in [-1,1]:
				var s := str(side)
				rig["leg"+s].rotation = Vector3(side*stride*0.45-body.rotation.x-0.09,0.17*side,0.025*side)
				rig["shin"+s].rotation.x = 0.03+walk*0.63*maxf(0,side*cos(time*9))
				rig["arm"+s].rotation = Vector3(-0.37-side*stride*0.41-1.33*strike,0,side*(0.057+0.2*lunge))
				rig["elbow"+s].rotation.x = 0.28-0.51*lunge-0.41*walk+side*0.12*breathe
		"spider","crystalspider":
			var scurry:float = time*(14.9+model.get_meta("variant",0)*0.63)
			for s in [-1,1]:
				for j in 4:
					var key := "%s%s"%[s,j]
					var phase:float = scurry + (j%2)*PI + s*PI*0.5 + j*0.29
					var lift := maxf(0,sin(phase))*walk
					var level:float = s*(lift*0.17-0.034*breathe+0.19*lunge)
					rig["leg"+key].rotation = Vector3(0,s*(j-1.5)*0.54+cos(phase)*walk*0.24,level)
					rig["joint"+key].rotation.z = -level*0.61+s*0.07*lift
				rig["fang"+str(s)].rotation = Vector3(0.16*breathe-0.31*lunge,-s*(0.08+strike*0.67-lunge*0.35),s*sin(time*10)*0.077)
			body.position.y += 0.49*breathe+0.61*absf(sin(scurry))*walk-1.73*lunge+strike*3.81
			body.position.z += 6.14*strike
			body.rotation = Vector3(strike*0.24-lunge*0.17,walk*sin(scurry*0.5)*0.13,hurt*0.18+walk*cos(scurry)*0.05)
			rig.abdomen.rotation.x = 0.13*breathe-0.16*strike
		"scarab":
			for s in [-1,1]:
				for j in 4:
					var leg:Node3D = rig["leg%s%s"%[s,j]]
					var angle:float = time*14+j*PI+s*PI/2
					leg.rotation.z = s*maxf(0,sin(angle))*walk*0.39
					leg.rotation.y = cos(angle)*walk*0.27+s*(j-1.5)*0.23
			body.position.y += absf(stride)*0.65+0.37*breathe+pulse*3
			body.position.z += strike*6
			body.rotation.x = strike*0.28-lunge*0.21
		"rat","slime","bogqueen","toad":
			body.position.y += absf(stride)*2+pulse*4
			body.position.z = strike*5
			body.rotation.x = strike*0.27-lunge*0.16
			body.rotation.z = stride*0.11
			var squash := 0.04*breathe+0.08*stride-0.11*lunge
			body.scale = Vector3(1-squash,1+squash,1-squash)
		_:
			if not rig.has("head"): return
			body.position.y += (absf(stride)-walk)*0.78-pulse*0.51
			body.position.z = strike*3
			body.rotation = Vector3(-lunge*0.1+strike*0.14-hurt*0.23,0.09*stride-lunge*0.5+strike*0.56,0.042*stride)
			body.rotation.y -= 0.23*guarding +0.27*casting
			rig.head.rotation = Vector3(0.048*breathe-0.12*lunge,0.078*cos(time*1.6),0.017*breathe)
			rig.head.position.y = model.get_meta("neck")+0.12*breathe
			if kind=="skeleton":
				body.rotation.x += 0.105
				rig.head.rotation.x -= 0.11
				rig.head.rotation.z += 0.15+0.089*breathe
			if kind in UNDEAD:
				var twitch := sin(14*time)*pow(maxf(0,cos(time*2.68)),14)
				var pitch := 0.25+0.088*breathe
				if kind=="crawler":
					body.position.y = 5.96+stride*0.42+pulse*1.47
					pitch = 1.21+0.035*breathe-0.21*strike
				body.rotation.x += pitch
				rig.head.rotation += Vector3(-pitch+0.17*breathe,0.25*twitch,0.28+0.23*twitch)
			for s in [-1,1]:
				var arm:Node3D = rig["arm"+str(s)]
				var leg:Node3D = rig["leg"+str(s)]
				leg.rotation.x = s*0.56*stride
				arm.rotation.y = 0.0
				arm.rotation.x = -s*0.26*stride-0.18+0.04*breathe
				arm.rotation.z = s*(0.089+0.016*breathe)
				if rig.has("shin1"):
					var knee := 0.066+maxf(0,s*cos(time*9))*walk*0.69+0.17*strike
					leg.rotation.x = s*0.43*stride - knee*0.51 - 0.066*s
					leg.rotation.z = 0.036*s
					leg.rotation.y = 0.096*s
					if kind=="skeleton": leg.rotation.x -= 0.105
					_bend(rig["shin"+str(s)],Vector3(0,-7.9,0.5),knee)
					var elbow := -0.29 + 0.034*breathe
					if s<0: elbow += -0.74*lunge + 0.13*strike
					if s>0: elbow -= 0.46*guarding-0.17*casting
					if s<0 and rig.has("item"): elbow -= 0.25
					if s<0 and model.get_meta("bow"): elbow = 0
					_bend(rig["elbow"+str(s)],Vector3(0,-5.67,-0.42),elbow)
					arm.rotation.x += 0.24
				if s==-1:
					arm.rotation.x += -0.78*lunge-1.03*strike
					arm.rotation.z -= 0.58*lunge
				else:
					arm.rotation.x -= 0.15*lunge + 0.52*guarding + 1.23*casting
					arm.rotation.y -= 0.34*guarding + 0.27*casting
					arm.rotation.z -= 0.29*guarding
				if kind in UNDEAD:
					if kind=="crawler":
						leg.rotation.x = 0.08+s*stride*0.07
						leg.rotation.z = s*0.24
						arm.rotation.x = -1.89+s*stride*0.61-pulse*0.84
						arm.rotation.z = s*(0.27+0.19*breathe)
					else:
						leg.rotation.x -= 0.24
						arm.rotation.x = -1.02-0.39*s+0.11*breathe-0.6*strike-s*0.25*stride
						arm.rotation.z = s*(0.16+0.091*breathe)
			if rig.has("shield"):
				var angle := Vector3(0.23+guarding*0.95,0.13+guarding*0.33,-0.05)
				rig.shield.rotation = angle
				# Keep the shaft centered in the left hand throughout the raise.
				rig.shield.position = Vector3(0,-10.5,2.48) - rig.shield.basis*Vector3(0,0,-3.73)
				rig.shield.visible = casting<0.28
			if rig.has("lamp"):
				rig.lamp.visible = casting<0.28
				rig.lamp.rotation.x = 0.41-0.13*breathe+0.19*stride
			if rig.has("fist1"):
				var archery := "bow" if rig.item.get_parent()==rig.elbow1 else "crossbow"
				var shape:String = model.get_meta("shape",archery if model.get_meta("bow") else "greatsword")
				MOTION.actor(model,shape,draw,attack,guarding,casting,lunge,strike,stride)
			elif rig.has("item"):
				var item:Node3D = rig.item
				if not model.get_meta("bow"):
					if kind in ["minotaur","foreman","ogre"]:
						rig["arm-1"].rotation.x -= 0.34
					item.rotation.x = (0.64 if rig.has("shin1") else 0.34)+2.28*strike+0.26*lunge
					item.rotation.z = 0.15+0.26*lunge-1.1*strike
					match model.get_meta("gear",""):
						"dagger":
							item.rotation.x -= 0.51*strike
							item.rotation.z += 0.82*strike
							rig["arm-1"].rotation.x -= 0.24*strike
						"axe","mace":
							item.rotation.z += 0.49*strike
							rig["arm-1"].rotation.x -= 0.26*lunge
						"staff":
							item.rotation.x += 0.73*casting
							item.rotation.z += 0.17*casting
					if kind=="skeleton":
						item.rotation.x += 0.38 + 0.14*breathe
						item.rotation.z += 0.22
			if model.get_meta("gear","")=="unarmed":
				rig["arm-1"].rotation.x -= 0.39+0.26*strike
				rig["arm-1"].rotation.z += 0.39*strike
			if swim>0.001:
				MOTION.swim_actor(rig,time,move,swim,rig.has("fist1"))

func _bend(limb:Node3D,pivot:Vector3,angle:float):
	var rotation := Basis(Vector3.RIGHT,angle)
	limb.transform = Transform3D(rotation,pivot-rotation*pivot)


func _specter(fire:bool):
	var veil := "403143" if fire else "24344e"
	var shade := "743a37" if fire else "495987"
	var rune := EMBER if fire else ICE
	var light := HONEY if fire else TEAL
	_part("body",0,21,0)
	_box(0,0,0,12,13,9,veil)
	_box(0,7,0,13,11,10,shade)
	_box(0,12,0,9,3,8,veil)
	_box(0,6,4.7,10,8,2.3,INK)
	_box(0,10,4.8,11,2,2.7,veil)
	_box(0,0,3.74,14,2,3,shade)
	_gem(0,-2,5,light,2.3)
	for s in [-1,1]:
		_box(s*2.18,7,5.8,3.27,1.4,0.93,rune,1,s*0.31)
		_box(s*3.9,4,5.8,1,2.7,0.7,light,0.65)
		_box(s*6.9,2.1,0,5,5.4,10.3,shade)
		_box(s*7.45,1,0,5.7,1,10.9,rune,0.47)
		if fire:
			_box(s*7.44,11,0,3,8,4,veil,0,-s*0.41)
			_box(s*8.72,15,0,1.7,4,2.3,EMBER,0.95)
			_box(s*3,13,0,1.4,5.7,4.3,HONEY,0.81)
	for i in range(-3,4):
		_box(i*2,-7,-0.6,2.1,8+i%2,8.6,veil if i%2==0 else shade)
		_box(i*2,-11.6-i%2,0,1.67,3,6.29,rune,0.66)
		_box(i*2,-14-i%3,0,1.17,2,5.12,light,0.4)
	for s in [-1,1]:
		_part("hand"+str(s),s*8,0,1,"body")
		_box(0,-3,3,4.5,5,8,veil,0,0,0.48)
		_box(0,-4,6,5,5,2.5,shade)
		_box(0,-4,8,4.1,4.2,3.55,BRONZE if fire else IRON)
		for i in 3: _box(i*1.59-1.59,-4,10,1.19,3.2,3.2,rune,0.71)
		_box(0,-1,10,2.7,2.7,2.7,light,1,PI/4)

func _leech():
	_part("body")
	for i in 6:
		_part("link"+str(i),0,4+i*0.25,i*4-10,"body")
		var c := 5+i
		_box(0,0,0,c,c,4.3,"542c50" if i%2 else "3f293d")
		_box(0,0,0,c+0.3,c+0.3,1.6,"a24362")
		if i==5:
			_box(0,0,2,9,9,2.1,"bf4671")
			_box(0,0,3,7.9,7.9,1.3,INK)
			for j in 8:
				var a := j*PI/4
				_box(cos(a)*3.51,sin(a)*3.51,3.65,2.68,1.27,1.84,LINEN,0,a)
			_box(0,0,3.74,2.36,2.36,1.6,EMBER,0.56,PI/4)

func _hound(fire:bool):
	var fur := INK if fire else "975b36"
	var trim := "9f362a" if fire else "cd985c"
	var eyes := EMBER if fire else TEAL
	_part("body",0,11,0)
	_box(0,0,0,11,11,18,fur)
	_box(0,1,6,12,12,8,trim)
	_box(0,2,-9,4,4,6,fur,0,0,0.53)
	_box(0,5,-12,3,3,5,trim,0,0,0.85)
	_box(0,4,6,12.4,2.4,8.5,BRONZE if fire else GILT)
	_gem(0,4,10,eyes,1.7)
	_box(0,8,8,11,9,9,fur)
	_box(0,6,14,7,4,6,trim)
	_box(0,7,16,4.43,2.9,4,INK)
	_box(0,3.9,13,6.98,1.77,5.7,WINE)
	for s in [-1,1]:
		_tube(Vector3(s*3.33,10,6),Vector3(s*5.71,17,4),2.45,0.06,fur)
		_tube(Vector3(s*3.46,11,7.48),Vector3(s*5.27,15.86,5.04),0.92,0.03,trim)
		_orb(s*2.78,9,11.47,3.84,2.16,2.16,"190f0c",0,s*0.33)
		_orb(s*2.6,9,12.63,2.26,0.74,0.93,eyes,0.84,s*0.27)
		_tube(Vector3(s*2.76,5.72,15.33),Vector3(s*2.39,2.41,16.18),0.84,0.04,LINEN)
		for j in 3:
			_box(s*5.5,0,-1-j*3,0.69,6,1.17,eyes,0.62,0,-0.48)
			if fire:
				_box(s*2,7,-1-j*3,2.75,5,2.7,EMBER,0.75)
				_box(s*2,10,-1-j*3,1.4,2.75,1.7,HONEY,0.95)
	for s in [-1,1]:
		for j in [-1,1]:
			_part("paw%s%s"%[s,j],s*3.79,0,j*6.4,"body")
			_box(0,-4.5,0,3.7,9,4.43,fur)
			_box(0,-8,0,3.86,1.35,4.53,EMBER if fire else GILT,0.72 if fire else 0)
			_box(0,-9.71,1,4,2.56,6,trim)
			for i in 3: _box(i*1.38-1.38,-10,4,0.74,1.84,1.32,BONE)




# The same wrapped-wood brazier is used by the camera, loot turntable and
# wall bracket. The local origin is at the fingers so it can be reparented.
func _torch_geometry(steady:bool=false,grade:int=1,tone:String=BRASS):
	_tube(Vector3(0,-8.5,0),Vector3(0,9,0),0.83,1.09,"795539",0,8)
	_loft([[-8.94,1.27,1.28],[-8.1,2.09,2.17],[-7.4,1.81,1.84]],"54412e")
	for i in 6:
		_tube(Vector3(0,-6.2+i*1.92,0),Vector3(0,-5.96+i*1.92,0),0.95+i*0.03,0.97+i*0.03,"3e2a20")
	_loft([[5.15,2.12,2.23],[6,2.74,2.81],[8.41,2.9,2.97],[10.55,5.14,5.22]],"483930")
	_loft([[6.73,2.65,2.7],[8,3.31,3.44],[10.2,4.39,4.48],[12.3,4.67,4.68],[13.67,3.94,4.12]],"68361c")
	for j in 6:
		var r := Vector3(sin(j*PI/3),0,cos(j*PI/3))
		_tube(Vector3.UP*8.42+r*1.61,Vector3.UP*12.42+r*2.64,0.4,0.28,"433636")
		_tube(Vector3.UP*12.42+r*2.64,Vector3.UP*13.85+r*2.58,0.29,0.06,"59493d")
		_orb(r.x*2.29,10.5,r.z*2.29,0.76,0.76,0.7,BRASS)
	for i in 4:
		var y := 6+i*1.82
		var radius := 1.31+i*0.46
		_tube(Vector3.UP*y,Vector3.UP*(y+0.46),radius,radius+0.13,"84603b" if i%2==0 else "534335",0,9)
	for n in range(1,grade):
		var h=4.83-n*.78
		_tube(Vector3.UP*h,Vector3.UP*(h+.42),1.22,1.32,GILT if n%2 else IRON,0,7)
	if grade>=3:
		for n in grade+1:
			var d=Vector3.RIGHT.rotated(Vector3.UP,n*TAU/(grade+1))
			_tube(d*1.6+Vector3.UP*8.3,d*3.2+Vector3.UP*11.42,.52,.27,GILT,0,5)
			_orb(d.x*3.2,11.6,d.z*3.2,1.0,1.21,.95,tone,.64)
	if grade==5:
		_loft([[1.13,2.4,2.4],[1.74,3.78,3.78],[2.48,2.35,2.35]],"211724",7)
		_tube(Vector3.UP*1.68,Vector3.UP*1.88,1.94,1.94,tone,.7,7)
	_orb(0,12.94,0,4.3,2.79,4.33,"e46b24",0.71)
	if steady:
		_loft([[12.51,3.91,4.15],[14.48,4.62,4.72],[17.21,2.21,2.12,0,0.38],[21.61,0.04,0.04,0,-1.46]],"ff9d32",7,1)
		_loft([[12.8,3.3,4.65],[15.3,3.1,5.15],[18.75,0.01,0.06,1.15,0.69]],"fff4b1",7,1)

func _torch_flame(parent:String):
	for j in 3:
		_part("flame"+str(j),(j-1)*1.38,12.83,0,parent)
		_loft([[-0.72,1.4,2.56],[1.22,2.41,3.56],[3.93,1.7,2.28,0,0.44],[7.23,0.06,0.11,0,-0.68]],"f65c16",6,1)
		_loft([[0,1.58,3.16],[1.71,1.72,4.41],[3.48,0.97,2.57,0.42,0.44],[5.55,0.09,0.29,1.15,0.83]],"ffaf32",6,1)
		_orb(0,1.4,1.98,1.21,3.16,0.87,"ffea9c",1)
		_part("spark"+str(j),0,15,0,parent)
		_orb(0,0,0,0.34,0.7,0.38,HONEY,1)

func _flicker(rig:Dictionary,time:float,wind:float=0):
	for j in 3:
		var u := time*12+j*17
		var fire:Node3D = rig["flame"+str(j)]
		fire.scale.y = (1.32 if j==1 else 0.79)+sin(u)*0.13+cos(u*2.66)*0.16
		fire.rotation.z = 0.16*cos(u*0.93)+0.14*sin(time*5.3)+wind
		var phase := fposmod(time*1.34+j*0.33,1.0)
		rig["spark"+str(j)].position = Vector3((j-1)*2+sin(time*5.2+j)*1.42,16+phase*12,0)
		rig["spark"+str(j)].scale = Vector3.ONE*(1-phase)

func _wall_torch():
	_part("body")
	_orb(0,22.14,0.47,4.37,8.19,1.21,"3b3533")
	_tube(Vector3(0,19.42,0.5),Vector3(0,22.04,7.11),0.62,0.38,"54403a")
	_tube(Vector3(0,23.21,0.48),Vector3(0,23.21,7.18),0.49,0.6,"463935")
	for i in [-1,1]: _orb(0,22.14+i*2.6,1.12,0.69,0.73,0.84,BRASS)
	_part("torch",0,21.58,7.2,"body",Vector3.ZERO,Vector3.ONE*0.68)
	_tube(Vector3(0,-0.38,0),Vector3(0,3.1,0),1.31,1.38,IRON)
	_torch_geometry()
	_torch_flame("torch")

func trap_height(model:Node3D,amount:float):
	var rig:Dictionary = model.get_meta("rig")
	if rig.has("spikes"):
		rig.spikes.scale.y = maxf(0.005,clampf(amount,0,1))
		model.set_meta("manual_spikes",true)

func open_chest(model:Node3D,progress:float):
	var rig:Dictionary = model.get_meta("rig")
	if rig.has("lid"):
		rig.lid.rotation.x = -1.86*smoothstep(0.0,1.0,progress)

func set_limb(model:Node3D,limb:String,shown:bool):
	var rig:Dictionary = model.get_meta("rig")
	var key:String = LIMBS.get(limb,limb)
	if rig.has(key): rig[key].visible = shown
	if key=="arm-1" and rig.has("main"):
		rig.main.visible = shown
		rig.sleeve1.visible = shown
	if key=="arm1" and rig.has("off"):
		model.set_meta("hidden_limbs",{"arm1":not shown})
		if not shown:
			for slot in ["off","guard","palm","sleeve-1"]: rig[slot].visible = false

## Effects are local-only children of the model root. Opposite sides of the
## network can independently disable gore without changing the animation.
func bleed(model:Node3D,amount:float,time:float):
	amount = clampf(amount,0,1)
	if amount<=0.001 and model.get_meta("bleed_amount",0.0)<=0.001: return
	var rig:Dictionary = model.get_meta("rig")
	var paint:ShaderMaterial = model.get_meta("paint")
	paint.set_shader_parameter("bleeding",amount)
	model.set_meta("bleed_amount",amount)
	if rig.has("main"): return
	if not model.has_meta("bleeder"):
		if not _cache.has("wounds"):
			_start()
			_part("pool")
			_orb(0,0,0,10.6,0.14,8.3,"470d10")
			for i in 19:
				var a := i*2.39996
				var radius := 2.87+0.31*i
				var w := 4.61-0.22*i
				_orb(radius*cos(a),-0.04,radius*sin(a),w,0.11,w*0.71,"6c1615" if i%2 else "420e13")
			_part("drops")
			for j in 7:
				_orb(sin(j*6.7)*1.41,cos(j*4.7)*1.83,sin(j*2.47)*1.61,0.26+j*0.05,0.66+j*0.14,0.42,"92241b",0.12)
			_bake("wounds")
		var fx:Dictionary = {}
		for id in ["pool","drops","spray"]:
			var piece := MeshInstance3D.new()
			piece.mesh = _cache.wounds["pool" if id=="pool" else "drops"].mesh
			piece.material_override = paint
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rig.root.add_child(piece)
			fx[id] = piece
		model.set_meta("bleeder",fx)
	var blood:Dictionary = model.get_meta("bleeder")
	for key in blood: blood[key].visible = amount>0.001
	if amount<=0.001: return
	var scale := 0.39+amount*0.66
	blood.pool.position = Vector3(0,0.23,1.21)
	blood.pool.scale = Vector3(scale,1,scale)
	for i in 2:
		var drip:Node3D = blood["drops" if i==0 else "spray"]
		var p := fposmod(time*1.81+i*0.5,1.0)
		var y := maxf(3.1,rig.body.position.y+3.82)
		drip.position = Vector3((2*i-1)*(2.49+3.66*p),y*(1.0-p*p),3.61+2.78*p)
		drip.scale = Vector3.ONE*(0.17+amount*0.78)
		drip.rotation.y = time*1.26+i*PI


## Fracture in rig space. The host can send a single seed and elapsed time
## instead of synchronizing a collection of rigid bodies. Seeking to 0
## restores the pose captured before the fall.
func death(model:Node3D,progress:float,seed:int=0):
	var rig:Dictionary = model.get_meta("rig")
	var body:Node3D = rig.body
	var t := clampf(progress,0.0,1.0)
	var kind:String = model.get_meta("kind")
	if not model.has_meta("fall_pose"):
		var pose_data := {}
		for key in rig:
			if key!="root": pose_data[key] = rig[key].transform
		model.set_meta("fall_pose",pose_data)
	var initial:Dictionary = model.get_meta("fall_pose")
	for key in initial:
		rig[key].transform = initial[key]
	if t<=0:
		model.remove_meta("fall_pose")
		return
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = seed
	var roll := seed_rng.randf_range(-0.45,0.45)
	var fall := smoothstep(0.0,0.73,t)
	var air := sin(PI*fall)
	if model.get_meta("bleed_amount",0.0)>0.001 and model.has_meta("bleeder"):
		var blood:Dictionary = model.get_meta("bleeder")
		blood.pool.scale = Vector3(0.73+fall,1,0.61+fall*1.35)
		blood.pool.position.z = -fall*4.13
		for i in 2:
			var spray:Node3D = blood["spray" if i==0 else "drops"]
			var flight := clampf(t*1.87-i*0.17,0,1)
			spray.position = Vector3((i*2-1)*flight*12.6,(body.position.y+4)*(1-flight*flight)+4.39*sin(PI*flight),2.5-flight*6.1)
			spray.visible = flight<0.98
	var big := kind in ["foreman","troll","minotaur","ogre","flesh"]
	var broken := kind in ["skeleton","husk","plague","flesh","crawler","boneking","king"]
	var start:Transform3D = initial.body
	var floor_height := 4.7 if big else 2.7
	if not rig.has("head"):
		if kind in ["spider","crystalspider"]:
			body.rotation.z = fall*(2.94+roll)+sin(t*28.0)*0.17*air
			body.position.y = lerpf(start.origin.y,7.8,fall)+air*6.27
			for side in [-1,1]:
				for j in 4:
					var key := "%s%s"%[side,j]
					rig["leg"+key].rotation.z -= side*(0.94*fall+0.23*air*sin(36*t+j))
					rig["joint"+key].rotation.z -= side*0.84*fall
			return
		body.scale = start.basis.get_scale().lerp(start.basis.get_scale()*Vector3(1.14,0.24,1.1),fall)
		body.rotation.z = roll*fall
		body.position.y = lerpf(start.origin.y,0.68,fall)+air*2.12
		return
	var bounce := maxf(0.0,sin((t-0.71)*PI/0.22))*float(t>=0.71)
	var pitch := -1.59 if kind!="crawler" else 1.57
	body.rotation = start.basis.get_euler().lerp(Vector3(pitch,roll,0),fall)+Vector3(0.049*bounce,0,0.29*air)
	body.position = start.origin.lerp(Vector3(1.3*roll,floor_height,-7.1),fall)+Vector3.UP*(air*3.13)
	body.position.y += bounce*0.56
	for limb:String in LIMBS:
		var key:String = LIMBS[limb]
		if not rig.has(key): continue
		var pivot:Node3D = rig[key]
		var side := -1.0 if limb.begins_with("right") else 1.0
		var arm := limb.ends_with("arm")
		var is_head := limb=="head"
		var separate := broken and (is_head or seed_rng.randf()<(0.84 if kind=="skeleton" else 0.54))
		var duration := seed_rng.randf_range(0.55,0.74)
		var delay := seed_rng.randf_range(0.07,0.24)
		var fly := clampf((t-delay)/duration,0.0,1.0)
		var yaw := seed_rng.randf_range(-1.32,1.32)
		var height := seed_rng.randf_range(2.36,8.42)
		var distance := seed_rng.randf_range(2,8)
		if not separate:
			pivot.rotation.x *= 1.0-fall
			pivot.rotation.z += side*(0.78 if arm else 0.16)*fall
			continue
		var position := Vector3(side*((6.4 if arm else 3.7)+distance),2.1,-9.6 if arm else -1.6)
		if is_head: position = Vector3(yaw*6.41,3.04,-17.89-distance)
		var world:Transform3D = start*initial[key]
		var spin := Vector3(-PI*0.5,yaw,roll)
		if is_head: spin = Vector3(0.27,yaw*2.4,-0.93)
		world.basis = Basis.from_euler(spin*fly).scaled_local(world.basis.get_scale())
		world.origin = world.origin.lerp(position,fly)+Vector3.UP*(4*fly*(1-fly)*height)
		pivot.transform = body.transform.affine_inverse()*world
	if rig.has("item"): rig.item.scale *= maxf(0.001,1-smoothstep(0.08,0.41,t))
	if rig.has("shield"): rig.shield.scale *= maxf(0.001,1-smoothstep(0.12,0.44,t))




# Distinctive kit is built into the underlying moving piece. Capes, quivers
# and belts therefore share the torso draw call and follow the same pose.
func _kit(job:String,accent:String):
	match job:
		"ranger":
			_tube(Vector3(-3,-2,-5.5),Vector3(5.4,9.4,-5.31),1.73,2.21,LEATHER)
			_tube(Vector3(4.92,8.7,-5.32),Vector3(5.4,9.41,-5.31),2.39,2.46,BRASS)
			for i in 6:
				var end := Vector3(7.15+i*0.68,12.31+(i%3)*0.87,-5.3+sin(i))
				_tube(Vector3(4.18,8.8,-5.36),end,0.16,0.16,WOOD)
				_orb(end.x,end.y,end.z,0.39,2.32,0.92,LINEN if i%2 else WINE,0,-0.48)
			_tube(Vector3(-3.71,10.71,2.47),Vector3(4.14,2.11,2.22),0.69,0.61,LEATHER)
		"duelist":
			_loft([[10.11,4.16,5.56,1.47],[11.82,8.32,7.89],[12.84,7.52,6.18]],LINEN,12)
			for i in 5:
				_orb(1.33,3.16+i*1.15,3.12,0.54,0.54,0.45,GILT)
			_loft([[1.88,8.46,5.71],[3.12,7.73,5.28]],accent)
		"occultist":
			for s in [-1,1]:
				for i in 6:
					var p := Vector3(s*(3.85-i*0.65),10.75-i*0.74,3.47+0.067*i)
					_tube(p,p+Vector3(0.31*s,-2.27,0.58),0.35,0.043,BONE)
			_gem(0,6.89,4.13,"dd1a42",1.26)
		"warden":
			for s in [-1,1]:
				for n in 4:
					var p := Vector3(4.8*s,11-n*1.41,1.38)
					_tube(p,p+Vector3(-2.57*s,-2.16,1.92),0.76,0.19,accent)
			_loft([[0.01,9.31,6.47],[1.8,8.84,6.18]],IRON)
		"alchemist":
			_orb(-1.81,5.12,-5.15,9,13,5.1,BOOT)
			for s in [-1,1]:
				_tube(Vector3(4.6*s,12.6,-4.44),Vector3(4.6*s,16.7,-4.44),0.64,0.56,BRASS)
				_orb(4.6*s,11.1,-4.44,3.65,5.16,3.65,IRON)
			for i in 4:
				var pos := Vector3(-3.12+i*1.94,0.26,3.81)
				var tint:String = ["e59233","93db6e","ec503e","5dbccc"][i]
				_orb(pos.x,pos.y,pos.z,1.54,2.41,1.66,tint,0.22)
				_orb(pos.x,1.54,pos.z,1.09,1.01,1.12,BRASS)
				_orb(pos.x,0.42,pos.z,1.76,0.42,1.77,LEATHER)

func _features(race:String,job:String,skin:String,hair:String,face:int,palette:int):
	if race=="orc":
		_orb(0,-1.92,1.48,4.03,2.31,2.53,skin)
		_orb(0,-1.62,2.69,2.82,0.33,0.51,INK)
		for s in [-1,1]:
			_tube(Vector3(s*1.31,-2.07,2.72),Vector3(s*1.47,-0.4,3.37),0.38,0.02,BONE)
			_tube(Vector3(s*0.26,0.51,2.24),Vector3(s*2.11,1,1.62),0.47,0.32,skin)
			_tube(Vector3(s*1.96,0,0),Vector3(s*4.93,1.12,-0.51),0.98,0.06,skin)
			_orb(s*3.49,0.53,0.17,0.44,0.71,0.41,BRASS)
	elif race=="ratkin":
		_tube(Vector3(0,-0.55,1.33),Vector3(0,-1.54,4.36),1.74,0.63,skin,0,8)
		_orb(0,-1.34,4.41,1.33,0.83,0.92,"472924")
		for s in [-1,1]:
			_orb(s*3.65,1.94,-0.41,3.32,3.16,1.09,hair,0,-s*0.32)
			_orb(s*3.73,1.99,0.11,2.31,2.36,0.67,"ac6963",0,-s*0.32)
			_orb(s*0.23,-2.09,4.07,0.36,1.07,0.42,BONE)
			for i in 3: _tube(Vector3(s*0.69,-1.41,3.85),Vector3(s*3.23,-1.76+i*0.45,3.65),0.072,0.015,SHADE,0,4)
	elif race in ["revenant","shade","ashen"]:
		var tint:String = {"shade":"c690ff","ashen":"ff8836","revenant":"8cea9d"}[race]
		for s in [-1,1]:
			_orb(s*0.96,0.03,2.3,1.27,0.47,0.3,tint,0.73,s*0.17)
			for i in 3:
				var x:float = s*(1.12+i*0.26)
				_tube(Vector3(x,-i*0.61,2.25),Vector3(x+s*0.26,-(i+1)*0.61,2.29-i*0.16),0.093,0.09,tint,0.51,4)
		if race=="shade":
			for s in [-1,1]:
				_tube(Vector3(s*1.78,1.57,0),Vector3(s*3.63,3.24,-0.63),0.89,0.57,INK)
				_tube(Vector3(s*3.63,3.24,-0.63),Vector3(s*3.55,5.76,-1.6),0.57,0.02,INK)
				_tube(Vector3(s*3.77,3.55,-0.48),Vector3(s*3.59,5.74,-1.44),0.14,0.025,tint,0.58)
		if race=="revenant":
			for s in [-1,1]:
				_tube(Vector3(s*2.17,-0.71,1.01),Vector3(s*1.02,-2.32,2.24),0.24,0.23,SHADE)
				_tube(Vector3(s*2.32,-0.91,0.01),Vector3(s*3.71,-4.89,1.91),0.46,0.25,hair)
				_tube(Vector3(s*3.71,-4.89,1.91),Vector3(s*3.77,-7.05,3.71),0.24,0.018,tint,0.38)
		if race=="ashen":
			for s in [-1,1]:
				for i in 3:
					var spur := Vector3(s*2.4,0.47-i*0.56,0.07)
					var end := spur+Vector3(s*(2.63-i*0.58),2.18-i*0.24,-2.61)
					_tube(spur,end,0.55,0.06,"493e3a")
					_tube(spur.lerp(end,0.68),end,0.22,0.02,tint,0.69)
	if face==1:
		_tube(Vector3(-1.69,1.21,1.95),Vector3(-0.84,-0.75,2.4),0.11,0.06,"752827")
		_tube(Vector3(-0.84,-0.75,2.4),Vector3(-1.23,-1.63,2.16),0.06,0.027,"752827")
	elif face==2:
		_orb(-2.53,-0.85,0.41,0.75,1.34,0.57,GILT)
		for j in 3: _orb(1+j*0.31,-0.46-j*0.25,2.23,0.21,0.21,0.25,"3a2e27")
	elif face==3:
		for i in 4: _orb(-1.74,0.31-i*0.37,1.95,0.62,0.33,0.64,INK,0,0.39)
		_tube(Vector3(2.21,-0.64,-0.41),Vector3(2.6,-4.55,-0.33),0.58,0.33,hair)
	elif face==4:
		_orb(1.06,0,2.39,1.46,1.27,0.46,BOOT)
		_tube(Vector3(2,0.27,1.57),Vector3(-1.71,1.28,2.1),0.16,0.12,BOOT)
		_orb(1.08,0,2.63,0.48,0.43,0.33,EYES[palette],0.46)
	if job=="duelist":
		_loft([[1.21,9.51,8.53],[1.61,9.47,8.59],[2.08,5.84,5.91],[3.66,5,5.52]],"413332",10)
		_tube(Vector3(1.87,1.12,-0.5),Vector3(5.37,5.11,-3.29),0.46,0.09,BRASS)
		_orb(4.33,4.04,-2.51,0.86,4.66,1.51,"a74030",0,-0.63,-0.36)
	if job=="warden":
		for s in [-1,1]:
			_tube(Vector3(s*1.93,1.44,-0.29),Vector3(s*4.07,3.1,-1.31),0.76,0.41,SHADE)
			_tube(Vector3(s*4.07,3.1,-1.31),Vector3(s*4.63,5.66,-0.51),0.45,0.03,BONE)
			_tube(Vector3(s*3.41,2.51,-1.1),Vector3(s*3.08,4.71,0.65),0.37,0.02,LINEN)
	if job=="alchemist":
		for s in [-1,1]:
			_tube(Vector3(s*1.19,0,2.03),Vector3(s*1.19,0,3.17),1.15,1.12,BRASS)
			_tube(Vector3(s*1.19,0,3.13),Vector3(s*1.19,0,3.28),0.85,0.86,"274237",0.11)
			_orb(s*1.18-0.23,0.31,3.34,0.35,0.22,0.13,LINEN,0.33)
		_tube(Vector3(0,-1.18,1.8),Vector3(0,-1.88,3.84),1.33,0.95,LEATHER)
		_tube(Vector3(0,-1.88,3.84),Vector3(0,-3.76,5.83),0.94,0.04,BONE)

func _decay(kind:String,variant:int,skin:String):
	var flesh := kind=="flesh"
	var cysts := kind=="plague"
	var c := "6a2d27" if flesh else "4b3028"
	_loft([[-1.61,6.72,4.42],[2.87,4.91,3.71],[8.71,7.68,4.14,-0.81],[11.2,10.44,4.95,-0.61],[12.66,3.47,3.41]],skin,9)
	_orb(0.72,4.1,1.89,3.57,4.23,1.37,"551f20")
	for i in 4:
		_orb(0.77,3.1+i*0.41,2.41,3.21,0.57,1.1,c,0,sin(i+variant)*0.22)
	for s in [-1,1]:
		var end := Vector3(4.7*s,-3.86-variant%3,-1.96)
		_tube(Vector3(s*2.43,0.31,-1.18),end,1.82,1.13,"423127")
		_tube(Vector3(s*0.4,0.86,2.11),Vector3(s*3.55,0.44,1.17),0.84,0.91,BOOT)
		if cysts:
			for i in 11:
				var p := Vector3(s*(3.8+2.34*cos(i*1.4)),7.13+i*0.57,sin(i+variant)*2.4)
				_orb(p.x,p.y,p.z,1.8,2.43,2.01,"9f9b4b" if i%2 else "675a2a")
				_orb(p.x,p.y,p.z+0.92,0.75,0.63,0.78,"cfc965",0.14)
		if not flesh:
			_tube(Vector3(0,10.41,-1.73),Vector3(s*4.76,9.8,-2.37),1.46,1.78,skin)
	if flesh:
		_orb(0,7,-1,14.3,16.28,9.43,"742922")
		_orb(0,7,3.21,8.9,13.1,4.12,"200f13")
		for i in 11:
			var t := i*TAU/11+variant
			var p := Vector3(5.32*cos(t),7.56+7.03*sin(t),3.91)
			_orb(p.x,p.y,p.z,4.81,4.23,3.42,"963b30" if i%2 else "813126")
			_tube(p,Vector3(p.x*0.42,6.85+sin(t)*3.68,6.94),1.1,0.03,BONE)
			if i%3==1:
				_orb(p.x,p.y,5.47,2.17,1.6,1.1,SHADE)
				_orb(p.x,p.y,6.02,0.84,0.75,0.6,EYES[variant],0.79)
			var base := Vector3(5.1*cos(t),8.0+5.8*sin(t),-1.3)
			var joint := Vector3(8.8*cos(t),9.5+9.7*sin(t),-4.6)
			_tube(base,joint,1.35,0.81,"67271f")
			_tube(joint,joint+Vector3(cos(t)*4.2,3.73,3.84),0.87,0.02,"ae8871")
		_orb(0,7.2,5.47,2.39,3.1,1.34,"9f5034")
		_orb(0,7.2,6.13,1.11,2.5,1.1,"260d08")

func _dead_face(kind:String,skin:String,variant:int):
	_skull("risen",variant)
	_orb(0,1.28,-0.34,4.93,3.92,5.17,skin)
	_orb(-1.68,0.05,0.31,1.93,4.9,3.38,skin)
	for s in [-1,1]:
		_tube(Vector3(s*2.18,1.14,1.33),Vector3(s*1.21,0.68,2.12),0.53,0.24,skin)
		if s==1 or variant%2==0:
			_tube(Vector3(s*1.86,-0.33,1.29),Vector3(s*1.34,-2.44,1.43),0.43,0.22,"893c33")
		if kind=="plague" or kind=="flesh":
			for i in 4:
				_orb(s*(1.6+sin(i)*0.51),1.13+i*0.53,1.22,1.03,1.19,1.28,"878239" if kind=="plague" else "8b4034")
	if kind=="crawler":
		for s in [-1,1]:
			_tube(Vector3(s*1.43,-0.61,1.93),Vector3(s*2.51,-2.51,3.33),0.55,0.46,INK)
			_tube(Vector3(s*2.51,-2.51,3.33),Vector3(s*1.04,-3.74,4.41),0.46,0.03,BONE)
	else:
		for i in 5:
			_tube(Vector3(i*0.88-2.15,2,-0.6),Vector3(i*0.94-2.26,-3.67+i*0.41,-2.87),0.39,0.07,"362a25")
