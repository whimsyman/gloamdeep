extends SceneTree

const Profile=preload("res://game/settings.gd")
const R=preload("res://game/rules.gd")
var app
var limit=0
var folder="res://.godot/campaign_qa_"+Crypto.new().generate_random_bytes(8).hex_encode()+"/"
func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	limit=Time.get_ticks_msec()+90000
	begin.call_deferred()

func _finalize():
	var path=ProjectSettings.globalize_path(folder)
	for file in ["preferences.cfg","history.cfg","expedition.gd3","expedition.gd3.tmp"]:
		if FileAccess.file_exists(path+file): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		printerr("Campaign check timed out")
		quit(1)
	return false

func click(x,y):
	var pos=Vector2(x,y)
	var motion=InputEventMouseMotion.new()
	motion.position=pos
	root.push_input(motion,true)
	await process_frame
	for state in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=pos
		e.pressed=state
		root.push_input(e,true)
		await process_frame
	await process_frame

func require(ok,label):
	if not ok:
		printerr("FAIL  ",label,"    ",app.screen)
		quit(1)
		return false
	print("PASS  ",label)
	return true

func begin():
	app=load("res://main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	var p=app.pref
	assert(p.testing)
	p.testing=false
	await click(207,480)
	if not require(app.screen=="settings","Title menu pointer navigation"): return
	await click(1054,151)
	await click(1001,265)
	if not require(p.o.ps2 and not p.o.distortion,"Distortion switch independent of shader"): return
	p.o.sensitivity=73
	p.o.fov=83
	p.rebind("Use",KEY_B)
	p.save()
	var other=Profile.new()
	other.folder=folder
	root.add_child(other)
	if not require(other.o.fov==83 and other.o.sensitivity==73 and other.keys.Use==KEY_B and not other.o.distortion,"Settings round trip"): return
	other.queue_free()
	await click(1024,642)
	await click(198,310)
	if not require(app.screen=="create","Character creator"): return
	await click(945,424)
	await click(713,268)
	await click(425,488)
	await click(369,539)
	app.seed_text="840911"
	await click(945,638)
	if not require(app.screen=="chapter" and app.run.h.job==3 and app.run.h.race==1,"Create elf wizard"): return
	if not require(app.run.h.face==1 and app.run.h.palette==4,"Customize face and colors"): return
	await click(664,545)
	if not require(app.screen=="play","Chapter dismissal"): return
	var r=app.run
	var key=InputEventKey.new()
	key.keycode=KEY_X
	key.pressed=true
	root.push_input(key,true)
	await process_frame
	key.pressed=false
	root.push_input(key,true)
	if not require(not r.h.light, "X toggles the offhand light"): return
	r.body.position=Vector3(-1.5,0,-1.5)
	r.h.pos=r.body.position
	r.action("Use")
	await process_frame
	await process_frame
	if not require(app.screen=="chest" and r.objects[0].contents.size()==3,"Inspect chest contents"):return
	r.action("chest",9)
	await process_frame
	await process_frame
	if app.screen=="chest": app.back()
	if not require(r.objects[0].used and r.h.opened==1,"Open chest"): return
	var items=r.h.items.duplicate()
	app.show_page("pause")
	app.exit_run()
	if not require(app.saved and app.screen=="title","Overwrite autosave on exit"): return
	await click(174,299)
	r=app.run
	if not require(r and r.objects[0].used and r.h.items==items and not r.h.light,"Reload inventory, offhand, floor and loot state"): return
	p.o.stories=false
	for d in range(1,21):
		if r.depth!=d: quit(1);return
		if d%4==1:
			var shrine=r.world.wing_end
			r.body.position=shrine
			r.h.pos=shrine
			r.action("Use")
			await process_frame
			await process_frame
			if not require(app.screen=="echo","Memory shrine in "+r.world.wing_name): return
			var before=r.h.items.size()
			var strength=r.h.stats[0]
			var choice=(d/4)%2
			r.action("memory",choice)
			r.action("memory",choice)
			await process_frame
			await process_frame
			if not require(r.h.memories.size()==d/4+1 and r.h.items.size()==before+choice and r.h.stats[0]==strength+1-choice and app.screen=="play","Unique memory reward"): return
			app.show_page("journal")
			app.menu.recall(d/4)
			if not require(app.screen=="recall","Recall a memory from the journal"): return
			app.show_page("play")
		var port=r.world.exit
		if d%4==0:
			var boss=r.mobs[-1]
			r.body.position=port
			r.h.pos=port
			r.action("Use")
			if not require(r.ward and not r.transition,"Locked gate "+str(d)): return
			r.ritual(boss,r.h)
			r.render_seals()
			if r.markers.size()==0: quit(1);return
			r.h.yaw=-PI/2
			r.h.cd=0.0
			r.h.mp=50
			r.h.spell=3
			r.action("Cast")
			if not require(boss.hp<boss.max,"Cast on "+r.mob_name(boss)): return
			r.hit(r.me,boss,10000,true)
			if d==20:
				await process_frame
				await process_frame
				break
		r.body.position=port
		r.h.pos=port
		r.action("Use")
		await process_frame
		await process_frame
		if d%4==0:
			if not require(r.town and r.world.region=="Lowtown","Enter Lowtown"): return
			r.h.pos=r.world.rooms[5]
			r.body.position=r.h.pos
			r.action("Use")
			await process_frame
			await process_frame
			r.action("deposit",1)
			if not require(r.h.stash.size()==1 and app.screen=="vault","Store item"): return
			r.action("take",0)
			app.back()
			r.body.position=r.world.exit
			r.h.pos=r.world.exit
			r.action("Use")
			await process_frame
			await process_frame
	if not require(app.screen=="victory" and r.h.memories.size()==5 and not app.saved,"All 20 floors and ending"): return
	app.back()
	app.launch()
	app.run.h.hp=0
	app.run.tick(.05)
	await process_frame
	await process_frame
	if not require(app.screen=="fallen" and app.loops==1,"Deathloop"): return
	app.back()
	app.queue_free()
	await create_timer(.4).timeout
	print("CAMPAIGN PASS")
	quit(0)
