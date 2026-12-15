extends Node
## Controller support (Steam Deck, Xbox, PlayStation, Switch pads).
## Play: sticks move/look, triggers attack/block, face buttons act.
## Menus: D-pad / left stick move the highlight, A confirms, B goes back.

var app
var p
var held={}
var active=false
const DEAD=.22
const LOOK=2.6      # radians-ish scale per second at full deflection (pixels of mouse look)
var menu_t=0.0
var last_dir=Vector2i.ZERO
var prev={}

func is_down(k):
	return held.get(k,false)

func _pad():
	var pads=Input.get_connected_joypads()
	return pads[0] if pads.size()>0 else -1

func _btn(d,b):
	return Input.is_joy_button_pressed(d,b)

func _edge(d,name,b):
	var now=_btn(d,b)
	var was=prev.get(name,false)
	prev[name]=now
	return now and not was

func _key(code,pressed):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)

func _process(dt):
	var mode=p.o.get("input",0) if p!=null else 0
	var d=_pad()
	if d<0 or mode==2:
		active=false
		held.clear()
		return
	if mode==1: active=true
	var lx=Input.get_joy_axis(d,JOY_AXIS_LEFT_X)
	var ly=Input.get_joy_axis(d,JOY_AXIS_LEFT_Y)
	var rx=Input.get_joy_axis(d,JOY_AXIS_RIGHT_X)
	var ry=Input.get_joy_axis(d,JOY_AXIS_RIGHT_Y)
	var rt=Input.get_joy_axis(d,JOY_AXIS_TRIGGER_RIGHT)
	var lt=Input.get_joy_axis(d,JOY_AXIS_TRIGGER_LEFT)
	var any=absf(lx)>.5 or absf(ly)>.5 or rt>.5 or lt>.5 or _btn(d,JOY_BUTTON_A) or _btn(d,JOY_BUTTON_START) or _btn(d,JOY_BUTTON_DPAD_DOWN) or _btn(d,JOY_BUTTON_DPAD_UP)
	if any: active=true
	if not active: return
	if app==null or app.run==null or app.screen!="play":
		_menu(d,dt,lx,ly)
		held.clear()
		return
	var s=Vector2(lx,ly)
	if s.length()<DEAD: s=Vector2.ZERO
	held["Forward"]=s.y<-.3
	held["Back"]=s.y>.3
	held["Left"]=s.x<-.3
	held["Right"]=s.x>.3
	held["Sprint"]=_btn(d,JOY_BUTTON_LEFT_STICK)
	held["Attack"]=rt>.35
	held["Block"]=lt>.35
	var r=Vector2(rx,ry)
	if r.length()>DEAD:
		var m=(r.length()-DEAD)/(1.0-DEAD)
		app.run.look(r.normalized()*m*m*dt*LOOK*420.0*(p.o.get("padlook",100)/100.0 if p!=null else 1.0))
	if rt>.35 and not prev.get("rt",false): app.run.press("Attack")
	prev["rt"]=rt>.35
	if _edge(d,"a",JOY_BUTTON_A): app.run.press("Jump")
	if _edge(d,"x",JOY_BUTTON_X): app.run.press("Use")
	if _edge(d,"y",JOY_BUTTON_Y): app.run.press("Offhand")
	var lb_down=_btn(d,JOY_BUTTON_LEFT_SHOULDER)
	held["Cast"]=_btn(d,JOY_BUTTON_RIGHT_SHOULDER)
	held["Cast left"]=lb_down
	if _edge(d,"rb",JOY_BUTTON_RIGHT_SHOULDER): app.run.press("Cast")
	if _edge(d,"lb",JOY_BUTTON_LEFT_SHOULDER): app.run.press("Cast left")
	if _edge(d,"b",JOY_BUTTON_B): held["Sneak"]=not held.get("Sneak",false)
	held["Sneak"]=held.get("Sneak",false)
	if _edge(d,"r3",JOY_BUTTON_RIGHT_STICK): app.run.press("Coat")
	if _edge(d,"up",JOY_BUTTON_DPAD_UP): app.run.press("Next spell" if lb_down else "Quick heal")
	if _edge(d,"down",JOY_BUTTON_DPAD_DOWN): app.run.press("Next left spell" if lb_down else "Quick mana")
	if _edge(d,"left",JOY_BUTTON_DPAD_LEFT): app.run.press("Pack")
	if _edge(d,"right",JOY_BUTTON_DPAD_RIGHT): app.run.press("Map")
	if _edge(d,"back",JOY_BUTTON_BACK): app.run.press("Hero")
	if _edge(d,"start",JOY_BUTTON_START): app.back()

func _menu(d,dt,lx,ly):
	menu_t-=dt
	var dir=Vector2i.ZERO
	if _btn(d,JOY_BUTTON_DPAD_UP) or ly<-.6: dir=Vector2i(0,-1)
	elif _btn(d,JOY_BUTTON_DPAD_DOWN) or ly>.6: dir=Vector2i(0,1)
	elif _btn(d,JOY_BUTTON_DPAD_LEFT) or lx<-.6: dir=Vector2i(-1,0)
	elif _btn(d,JOY_BUTTON_DPAD_RIGHT) or lx>.6: dir=Vector2i(1,0)
	if dir!=Vector2i.ZERO and (dir!=last_dir or menu_t<=0.0):
		var code=KEY_UP if dir.y<0 else (KEY_DOWN if dir.y>0 else (KEY_LEFT if dir.x<0 else KEY_RIGHT))
		_key(code,true)
		_key(code,false)
		menu_t=.32 if dir!=last_dir else .12
	if dir==Vector2i.ZERO: menu_t=0.0
	last_dir=dir
	if _edge(d,"ma",JOY_BUTTON_A):
		_key(KEY_ENTER,true)
		_key(KEY_ENTER,false)
	if _edge(d,"mb",JOY_BUTTON_B) or _edge(d,"mstart",JOY_BUTTON_START):
		_key(KEY_ESCAPE,true)
		_key(KEY_ESCAPE,false)
