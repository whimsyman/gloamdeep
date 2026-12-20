extends "res://tests/render_deck.gd"
## Exercise the actual glyphs, vault lighting, overlays and handheld spell wheel.
const R=preload("res://game/rules.gd")

func check():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.pref.pad.claim(7)
	app.pref.pad.set_process(false)
	app.pref.o.family=4
	app.mode="solo"
	app.seed_value=11145
	app.pref.o.stories=false
	app.launch()
	var r=app.run
	r.set_physics_process(false)
	var b=r.world.belfry
	var a=r.h
	r.body.position=b.center-b.dir*5.35
	r.body.position.y=r.world.floor_y(r.body.position)
	a.pos=r.body.position
	a.yaw=atan2(-b.dir.x,-b.dir.z)
	r.body.rotation.y=a.yaw
	r.look_y=.015
	r.t=5.25
	a.items=[300,308,301,302,304,305,314,317,322,334,335,339,342,345,351,352,357,358,360,362,369,377,387,399]
	a.worn.weapon=300
	a.quick[0]=300
	a.gear=[1,1,1,1,1,1]
	R.sync_cells(a)
	a.spells=range(24)
	a.spell_l=10
	a.spell=23
	r.explore()
	await create_timer(.34).timeout
	await shot("vault")
	app.pref.pad.view_down=true
	app.pref.pad.view_age=.63
	app.pref.pad.wheel_slot=5
	app.pref.pad.wheel_page=2
	await shot("circle")
	app.pref.pad.view_down=false
	app.show_page("pack")
	await shot("treasures")
	app.show_page("relics")
	app.menu.book_page=2
	app.refresh()
	await shot("folio")
	app.show_page("title")
	app.queue_free()
	await create_timer(.33).timeout
	quit()
