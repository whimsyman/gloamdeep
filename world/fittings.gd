extends Node3D
## Stateful furnishings. Local +Z points toward the player-facing side.
const G = preload("res://world/geometry.gd")
const T = preload("res://world/tiles.gd")
const Models = preload("res://models/models.gd")
const Relics = preload("res://world/relics.gd")
const HINGE := 0.946
const OPEN_TIME := 0.57
const IRON := Color("464051")
const BLACK := Color("211f29")
const BRASS := Color("c79050")
const ASH := Color("91818d")
const OAK := Color("975736")
const WALNUT := Color("523032")
const LINEN := Color("edd7b5")
const RED := Color("972a3a")
const TEAL := Color("55f3e5")
const STEEL := Color("a9b4c3")
const AMBER := Color("ff9745")
const GLASS := [Color("99364b"),Color("458762"),Color("618ab1"),Color("9e799a"),Color("e98636")]
const Y := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT

var _models := Models.new()
var _parts := []
var _halo: QuadMesh
var _t := 0.0
var _initial := true

func install(level) -> void:
	_halo = QuadMesh.new()
	_halo.size = Vector2.ONE * 1.99
	_halo.material = T.glow().duplicate()
	_halo.material.set_shader_parameter("tint",AMBER)
	for f in level.features:
		if f.kind=="arch":
			_parts.append(null)
			continue
		var holder := Node3D.new()
		holder.position = f.base
		holder.rotation.y = f.yaw
		add_child(holder)
		var part := {"node":holder,"hp":f.hp,"lamp":null,"torch":null,"body":null,"slide":0.0,"wobble":0.0}
		if f.has("block"):
			var body := StaticBody3D.new()
			body.position = f.base+Y*(f.size.y*0.5)
			body.rotation.y = f.yaw
			add_child(body)
			var collision := CollisionShape3D.new()
			collision.shape = BoxShape3D.new()
			collision.shape.size = f.size
			body.add_child(collision)
			part.body = body
			var g := G.new()
			match f.kind:
				"door": _door(g)
				"book","wall","stone","sconce","skull","chain": _secret(g,f.kind)
				"table": _table(g,f.theme)
				"chair","bench": _chair(g,f.kind=="bench",f.theme=="throne")
				"armor_stand": _armor(g)
				"urn": _urn(g)
				"shelf": _shelf(g,f.theme)
			var model := MeshInstance3D.new()
			model.mesh = g.mesh()
			if f.kind=="door":
				# The leaf is offset from a fixed iron pivot on its left jamb.
				holder.position-=holder.basis.x*HINGE
				model.position.x=HINGE
			holder.add_child(model)
		if f.kind in ["torch","sconce"]:
			var torch := _models.make("torch")
			holder.add_child(torch)
			if f.kind=="sconce":
				torch.position.z = 0.21
			part.torch = torch
			var light := OmniLight3D.new()
			light.position = torch.position+Vector3(0,1.62,0.57)
			light.light_color = AMBER
			var variation := absf(sin(f.base.x*1.217+f.base.z*3.14))
			light.omni_range = 4.8+variation*1.56
			light.light_color=AMBER.lerp(Color("ff6426"),variation*.33)
			part.power = 2.36+variation*.97
			light.light_energy = part.power
			holder.add_child(light)
			part.lamp = light
			var glow := MeshInstance3D.new()
			glow.mesh = _halo
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			light.add_child(glow)
		_parts.append(part)

