extends SceneTree
## Run with the editor binary, dummy audio and -- --verify on an offscreen desktop.
var app

func _initialize():
	if not OS.has_feature("editor") or not "--verify" in OS.get_cmdline_user_args() or AudioServer.get_driver_name()!="Dummy" or DisplayServer.get_name()=="headless":
		quit(2)
		return
	check.call_deferred()

func shot(label):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var dir="res://.godot/"
	var prefix="deck_"+str(root.size.y)+"_"
	var image=root.get_texture().get_image()
	image.save_png(dir+prefix+label+".png")
	print(prefix,label," ",image.get_size()," offset ",app.menu.position)

func check():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.pref.pad.claim(7)
	await shot("title")
	app.new_game(false)
	app.show_page("create")
	await shot("create")
	for tab in [7,3,4,0]:
		app.menu.tab=tab
		app.show_page("settings")
		await shot("settings"+str(tab))
	app.menu.tab=7
	app.show_page("pad_bindings")
	await shot("bindings")
	app.pref.o.family=2
	app.show_page("handheld")
	app.menu.toggle_meter()
	app.pref.pad.axes=[.52,-.58,-.4,.13]
	app.pref.pad.trigger_values=[.33,.64]
	await shot("meter")
	app.pref.pad.forget()
	app.mode="solo"
	app.seed_value=11145
	app.pref.o.stories=false
	app.launch()
	var run=app.run
	run.set_physics_process(false)
	run.h.spells=[0,1,2,3,4,5,6,7]
	run.h.spell_l=3
	await shot("play")
	run.h.spell_l=7
	run.pulse=1.0
	run.cast_shape="water"
	await shot("water")
	run.pulse=0.0
	run.h.spell_l=3
	app.pref.pad.set_process(false)
	app.pref.pad.view_down=true
	app.pref.pad.view_age=.6
	run.h.spells=range(24)
	app.pref.pad.wheel_slot=5
	app.pref.pad.wheel_page=2
	await shot("shortcuts")
	app.pref.o.family=4
	app.pref.pad.wheel_slot=0
	app.pref.pad.wheel_page=0
	await shot("deck_wheel")
	app.pref.pad.view_down=false
	for page in ["pack","relics","hero","map","pause"]:
		app.show_page(page)
		await shot(page)
	app.show_page("title")
	app.queue_free()
	await create_timer(.25).timeout
	quit()
