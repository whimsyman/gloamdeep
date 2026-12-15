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
	cam.position.y = 1.03
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.33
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
