extends SceneTree
## Exercise real routed joy events without depending on a physical gamepad.
var app
var pad
var p
var failures=0
var checks=0
var deadline=0

func _initialize():
	if not OS.has_feature("editor") or not "--verify" in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	deadline=Time.get_ticks_msec()+40000
	begin.call_deferred()

func _process(_dt):
	if Time.get_ticks_msec()>deadline:
		printerr("Controller test timed out")
		quit(1)
	return false

func expect(ok,what):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL  ",what," on ",app.screen)
	else: print("PASS  ",what)

func button(id,down,device=7):
	var event=InputEventJoypadButton.new()
	event.device=device
	event.button_index=id
	event.pressed=down
	root.push_input(event,true)

func tap(id,device=7):
	button(id,true,device)
	button(id,false,device)

func axis(id,value,device=7):
	var event=InputEventJoypadMotion.new()
	event.device=device
	event.axis=id
	event.axis_value=value
	root.push_input(event,true)

func chord(id):
	button(JOY_BUTTON_BACK,true)
	tap(id)
	button(JOY_BUTTON_BACK,false)

func begin():
	app=load("res://main.tscn").instantiate()
	app.pref.folder="res://.godot/no_controller_profile/"
	root.add_child(app)
	await process_frame
	p=app.pref
	pad=p.pad
	pad.set_process(false) # use fixed time steps for repeat and stick curves
	var cfg=ConfigFile.new()
	cfg.set_value("options","touch",1)
	cfg.set_value("options","limit",999)
	cfg.set_value("options","movedead",-50)
	cfg.set_value("keys","Use",KEY_Z)
	p.read_settings(cfg)
	expect(p.o.touch and p.o.limit<p.CAPS.size() and p.o.movedead==5,"Legacy touch and out-of-range settings migrate")
	expect(p.keys.Use==KEY_Z and p.keys["Cast left"]==KEY_E,"Old keys survive new defaults without duplicates")
	p.read_settings(ConfigFile.new())
	expect(p.testing and not pad.active,"Isolated profile starts with desktop prompts")
	axis(JOY_AXIS_LEFT_X,.09)
	expect(not pad.active,"Stick drift leaves keyboard focus alone")
	button(JOY_BUTTON_DPAD_DOWN,true)
	button(JOY_BUTTON_DPAD_DOWN,true)
	expect(pad.active and pad.device==7 and app.menu.highlighted==1,"D-pad navigates once with any device ID")
	pad._process(.29)
	expect(app.menu.highlighted==1,"Initial repeat delay")
	pad._process(.10)
	expect(app.menu.highlighted==2,"Held direction repeats on timer")
	button(JOY_BUTTON_DPAD_DOWN,false)
	tap(JOY_BUTTON_DPAD_UP)
	tap(JOY_BUTTON_DPAD_UP)
	expect(app.menu.highlighted==0,"Direction release resets repeat")
	button(JOY_BUTTON_A,true)
	button(JOY_BUTTON_A,true)
	expect(app.screen=="slots","Pressed confirm stops on first page")
	button(JOY_BUTTON_A,false)
	tap(JOY_BUTTON_B)
	expect(app.screen=="title","Back returns exactly one page")
	app.seed_value=11145
	p.o.stories=false
	app.launch()
	var r=app.run
	r.set_physics_process(false)
	var h=r.h
	axis(JOY_AXIS_LEFT_X,.10)
	expect(pad.move==Vector2.ZERO,"Inner deadzone")
	axis(JOY_AXIS_LEFT_X,.58)
	expect(is_equal_approx(pad.move.x,.50),"Partial stick gives half strength")
	axis(JOY_AXIS_LEFT_Y,-1)
	expect(is_equal_approx(pad.move.length(),1.0) and pad.move.x>0 and pad.move.y<0,"Diagonal length capped and direction preserved")
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_LEFT_Y,0)
	axis(JOY_AXIS_RIGHT_X,1)
	var start=h.yaw
	for i in 30: pad._process(1.0/30)
	var turn=angle_difference(start,h.yaw)
	start=h.yaw
	p.o.sensitivity=1
	for i in 60: pad._process(1.0/60)
	expect(absf(turn)>2.8 and absf(turn-angle_difference(start,h.yaw))<.001,"Look speed independent of frame rate and mouse")
	axis(JOY_AXIS_RIGHT_X,0)
	p.o.padinvert=true
	axis(JOY_AXIS_RIGHT_Y,1)
	h.guard=true
	pad._process(.05)
	expect(is_equal_approx(h.pitch,.05*3.35*.77*.62),"Independent inverted Y and guard precision")
	h.guard=false
	axis(JOY_AXIS_RIGHT_Y,0)
	axis(JOY_AXIS_TRIGGER_LEFT,.44)
	axis(JOY_AXIS_TRIGGER_LEFT,.30)
	expect(app.held("Block"),"Trigger hysteresis holds guard through jitter")
	axis(JOY_AXIS_TRIGGER_LEFT,.15)
	expect(not app.held("Block"),"Trigger releases guard")
	p.o.toggle=true
	tap(JOY_BUTTON_LEFT_STICK)
	expect(r.sprint_on,"Toggle sprint works")
	tap(JOY_BUTTON_LEFT_STICK)
	expect(not r.sprint_on,"Second click cancels sprint")
	button(JOY_BUTTON_B,true)
	button(JOY_BUTTON_B,true)
	button(JOY_BUTTON_B,false)
	expect(app.held("Sneak"),"Crouch toggles once")
	h.swimming=true
	expect(not app.held("Sneak"),"No forced diving on entering water")
	button(JOY_BUTTON_B,true)
	expect(app.held("Sneak"),"Hold B to dive")
	button(JOY_BUTTON_B,false)
	button(JOY_BUTTON_A,true)
	expect(app.held("Jump") and not app.held("Sneak"),"Hold A to surface")
	button(JOY_BUTTON_A,false)
	h.swimming=false
	p.o.crouch=false
	tap(JOY_BUTTON_B)
	expect(not app.held("Sneak"),"Hold-to-sneak releases")
	var mana=h.mp
	chord(JOY_BUTTON_DPAD_DOWN)
	expect(h.spell_l>=0 and h.mp==mana and app.screen=="play","Left spell shortcut avoids accidental cast or potion")
	chord(JOY_BUTTON_DPAD_UP)
	expect(h.spell==4 and h.mp==mana,"Cycle main spell without casting")
	chord(JOY_BUTTON_DPAD_LEFT)
	expect(app.screen=="map","View and left open map without also opening pack")
	tap(JOY_BUTTON_B)
	expect(app.screen=="play" and not app.held("Sneak"),"Back from map never crouches")
	tap(JOY_BUTTON_BACK)
	expect(app.screen=="pack","Tap View opens pack")
	tap(JOY_BUTTON_BACK)
	expect(app.screen=="play","Tap View closes pack on press without reopening on release")
	button(JOY_BUTTON_BACK,true)
	pad._process(.65)
	button(JOY_BUTTON_BACK,false)
	expect(app.screen=="play","Reading shortcut guide does not open pack")
	tap(JOY_BUTTON_DPAD_RIGHT)
	expect(h.wpn==0,"Do not treat tools as weapons")
	h.items.append(7)
	tap(JOY_BUTTON_DPAD_RIGHT)
	expect(h.wpn==2 and h.worn.weapon==7,"Skip missing families and equip the carried dagger")
	tap(JOY_BUTTON_DPAD_LEFT)
	expect(h.wpn==0,"Cycle backward")
	h.items.append(16)
	h.gear[5]=1
	r.action("equip",5)
	axis(JOY_AXIS_TRIGGER_RIGHT,.8)
	expect(r.drawing,"Right trigger starts draw")
	pad.desktop(true)
	expect(r.drawing and pad.active,"Gyro mouse motion cannot interrupt a held draw")
	axis(JOY_AXIS_LEFT_Y,-1)
	tap(JOY_BUTTON_START)
	expect(app.screen=="pause" and not r.drawing and pad.move.is_zero_approx(),"Pause cancels draw and movement")
	tap(JOY_BUTTON_START)
	axis(JOY_AXIS_LEFT_Y,-.91)
	axis(JOY_AXIS_TRIGGER_RIGHT,.7)
	expect(app.screen=="play" and not r.drawing and pad.move.is_zero_approx(),"Held trigger and stick do not bleed across pause")
	axis(JOY_AXIS_LEFT_Y,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,.7)
	r.bow_input(.28,true)
	axis(JOY_AXIS_TRIGGER_RIGHT,.05)
	r.bow_input(.016,true)
	expect(not r.drawing and r.swing>0 and h.cd>0,"Fresh draw and release shoots")
	axis(JOY_AXIS_TRIGGER_LEFT,.75)
	pad.focus(false)
	axis(JOY_AXIS_RIGHT_X,1)
	axis(JOY_AXIS_LEFT_X,1)
	tap(JOY_BUTTON_START)
	pad.focus(true)
	expect(not app.held("Block") and pad.move==Vector2.ZERO and pad.aim==Vector2.ZERO and app.screen=="play","Focus loss clears state and ignores background actions")
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_X,0)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	p.o.swap=true
	p.o.scheme=1
	axis(JOY_AXIS_RIGHT_Y,-1)
	expect(pad.move==Vector2.UP and p.hint("Attack")=="RB" and p.hint("Sprint")=="R3","Swapped sticks and bumper layout agree with prompts")
	axis(JOY_AXIS_RIGHT_Y,0)
	p.o.scheme=2
	expect(p.hint("Attack")=="LT" and p.hint("Cast")=="LB","Left trigger layout")
	p.o.scheme=0
	p.o.swap=false
	axis(JOY_AXIS_TRIGGER_LEFT,.8)
	pad.connection(8,false)
	expect(app.held("Block"),"Other controllers disconnect independently")
	pad.connection(7,false)
	expect(app.screen=="pause" and not pad.active and not p.down("Block"),"Unplugging the active device pauses and clears input")
	tap(JOY_BUTTON_B,3)
	expect(app.screen=="play" and pad.device==3 and pad.active,"New controller takes over after unplug")
	var mouse=InputEventMouseMotion.new()
	mouse.relative=Vector2(8,6)
	await process_frame
	await process_frame
	root.push_input(mouse,true)
	expect(not pad.active and p.hint("Use")=="E","Mouse switches hints back")
	axis(JOY_AXIS_RIGHT_X,.75,3)
	expect(pad.active and p.hint("Use")=="X","Stick restores controller prompts")
	axis(JOY_AXIS_RIGHT_X,0,3)
	p.o.input=2
	pad._process(.02)
	tap(JOY_BUTTON_BACK,3)
	expect(not pad.active and app.screen=="play","Keyboard setting ignores gameplay button")
	tap(JOY_BUTTON_START,3)
	expect(pad.active and app.screen=="pause","Start can recover controller from keyboard mode")
	p.o.input=0
	tap(JOY_BUTTON_B,3)
	h.cd=0.0
	h.cd_l=0.0
	h.spells.append(7)
	h.spell_l=7
	h.mp=0
	app.hud.messages.clear()
	for i in 30: r.attempt_left()
	expect(app.hud.messages.size()==1 and h.mp==0,"Empty channels do not flood the HUD")
	r.next_shot=r.t+.10
	r.attempt("Cast",false)
	expect(r.primed=="","Holding cast does not queue a shot after release")
	r.attempt("Cast")
	expect(r.primed=="Cast","Single press during recovery still queues a shot")
	var touch=InputEventScreenTouch.new()
	p.o.touch=true
	touch.index=1
	touch.position=p.touch.position+Vector2(1175,305)
	touch.pressed=true
	root.push_input(touch,true)
	expect(p.touch.active and p.down("Jump") and not pad.active,"Translated touch coordinates hold Jump")
	touch.pressed=false
	root.push_input(touch,true)
	expect(not p.down("Jump"),"Touch release clears jump")
	tap(JOY_BUTTON_START,3)
	expect(not p.touch.active and app.screen=="pause","Controller takes over from touch")
	app.menu.tab=7
	app.show_page("pad_bindings")
	await process_frame
	tap(JOY_BUTTON_A,3)
	await process_frame
	expect(pad.learning=="Attack","Confirm starts assignment on selected action")
	tap(JOY_BUTTON_X,3)
	await process_frame
	expect(p.o.scheme==3 and pad.learning=="" and pad.label("Attack")=="X" and pad.label("Use")=="RT","Reassign a face button with conflict swap")
	tap(JOY_BUTTON_A,3)
	await process_frame
	tap(JOY_BUTTON_START,3)
	await process_frame
	expect(app.screen=="pad_bindings" and pad.learning=="" and pad.label("Attack")=="X","Menu cancels assignment and stays on bindings")
	p.o.swap=true
	tap(JOY_BUTTON_A,3)
	await process_frame
	tap(JOY_BUTTON_LEFT_STICK,3)
	await process_frame
	expect(pad.label("Attack")=="L3" and pad.label("Coat")=="X","Binding a swapped stick click")
	cfg.set_value("controller","custom",p.custom)
	cfg.set_value("options","scheme",3)
	cfg.set_value("options","swap",true)
	p.read_settings(cfg)
	expect(pad.label("Attack")=="L3" and pad.label("Coat")=="X","Custom bindings survive preferences load")
	var broken=p.custom.duplicate()
	broken.start="Attack"
	cfg.set_value("controller","custom",broken)
	p.read_settings(cfg)
	expect(pad.label("Attack")=="RT" and pad.label("Pause")=="Menu","Damaged remaps recover a complete layout")
	tap(JOY_BUTTON_B,3)
	expect(app.screen=="settings" and app.menu.tab==7,"Back returns to controller settings")
	app.show_page("title")
	app.queue_free()
	await create_timer(.3).timeout
	print("Controller checks: ",checks," total, ",failures," failed")
	quit(1 if failures>0 else 0)
