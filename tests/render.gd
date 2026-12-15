extends SceneTree

var app
func _initialize():
	if not "--verify" in OS.get_cmdline_user_args():
		quit(1)
		return
	call_deferred("check")

func check():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await shot("title")
	app.new_game(false)
	await shot("slots")
	app.show_page("create")
	await shot("create")
	for color in [1,4]:
		app.pref.o.palette=color
		app.pref.o.race=4
		app.pref.o.job=3
		app.refresh()
		await shot("dye"+str(color))
	app.pref.o.palette=0
	app.pref.o.race=0
	app.pref.o.job=0
	app.show_page("online")
	await shot("online")
	for tab in [0,1,2,3,4,5,6]:
		app.menu.tab=tab
		app.show_page("settings")
		await shot("settings"+str(tab))
	if "--menus" in OS.get_cmdline_user_args():
		app.queue_free()
		await process_frame
		quit()
		return
	app.mode="solo"
	app.seed_value=11145
	app.launch()
	await shot("chapter")
	app.show_page("play")
	var r=app.run
	await shot("play")
	r.set_physics_process(false)
	r.h.guard=true
	r.block=1.0
	await shot("guard")
	var start_fov=app.pref.o.fov
	for field in [55,105]:
		app.pref.o.fov=field
		r.cam.fov=field
		await shot("guard"+str(field))
	app.pref.o.fov=start_fov
	r.cam.fov=start_fov
	r.h.guard=false
	r.block=0.0
	r.set_physics_process(true)
	r.h.pos=Vector3(-1.5,0,-1.5)
	r.body.position=r.h.pos
	r.action("Use")
	await shot("chest")
	r.action("chest",9)
	await process_frame
	await process_frame
	r.body.position=r.world.spawn
	app.hud.messages.clear()
	app.show_page("play")
	app.pref.o.ps2=false
	await shot("clean")
	app.pref.o.ps2=true
	for page in ["pack","outfit","relics","hero","skills","journal","map","shop","pause"]:
		app.show_page(page)
		await shot(page)
	r.h.mapped=true
	app.show_page("map")
	await shot("all")
	app.show_page("play")
	r.h.pos=r.world.wing_end
	r.body.position=r.h.pos
	r.action("Use")
	await shot("echo")
	app.show_page("play")
	r.body.position=r.world.rooms[1]+Vector3(0,0,3.4)
	r.body.rotation.y=-.19
	app.hud.title_time=0
	await shot("foe")
	app.hud.visible=false
	app.pref.o.ps2=false
	await shot("sample")
	app.hud.visible=true
	app.pref.o.ps2=true
	r.hit(r.me,r.mobs[0],500,false)
	await shot("burst")
	r.set_physics_process(false)
	for key in [2,3,6,9,12,15,16,17]:
		r.h.worn.weapon=key
		r.h.wpn=key/3
		await shot("held"+str(key))
		if key==15:
			r.drawing=true
			r.pull=.44
			await shot("bowhalf")
			r.pull=1.0
			r.h.draw=r.pull
			await shot("bowdraw")
			r.h.draw=0.0
			r.swing=1.0
			r.pull=0.0
			r.drawing=false
			await shot("release")
			r.swing=0
		if key==16:
			r.pull=1.0
			await shot("longdraw")
			r.pull=0.0
	r.h.worn.weapon=0
	r.h.wpn=0
	r.set_physics_process(true)
	var m=r.mobs.filter(func(mob): return mob.kind=="flesh")[0]
	r.body.position=m.pos+Vector3(0,0,3.26)
	r.body.rotation.y=0
	m.yaw=0
	await shot("flesh")
	r.h.spell=2
	r.h.spells.append(2)
	r.pulse=1.0
	r.action("Cast")
	await shot("frost")
	r.set_physics_process(false)
	for s in [0,1,2,3,4,5,6]:
		r.h.spell=s
		if not s in r.h.spells: r.h.spells.append(s)
		r.h.cd=0
		r.h.mp=r.R.mp(r.h)
		r.hazards.clear()
		r.cast_shape=r.R.SPELLS[s]
		r.pulse=.98
		m.pos=r.h.pos+Vector3.FORWARD*3
		m.hp=m.max
		m.push=Vector3.ZERO
		r.h.yaw=0
		r.action("Cast")
		await shot("cast"+str(s))
	r.set_physics_process(true)
	r.depth=4
	r.town=true
	r.build_floor(true)
	app.hud.title_time=0
	await shot("town")
	for page in ["scholar","vault","warden","victory"]:
		app.show_page(page)
		await shot(page)
	app.show_page("play")
	r.town=false
	for d in [2,5,6,9,10,13,14,17,20]:
		r.depth=d
		r.build_floor(true)
		if d==20:
			r.body.position=r.world.exit+Vector3(0,0,3.7)
			r.body.rotation.y=-.37
			r.ritual(r.mobs[-1],r.h)
		app.hud.title_time=0
		await shot("depth"+str(d))
	app.show_page("title")
	app.queue_free()
	await create_timer(.25).timeout
	quit()

func shot(key):
	for i in 4: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/check_"+key+".png")
	print("Rendered ",key)
