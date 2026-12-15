extends Control
## On-screen controls for phones and tablets. Shown during play once a touch is seen.
## Sticks and buttons feed the same bindings the keyboard uses (held states + run.press).

var app
var p
var active=false
var held={}
var touches={}   # finger index -> {role, origin, pos, key}
var stick=Vector2.ZERO
var stick_origin=Vector2(190,540)
const STICK_R=95.0
const GOLD=Color("dcb97f")
# name, centre, radius, label, kind ("hold" or "tap"), action
const BUTTONS=[
	["attack",Vector2(1150,455),70,"ATK","hold","Attack"],
	["block",Vector2(1015,530),50,"BLOCK","hold","Block"],
	["jump",Vector2(1175,305),42,"JUMP","hold","Jump"],
	["use",Vector2(1040,395),44,"USE","tap","Use"],
	["cast",Vector2(1040,295),38,"CAST","hold","Cast"],
	["spell",Vector2(945,295),28,"»","tap","Next spell"],
	["left_spell",Vector2(840,295),27,"L »","tap","Next left spell"],
	["left_cast",Vector2(840,386),39,"L CAST","hold","Cast left"],
	["light",Vector2(945,395),32,"TORCH","tap","Offhand"],
	["coat",Vector2(925,490),32,"ARROW","tap","Coat"],
	["heal",Vector2(60,195),30,"HP","tap","Quick heal"],
	["mana",Vector2(140,195),30,"MP","tap","Quick mana"],
	["sneak",Vector2(60,380),34,"SNEAK","toggle","Sneak"],
	["sprint",Vector2(60,290),34,"RUN","toggle","Sprint"],
	["pack",Vector2(1000,40),30,"PACK","tap","Pack"],
	["map",Vector2(1070,40),30,"MAP","tap","Map"],
	["hero",Vector2(1140,40),30,"HERO","tap","Hero"],
	["pause",Vector2(1220,40),30,"II","tap","Escape"],
]

func _ready():
	size=Vector2(1280,720)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	z_index=40

func enabled():
	return p!=null and p.o.touch

func shown():
	return enabled() and active and app and app.screen=="play" and app.run!=null

func is_down(k):
	return held.get(k,false)

func _process(_dt):
	if not enabled() and active:
		active=false
		_release_all()
	visible=shown()
	if visible: queue_redraw()

func _button_at(p) -> Variant:
	for b in BUTTONS:
		if p.distance_to(b[1])<=b[2]+10: return b
	return null

func _set_stick(p):
	var d=p-stick_origin
	if d.length()>STICK_R: d=d.normalized()*STICK_R
	stick=d/STICK_R
	if stick.length()>.97 and not held.get("Sneak",false): held["Sprint"]=true
	elif touches.values().all(func(t):return t.role!="sprint"): held["Sprint"]=held.get("SprintLatch",false)

func _release_all():
	held.clear()
	touches.clear()
	stick=Vector2.ZERO

func _input(e):
	if e is InputEventScreenTouch and e.pressed and enabled():
		p.pad.desktop()
		active=true
	if not shown():
		if not touches.is_empty(): _release_all()
		return
	if e is InputEventScreenTouch:
		var pos=e.position-position
		if e.pressed:
			var b:Variant=_button_at(pos)
			if b:
				touches[e.index]={"role":b[0]}
				match b[4]:
					"hold":
						held[b[5]]=true
						if b[5]!="Block": app.run.press(b[5])
					"toggle":
						if b[5]=="Sneak" and app.run.h.swimming:
							held["Sneak"]=true
							touches[e.index].dive=true
						else: held[b[5]]=not held.get(b[5],false)
						if b[5]=="Sprint": held["SprintLatch"]=held["Sprint"]
						if b[5]=="Sprint" and p.o.toggle: app.run.press("Sprint")
					_:
						if b[5]=="Escape": app.back()
						else: app.run.press(b[5])
			elif pos.x<460 and pos.y>240:
				stick_origin=pos
				touches[e.index]={"role":"stick"}
				_set_stick(pos)
			else:
				touches[e.index]={"role":"look","last":pos}
		else:
			if touches.has(e.index):
				var t=touches[e.index]
				if t.get("dive",false): held["Sneak"]=false
				if t.role=="stick":
					stick=Vector2.ZERO
					if not held.get("SprintLatch",false): held["Sprint"]=false
				for b in BUTTONS:
					if b[0]==t.role and b[4]=="hold": held[b[5]]=false
				touches.erase(e.index)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and touches.has(e.index):
		var t=touches[e.index]
		if t.role=="stick": _set_stick(e.position-position)
		elif t.role=="look":
			app.run.look(e.relative*2.4)
		get_viewport().set_input_as_handled()

func _draw():
	var f=ThemeDB.fallback_font
	draw_circle(stick_origin,STICK_R,Color(1,1,1,.05))
	draw_arc(stick_origin,STICK_R,0,TAU,48,Color(GOLD,.45),2.0)
	draw_circle(stick_origin+stick*STICK_R,38,Color(GOLD,.4))
	for b in BUTTONS:
		var on=held.get(b[5],false) if b[4]!="tap" else false
		var c=Color(GOLD,.62 if on else .22)
		draw_circle(b[1],b[2],Color(.07,.06,.05,.55))
		draw_circle(b[1],b[2],c)
		draw_arc(b[1],b[2],0,TAU,36,Color(GOLD,.7),2.0)
		var s=int(b[2]*.42) if b[3].length()>2 else 24
		var w=f.get_string_size(b[3],HORIZONTAL_ALIGNMENT_LEFT,-1,s)
		draw_string(f,b[1]+Vector2(-w.x/2,s*.36),b[3],HORIZONTAL_ALIGNMENT_LEFT,-1,s,Color("f1e6cf"))
