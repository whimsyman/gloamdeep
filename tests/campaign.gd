extends SceneTree

const Profile=preload("res://game/settings.gd")
const R=preload("res://game/rules.gd")
const Checkpoint=preload("res://net/checkpoint.gd")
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
	for n in range(1,Checkpoint.COUNT+1):
		Checkpoint.clear(Checkpoint.path(folder,"expedition",n))
	for file in ["preferences.cfg","history.cfg"]:
		if FileAccess.file_exists(path+file): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		printerr("Campaign check timed out")
		quit(1)
	return false

func click(x,y):
	var pos=app.menu.position+Vector2(x,y)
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
	if not require(app.screen=="slots" and not app.loading_slot,"Choose a new single-player save"): return
	await click(630,193)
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
	if not require(app.slot==1 and app.save_path==folder+"expedition.gd3" and app.slot_info(1).ok,"Legacy save is slot one"): return
	var key=InputEventKey.new()
	key.keycode=KEY_X
	key.pressed=true
	root.push_input(key,true)
	root.push_input(key.duplicate(),true)
	await process_frame
	key.pressed=false
	root.push_input(key,true)
	if not require(not r.h.light, "Repeated key-down only toggles offhand once"): return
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
	if not await input_checks(r): return
	var items=r.h.items.duplicate()
	app.show_page("pause")
	app.exit_run()
	if not require(app.saved and app.screen=="title","Overwrite autosave on exit"): return
	if not await other_slots(): return
	await click(174,299)
	if not require(app.screen=="slots" and app.loading_slot,"Load menu shows a slot chooser"): return
	await click(626,194)
	r=app.run
	if not require(r and r.objects[0].used and r.h.items==items and r.h.cells[1]==23 and not r.h.light,"Reload inventory layout, offhand, floor and loot state"): return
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
			if 3 not in r.h.spells: r.h.spells.append(3)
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

func input_checks(r):
	app.show_page("pack")
	await click(245,243)
	if not require(app.menu.grab_index==1,"Click to pick up an inventory item"):return false
	await click(610,459)
	if not require(r.h.cells[1]==23 and app.menu.grab_index==-1,"Click an empty grid cell to place it"):return false
	app.show_page("pause")
	var mouse=InputEventMouseButton.new()
	mouse.position=Vector2(90,74)
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	Input.parse_input_event(mouse.duplicate())
	Input.flush_buffered_events()
	app.show_page("play")
	await physics_frame
	await physics_frame
	var prevented=not app.held("Attack") and r.h.attack==0 and r.swing==0
	mouse.pressed=false
	Input.parse_input_event(mouse.duplicate())
	Input.flush_buffered_events()
	if not require(prevented,"A held menu click cannot attack after closing the menu"):return false
	mouse.pressed=true
	Input.parse_input_event(mouse.duplicate())
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	mouse.pressed=false
	Input.parse_input_event(mouse.duplicate())
	Input.flush_buffered_events()
	if not require(r.h.attack>0,"A fresh gameplay click attacks normally"):return false
	var old=r.h.wpn
	var expected=old
	for step in range(1,7):
		var family=(old+step)%6
		if R.weapon_in_pack(r.h,family)>=0:
			expected=family
			break
	mouse.button_index=MOUSE_BUTTON_WHEEL_DOWN
	mouse.pressed=true
	root.push_input(mouse,true)
	root.push_input(mouse.duplicate(),true)
	if not require(expected!=old and r.h.wpn==expected,"A duplicated scroll impulse cycles exactly one owned weapon"):return false
	r.action("equip",old)
	return true

func other_slots():
	# Re-encode the first expedition exactly like a pre-slot v3 game.
	var legacy=Checkpoint.read(app.save_path,"expedition")
	legacy.erase("saved_at")
	legacy.erase("stamp")
	var raw=FileAccess.open(folder+"expedition.gd3",FileAccess.WRITE)
	raw.store_var(legacy)
	raw.close()
	if not require(app.slot_info(1).ok and not app.slot_info(1).recovered,"Original v3 file reads directly without a backup"):return false
	var first=FileAccess.get_sha256(app.save_path)
	app.new_game(false)
	await click(652,196)
	app.confirm_hero()
	if not require(app.screen=="replace_slot" and not app.run,"Occupied slot requires confirmation"): return false
	app.back()
	app.back()
	if not require(app.screen=="slots" and first==FileAccess.get_sha256(app.save_path),"Cancelling a replacement preserves the original"): return false
	await click(620,274)
	app.seed_text="25561"
	app.confirm_hero()
	if not require(app.run and app.slot==2 and app.run.run_seed==25561,"Begin an independent second slot"): return false
	app.show_page("pause")
	app.exit_run()
	if not require(app.save_path==folder+"expedition_2.gd3" and FileAccess.file_exists(app.save_path+".bak"),"Previous checkpoint retained as a backup"): return false
	# Truncate this isolated synthetic file to reproduce an interrupted write.
	var f=FileAccess.open(folder+"expedition_2.gd3",FileAccess.WRITE)
	f.store_string("short")
	f.close()
	app.load_game()
	if not require(app.slot_info(2).recovered and app.slot_info(1).ok,"Recognize a damaged save and offer its backup"): return false
	await click(620,274)
	if not require(app.run and app.run.run_seed==25561,"Resume slot two from its good checkpoint"): return false
	app.run.h.hp=0
	app.run.tick(.05)
	await process_frame
	await process_frame
	if not require(app.screen=="fallen" and app.saved and not app.slot_info(2).exists and app.slot_info(1).ok,"Only the completed slot and its backup retire"): return false
	app.back()
	return true
