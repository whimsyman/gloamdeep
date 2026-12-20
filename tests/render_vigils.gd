extends "res://tests/render_deck.gd"
## Draw the real meshes, UI, shaders and transient effects in an isolated
## renderer. Keep a fixed simulation clock so repeated comparisons are useful.
const R=preload("res://game/rules.gd")

func check():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.pref.pad.claim(7)
	app.mode="solo"
	app.seed_value=11145
	app.pref.o.stories=false
	app.launch()
	var r=app.run
	r.set_physics_process(false)
	r.h.spells=range(R.SPELLS.size())
	r.h.spell_l=20
	r.h.spell=23
	r.h.sight=14
	r.h.glass_time=5
	r.h.glass=17
	r.h.wind=4
	await shot("hud23")
	app.show_page("relics")
	for i in 3:
		app.menu.book_page=i
		app.refresh()
		await shot("leaf"+str(i))
	app.show_page("play")
	var a=r.h
	var forward=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	var target=a.pos+forward*3.62
	target.y=r.world.floor_y(target)
	r.look_y=-.2
	r.t=3.8
	for m in r.mobs: m.hp=0.0
	var id=0
	for j in r.mobs.size():
		if r.mobs[j].kind=="skeleton":
			id=j
			break
	r.mobs[id].pos=target+forward*.31
	r.view_mobs[id].position=r.mobs[id].pos
	r.mobs[id].yaw=a.yaw+PI
	r.mobs[id].hp=2500
	r.mobs[id].max=2500
	var sheet=Image.create(4*400,4*250,false,Image.FORMAT_RGBA8)
	for s in range(8,24):
		r.hazards.clear()
		a.spell=s
		a.mp=R.mp(a)-3
		a.cd=0.0
		r.pulse=.94
		r.cast_shape=R.SPELLS[s]
		r.sight_t=0.0
		r.strike(r.me,true)
		for f in r.hazards:
			if f.kind=="starfall": f.life=.28
			elif f.kind=="clock": f.life=5.7
		for i in 6:
			r.pulse=.62
			await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		image.save_png("res://.godot/rite_"+R.SPELLS[s]+".png")
		image.resize(400,250,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image,Rect2i(0,0,400,250),Vector2i(400*((s-8)%4),250*((s-8)/4)))
		print("Rendered ",R.SPELLS[s])
		await create_timer(.51).timeout
	sheet.save_png("res://.godot/rites.png")
	app.show_page("title")
	app.queue_free()
	await create_timer(.22).timeout
	quit()
