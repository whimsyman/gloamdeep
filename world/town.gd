extends "res://world/dungeon.gd"
## Lowtown's square stays familiar across chapters. The date of the expedition
## changes the shingles, upstairs lights, little gardens and market wares.
const G = preload("res://world/geometry.gd")
const T = preload("res://world/tiles.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TIMBER := Color("593a37")
const OAK := Color("ae7047")
const ROCK := Color("858398")
const SLATE := Color("3a425d")
const STEEL := Color("9a9fb2")
const BRASS := Color("e9ae50")
const SUN := Color("ffd47b")
const BLACK := Color("231d2c")
const PARCHMENT := Color("ffe6ab")
const SCARLET := Color("c43c39")
const SAGE := Color("379786")
const ROOFS := [Color("804141"), Color("455276"), Color("72455b"), Color("733039")]
const PLASTER := [Color("efa66a"), Color("e0c7a1"), Color("b89784"), Color("c4b7a1")]

func build(run_seed: int, depth: int) -> void:
	region = "Lowtown"
	_rng.seed = run_seed ^ (depth * 0x1d5af)
	spawn = Vector3(0,0,8)
	exit = Vector3(0,0,-10)
	rooms.assign([spawn, Vector3(-6,0,4), Vector3(-6,0,-2), Vector3(6,0,4),
		Vector3(6,0,-2), Vector3(-4,0,-8), Vector3(4,0,-8), exit])
	for x in range(-4,5):
		for z in range(-5,7):
			var c := Vector2i(x,z)
			cells[c] = true
			_room_at[c] = 0
	_build_collision()
	_counters()
	_sky()
	for x in [-1, 1]:
		var paving := G.new()
		for c: Vector2i in cells:
			if (c.x >= 0) == (x > 0):
				_pave(paving, c)
		_finish(paving)
		var n: Vector3 = -X * x
		_house(Vector3(x*9,0,4),n,6.0,"fruit" if x<0 else "herbs")
		_house(Vector3(x*9,0,-2),n,6.0,"forge" if x<0 else "books")
		_house(Vector3(x*9,0,-8),n,6.0,"homes")
		_house(Vector3(x*9,0,10),n,6.0,"homes")
		_house(Vector3(x*5.96,0,-11),Z,6.12,"stores" if x<0 else "inn")
		_house(Vector3(x*6,0,13),-Z,6.0,"homes")
	_house(Vector3(0,0,13),-Z,6.0,"homes")
	_gate()
	_festoons(1.17)
	_festoons(10.8)

func _counters() -> void:
	var solid := StaticBody3D.new()
	add_child(solid)
	for side in [-1,1]:
		for z in [-2,4]:
			var stand := CollisionShape3D.new()
			stand.shape = BoxShape3D.new()
			stand.shape.size = Vector3(1.39,2.52,4.82)
			stand.position = Vector3(side*8.31,1.26,z)
			solid.add_child(stand)
		var tower := CollisionShape3D.new()
		tower.shape = BoxShape3D.new()
		tower.shape.size = Vector3(2.44,4.6,0.62)
		tower.position = Vector3(side*2.91,2.3,-10.69)
		solid.add_child(tower)

func _finish(g: G) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = g.mesh()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)

