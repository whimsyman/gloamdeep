extends "res://ui/panel.gd"

var tab=0
const TABS=["Display","Sound","Gameplay","Controls","Key bindings","Interface","PS2"]
const ROWS=[
	[["Window mode","window",["Windowed","Borderless","Fullscreen"]],["Window size","size",["960 × 540","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440"]],["Vertical sync","vsync"],["Frame limit","limit",["30","60","90","120","144","Unlimited"]],["3D resolution","scale",["50%","75%","100%"]],["Edge smoothing","aa",["Off","MSAA 2×","MSAA 4×","MSAA 8×"]],["Torch brightness","light",40,180,"%"],["Field of view","fov",55,105,"°"]],
	[["Master volume","master",0,100,"%"],["Music","music",0,100,"%"],["Effects","sounds",0,100,"%"],["Ambience","ambience",0,100,"%"],["Menu sounds","ui",0,100,"%"],["Mute in background","muted"]],
	[["New run difficulty","difficulty",R.DIFFICULTIES],["Show story on descent","stories"],["Auto-loot nearby coins & draughts","auto"],["Head bob","bob",0,100,"%"],["Camera shake","shake",0,100,"%"],["Hit flashes","flash"],["Blood and dismemberment","gore"],["Friendly fire in new hosted games","friendly"]],
	[["Input device","input",["Auto","Controller","Keyboard & mouse"]],["Mouse sensitivity","sensitivity",1,140,"%"],["Controller look speed","padlook",20,200,"%"],["On-screen touch controls","touch"],["Invert vertical look","invert"],["Toggle sprint","toggle"]],
	[],
	[["Minimap","minimap"],["Damage numbers","numbers"],["Party nametags","names"],["Crosshair","cross",["Diamond","Dot","Large","Hidden"]],["Show controls","tips"],["Show frame rate","fps"]],
	[["PS2 horror shader","ps2"],["Lens distortion","distortion"],["Film grain","grain"]]
]
func settings():
	frame(93,38,1094,644)
	text("Settings",136,55,880,67,48,IVORY,HEAD)
	for i in TABS.size():
		btn(TABS[i],136+i*145,134,140,43,switch_tab.bind(i),tab==i,20)
	if tab==4:
		for i in p.keys.size():
			var k=p.keys.keys()[i]
			var x=155+i/14*505
			var y=192+i%14*28
			text(k,x,y,222,27,20)
			btn("Press a key" if wait_key==k else p.key(k),x+218,y,235,27,listen.bind(k),wait_key==k,19)
		text("Select an action, then press a key or mouse button. Esc cancels. Keys 1–6 select weapons.",135,618,996,26,18,PALE,BODY,1)
	else:
		for i in ROWS[tab].size():
			var row=ROWS[tab][i]
			var k=row[1]
			var y=199+i*49
			if i%2==0: box(135,y,1007,46,Color("251f19"))
			text(row[0],160,y,480,45,22)
			if row.size()==2:
				btn("On" if p.o[k] else "Off",913,y+4,190,37,change.bind(k,not p.o[k]),p.o[k])
			elif row.size()==3:
				var n=p.o[k]
				btn("‹",726,y+4,49,37,change.bind(k,posmod(n-1,row[2].size())),false,27)
				text(row[2][n],782,y,265,45,21,GOLD,BODY,1)
				btn("›",1054,y+4,49,37,change.bind(k,(n+1)%row[2].size()),false,27)
			else:
				var s=HSlider.new()
				s.min_value=row[2]
				s.max_value=row[3]
				s.value=p.o[k]
				s.add_theme_stylebox_override("slider",skin(Color("31291f"),BRASS,1))
				s.get_theme_stylebox("slider").content_margin_top=7
				for key in ["grabber_area","grabber_area_highlight"]: s.add_theme_stylebox_override(key,skin(Color("c08f50")))
				place(s,681,y+5,308,35)
				var l=text(str(int(s.value))+row[4],995,y,110,45,21,GOLD,BODY,2)
				s.value_changed.connect(adjust.bind(k,l,row[4]))
				s.drag_ended.connect(func(_b): p.save())
		if tab==6:
			var sample=TextureRect.new()
			sample.texture=preload("res://assets/crypt.png")
			sample.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			sample.texture_filter=TEXTURE_FILTER_NEAREST
			box(681,356,424,240,INK,BRASS,1)
			place(sample,685,359,416,234)
			if p.o.ps2:
				var m=ShaderMaterial.new()
				m.shader=preload("res://ui/horror.gdshader")
				m.set_shader_parameter("preview",true)
				m.set_shader_parameter("distortion",p.o.distortion)
				m.set_shader_parameter("grain",p.o.grain)
				sample.material=m
			text("THE CRYPTS",163,377,483,45,23,GOLD,SERIF)
			text("The PS2 filter deepens shadows and gives the world a coarse, low-resolution finish.\n\nTurn off lens distortion to remove the curved edges, image drift and colour separation.",164,428,467,141,21,PALE,BODY,0,true)
		if tab==3:
			line(161,379,935)
			text("Change keyboard and mouse buttons under Key bindings.\nHold to strike repeatedly or draw a bow. Release to shoot. Scroll to change weapons.",166,408,930,82,22,PALE,BODY,0,true)
	line(136,607,1007)
	btn("Done",954,619,187,43,app.back,true,19,"",SERIF)
	btn("Reset this tab",137,619,211,43,reset_options)

func switch_tab(i):
	tab=i
	wait_key=""
	refresh_later()

func change(k,v):
	p.o[k]=v
	p.apply(k in ["window","size"])
	p.save()
	refresh_later()

func adjust(n,k,l,suffix):
	l.text=str(int(n))+suffix
	p.o[k]=int(n)
	p.apply()
	app.audio.volume()

func reset_options():
	if tab==4: p.keys=p.BINDINGS.duplicate()
	for row in ROWS[tab]: p.o[row[1]]=p.DEFAULTS[row[1]]
	p.apply(tab==0)
	app.audio.volume()
	p.save()
	refresh_later()

func listen(k):
	wait_key=k
	refresh_later()

func refresh_later():
	if not dirty:
		dirty=true
		app.refresh.call_deferred()
