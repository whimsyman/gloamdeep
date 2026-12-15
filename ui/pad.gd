extends Node
## A single physical controller owns a gesture from press through release.
## Gameplay never sends synthetic keyboard events into Godot's focus system.
const BUTTONS={
	JOY_BUTTON_A:"accept", JOY_BUTTON_B:"back", JOY_BUTTON_X:"x", JOY_BUTTON_Y:"y",
	JOY_BUTTON_BACK:"select", JOY_BUTTON_START:"start",
	JOY_BUTTON_LEFT_STICK:"ls", JOY_BUTTON_RIGHT_STICK:"rs",
	JOY_BUTTON_LEFT_SHOULDER:"prev", JOY_BUTTON_RIGHT_SHOULDER:"next",
	JOY_BUTTON_DPAD_UP:"up", JOY_BUTTON_DPAD_DOWN:"down",
	JOY_BUTTON_DPAD_LEFT:"left", JOY_BUTTON_DPAD_RIGHT:"right"
}
const DIRECTIONS=["up","down","left","right"]
const PLAY={"accept":"Jump","back":"Sneak","x":"Use","y":"Offhand","select":"Pack",
	"prev":"Cast left","next":"Cast","lt":"Block","rt":"Attack","ls":"Sprint","rs":"Coat",
	"up":"Quick heal","down":"Quick mana","left":"Previous","right":"Next","start":"Pause"}
const CHORD={"up":"Next spell","down":"Next left spell","left":"Map","right":"Loadout",
	"accept":"Signal","back":"Skills","x":"Journal","y":"Hero"}
const CAPS={"accept":"A","back":"B","x":"X","y":"Y","select":"View","start":"Menu",
	"ls":"L3","rs":"R3","prev":"LB","next":"RB","lt":"LT","rt":"RT",
	"up":"↑","down":"↓","left":"←","right":"→"}
var app
var p
var active=false
var learning=""
var device=-1
var held={}
var pressed={}
var axes=[0.0,0.0,0.0,0.0]
var recenter=[false,false]
var move=Vector2.ZERO
var aim=Vector2.ZERO
var direction=""
var repeat_in=0.0
var view_down=false
var view_age=0.0
var chord_used=false
var latched=false
var suspended=false

func _ready():
	Input.joy_connection_changed.connect(connection)
	var ids=Input.get_connected_joypads()
	if not p.testing and not ids.is_empty() and p.o.input!=2:
		device=ids[0]
		active=true

func connection(id,connected):
	if connected:
		if device==-1 and not p.testing and p.o.input!=2: claim(id)
	elif id==device:
		var was_playing=active and app.screen=="play"
		if learning!="": choose_button("")
		forget()
		device=-1
		set_active(false)
		if was_playing:
			app.show_page("pause")
			app.hud.tell("Controller disconnected" + ("   •   Party play continues" if app.run.online else ""))

func set_active(value):
	if active==value: return
	active=value
	if app.menu.is_inside_tree():
		app.cursor()
		app.menu.pad_sync()

func claim(id):
	if device!=id:
		var pending=learning
		forget()
		learning=pending
		device=id
	if not active:
		p.touch._release_all()
		p.touch.active=false
		set_active(true)

func desktop(motion=false):
	if learning!="": return
	if not active: return
	# Steam Input may deliver gyro aiming as mouse movement while the user
	# holds a trigger. Accept that look delta without interrupting the draw.
	if motion and app.screen=="play" and (p.o.input==1 or view_down or not held.is_empty() or not move.is_zero_approx()): return
	change_page()
	set_active(false)

func forget():
	change_page()
	pressed.clear()
	axes.fill(0.0)
	recenter.fill(false)

func change_page():
	learning=""
	# Keep physical button edges swallowed until release (A on Continue,
	# RT in a list, etc.). Held sticks must pass back through their deadzone.
	for i in 2: recenter[i]=not radial(raw(i),dead(i)).is_zero_approx()
	held.clear()
	move=Vector2.ZERO
	aim=Vector2.ZERO
	latched=false
	direction=""
	repeat_in=0.0
	view_down=false
	chord_used=false
	view_age=0.0
	if active and app.run!=null and app.screen=="play":
		app.run.cancel_gesture()
	if active and not p.testing and device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)

func focus(value):
	suspended=not value
	if suspended: change_page()

# A custom layout is a permutation of gameplay actions. Menu and View
# never move, so there is always a way to get back to Settings.
static func valid_layout(layout):
	if not layout is Dictionary or layout.size()!=PLAY.size(): return PLAY.duplicate()
	var seen={}
	for button in PLAY:
		var mapped=layout.get(button)
		if mapped not in PLAY.values() or seen.has(mapped): return PLAY.duplicate()
		if button in ["start","select"] and mapped!=PLAY[button]: return PLAY.duplicate()
		seen[mapped]=true
	return layout.duplicate()

func choose_button(action):
	learning=action
	direction=""
	app.menu.refresh_later()

func assign(button):
	if button not in ["start","select"]:
		var layout={}
		for key in PLAY: layout[key]=command(key)
		var previous=layout.find_key(learning)
		layout[previous]=layout[button]
		layout[button]=learning
		if p.o.swap:
			var stick=layout.ls
			layout.ls=layout.rs
			layout.rs=stick
		p.custom=layout
		p.o.scheme=3
		p.save()
		app.audio.play("select",.55)
	choose_button("")

