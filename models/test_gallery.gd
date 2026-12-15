extends SceneTree
## Run with --script res://models/test_gallery.gd to render the model and
## held-item sheets in .godot/proof. Requires an active graphics renderer.

var m = preload("res://models/models.gd").new()
var loot = preload("res://models/loot.gd").new()
const C = preload("res://game/catalog.gd")
const PATH = "res://.godot/proof/"
const TESTS = preload("res://models/test_models.gd")
const JOBS = TESTS.JOBS
const RACES = TESTS.RACES
const MOBS = TESTS.MOBS
var cam:Camera3D
func _initialize():
	go.call_deferred()
func go():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH))
	cam = Camera3D.new()
	cam.fov = 72
	cam.near = 0.03
	root.add_child(cam)
	var bg = Environment.new()
	bg.background_mode = Environment.BG_COLOR
	bg.background_color = Color("17171c")
	bg.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	bg.ambient_light_color = Color("adb2d4")
	bg.ambient_light_energy = 0.38
	cam.environment = bg
	var l = DirectionalLight3D.new()
	l.rotation = Vector3(-0.82,-0.68,0)
	l.light_color = Color("ffdea7")
	l.light_energy=1.42
	root.add_child(l)
	var rim = DirectionalLight3D.new()
	rim.rotation = Vector3(-0.44,2.38,0)
	rim.light_color = Color("8baac7")
	rim.light_energy=1.3
	root.add_child(rim)
	for n in 2:
		var sheet = Image.create_empty(1248,702,false,Image.FORMAT_RGBA8)
		for i in 9:
			var group = Node3D.new()
			cam.add_child(group)
			var article = C.item(n*9+i+60*(i%5))
			var a = m.hands(article.base,article.tier-1,loot.model(article))
			group.add_child(a)
			m.pose(a,1.0,0,0,0,0)
			var b = m.hero(RACES[i%10],JOBS[(i+2)%10],article.base,article.tier-1,loot.model(article))
			group.add_child(b)
			b.position=Vector3(0,-1,-1.79)
			b.rotation.y = 0.24
			m.animate(b,0,0,0,0)
			await snap(sheet,i,3,416,234)
			group.free()
		sheet.save_png(PATH+"gear%d.png"%n)
	var poses = Image.create_empty(1248,936,false,Image.FORMAT_RGBA8)
	var sequence = [
		["sword","torch",0,0,0],["bow","none",0,0,0],["axe","lantern",0,0,0],
		["sword","shield",0,0,0],["sword","shield",0,1,0],["mace","buckler",0,1,0],
		["sword","torch",0.8,0,0],["sword","torch",0.51,0,0],["sword","torch",0.31,0,0],
		["dagger","none",0.44,0,0],["staff","magic",0,0,0.65],["mace","torch",0,0,0.9]]
	for i in sequence.size():
		var q = sequence[i]
		var pawn = m.hands(q[0],0,null,{"offhand":q[1],"spell":"frost"})
		cam.add_child(pawn)
		m.pose(pawn,1.0,0,q[2],q[3],q[4])
		var enemy = m.make("skeleton",i%6)
		cam.add_child(enemy)
		enemy.position = Vector3(0,-1.47,-2.18)
		m.animate(enemy,i*0.25,0.4,q[2],q[2]*0.4)
		await snap(poses,i,3,416,234)
		enemy.free()
		pawn.free()
	poses.save_png(PATH+"poses.png")
	var paired = Image.create_empty(1440,1350,false,Image.FORMAT_RGBA8)
	for i in 20:
		var gear = C.item([15,16,17,2,5][i/4])
		var wave:float = [0.0,0.54,1.0,0.0][i%4]
		var swing:float = (0.71 if i%4==3 else 0.0) if i<12 else [0.0,0.82,0.54,0.23][i%4]
		var pair = m.hands(gear.base,0,loot.model(gear),{"offhand":"shield","palette":1})
		if i%4==3: m.pose(pair,1,0,0,0,0,"bolt",1)
		m.pose(pair,1.03,0,swing,0,0,"bolt",wave)
		cam.add_child(pair)
		await snap(paired,i,4,360,270)
		pair.free()
	paired.save_png(PATH+"paired.png")
	var archery = Image.create_empty(1600,1350,false,Image.FORMAT_RGBA8)
	for i in 24:
		var gear = C.item(15+i/8)
		var frame = i%4
		var draw:float = [0.0,0.48,1.0,0.0][frame]
		var shot := 0.72 if frame==3 else 0.0
		var first:bool = (i/4)%2==0
		var pair = m.hands(gear.base,0,loot.model(gear),{"offhand":"torch","palette":0}) if first else m.hero("human","ranger",gear.base,0,loot.model(gear),{"palette":1})
		cam.add_child(pair)
		if first:
			if frame==3: m.pose(pair,1.0,0.0,0.0,0.0,0.0,"bolt",1.0)
			m.pose(pair,1.03,0.0,shot,0.0,0.0,"bolt",draw)
		else:
			pair.position=Vector3(0,-1.13,-1.34)
			pair.rotation.y=1.29
			if frame==3: m.animate(pair,1.0,0,0,0,0,0,1)
			m.animate(pair,1.03,0.0,shot,0,0,0,draw)
		await snap(archery,i,4,400,225)
		if first:
			var dot := Vector2i(i%4*400+200,i/4*225+112)
			archery.fill_rect(Rect2i(dot-Vector2i(2,0),Vector2i(5,1)),Color.WHITE)
			archery.fill_rect(Rect2i(dot-Vector2i(0,2),Vector2i(1,5)),Color.WHITE)
		pair.free()
	archery.save_png(PATH+"archery.png")
	var spellbook = Image.create_empty(1440,810,false,Image.FORMAT_RGBA8)
	for i in 12:
		var casting:bool = i<m.RULES.SPELLS.size()
		var spell = m.RULES.SPELLS[i] if casting else "bolt"
		var a = m.hands("staff",0,null,{"offhand":"magic" if casting else "none","unarmed":not casting,"palette":i%6})
		cam.add_child(a)
		m.pose(a,1,0,0.54 if i==8 else 0.0,0,0.63 if casting else 0,spell,0,1.0 if i>=9 else 0)
		await snap(spellbook,i,4,360,270)
		a.free()
	spellbook.save_png(PATH+"spells.png")
	cam.position.y = 1.03
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var pairbody=Image.create_empty(1400,1400,false,Image.FORMAT_RGBA8)
	cam.size = 2.5
	for i in 25:
		var gear = C.item([15,16,17,2,5][i/5])
		var wave:float = [0.0,0.5,1.0,1.0,0.0][i%5]
		var swing:float = 0.0 if i<15 else [0.0,0.78,0.57,0.47,0.0][i%5]
		var a = m.hero("human","ranger",gear.base,0,loot.model(gear),{"palette":i%6})
		if i%5==4:
			a.free()
			a = loot.model(gear)
		else:
			m.animate(a,1.03,0,swing,0,0,0,wave)
		root.add_child(a)
		a.position=Vector3(0,1.02 if i%5==4 else 0,-5)
		a.rotation.y = [0.25,0.39,-0.27,1.3,0.38][i%5]
		await snap(pairbody,i,5,280,280,true)
		a.free()
	pairbody.save_png(PATH+"pairbody.png")
	var terrors=Image.create_empty(1500,1200,false,Image.FORMAT_RGBA8)
	for i in 20:
		var id:String = ["harrow","spider","crystalspider","husk"][i/5]
		var a = m.make(id,i%5)
		root.add_child(a)
		cam.size = 3.09 if i<5 else 2.63
		cam.position.y = 1.31 if i<5 else 1.0
		a.position=Vector3(0,0,-5)
		a.rotation.y = [0.4,0,-0.81,1.15,0.23][i%5]
		m.animate(a,1.03+i*0.24,0.15*(i%5),0.46 if i%5==4 else 0,0)
		if i>=15:
			m.bleed(a,0.25*(i%5),0.42)
			if i>=18: m.death(a,(i-17)*0.39)
		await snap(terrors,i,5,300,300,true)
		a.free()
	terrors.save_png(PATH+"terrors.png")
	cam.position.y = 1.03
	cam.size = 2.33
	var cloth=Image.create_empty(1200,960,false,Image.FORMAT_RGBA8)
	for i in 24:
		var a = m.hero("human",["wizard","warrior","cleric","rogue"][i/6],"",0,null,{"palette":i%6,"worn":{"hood":19,"robe":23} if i>=18 else {}})
		root.add_child(a)
		a.position=Vector3(0,0,-5)
		a.rotation.y=0.41
		await snap(cloth,i,6,200,240,true)
		a.free()
	cloth.save_png(PATH+"dyes.png")
	var heroes = Image.create_empty(1720,1920,false,Image.FORMAT_RGBA8)
	for i in 100:
		var agent = m.hero(RACES[i%10],JOBS[i/10],"",0,null,{"face":(i/6)%5,"palette":i%6})
		root.add_child(agent)
		agent.position = Vector3(0,0,-5)
		agent.rotation.y = 0.3
		m.animate(agent,0,0.0,0.0,0.0)
		await snap(heroes,i,10,172,192,true)
		agent.free()
	heroes.save_png(PATH+"heroes.png")
	var mobs = Image.create_empty(1600,1000,false,Image.FORMAT_RGBA8)
	cam.size = 2.7
	cam.position.y = 1.22
	for i in MOBS.size():
		var agent = m.make(MOBS[i])
		root.add_child(agent)
		agent.position = Vector3(0,0,-5)
		agent.rotation.y = 0.39
		m.animate(agent,0,0,0,0)
		await snap(mobs,i,8,200,200,true)
		agent.free()
	mobs.save_png(PATH+"bestiary.png")
	var undead = Image.create_empty(1320,1250,false,Image.FORMAT_RGBA8)
	cam.size = 2.18
	cam.position.y = 0.96
	for i in 30:
		var agent = m.make(["skeleton","husk","plague","crawler","flesh"][i/6],i%6)
		root.add_child(agent)
		agent.position = Vector3(0,0,-5)
		agent.rotation.y = 0.53-(i%6)*0.16
		m.animate(agent,0.37+i*0.13,(i%2)*0.5,0,0)
		await snap(undead,i,6,220,250,true)
		agent.free()
	undead.save_png(PATH+"undead.png")
	var motion = Image.create_empty(1440,1320,false,Image.FORMAT_RGBA8)
	cam.size = 2.42
	cam.position.y = 1.02
	for i in 30:
		var seq := i % 6
		var phase:float = [0.0,0.82,0.64,0.49,0.34,0.19][seq]
		var agent = m.hero("human","warrior","sword",0,null,{"offhand":"shield"})
		if i>=12:
			agent.free()
			agent = m.make(["husk","crawler","skeleton"][(i-12)/6],3)
		root.add_child(agent)
		agent.position = Vector3(0,0,-5)
		agent.rotation.y = -0.62 if i<12 else 0.66
		if i>=6 and i<12:
			m.animate(agent,0.27+i*0.04,0.5,0,0,seq*0.2,0)
		elif i>=24:
			m.death(agent,seq*0.2,41)
		else:
			m.animate(agent,0.27+i*0.04,0.5,phase,0)
		await snap(motion,i,6,240,264,true)
		agent.free()
	motion.save_png(PATH+"motion.png")
	cam.size = 1.87
	cam.position.y = 1.81
	for i in 3:
		var agent = m.make(["skeleton","boneking","king"][i])
		root.add_child(agent)
		agent.position = Vector3(1.1*(i-1),0,-5)
		agent.rotation.y = 0.38-i*0.29
		m.animate(agent,0,0,0,0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(PATH+"skulls.png")
	quit()
func snap(sheet,i,n,w,h,crop=false):
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	if crop:
		var x = int(pic.get_height()*float(w)/h)
		pic=pic.get_region(Rect2i((pic.get_width()-x)/2,0,x,pic.get_height()))
	pic.resize(w,h,Image.INTERPOLATE_BILINEAR)
	pic.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(pic,Rect2i(0,0,w,h),Vector2i((i%n)*w,(i/n)*h))