func _sky() -> void:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type sky;
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1121,.1577,.1235));
	q += dot(q, q.yzx + 31.71);
	return fract((q.x+q.y)*q.z);
}
void sky() {
	vec3 v = normalize(floor(EYEDIR * 360.0) / 360.0);
	vec3 moon = normalize(vec3(-0.012,0.59,-1.0));
	float dist = distance(v, moon);
	float roll = smoothstep(0.03,0.71,v.y);
	vec3 night = mix(vec3(.297,.29,.434),vec3(.036,.056,.147),roll);
	float field = hash(floor(SKY_COORDS * vec2(750.0,375.0)));
	if (field > .995 && v.y>.15) night += vec3(.39,.47,.56)*(field-.995)*200.;
	night += vec3(.20,.31,.37)*exp(-dist*6.3);
	night += vec3(.19,.31,.34)*exp(-dist*11.);
	if (dist < .055) {
		float crater = hash(floor(v.xy*86.0));
		night = vec3(.81,.92,.98) * (crater < .23 ? .91 : 1.0);
	}
	float stripe = hash(floor(SKY_COORDS*vec2(18.0,116.0))) + hash(floor(SKY_COORDS*vec2(63.0,233.0))) * .4;
	if (stripe>.92 && v.y<.39) night = mix(night,vec3(.36,.34,.55),.28);
	COLOR = night;
}
"""
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("93a5e4")
	env.ambient_light_energy = 0.52
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 6
	env.fog_depth_end = 40
	env.fog_depth_curve = 1.66
	env.fog_density = 1
	env.fog_light_color = Color("41476b")
	env.fog_sky_affect = 0
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-0.77,0.55,0)
	moon.light_color = Color("9cb7ff")
	moon.light_energy = 0.48
	add_child(moon)

func _pave(g: G, c: Vector2i) -> void:
	var p := center(c)
	g.align(p)
	var street := absi(c.x)<=1 or c.y in [-1,2]
	var color := ROCK if street else Color("877e75")
	var value := _rng.randf_range(0.88,1.05)
	if absi(c.x)==4 or c.y in [-5,6]:
		value *= 0.64
	g.face(p, X*2, -Z*2, color*value, T.FLOOR if street else T.WALL)
	if absi(c.x)==1 and not c.y in [-1,2]:
		var x := signi(c.x)
		g.block(0.88*x,0.009,0,0.23,0.018,2,Color("b4a18e"))
		g.block(0.71*x,0.008,0,0.1,0.016,2,SLATE)
	if c.x == 0 and c.y in [-2,1,4]:
		g.face(p+Y*0.012, X*1.46,-Z*1.46,Color.WHITE,T.GLYPH,Vector2.ONE,0.1)
	if abs(c.x)==4:
		for i in 7:
			var h := _rng.randf_range(0.05,0.29)
			g.block(signi(c.x)*_rng.randf_range(0.4,0.84),h*0.5,_rng.randf_range(-0.9,0.9),0.11,h,0.07,Color("6b864d"))

func _house(p: Vector3, facing: Vector3, width: float, trade: String) -> void:
	var g := G.new()
	g.align(p,facing)
	var roof: Color = ROOFS[_rng.randi() % ROOFS.size()]
	var plaster: Color = PLASTER[_rng.randi() % PLASTER.size()]
	var high := trade in ["inn","books"] or (trade=="homes" and _rng.randf()<0.44)
	var h := 6.58 if high else 4.61
	var pitch := _rng.randf_range(2.03,3.33)
	g.block(0,1.53,-2.1,width,3.06,4.2,ROCK,T.WALL)
	g.block(0,(h+2.98)/2,-2.03,width,h-2.98,4.34,plaster)
	for y in [0.18,2.97,h]:
		g.block(0,y,0.07,width,0.23,0.37,TIMBER)
	for s in [-1,1]:
		g.block(s*(width*0.5-0.14),h/2,0.11,0.26,h,0.36,TIMBER)
		g.block(s*1.09,(h+2.9)/2,0.133,0.16,h-2.82,0.23,TIMBER)
		if high:
			_window(g,s*1.83,4.31,1.06,1.44)
			_window(g,s*1.83,5.99,1.06,0.77)
		else:
			_window(g,s*1.83,3.8,0.94,1.03)
	g.block(0,h+pitch*0.42,0.075,0.195,pitch*1.1,0.26,TIMBER)
	if high:
		g.block(0,5.3,0.132,width,0.17,0.24,TIMBER)
		g.face(g.world(0,4.11,0.17),g.right*1.23,Y*2.4,Color.WHITE,T.BANNER)
	elif trade in ["homes","stores"]:
		for side in [-1,1]:
			g.face(g.world(0,3.8,0.18),g.right*0.16, g.right*side*1.96+Y*1.46,TIMBER,T.WOOD)
	else:
		g.face(g.world(0,3.82,0.17),g.right*0.97,Y*0.97,Color.WHITE,T.GLYPH)
	for i in 12:
		var f := (i+0.5)/12.0
		var y := h+pitch*f
		g.block(0,y,-1.99,width*(1.02-f),pitch/12.0,4.09,plaster)
		for s in [-1,1]:
			g.block(s*(width*0.5+0.1)*(1.0-f),y,-1.92,width/12+0.13,pitch/12+0.088,5.03,roof*(1.0 if i%2 else 0.9),T.WOOD)
	g.block(0,h+pitch+0.08,-1.92,0.44,0.18,5.23,SLATE)
	g.block(1.68,h+0.83,-1.4,0.77,4.11,0.82,ROCK,T.WALL)
	g.block(1.68,h+2.82,-1.4,0.91,0.23,1,SLATE)
	if trade in ["forge","inn"]:
		_smoke(g.world(1.68,h+2.94,-1.4))
	match trade:
		"fruit","herbs","books":
			_stall(g,trade)
		"forge":
			_forge(g)
		_:
			_door(g)
			for side in [-1,1]:
				_window(g,side*1.84,1.64,1.18,1.34)
				_planter(g,side*1.84)
			_lantern(g,-0.91,2.09,0.38)
			if trade == "inn":
				_sign(g,"inn")
	_finish(g)

func _window(g: G, x: float, y: float, w: float, h: float) -> void:
	var glow := _rng.randf_range(0.69,1.06) if _rng.randf()>0.26 else 0.052
	g.block(x,y,0.208,w+0.18,h+0.18,0.17,TIMBER)
	g.face(g.world(x,y,0.304),g.right*w,Y*h,SUN,T.BLOCK,Vector2.ONE,glow,0.85)
	g.block(x,y,0.321,0.089,h,0.055,TIMBER)
	g.block(x,y+0.09,0.324,w,0.077,0.059,TIMBER)
	g.block(x,y-h*0.5-0.13,0.252,w+0.39,0.13,0.31,OAK)

func _door(g: G) -> void:
	g.block(0,1.27,0.081,1.68,2.55,0.16,TIMBER)
	g.block(0,1.16,0.191,1.33,2.32,0.079,OAK,T.WOOD)
	for y in [0.24,1.96]:
		g.block(0,y,0.26,1.35,0.13,0.07,SLATE)
	g.block(-0.43,1.03,0.26,0.14,0.14,0.18,BRASS)

func _planter(g: G, x: float) -> void:
	g.block(x,0.4,0.25,1.26,0.74,0.46,TIMBER,T.WOOD)
	g.block(x,0.73,0.27,1.39,0.14,0.57,OAK)
	for i in 7:
		var a := x+0.16*(i-3)
		var h := _rng.randf_range(0.22,0.53)
		g.block(a,0.76+0.5*h,0.31,0.13,h,0.19,Color("638345"))
		g.block(a,0.76+h,0.31,0.14,0.16,0.14,SCARLET if i%2 else SUN)

func _stall(g: G, trade: String) -> void:
	var cloth := SCARLET if trade=="fruit" else SAGE if trade=="herbs" else Color("5969af")
	g.block(0,1.42,0.11,4.63,2.62,0.24,TIMBER,T.WOOD)
	for side in [-1,1]:
		g.block(2.24*side,1.29,1.37,0.14,2.58,0.14,OAK)
		g.block(2.24*side,2.62,1.37,0.24,0.24,0.24,BRASS)
	for i in 9:
		var x := (i-4)*0.56
		var col := cloth if i%2==0 else PARCHMENT
		for step in 5:
			g.block(x,2.98-step*0.113,0.21+step*0.36,0.56,0.16,0.39,col)
		g.block(x,2.43,1.77,0.55,0.29,0.12,col)
		g.block(x,2.27,1.77,0.38,0.13,0.12,col)
	g.block(0,0.52,0.62,4.61,1.04,1.24,OAK,T.WOOD)
	g.block(0,1.01,0.66,4.83,0.16,1.35,TIMBER)
	for j in 2:
		var y := 1.14+j*0.59
		if j==1:
			g.block(0,y-0.06,0.38,4.51,0.098,0.77,OAK)
		for i in range(-7,8):
			var x := i*0.274
			var z := 0.91 if j==0 else 0.55
			var h := _rng.randf_range(0.23,0.46)
			var tint: Color = [SCARLET,SUN,SAGE,Color("ac6fb1")][_rng.randi() % 4]
			if trade == "books":
				g.block(x,y+0.5*h,z,0.233,h,0.31,tint*0.81)
				g.block(x,y+0.11,z+0.16,0.18,0.043,0.034,BRASS)
			elif trade == "herbs":
				var vial := 0.57*h + 0.051
				g.block(x,y+vial*0.5,z,0.168,vial,0.162,tint,T.PLAIN,0.37)
				g.block(x,y+vial+0.033,z,0.104,0.09,0.11,PARCHMENT)
				g.block(x,y+vial+0.093,z,0.086,0.067,0.091,BRASS)
			else:
				g.block(x,y+0.113,z,0.226,0.226,0.23,tint)
				g.block(x,y+0.258,z,0.083,0.078,0.089,SAGE)
	_lantern(g,-1.94,1.87,1.5)
	_sign(g, trade)

func _forge(g: G) -> void:
	g.block(0,1.48,0.44,4.34,2.73,0.89,SLATE,T.WALL)
	g.block(0,1.24,0.95,3.46,1.57,0.15,BLACK)
	g.block(0,0.43,0.99,3.85,0.36,0.42,STEEL)
	for i in range(-5,6):
		var h := _rng.randf_range(0.43,1.03)
		g.block(i*0.27,0.62+h*0.5,1.11,0.251,h,0.12,Color("fe5522"),T.PLAIN,1.66)
		g.block(i*0.27,0.62+h*0.24,1.21,0.267,h*0.47,0.16,SUN,T.PLAIN,1.5)
	for i in range(-3,4):
		g.block(i*0.48,1.19,1.27,0.093,1.83,0.12,BLACK)
	g.block(0,2.17,0.97,3.91,0.33,0.47,ROCK)
	g.block(-1.96,0.41,1.27,0.53,0.82,0.55,TIMBER)
	g.block(-1.96,0.91,1.27,1.06,0.31,0.77,BLACK)
	_light(g.world(0,1.29,1.89),Color("ff7131"),3.7,6.4)
	_sign(g,"forge")

func _sign(g: G, trade: String) -> void:
	var x := 1.86
	g.block(x,3.19,1.07,0.14,0.14,2.61,TIMBER)
	g.block(x,3.13,2.12,0.11,0.43,0.11,BRASS)
	g.block(x,2.77,2.12,1.04,0.94,0.12,BRASS)
	g.block(x,2.77,2.19,0.94,0.84,0.08,TIMBER)
	match trade:
		"herbs":
			g.block(x,2.77,2.24,0.19,0.64,0.06,SAGE,T.PLAIN,1.02)
			g.block(x,2.77,2.24,0.61,0.19,0.07,SAGE,T.PLAIN,1.02)
		"books":
			for s in [-1,1]:
				g.block(x+s*0.184,2.77,2.24,0.31,0.48,0.065,PARCHMENT,T.PLAIN,0.61)
		"forge":
			g.block(x,2.71,2.24,0.12,0.52,0.06,OAK,T.PLAIN,0.91)
			g.block(x,2.97,2.24,0.59,0.22,0.07,STEEL,T.PLAIN,0.87)
		"inn":
			g.block(x,2.69,2.24,0.76,0.19,0.06,BRASS,T.PLAIN,0.93)
			g.block(x-0.33,2.77,2.24,0.11,0.49,0.07,BRASS,T.PLAIN,0.93)
			g.block(x-0.16,2.83,2.24,0.21,0.12,0.08,PARCHMENT,T.PLAIN,0.91)
		_:
			g.block(x,2.75,2.24,0.52,0.42,0.06,BRASS,T.PLAIN,0.88)
			g.block(x,3.01,2.24,0.28,0.14,0.06,BRASS,T.PLAIN,0.95)
			g.block(x,2.91,2.28,0.45,0.07,0.04,TIMBER)
			g.block(x,2.72,2.29,0.13,0.21,0.04,SUN,T.PLAIN,0.52)

func _gate() -> void:
	var g := G.new()
	g.align(Vector3(0,0,-11),Z)
	g.block(0,2.63,-1.3,5.83,5.26,2.6,ROCK,T.WALL)
	g.block(0,1.77,0.11,3.83,3.54,0.22,BLACK)
	for i in range(-5,6):
		g.block(i*0.33,1.91,0.237,0.102,3.82,0.071,SLATE)
	for i in 3:
		g.block(0,0.78+i*1.12,0.26,3.91,0.13,0.13,SLATE)
	for s in [-1,1]:
		var x: float = s*2.91
		g.block(x,3.87,-1.13,2.42,7.74,3.4,ROCK,T.WALL)
		for j in [0.22,4.33,7.31]:
			g.block(x,j,-1.08,2.66,0.37,3.68,STEEL)
		g.face(g.world(x,3.27,0.62),g.right*1.03,Y*2.81,Color.WHITE,T.BANNER,Vector2.ONE,0.24)
		for j in 7:
			var w := 3.15-j*0.422
			g.block(x,7.76+j*0.37,-1.08,w,0.41,w+0.39,SLATE,T.WOOD)
		g.block(x,10.64,-1.08,0.14,1.23,0.14,OAK)
		g.block(x+0.54,11.01,-1.08,1.12,0.62,0.08,SCARLET)
		g.block(x+1.21,10.99,-1.08,0.31,0.32,0.08,BRASS)
		g.block(x,5.82,0.59,0.44,1.25,0.09,SUN,T.PLAIN,0.91)
		for j in 4:
			g.block(s*(1.76-j*0.31),3.37+j*0.31,0.41,0.74,0.32,0.41,STEEL)
		_lantern(g,s*1.89,2.13,1.01)
	g.block(0,4.67,0.35,1.13,0.61,0.71,STEEL)
	g.face(g.world(0,4.84,0.74),g.right*1.12,Y*1.12,Color.WHITE,T.GLYPH,Vector2.ONE,0.65)
	_light(g.world(0,3.5,1.92),Color("57d9ff"),1.95,5.9)
	_finish(g)

func _festoons(z: float) -> void:
	var g := G.new()
	g.align(Vector3(0,0,z))
	for i in range(-24,25):
		var x := i*0.37
		var y := 4.91+pow(x/8.81,2.0)*1.71
		g.block(x,y,0,0.38,0.064,0.047,TIMBER)
		if i%6==0 and i!=0:
			_lantern(g,x,y-0.37,0)
		elif i%2==0 and i!=0:
			var cloth := SCARLET if i%4==0 else PARCHMENT
			for j in 4:
				g.block(x,y-0.07-j*0.124,0,0.49-j*0.116,0.132,0.035,cloth,T.BLOCK,0.19)
	_light(g.world(0,3.36,0),Color("ffb765"),1.91,8.62)
	_finish(g)

func _lantern(g: G, x: float, y: float, z: float) -> void:
	g.block(x,y,z,0.349,0.43,0.343,SUN,T.PLAIN,1.24)
	for side in [-1,1]:
		g.block(x,y+side*0.26,z,0.431,0.098,0.43,BLACK)
		g.block(x+side*0.152,y,z,0.043,0.451,0.37,BRASS)
	g.block(x,y+0.354,z,0.051,0.19,0.053,BLACK)
	if z>0:
		_light(g.world(x,y,z+0.46),Color("ffac54"),2.84,7.33)

func _light(p: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_energy = energy
	lamp.light_color = tint
	lamp.omni_range = reach
	add_child(lamp)

func _smoke(p: Vector3) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var smoke := CPUParticles3D.new()
	smoke.mesh = BoxMesh.new()
	smoke.mesh.size = Vector3(0.36,0.29,0.34)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	smoke.mesh.material = mat
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.colors = [Color(0.57,0.53,0.55,0.43),Color(0.2,0.24,0.34,0)]
	smoke.amount = 31
	smoke.lifetime = 5.17
	smoke.preprocess = 4.1
	smoke.direction = Vector3.UP
	smoke.gravity = Vector3(0.4,0.084,0.0)
	smoke.initial_velocity_min = 0.89
	smoke.initial_velocity_max = 1.12
	smoke.spread = 13
	smoke.position = p
	add_child(smoke)
