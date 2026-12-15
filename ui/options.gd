extends "res://ui/panel.gd"

var tab=0
const TABS=["Display","Sound","Gameplay","Controls","Key bindings","Interface","PS2","Controller"]
const ROWS=[
	[["Window mode","window",["Windowed","Borderless","Fullscreen"]],["Window size","size",["960 × 540","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440","1280 × 800"]],["Vertical sync","vsync"],["Frame limit","limit",["30","60","90","120","144","Unlimited","40","45"]],["3D resolution","scale",["50%","75%","100%"]],["Edge smoothing","aa",["Off","MSAA 2×","MSAA 4×","MSAA 8×"]],["Torch brightness","light",40,180,"%"],["Field of view","fov",55,105,"°"]],
	[["Master volume","master",0,100,"%"],["Music","music",0,100,"%"],["Effects","sounds",0,100,"%"],["Ambience","ambience",0,100,"%"],["Menu sounds","ui",0,100,"%"],["Mute in background","muted"]],
	[["New run difficulty","difficulty",R.DIFFICULTIES],["Show story on descent","stories"],["Auto-loot nearby coins & draughts","auto"],["Head bob","bob",0,100,"%"],["Camera shake","shake",0,100,"%"],["Hit flashes","flash"],["Blood and dismemberment","gore"],["Friendly fire in new hosted games","friendly"]],
	[["Input device","input",["Auto","Controller","Keyboard & mouse"]],["Mouse sensitivity","sensitivity",1,140,"%"],["On-screen touch controls","touch"],["Invert mouse Y axis","invert"],["Toggle sprint","toggle"]],
	[],
	[["Minimap","minimap"],["Damage numbers","numbers"],["Party nametags","names"],["Crosshair","cross",["Diamond","Dot","Large","Hidden"]],["Show controls","tips"],["Show frame rate","fps"]],
	[["PS2 horror shader","ps2"],["Lens distortion","distortion"],["Film grain","grain"]],
	[["Button layout","scheme",["Standard","Bumper attack","Left trigger attack","Custom"]],["Swap sticks and stick clicks","swap"],["Look speed","padlook",20,200,"%"],["Look response","curve",["Linear","Balanced","Fine aim"]],["Aim speed while drawing or guarding","precision",20,100,"%"],["Movement deadzone","movedead",5,40,"%"],["Camera deadzone","lookdead",5,40,"%"],["Invert controller Y axis","padinvert"],["Toggle sneak on land","crouch"],["Vibration","rumble",0,100,"%"]]
]
func settings():
	frame(93,38,1094,644)
	text("Settings",136,55,880,67,48,IVORY,HEAD)
	var x_tab=136
	for i in TABS.size():
		# Keep the PS2 preview at the right edge of the tab strip.
		var id=[0,1,2,3,7,4,5,6][i]
		var width=[120,105,126,124,147,150,126,114][i]
		btn(TABS[id],x_tab,134,width-5,43,switch_tab.bind(id),tab==id,20)
		x_tab+=width
	if tab==4:
		for i in p.keys.size():
			var k=p.keys.keys()[i]
			var x=155+i/13*505
			var y=190+i%13*29
			text(k,x,y,222,27,20)
			btn("Press a key" if wait_key==k else p.key(k),x+218,y,235,27,listen.bind(k),wait_key==k,19)
		text("Select an action, then press a key or mouse button. Esc cancels. Keys 1–6 select weapons.",135,572,996,28,18,PALE,BODY,1)
	else:
		for i in ROWS[tab].size():
			var row=ROWS[tab][i]
			var k=row[1]
			var y=(185+i*41 if tab==7 else 199+i*49)
			if i%2==0: box(135,y,1007,40 if tab==7 else 46,Color("251f19"))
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
			line(161,458,935)
			var controller=p.pad
			text("Field controls",161,464,420,32,23,GOLD,HEAD)
			for i in 3:
				var row=[["Move","Sprint","Jump","Sneak"],["Look","Use","Offhand","Coat"],["Attack","Block","Cast","Cast left"]][i]
				var parts=PackedStringArray()
				for k in row:
					var glyph="LS" if k=="Move" else ("RS" if k=="Look" else controller.label(k))
					if p.o.swap and k in ["Move","Look"]: glyph="LS" if k=="Look" else "RS"
					parts.append(glyph+"  "+k)
				text("    ".join(parts),161,496+i*30,523,30,19,IVORY)
			text(controller.label("Previous")+"  /  "+controller.label("Next")+"    Change weapon",702,464,435,32,19,IVORY)
			text(controller.label("Quick heal")+"  /  "+controller.label("Quick mana")+"    Health / mana",702,496,435,30,19,IVORY)
			text("Tap View    Open pack",702,526,435,30,19,IVORY)
			text("Hold View    Show shortcuts",702,556,435,30,19,IVORY)
		if tab==7:
			btn("Customize buttons",865,67,273,41,app.show_page.bind("pad_bindings"),false,21)
			var summary="    ".join([p.pad.label("Attack")+"  Attack",p.pad.label("Block")+"  Guard",p.pad.label("Cast")+"  Cast",p.pad.label("Cast left")+"  Cast left"])
			text(summary,355,619,593,43,19,GOLD,BODY,1)
	line(136,607,1007)
	btn("Done",954,619,187,43,app.back,true,19,"",SERIF)
	btn("Reset this tab",137,619,211,43,reset_options)

func pad_bindings():
	frame(93,38,1094,644)
	text("Controller bindings",136,53,870,64,46,IVORY,HEAD)
	text("Gameplay only    /    Menu and View are reserved",522,66,611,44,18,PALE,BODY,2)
	line(136,127,1007)
	var pad=p.pad
	var actions=["Attack","Block","Cast","Cast left","Previous","Next","Coat","Use","Jump","Sneak","Sprint","Offhand","Quick heal","Quick mana"]
	var labels={"Previous":"Previous weapon","Next":"Next weapon","Coat":"Light arrow","Cast":"Cast right","Block":"Guard"}
	var dirs={"↑":"D-pad up","↓":"D-pad down","←":"D-pad left","→":"D-pad right"}
	for i in actions.size():
		var action=actions[i]
		var x=138+i/7*516
		var y=146+i%7*53
		if i%2==0: box(x,y,486,48,Color("251f19"))
		text(labels.get(action,action),x+17,y,253,48,22)
		var k=pad.label(action)
		var waiting=pad.learning==action
		var b=btn("Press button" if waiting else dirs.get(k,k),x+268,y+4,205,40,pad.choose_button.bind(action),waiting,21)
		tag(b,"binding:"+action)
		b.disabled=pad.learning!="" and not waiting
	line(136,525,1007)
	if pad.learning=="":
		text("Choose an action, then press a button or trigger. Assigned buttons swap places.",155,543,975,40,21,PALE,BODY,1)
	else:
		text("Assigning "+labels.get(pad.learning,pad.learning)+"    /    Press Menu or Esc to cancel",141,543,995,40,21,GOLD,BODY,1)
	btn("Reset bindings",137,612,218,45,reset_bindings)
	btn("Cancel" if pad.learning!="" else "Done",930,612,210,45,app.back,true,20)
	text("View    Pack and shortcuts       •       Menu    Pause",360,612,565,45,19,GOLD,BODY,1)

func reset_bindings():
	p.custom.clear()
	p.o.scheme=0
	p.o.swap=false
	p.pad.choose_button("")
	p.save()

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
	if tab==7: p.custom.clear()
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