func command(button):
	if p.o.scheme==1: button={"lt":"prev","rt":"next","prev":"lt","next":"rt"}.get(button,button)
	if p.o.scheme==2: button={"lt":"rt","rt":"lt","prev":"next","next":"prev"}.get(button,button)
	if p.o.swap: button={"ls":"rs","rs":"ls"}.get(button,button)
	return p.custom.get(button,PLAY.get(button,"")) if p.o.scheme==3 else PLAY.get(button,"")

func label(action):
	var key=CHORD.find_key(action)
	if key!=null: return "View + "+CAPS[key]
	for button in PLAY:
		if command(button)==action: return CAPS[button]
	return ""

func is_down(k):
	if k=="Sneak" and latched:
		if app.run and app.run.h.swimming: latched=false
		else: return true
	return held.has(k)

func buzz(strong=false):
	if not active or p.testing or suspended or p.o.rumble==0 or app.screen!="play": return
	if device in Input.get_connected_joypads():
		var amount=p.o.rumble*.01
		Input.start_joy_vibration(device,amount*(.8 if strong else .38),amount*(.65 if strong else .09),.13 if strong else .06)

func raw(i):
	return Vector2(axes[i*2],axes[i*2+1])

func dead(i):
	return (p.o.lookdead if (i==1)!=p.o.swap else p.o.movedead)*.01

static func radial(v,threshold):
	var length=v.length()
	if length<=threshold: return Vector2.ZERO
	return v/length*((minf(1.0,length)-threshold)/(1.0-threshold))

func stick(index):
	var v=radial(raw(index),dead(index))
	if recenter[index]:
		if v.is_zero_approx(): recenter[index]=false
		return
	if not active or suspended or learning!="": return
	if app.screen=="play":
		if (index==1)!=p.o.swap: aim=v
		else: move=v
	elif index==0:
		var s=raw(0)
		var axis=maxf(absf(s.x),absf(s.y))
		if axis<.38: navigate("")
		elif axis>=.60:
			if absf(s.x)>absf(s.y): navigate("right" if s.x>0 else "left")
			else: navigate("down" if s.y>0 else "up")

func navigate(button):
	if button==direction: return
	direction=button
	repeat_in=.36
	if button!="": app.menu.pad_action(button)

func feed(e):
	if e.device<0: return
	var button=""
	var down=false
	if e is InputEventJoypadMotion:
		var axis=e.axis
		if axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			button="lt" if axis==JOY_AXIS_TRIGGER_LEFT else "rt"
			down=e.axis_value>(.20 if device==e.device and pressed.has(button) else .38)
		elif axis>=0 and axis<4:
			var index=axis>>1
			var deliberate=absf(e.axis_value)>maxf(dead(index),.24 if app.screen=="play" else .55)
			if not active or device!=e.device:
				if not suspended and p.o.input!=2 and deliberate: claim(e.device)
				elif e.device!=device: return
			axes[axis]=e.axis_value
			if suspended: recenter[index]=not radial(raw(index),dead(index)).is_zero_approx()
			else: stick(index)
			return
		else: return
	else:
		button=BUTTONS.get(e.button_index,"")
		if button=="": return
		down=e.pressed
	if down and not suspended:
		if p.o.input==2 and app.screen=="play" and button!="start": return
		if e.device!=device or not active: claim(e.device)
	if e.device!=device or pressed.has(button)==down: return
	if down: pressed[button]=true
	else: pressed.erase(button)
	if not active or suspended: return
	if app.screen!="play":
		if learning!="":
			if down: assign(button)
			return
		if button in DIRECTIONS:
			if down: navigate(button)
			elif direction==button: navigate("")
		elif down: app.menu.pad_action(button)
		return
	if button=="start":
		if down: app.back()
		return
	if p.o.input==2 or app.run==null: return
	if button=="select":
		if down:
			view_down=true
			view_age=0.0
			chord_used=false
		elif view_down:
			view_down=false
			if not chord_used and view_age<.34: app.run.press("Pack")
		return
	var cmd=command(button)
	if not down:
		held.erase(cmd)
		return
	if view_down and CHORD.has(button):
		chord_used=true
		app.run.press(CHORD[button])
		return
	match cmd:
		"Previous","Next": app.cycle_weapon(-1 if cmd=="Previous" else 1)
		"Sneak":
			if p.o.crouch and not app.run.h.swimming:
				latched=not latched
			else:
				latched=false
				held[cmd]=true
		"Block": held[cmd]=true
		_:
			if cmd in ["Attack","Jump","Sprint","Cast","Cast left"]: held[cmd]=true
			app.run.press(cmd)

func _process(dt):
	if not active or suspended: return
	if app.screen!="play":
		if direction!="":
			repeat_in-=dt
			if repeat_in<=0:
				repeat_in=.115
				app.menu.pad_action(direction)
		return
	if view_down: view_age+=dt
	if p.o.input==2:
		desktop()
		return
	if not app.run or app.run.h.hp<=0 or aim.is_zero_approx(): return
	var response=pow(aim.length(),[1.0,1.65,2.35][p.o.curve])
	var speed=3.35*p.o.padlook*.01
	if app.run.drawing or app.run.h.guard: speed*=p.o.precision*.01
	var delta=aim.normalized()*response*speed*minf(dt,.08)
	delta.y*=-.77 if p.o.padinvert else .77
	app.run.turn(delta)