func apply(level, states: Array, dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	_t += dt
	for i in _parts.size():
		var f: Dictionary = level.features[i]
		if f.kind=="arch": continue
		var part: Dictionary = _parts[i]
		var root: Node3D = part.node
		var hp: int = states[i] if states.size()>i else f.hp
		if hp!=part.hp:
			if (hp<=0)!=(part.hp<=0):
				level._set_block(i,hp>0)
				if part.body:
					part.body.collision_layer = 1 if hp>0 else 0
				if hp>0:
					part.slide=0.0
					root.rotation.y=f.yaw
					root.position.y=f.base.y
				elif f.kind=="door":
					part.slide = 0.0 if _initial else OPEN_TIME
				elif f.kind in ["book","stone","sconce","chain","skull"]:
					part.slide = 0.0 if _initial else 0.52
				elif hp<=0 and not _initial and not part.torch:
					_fragments(f)
			elif hp>0:
				part.wobble = 0.21
			part.hp = hp
		if hp<=0:
			if f.kind=="door":
				part.slide=maxf(0.0,part.slide-dt)
				var amount: float=1.0-part.slide/OPEN_TIME
				root.visible=eye.distance_squared_to(f.base)<950
				root.rotation.y=f.yaw-PI*.5*smoothstep(0.0,1.0,amount)
			elif part.slide>0:
				part.slide = maxf(0.0,part.slide-dt)
				root.position.y = f.base.y - 3.46*(1.0-part.slide/0.52)
			else:
				root.visible = false
			continue
		root.visible = eye.distance_squared_to(f.base)<950
		if not root.visible:
			continue
		if part.wobble>0.0:
			part.wobble = maxf(0.0,part.wobble-dt)
			root.rotation.z = 0.18*part.wobble*sin(74.0*part.wobble)
		if part.torch:
			var phase := _t*9.83+i*3.17
			part.lamp.visible = eye.distance_squared_to(f.base)<400
			if part.lamp.visible:
				_models.animate(part.torch,_t+i,0,0,0)
				part.lamp.light_energy = part.power+0.22*sin(phase)+0.14*sin(phase*2.13)
	_initial = false

func _fragments(f: Dictionary) -> void:
	var stone: bool = f.kind in ["wall","urn","armor_stand"]
	var debris := Node3D.new()
	debris.position = f.base
	add_child(debris)
	var tween := debris.create_tween().set_parallel()
	for i in 9:
		var chunk := MeshInstance3D.new()
		var piece := BoxMesh.new()
		piece.size = Vector3(0.08+0.02*(i%5),0.13 if stone else 0.33,0.09)
		piece.material = StandardMaterial3D.new()
		piece.material.albedo_color = ASH if stone else OAK
		chunk.mesh = piece
		debris.add_child(chunk)
		chunk.position.y = 0.3+0.13*i
		tween.tween_property(chunk,"position",Vector3(sin(i*4.81),-0.1,cos(i*4.81)),0.38)
		tween.tween_property(chunk,"rotation",Vector3(i*1.3,i*0.82,i),0.38)
	tween.chain().tween_callback(debris.queue_free)

func _door(g: G) -> void:
	for j in 8:
		g.block(j*0.249-0.8715,1.37,0,0.244,2.74,0.164,OAK*(0.83+0.13*(j%2)),T.WOOD)
	for y in [0.28,1.11,2.19,2.62]:
		g.block(0,y,0,1.988,0.139,0.203,IRON)
		g.block(-HINGE,y,0,0.11,0.214,0.26,BLACK)
		g.block(-HINGE,y+0.086,0,0.13,0.039,0.277,BRASS)
		for s in [-1,1]:
			g.block(s*0.78,y,0,0.062,0.064,0.238,BRASS)
	g.block(0,2.81,0,1.25,0.23,0.2,WALNUT)
	g.block(0,2.97,0,0.79,0.17,0.18,IRON)
	g.block(0.59,1.23,0,0.22,0.36,0.24,BLACK)
	g.block(0.59,1.23,0,0.146,0.15,0.39,BRASS)
	for side in [-1,1]:
		g.face(Vector3(0,1.69,side*0.092),X*side*0.68,Y*0.68,Color.WHITE,T.GLYPH,Vector2.ONE,0.14)

func _secret(g: G, kind: String) -> void:
	g.block(0,1.6,0,2,3.2,0.265,ASH,T.WALL)
	g.block(0,0.15,0.067,2,0.3,0.24,ASH*0.73)
	match kind:
		"chain":
			g.block(0,2.83,0.16,0.51,0.32,0.26,IRON)
			g.block(0,2.83,0.31,0.22,0.21,0.11,BRASS)
			Relics.chain(g,0,0.29,2.76,7)
			for s in [-1,1]:
				g.block(s*.12,1.46,.29,.044,.25,.082,BRASS)
				g.block(0,1.46+s*.113,.29,.224,.05,.082,BRASS)
			g.block(0,1.34,.30,.076,.073,.09,TEAL,T.PLAIN,.51)
		"skull":
			var bone:=Color("c6b394")
			g.block(0,1.62,.155,.77,.85,.119,BLACK)
			g.block(0,1.67,.267,.46,.37,.22,bone)
			g.block(0,1.86,.254,.361,.097,.193,bone)
			g.block(0,1.425,.24,.333,.182,.202,bone*.82)
			g.block(0,1.557,.382,.072,.083,.028,BLACK)
			for s in [-1,1]:
				g.block(.126*s,1.657,.382,.113,.123,.038,BLACK)
				g.block(.126*s,1.657,.402,.042,.042,.013,TEAL,T.PLAIN,.63)
			for j in 5:
				g.block(.060*j-.12,1.481,.361,.049,.101,.054,bone)
		"book":
			_shelf(g,"archives")
			g.block(-0.215,1.62,0.397,0.192,0.36,0.29,RED)
			g.block(-0.215,1.63,0.551,0.083,0.096,0.031,BRASS,T.PLAIN,0.62)
		"stone":
			g.block(0,1.58,0.14,0.85,0.42,0.19,STEEL)
			g.face(Vector3(0,1.58,0.239),X*0.31,Y*0.31,Color.WHITE,T.GLYPH,Vector2.ONE,0.33)
		"sconce":
			g.block(0,1.21,0.17,0.43,0.62,0.12,BRASS)
			g.block(0,1.12,0.22,0.12,0.23,0.08,TEAL,T.PLAIN,0.63)
		"wall":
			var x := 0.06
			for j in 17:
				x += 0.089 if j%5<2 else -0.077
				g.block(x,0.52+j*0.138,0.14,0.113,0.156,0.03,BLACK)
				if j%4==1:
					g.block(x+0.1,0.52+j*0.138,0.145,0.18,0.031,0.049,BRASS,T.PLAIN,0.44)

func _table(g: G, theme: String) -> void:
	g.block(0,0.82,0,1.92,0.135,1.12,OAK,T.WOOD)
	for s in [-1,1]:
		for t in [-1,1]:
			g.block(0.79*s,0.38,0.4*t,0.145,0.76,0.15,WALNUT)
			g.block(0.79*s,0.14,0.4*t,0.164,0.12,0.17,BRASS)
		g.block(0.79*s,0.26,0,0.126,0.11,0.82,OAK)
	if theme=="banquet":
		g.block(0,0.9,0,0.58,0.04,1.17,RED)
		g.block(0,0.69,0.585,0.58,0.45,0.046,RED)
		g.block(0,0.49,0.59,0.58,0.038,0.063,BRASS)
		g.block(0,0.968,0,0.47,0.079,0.41,STEEL)
		g.block(0,1.061,0,0.39,0.154,0.26,Color("99432a"))
		for s in [-1,1]:
			g.block(s*0.59,0.93,0.29,0.32,0.052,0.27,LINEN)
			g.block(s*0.58,0.985,-0.27,0.048,0.21,0.048,BRASS)
			g.block(s*0.58,1.1,-0.27,0.15,0.13,0.15,BRASS)
			g.block(s*0.58,1.169,-0.27,0.113,0.011,0.113,RED)
	else:
		g.block(-0.17,0.911,0,0.78,0.047,0.74,LINEN)
		for j in 4:
			g.block(-0.19,0.939,j*0.109-0.17,0.43,0.01,0.028,WALNUT)
		for j in 3:
			g.block(0.56+j*0.09,0.97+0.091*j,0,0.37,0.091,0.46,GLASS[j])

func _chair(g: G, bench: bool, regal: bool) -> void:
	var w := 1.61 if bench else 0.64
	for s in [-1,1]:
		for t in [-1,1]:
			g.block(s*w*0.39,0.23,t*0.21,0.088,0.46,0.092,WALNUT)
	g.block(0,0.46,0,w,0.14,0.61,OAK,T.WOOD)
	if not bench:
		g.block(0,0.84,-0.26,0.62,0.75,0.112,WALNUT,T.WOOD)
		g.block(0,0.89,-0.19,0.46,0.56,0.056,RED)
		for s in [-1,1]:
			g.block(s*0.28,1.03,-0.25,0.072,0.99 if regal else 0.64,0.15,BRASS)
		if regal:
			g.block(0,1.29,-0.26,0.61,0.24,0.15,BRASS)

func _armor(g: G) -> void:
	g.block(0,0.064,0,0.78,0.13,0.62,IRON)
	g.block(0,0.79,0,0.14,1.57,0.14,OAK)
	g.block(0,1.11,0,0.62,0.62,0.39,IRON)
	g.block(0,1.22,0,0.66,0.33,0.45,STEEL)
	g.block(0,0.89,0,0.68,0.09,0.42,BRASS)
	g.block(0,1.62,0,0.433,0.36,0.439,STEEL)
	g.block(0,1.61,0.231,0.37,0.075,0.047,BLACK)
	g.block(0,1.64,0.244,0.069,0.24,0.045,BRASS)
	g.block(0,1.82,0,0.102,0.17,0.41,RED)
	for side in [-1,1]:
		g.block(side*0.34,1.37,0,0.26,0.23,0.43,BRASS)
		g.block(side*0.39,1.14,0,0.133,0.38,0.25,IRON)
		g.block(side*0.18,0.66,0,0.28,0.39,0.39,RED)

func _shelf(g: G, theme: String) -> void:
	g.block(0,1.17,-0.177,1.64,2.27,0.21,WALNUT,T.WOOD)
	for s in [-1,1]:
		g.block(s*0.785,1.14,0,0.102,2.28,0.654,OAK)
	for j in 5:
		var h := j*0.43+0.2
		g.block(0,h,0,1.61,0.083,0.65,OAK)
		for i in 8:
			var col: Color = GLASS[(j*3+i)%GLASS.size()]
			var x := i*0.177-0.62
			if theme in ["nursery","apothecary"]:
				g.block(x,h+0.136,0.073,0.126,0.19,0.16,col,T.BLOCK,0.35)
				g.block(x,h+0.271,0.073,0.078,0.096,0.091,LINEN)
			else:
				g.block(x,h+0.19,0.073,0.156,0.28+0.04*(i%3),0.403,col)
				g.block(x,h+0.11,0.284,0.147,0.03,0.021,BRASS)
	g.block(0,2.24,0,1.691,0.11,0.7,OAK)

func _urn(g: G) -> void:
	g.block(0,0.16,0,0.41,0.32,0.41,ASH)
	g.block(0,0.44,0,0.69,0.46,0.69,Color("ac6947"))
	g.block(0,0.62,0,0.72,0.09,0.72,BRASS)
	g.block(0,0.74,0,0.43,0.18,0.43,Color("ac6947"))
	g.block(0,0.86,0,0.59,0.09,0.59,BRASS)
	g.block(0,0.91,0,0.31,0.047,0.31,BLACK)
