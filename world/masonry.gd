extends Node3D
## Each biome keeps its own palette, floor treatment, architecture and lights.
## Columns: wall, floor, shadow, mist, accent, ambient light.
const PALETTE := {
	"Crypts": ["8f92aa", "858393", "232538", "193248", "48f5ec", "91a4d4"],
	"Flooded Cistern": ["72969f", "598796", "192c46", "19415a", "4cfdec", "579bd3"],
	"Drowned Mire": ["77885e", "657951", "1f3732", "264837", "b5ef44", "92b387"],
	"Fungal Caverns": ["81608d", "6b6484", "322045", "492a61", "f35dff", "ba90cd"],
	"Hollow Mines": ["9d806a", "96755a", "261d2b", "392c2f", "5addf3", "a68c94"],
	"Frozen Halls": ["96b9cf", "86aabf", "234368", "336487", "6fd9ff", "92bce7"],
	"Sand Labyrinth": ["c99c72", "c69964", "38243f", "5d3d42", "7197ff", "d29d96"],
	"Clockwork Forge": ["936f62", "857670", "332637", "602721", "fca033", "db9c8f"],
	"Burning Deep": ["715366", "715562", "351627", "5c1612", "ff6030", "cb7b7e"],
}
const Geometry = preload("res://world/geometry.gd")
const Relics = preload("res://world/relics.gd")
const Tiles = preload("res://world/tiles.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const IRON := Color("464051")
const BRASS := Color("cca25f")
const OAK := Color("855032")
const COAL := Color("302632")
const AMBER := Color("ff9745")
const TEAL_GLASS := Color("65e4d9")
const CARPET_LIFT := 0.016

var _rng := RandomNumberGenerator.new()
var _wall: Color
var _floor: Color
var _shadow: Color
var _accent: Color
var _name: String
var _cave: bool
var _mine: bool
var _wet: bool
var _hell: bool
var _lights: Array[OmniLight3D] = []
var _active: Array[OmniLight3D] = []
var _halos := {}
var _motes: CPUParticles3D
var _refresh := 0.0
var _time := 0.0
var _level
var _busy := {}
var _water: Geometry
var _env: Environment
var _mist: Color
var _air: Color
var _underwater := false
var _horizon := 25.0

func build(level, chamber: Dictionary, art_seed: int, _depth: int) -> void:
	_rng.seed = art_seed
	_level = level
	for f in level.features:
		if f.has("block"):
			_busy[f.block] = true
	_name = level.region
	_cave = _name in ["Drowned Mire", "Fungal Caverns"]
	_mine = _name in ["Hollow Mines", "Clockwork Forge"]
	_wet = _cave or _name == "Flooded Cistern"
	_hell = _name == "Burning Deep"
	if not level.liquids.is_empty(): _water=Geometry.new()
	var palette: Array = PALETTE[_name]
	_wall = Color(palette[0])
	_floor = Color(palette[1])
	_shadow = Color(palette[2])
	_accent = Color(palette[4])
	_atmosphere(Color(palette[3]), Color(palette[5]))
	if DisplayServer.get_name() != "headless":
		_drift()
	var chunks := {}
	for c: Vector2i in level.cells:
		var key := Vector2i(floori(c.x / 4.0), floori(c.y / 4.0))
		if not chunks.has(key):
			chunks[key] = Geometry.new()
		var g: Geometry = chunks[key]
		var p: Vector3 = level.center(c)
		var id: int = chamber.get(c, -1)
		var high := id >= 0
		var slope: Vector3 = level.ramps.get(c,Vector3.ZERO)
		var rise := slope.length()
		var base := p - Y*rise
		var top: float=level.ceiling_y(c)
		var h := top-base.y
		var nave := c.x == 0 and c.y <= 1 and c.y >= -8
		var mask := 0
		for i in 4:
			if not level.cells.has(c + [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][i]):
				mask |= 1 << i
		_tile(g, p, h, nave, id, mask, slope, c)
		if high and c not in level.wing and c not in level.diving_pool:
			_dress(g,c,p,h,id,nave and _name=="Crypts")
		if c in level.diving_pool and p in level.dive_loot:
			_lamp(p+Y*1.55,Color("3bcadc"),3.32,6.44,0.78)
		if not level.belfry.is_empty() and (id==level.belfry.id or p==level.belfry.gate):
			_choir(g,p,h)
		if not level.wing.is_empty() and p==level.wing_end:
			g.align(p)
			g.face(p+Y*0.014,X*1.88,-Z*1.88,Color.WHITE,Tiles.GLYPH,Vector2.ONE,0.76)
			_lamp(p+Y*2.33,_accent,2.8,6.8,0.76)
		if _name == "Crypts" and c == Vector2i(-2,-1):
			g.align(Vector3(-3.47,0,-2.4))
			Relics.bell(g)
		for d: Vector2i in level.DIRS:
			var n := c + d
			var dir := Vector3(d.x, 0.0, d.y)
			g.align(base + dir, -dir)
			if not level.cells.has(n):
				_edge(g, h, id, c, d)
			else:
				if c in level.diving_pool and n in level.diving_pool:
					# The entire swimming chamber shares a single high vault.
					continue
				# Close both sides of a lintel, even beside an uphill ramp.
				var opening: float=level.ceiling_y(n)
				if high!=chamber.has(n):
					opening=level.center(c if high else n).y+3.2
				var gap:=top-opening
				if gap>.0001:
					g.face(g.world(0,h-gap*.5,0),g.right*2,Y*gap,_wall*.83,Tiles.WALL,Vector2(1,gap/2),0,1,.58)
				if high and not chamber.has(n) and not level._panels.has(n):
					_arch(g, id, c, d)
					if not level.belfry.is_empty() and p==level.belfry.gate and n in level.belfry.tiles:
						_sanctuary_gate(g)
					if p==level.wing_start and level.wing.has(n):
						_sanctuary_gate(g)
					if n in level.diving_pool:
						_lamp(g.world(0,2.7,0.45),Color("5cc8cd"),2.0,5.5,0.79)
						for s in [-1,1]:
							g.block(s*.9,1.52,.26,.121,.37,.086,TEAL_GLASS,Tiles.PLAIN,.78)
		if c == Vector2i(0, -5):
			_lamp(p + Y * 2.3, _accent, 2.28, 6.7, 0.0)
	for chunk: Geometry in chunks.values():
		var piece := MeshInstance3D.new()
		piece.mesh = chunk.mesh()
		piece.visibility_range_end = 32.0
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	if _water and not _water._verts.is_empty():
		var pool := MeshInstance3D.new()
		pool.mesh=_water.mesh()
		pool.material_override=ShaderMaterial.new()
		pool.material_override.shader=preload("res://world/water.gdshader")
		pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
	_water = null
	_level = null

func _atmosphere(mist: Color, ambient: Color) -> void:
	var env := Environment.new()
	_env=env
	_mist=mist.darkened(.27 if _wet else .36)
	_air=ambient
	_horizon=20.0 if _wet else (21.5 if _hell else 24.5)
	env.background_mode = Environment.BG_COLOR
	env.background_color = _mist
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = .27 if _wet else (.23 if _hell or _mine else .255)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 1.0
	env.fog_depth_end = _horizon
	env.fog_depth_curve = 1.27
	env.fog_density = 1.0
	env.fog_light_color = _mist
	env.fog_light_energy = 0.74
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

func _drift() -> void:
	# A single local emitter follows the camera. Individual flakes and sparks
	# remain in world space as the player moves or turns.
	var ice := _name == "Frozen Halls"
	var fleck := QuadMesh.new()
	fleck.size = Vector2(0.014, 0.037) if _hell else Vector2.ONE * (0.025 if ice or _cave else 0.014)
	var tint := _accent if _hell or _cave or ice else Color("d9c59e")
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.vertex_color_use_as_albedo = true
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust.billboard_keep_scale = true
	fleck.material = dust
	_motes = CPUParticles3D.new()
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.mesh = fleck
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(6.5, 0.4 if _hell or ice else 1.6, 6.5)
	_motes.direction = Vector3.DOWN if ice else Vector3.UP
	_motes.amount = 146 if _hell or _cave or ice else 78
	_motes.lifetime = 4.9
	_motes.preprocess = 4.6
	_motes.gravity = Vector3.ZERO
	_motes.spread = 21 if _hell or ice else 88
	_motes.initial_velocity_min = 0.48 if _hell or ice else 0.075
	_motes.initial_velocity_max = 1.12 if _hell or ice else 0.23
	_motes.scale_amount_min = 0.45
	_motes.scale_amount_max = 1.22
	_motes.color_ramp = Gradient.new()
	_motes.color_ramp.offsets = [0.0,0.28,0.64,1.0]
	_motes.color_ramp.colors = [Color(tint,0), Color(tint,0.81 if _hell or _cave or ice else 0.41), Color(tint,0.37), Color(tint,0)]
	_motes.position.y = 3.97 if ice else 0.32 if _hell else 1.79
	add_child(_motes)

func _dress(g: Geometry,c: Vector2i,p: Vector3,h: float,id: int,nave_carpet: bool) -> void:
	if id<=0: return
	var theme: String=_level.floor_plan[id]
	var local: Vector2i=c-_level.hall_centers[id]
	var formal:=theme in ["throne","chapel","sanctum","reliquary","observatory"]
	var timber:=theme in ["workshop","foundry","library","archives","barracks","scriptorium","banquet"]
	g.align(p)
	if timber and local.y%2==0:
		g.block(0,h-.147,0,2,.29,.3,OAK,Tiles.WOOD)
		g.block(0,h-.153,0,.146,.321,.322,IRON)
	if formal and (local.x==0 or local.y==0):
		g.block(0,h-.106,0,2,.214,2,_wall*.81)
		for side in [-1,1]:
			g.block(side*.81,h-.215,0,.065,.081,2,BRASS)
	if c not in _level.liquids:
		if not nave_carpet and theme in ["throne","banquet","chapel"] and local.x==0:
			g.face(p+Y*CARPET_LIFT,X*1.49,-Z*2,Color.WHITE,Tiles.CARPET)
		if (formal or c in _level.vaults) and local==Vector2i.ZERO:
			g.face(p+Y*.024,X*1.86,-Z*1.86,Color.WHITE,Tiles.GLYPH,Vector2.ONE,.33)
	if local!=Vector2i.ZERO: return
	if formal or theme in ["banquet","library","treasury","scriptorium"]:
		# A vaulted chamber's chandelier casts a warm or votive light.
		var height:=h-1.12
		var tint:=_accent if formal else Color("ffb15d")
		Relics.chain(g,0,0,h,6)
		g.block(0,height,0,1.42,.085,.14,IRON)
		g.block(0,height,0,.14,.085,1.42,IRON)
		for i in 4:
			var dir:=Vector3.RIGHT.rotated(Y,i*PI*.5)
			g.align(p+dir*.65)
			g.block(0,height+.04,0,.215,.109,.215,BRASS)
			g.block(0,height+.196,0,.08,.23,.08,Color("d5c8a2"))
			g.block(0,height+.382,0,.074,.159,.074,tint,Tiles.PLAIN,1.65)
		_lamp(p+Y*(height-.21),tint,2.35 if formal else 2.83,6.62,.95)
	elif theme in ["bath","grove","nursery","apothecary"]:
		for side in [-1,1]:
			var x: float=side*.43
			g.block(x,h-.59,0,.066,1.18,.066,Color("484a39"))
			g.block(x,h-1.19,0,.24,.38,.24,_accent,Tiles.BLOCK,.52)
			g.block(x,h-1.46,0,.132,.16,.132,_accent,Tiles.BLOCK,.75)
		_lamp(p+Y*(h-1.6),_accent,1.79,5.6,1.04)
	elif c in _level.vaults:
		_lamp(p+Y*2.76,_accent,2.2,5.44,.84)

func _tile(g: Geometry, p: Vector3, h: float, nave: bool, id: int, mask: int, slope: Vector3, c: Vector2i) -> void:
	g.align(p)
	var carpet := nave and _name == "Crypts"
	var tint := _floor * _rng.randf_range(0.88, 1.06)
	var style := Tiles.WOOD if _mine else Tiles.FLOOR
	var heat := 16.0 + mask
	var rise := slope.length()
	g.face(p + (h-rise) * Y, X * 2, Z * 2, _wall * 0.5, Tiles.WOOD if _mine else Tiles.FLOOR)
	var wet: bool = _level.liquids.get(c) is float
	if _level.liquids.get(c) is String:
		style = Tiles.VEIN
		tint = Color.WHITE
		heat = 0.67
	if wet:
		var surface: float = _level.liquids[c]-p.y
		var water := Color("34858e").lerp(_accent,.22)
		var length := 2.0
		if rise>0:
			g.align(p,slope.normalized())
			length = clampf(surface/rise+1.0,0.0,2.0)
		if length>0:
			_water.face(g.world(0,surface,-1+length/2),g.right*2,-g.front*length,water,Tiles.WATER,Vector2(1,length/2),clampf(surface/3.0,0,1))
	if rise>0:
		g.align(p,slope.normalized())
		var n := maxi(3,ceili(2*rise/0.16))
		var tread := 2.0/n
		var step_height:=tread*rise
		for j in n:
			# Closed staircase profile. The back faces of trim blocks are
			# intentionally culled at local z=0, so build each riser explicitly.
			var edge:=j*tread-1.0
			var z:=edge+tread*.5
			var y:=(j+1)*step_height-rise
			g.face(g.world(0,y,z),g.right*2,-g.front*tread,tint,style,Vector2(1,tread*.5))
			g.face(g.world(0,y-step_height*.5,edge),-g.right*2,Y*step_height,tint*.8,style,Vector2(1,step_height*.5),0,.57,1.0)
			g.block(0,y-.021,edge+.001,1.997,.052,.052,_wall*1.08)
			if carpet:
				g.face(g.world(0,y+CARPET_LIFT,z),g.right*1.56,-g.front*tread,Color("942630"),Tiles.BLOCK)
				g.face(g.world(0,y-step_height*.5+CARPET_LIFT,edge-.028),-g.right*1.56,Y*step_height,Color("761d28"),Tiles.BLOCK)
				for s in [-1,1]:
					g.block(s*0.703,y+CARPET_LIFT,z,0.056,0.014,tread,BRASS)
		return
	g.face(p, X * 2, -Z * 2, tint, style, Vector2.ONE, heat)
	if wet:
		return
	if carpet:
		g.face(p + CARPET_LIFT * Y, X * 1.56, -Z * 2, Color.WHITE, Tiles.CARPET)
	if nave and _mine:
		Relics.rails(g)
	if nave and _name == "Sand Labyrinth" and p.z != 0:
		g.face(p + 0.009 * Y, X * 1.51, -Z * 1.51, Color.WHITE, Tiles.GLYPH, Vector2.ONE, 0.24)
	if id == 0 and p.x != 0 and absf(p.z) == 2.0:
		g.block(0, h - 0.15, 0, 2.0, 0.3, 0.36, OAK if _mine else _wall, Tiles.WOOD if _mine else Tiles.BLOCK)
	if not carpet and _rng.randf() < 0.22:
		var a := _rng.randf_range(-0.72, 0.72)
		var b := _rng.randf_range(-0.72, 0.72)
		for i in _rng.randi_range(2, 5):
			var w := _rng.randf_range(0.04, 0.19)
			g.block(a + _rng.randf_range(-0.24, 0.24), w * 0.16, b + _rng.randf_range(-0.24, 0.24), w, w * 0.32, w * 0.86, tint * _rng.randf_range(0.5, 1.1))

func _edge(g: Geometry, h: float, id: int, c: Vector2i, d: Vector2i) -> void:
	var tint := _wall * _rng.randf_range(0.92, 1.06)
	var entry_front := id == 0 and d == Vector2i.UP
	var crypt_door := entry_front and absi(c.x) == 1
	var rear := id == 0 and d == Vector2i.DOWN
	var stone := Tiles.BLOCK if _cave else Tiles.WALL
	g.face(g.world(0, 0.52, 0), g.right * 2, Y * 1.04, tint, stone, Vector2(1, 0.52), 0, 0.42, 1, Vector2(0, 0.48))
	g.face(g.world(0, 1.04 + (h - 1.04) * 0.5, 0), g.right * 2, Y * (h - 1.04), tint, stone, Vector2(1, (h - 1.04) * 0.5), 0, 1, 0.47, Vector2(0, 1 - h * 0.5))
	g.block(0, 0.17, 0.065, 2.0, 0.34, 0.13, tint * 0.72)
	if c in _level.diving_pool:
		_pool_wall(g,h,tint,c)
		return
	if id >= 0:
		g.block(0, 3.61, 0.09, 2.0, 0.22, 0.18, tint * 0.64)
		g.block(0, 3.82, 0.13, 2.0, 0.2, 0.26, tint)
		if _busy.has(c):
			return
	if c in _level.wing and _level.center(c)==_level.wing_end:
		g.face(g.world(0,1.97,0.035),g.right*0.92,Y*0.92,Color.WHITE,Tiles.GLYPH,Vector2.ONE,0.42)
		return
	if crypt_door:
		var outer := 0.18 * signf(c.x)
		var inner := -0.72 * signf(c.x)
		_pier(g, inner, OAK if _mine else tint)
		if _mine:
			Relics.pipes(g, h)
			Relics.gear(g, outer)
		elif _hell:
			Relics.brazier(g, outer, _accent)
			Relics.chain(g, outer, 0.39, h, 10)
			_lamp(g.world(outer, 1.9, 0.8), AMBER, 3.4, 7.4, 1.8)
			return
		elif _wet:
			_fungi(g)
			_spikes(g, h)
			Relics.crystal(g, outer, _accent)
			_lamp(g.world(outer, 1.4, 0.81), _accent, 3.1, 7.6, 1.3)
			return
		elif _name == "Frozen Halls":
			_spikes(g, h)
			Relics.crystal(g, outer, _accent)
			_lamp(g.world(outer, 1.4, 0.81), _accent, 3.1, 7.6, 1.3)
			return
		elif _name == "Sand Labyrinth":
			Relics.crest(g, outer)
		else:
			_banner(g, outer)
			_candles(g, -0.12 * signf(c.x))
		_torch(g, inner, 1.9, 0.61)
		return
	if _level.ramps.has(c):
		for i in 2:
			g.block(0,h-0.54-i*0.16,0.08,2,0.11,0.16,OAK if _mine else tint*0.76)
		return
	if _mine and _rng.randf() < 0.32:
		_pier(g, 0.0, OAK)
		return
	if id == 0 and d.x != 0 and c.y == 0:
		_pier(g, 0, tint)
		_torch(g, 0, 2.0, 0.65)
		return
	var choice := _rng.randf()
	if id >= 0 and _rng.randf() < 0.19:
		Relics.chain(g, 0, 0.57, h, _rng.randi_range(4,10))
	if _cave or _name == "Frozen Halls":
		_spikes(g, h)
	if _wet and choice < 0.58:
		_fungi(g)
	elif _hell and choice < 0.32:
		_vent(g)
	elif _name == "Clockwork Forge" and choice < 0.32:
		Relics.pipes(g,h)
		Relics.gear(g, 0)
	elif _name == "Frozen Halls" and choice < 0.43:
		Relics.crystal(g, 0, _accent)
	elif _name == "Sand Labyrinth" and choice < 0.25:
		Relics.crest(g, 0)
	elif _name == "Crypts" and not entry_front and choice < 0.11:
		Relics.skulls(g,tint)
	elif entry_front or rear and c.x == 0 or choice < 0.11:
		_window(g, id >= 0)
	elif id >= 0 and choice < 0.2:
		_banner(g, 0)
	elif choice < 0.27 and id != 0:
		_torch(g, 0, 1.76, 0.32)
	elif choice < 0.38 and id >= 0:
		_candles(g, 0)
	elif choice < 0.49 and id >= 0:
		_torch(g,0,1.87,0.32)
	elif id >= 0 and choice < 0.66:
		_pier(g, 0, tint)

func _pool_wall(g: Geometry,h: float,tint: Color,c: Vector2i) -> void:
	# The same canal marker follows the waterline and leads back to the stairs.
	var water: float=_level.liquids.get(c,g.origin.y)-g.origin.y
	var stairs: bool=c in _level.ramps
	if water>.1:
		g.block(0,water+.14,.09,2,.176,.18,tint*.65)
		g.block(0,water+.205,.179,2,.039,.038,TEAL_GLASS,Tiles.PLAIN,.39 if stairs else .11)
	if stairs:
		for x in [-.81,.81]:
			g.block(x,water+.58,.086,.16,.57,.16,tint*.72)
			g.block(x,water+.62,.173,.067,.335,.078,TEAL_GLASS,Tiles.PLAIN,.88)
		return
	var variant:=absi(c.x*19+c.y*7)%5
	if variant==0:
		g.block(0,h*.5,.124,.42,h,.24,tint*.76)
		for j in 4:
			g.block(0,.48+j*1.74,.159,.57,.172,.326,tint*1.15)
	elif variant==1:
		Relics.skulls(g,tint)
	elif variant==2:
		Relics.crystal(g,-.48,Color("48aeae"))
	elif variant==3:
		Relics.chain(g,.61,.29,h,mini(28,int(h*4.2)))
	for i in range(2,6):
		var x:=sin(c.x*7.0+c.y+i*3.9)*.7
		var length:=.27+.12*i
		var shade:=Color("456954").lerp(TEAL_GLASS,.11*i)
		g.block(x,length*.5,.22+i*.032,.07,length,.061,shade)
		g.block(x+.06,length*.74,.22+i*.032,.151,.081,.055,shade)

func _arch(g: Geometry, id: int, c: Vector2i, d: Vector2i) -> void:
	var stone := OAK if _mine else _wall
	g.block(0, 3.56, 0.09, 2.0, 0.23, 0.18, stone * 0.67)
	g.block(0, 3.81, 0.13, 2.0, 0.22, 0.26, stone)
	for flank in [-1, 1]:
		if _level.open_flank(c,d,flank): continue
		g.block(flank*.905,.115,.15,.227,.23,.562,stone*.74)
		g.block(flank*.913,.264,.128,.214,.081,.522,stone*1.03)
		g.block(flank * 0.95, 1.0, 0.02, 0.14, 2.0, 0.42, stone * 0.78)
		g.block(flank * 0.9, 2.04, 0.022, 0.28, 0.18, 0.51, stone)
		for j in 4:
			var w := 0.18 + j * 0.19
			g.block(flank * (1.0 - 0.5 * w), 2.25 + j * 0.255, 0.0, w, 0.247, 0.42, stone * (0.87 + (j % 2) * 0.11))
	g.block(0, 3.28, 0.0, 2, 0.27, 0.53, stone)
	g.block(0, 3.19, 0.029, 0.47, 0.67, 0.64, IRON)
	g.block(0, 3.19, 0.36, 0.19, 0.19, 0.08, _accent, Tiles.PLAIN, 1.1)
	g.block(0, 3.19, 0.35, 0.07, 0.43, 0.07, BRASS)
	g.block(0, 3.19, 0.35, 0.31, 0.06, 0.07, BRASS)
	if id != 0 and _rng.randf() < 0.69:
		_lamp(g.world(0, 2.44, 0.66), _accent, 1.65, 5.8, 0)

func _sanctuary_gate(g: Geometry) -> void:
	# Repeated gold inlays and a cold light identify a route to a memory.
	for side in [-1,1]:
		for tier in 3:
			g.block(0.899*side,1.82+0.102*tier,0.305,0.133,0.046,0.053,BRASS)
		g.block(0.905*side,1.15,0.278,0.064,1.13,0.062,_accent,Tiles.PLAIN,1.26)
	g.face(g.world(0,4.26,0.067),g.right*1.08,Y*1.08,Color.WHITE,Tiles.GLYPH,Vector2.ONE,0.64)
	_lamp(g.world(0,2.85,0.52),_accent,2.73,6.2,0.96)

func _pier(g: Geometry, x: float, col: Color) -> void:
	var tex := Tiles.WOOD if _mine else Tiles.BLOCK
	g.block(x, 2.08, 0.15, 0.49, 4.16, 0.3, col * 0.92, tex)
	for y in [0.2, 3.37]:
		g.block(x, y, 0.22, 0.71, 0.4, 0.44, col * 0.8, tex)
		g.block(x, y + 0.26, 0.235, 0.78, 0.11, 0.47, col * 1.15, tex)
	for y in [0.57, 2.96]:
		g.block(x, y, 0.17, 0.56, 0.12, 0.34, IRON)

func _banner(g: Geometry, x: float) -> void:
	g.block(x, 3.39, 0.07, 1.21, 0.082, 0.14, IRON)
	for side in [-1, 1]:
		g.block(x + 0.622 * side, 3.39, 0.074, 0.1, 0.14, 0.15, BRASS)
	g.face(g.world(x, 2.04, 0.145), g.right * 1.06, Y * 2.75, Color.WHITE, Tiles.BANNER, Vector2.ONE, 0.1, 0.63)

func _torch(g: Geometry, x: float, y: float, z: float) -> void:
	var base := g.world(x,y-1.62,maxf(0.0,z-0.36))
	_level.features.append({"kind":"torch","hp":1,"base":base,"pos":base+Y*1.62+g.front*0.36,
		"yaw":atan2(g.front.x,g.front.z)})

func _candles(g: Geometry, x: float) -> void:
	for i in 4:
		var a := x + i * 0.15 - 0.23
		var z := _rng.randf_range(0.24, 0.43)
		var h := _rng.randf_range(0.13, 0.46)
		g.block(a, h * 0.5, z, 0.093, h, 0.09, Color("e5cea2"))
		g.block(a, h + 0.065, z, 0.047, 0.112, 0.045, Color("ffbd5f"), Tiles.PLAIN, 1.43)
	_lamp(g.world(x, 0.5, 0.55), AMBER, 0.94, 2.8, 1.0)

func _window(g: Geometry, tall: bool) -> void:
	var h := 1.69 if tall else 1.25
	g.face(g.world(0, 1.69, 0.016), g.right * 0.87, Y * h, Color.WHITE, Tiles.GRATE)
	for side in [-1, 1]:
		g.block(side * 0.49, 1.69, 0.054, 0.12, h, 0.108, _wall * 0.86)
		g.block(0, 1.69 + side * (h * 0.5 + 0.08), 0.09, 1.28, 0.17, 0.18, _wall * 1.05)

func _vent(g: Geometry) -> void:
	g.face(g.world(0, 1.6, 0.016), g.right * 2.0, Y * 3.2, Color.WHITE, Tiles.VEIN, Vector2(1, 1.5), 0.79)

func _spikes(g: Geometry, h: float) -> void:
	for i in 3:
		var x := _rng.randf_range(-0.88, 0.88)
		var length := _rng.randf_range(0.35, 1.7)
		g.block(x, h - length * 0.38, 0.16, 0.34, length * 0.76, 0.32, _wall)
		g.block(x, h - length * 0.87, 0.17, 0.18, length * 0.26, 0.17, _wall)

func _fungi(g: Geometry) -> void:
	for i in _rng.randi_range(2, 5):
		var x := _rng.randf_range(-0.66, 0.66)
		var h := _rng.randf_range(0.16, 0.52)
		var z := _rng.randf_range(0.24, 0.45)
		g.block(x, h * 0.5, z, 0.08, h, 0.08, Color("d5c8ad"))
		g.block(x, h, z, h * 0.7, 0.075, h * 0.7, _accent, Tiles.PLAIN, 0.73)
		g.block(x, h + 0.071, z, h * 0.42, 0.07, h * 0.42, _accent, Tiles.PLAIN, 0.94)
	if _rng.randf() < 0.34:
		_lamp(g.world(0, 0.53, 0.59), _accent, 1.3, 3.6, 1.3)

func _lamp(p: Vector3, tint: Color, power: float, reach: float, glare: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = power
	light.omni_range = reach
	light.omni_attenuation = 1.02
	light.position = p
	light.visible = false
	add_child(light)
	light.set_meta("power", power)
	_lights.append(light)
	if glare > 0:
		var key := Vector2(tint.to_rgba32() >> 8, glare)
		if not _halos.has(key):
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * glare
			quad.material = Tiles.glow().duplicate()
			quad.material.set_shader_parameter("tint", tint)
			_halos[key] = quad
		var halo := MeshInstance3D.new()
		halo.mesh = _halos[key]
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.add_child(halo)

func _process(delta: float) -> void:
	_time += delta
	_refresh -= delta
	if _refresh < 0.0:
		_refresh = 0.19
		var camera := get_viewport().get_camera_3d()
		if camera:
			var p := camera.global_position
			if _wet:
				var level:=get_parent()
				var depth: float=level.water_depth(p)
				var submerged: bool=depth>.05 and p.y<level.floor_y(p)+depth-.01
				if submerged!=_underwater:
					_underwater=submerged
					_env.fog_light_color=Color("175160") if submerged else _mist
					_env.fog_depth_end=11.5 if submerged else _horizon
					_env.fog_depth_begin=.04 if submerged else 1.0
					_env.fog_depth_curve=.72 if submerged else 1.27
					_env.ambient_light_color=Color("5babbf") if submerged else _air
			if _motes:
				_motes.position.x = p.x
				_motes.position.z = p.z
			_active.clear()
			for light in _lights:
				light.visible = light.position.distance_squared_to(p) < 400.0
				if light.visible:
					_active.append(light)
	for light in _active:
		var phase := _time * 8.41 + light.position.x + light.position.z
		light.light_energy = light.get_meta("power") * (1.0 + 0.06 * sin(phase) + 0.043 * sin(phase * 2.41))

func _choir(g:Geometry,p:Vector3,h:float):
	var b=_level.belfry
	if p==b.gate:
		_lamp(p+Y*2.54,Color("f3ba76"),2.25,5.64,.58)
		g.align(p,-b.dir)
		for i in 3:
			g.block((i-1)*.36,2.56+.11*i,-.72,.15,.22+i*.09,.16,Color(preload("res://world/belfry.gd").HUES[i]),Tiles.PLAIN,.89)
		return
	var idx:int=b.bells.find(p)
	if idx<0: return
	var tint=Color(preload("res://world/belfry.gd").HUES[idx])
	g.align(p,(b.center-p).normalized())
	# Pipes at three different lengths give each wall a readable silhouette.
	var length=4-idx
	for j in 7:
		var x=(j-3)*.229
		var size=length-.347*absf(j-3)
		g.block(x,h-size*.5-.21,-1.79,.194,size,.204,BRASS)
		g.block(x,h-size-.23,-1.79,.216,.113,.233,IRON)
		g.block(x,h-size-.34,-1.79,.13,.11,.165,tint,Tiles.PLAIN,.61)
	for signum in [-1,1]:
		g.block(signum*.76,h-.24,0,.34,.54,.59,OAK,Tiles.WOOD)
		g.block(signum*.94,h-.6,0,.16,.23,.38,BRASS)
	g.block(0,h-.43,0,2.0,.19,.38,OAK,Tiles.WOOD)
	Relics.chain(g,0,0,h-.51,ceili((h-2.67+.09*idx)/.174))
	g.face(p+Y*.023,X*1.83,-Z*1.83,tint,Tiles.GLYPH,Vector2.ONE,.41)
	for i in idx+1:
		g.block((i-idx*.5)*.24,.042,.73,.123,.044,.28,tint,Tiles.PLAIN,.85)
