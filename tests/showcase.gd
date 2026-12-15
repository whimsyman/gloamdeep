extends SceneTree
## Stage each spell alone, clearing old particles and combat text between takes.
const R=preload("res://game/rules.gd")
var app
var r
var eye
var foe

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	begin.call_deferred()

func begin():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.pref.o.stories=false
	app.seed_value=11145
	app.launch()
	app.show_page("play")
	r=app.run
	r.set_physics_process(false)
	r.body.position=r.world.rooms[1]+Vector3(0,0,3.95)
	r.body.rotation.y=-.145
	r.h.pos=r.body.position
	r.h.yaw=r.body.rotation.y
	r.h.pitch=-.063
	r.look_y=r.h.pitch
	r.h.spells=[0,1,2,3,4,5,6]
	r.h.light=false
	r.h.worn.erase("shield")
	foe=r.mobs[0]
	foe.yaw=0
	foe.max=490
	foe.hp=foe.max
	app.hud.title_time=0
	await create_timer(.4).timeout
	for i in 7:
		await reset()
		r.h.spell=i
		r.h.mp=R.mp(r.h)
		r.h.cd=0
		r.next_shot=r.t
		r.h.hp=R.hp(r.h)-17 if i==4 else R.hp(r.h)
		r.h.stealth=0
		r.equip()
		r.attempt("Cast")
		foe.hurt=.15
		await create_timer(.069 if i<4 else .138).timeout
		await snap(R.SPELLS[i])
		if i==1:
			await create_timer(.68).timeout
			await snap("field")
	await reset()
	foe.hp=0
	foe.fall=1
	for kind in ["spider","harrow"]:
		var old=r.mobs.size()
		r.enemy(kind,foe.pos)
		var v=app.models.make(kind,2)
		r.world.add_child(v)
		r.view_mobs.append(v)
		v.position=foe.pos
		await create_timer(.33).timeout
		await snap(kind)
		r.mobs[old].hp=0
		r.mobs[old].fall=1
	app.queue_free()
	await process_frame
	quit()

func reset():
	r.hazards.clear()
	app.hud.messages.clear()
	app.hud.hits.clear()
	foe.hp=foe.max
	foe.stun=0
	foe.hurt=0
	await create_timer(.87).timeout

func snap(label):
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_png("res://.godot/check_"+label+".png")
	print("Showcase ",label)
