extends Control

const G = preload("res://ui/glyphs.gd")
const R = preload("res://game/rules.gd")
const HEAD = preload("res://assets/pirataone.ttf")
const SERIF = preload("res://assets/cinzel.ttf")
const BODY = preload("res://assets/alegreyasans.ttf")
const ART = preload("res://assets/castle.png")
const IVORY = Color("eadbc1")
const GOLD = Color("d2b17e")
const PALE = Color("b6a897")
const TEAL = Color("b4c1a4")
const RED = Color("d78665")
const BRASS = Color("715a42")
const INK = Color("100f0d")
const PANEL = Color("241f1a")
var app
var p

var preview
var preview_item=false
var clock=0.0
var highlighted=-1
var first_button
var wait_key=""
var dirty=false
var last_hover=-500

func pad_on():
	return p!=null and p.pad!=null and p.pad.active

# Every interactive control gets a stable address across menu rebuilds. Give
# moving entries (inventory items, spells, etc.) a key independent of position.
func tag(v,id,role="",index=-1,preferred=false):
	v.set_meta("pad_id",id)
	v.set_meta("pad_role",role)
	v.set_meta("pad_index",index)
	v.set_meta("pad_default",preferred)
	return v

func on_inspect(v,fn):
	v.focus_entered.connect(fn)
	v.mouse_entered.connect(func():
		if not pad_on(): fn.call())

func alt_label(v,caption):
	v.set_meta("mouse_text",v.text)
	v.set_meta("pad_text",caption)
	return v

func command_hint(v,format,commands):
	v.set_meta("hint_format",format)
	v.set_meta("hint_keys",commands)
	refresh_hint(v)
	return v

func refresh_hint(v):
	var keys=[]
	var directions={"↑":"D-pad up","↓":"D-pad down","←":"D-pad left","→":"D-pad right"}
	for command in v.get_meta("hint_keys"):
		var hint=p.hint(command)
		keys.append(directions.get(hint,hint))
	v.text=v.get_meta("hint_format")%keys

func place(v,x,y,w,h,root=self):
	root.add_child(v)
	v.position=Vector2(x,y)
	v.size=Vector2(w,h)
	return v

func skin(bg,border=Color.TRANSPARENT,b=0,pad=0):
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(b)
	s.content_margin_left=pad
	s.content_margin_right=pad
	s.content_margin_top=0
	s.content_margin_bottom=0
	return s

func box(x,y,w,h,c,bd=Color.TRANSPARENT,b=0,root=self):
	var v=Panel.new()
	v.mouse_filter=MOUSE_FILTER_IGNORE
	v.add_theme_stylebox_override("panel",skin(c,bd,b))
	return place(v,x,y,w,h,root)

func text(s,x,y,w,h=32,fs=22,col=IVORY,font=BODY,align=0,wrap=false,root=self):
	var v=Label.new()
	v.mouse_filter=MOUSE_FILTER_IGNORE
	v.text=str(s)
	v.add_theme_font_override("font",font)
	v.add_theme_font_size_override("font_size",fs)
	v.add_theme_color_override("font_color",col)
	v.add_theme_color_override("font_shadow_color",Color("000000b8"))
	v.add_theme_constant_override("shadow_offset_y",2)
	v.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	v.horizontal_alignment=align
	if wrap:
		v.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.clip_text=true
	return place(v,x,y,w,h,root)

func icon(k,x,y,s=32,root=self):
	var v=TextureRect.new()
	v.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if k in G.OBJECT_IDS else (TEXTURE_FILTER_LINEAR if k in G.Book.STROKES else TEXTURE_FILTER_NEAREST)
	v.texture=G.icon(k)
	v.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	v.mouse_filter=MOUSE_FILTER_IGNORE
	return place(v,x,y,s,s,root)

func btn(s,x,y,w,h,fn,chosen=false,fs=21,glyph="",font=BODY):
	var v=Button.new()
	v.text=s
	v.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	v.add_theme_font_override("font",font)
	v.add_theme_font_size_override("font_size",fs)
	v.add_theme_color_override("font_color",GOLD if chosen else IVORY)
	v.add_theme_color_override("font_hover_color",Color("fff4c5"))
	v.add_theme_color_override("font_focus_color",GOLD)
	v.add_theme_color_override("font_disabled_color",Color("877e73"))
	var pad=10 if glyph=="" else 46
	v.add_theme_stylebox_override("normal",skin(Color("52251c") if chosen else Color("221e19"),GOLD if chosen else Color("5b4b3b"),1,pad))
	v.add_theme_stylebox_override("hover",skin(Color("473122"),GOLD,1,pad))
	v.add_theme_stylebox_override("pressed",skin(Color("62382a"),IVORY,2,pad))
	v.add_theme_stylebox_override("disabled",skin(Color("181613"),Color("343027"),1,pad))
	v.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,Color("ad8c59"),1))
	v.mouse_entered.connect(func():
		var now=Time.get_ticks_msec()
		if not pad_on() and not v.disabled and now-last_hover>80:
			app.audio.play("hover",.26)
			last_hover=now)
	v.pressed.connect(func():
		app.audio.play("select",.57)
		fn.call())
	place(v,x,y,w,h)
	if glyph!="":
		icon(glyph,10,(h-30)*.5,30,v)
		v.alignment=HORIZONTAL_ALIGNMENT_LEFT
	if not first_button: first_button=v
	return v

func field(value,x,y,w,max_len,placeholder=""):
	var v=LineEdit.new()
	v.text=value
	v.placeholder_text=placeholder
	v.max_length=max_len
	v.add_theme_font_override("font",BODY)
	v.add_theme_font_size_override("font_size",24)
	v.add_theme_color_override("font_color",IVORY)
	v.add_theme_stylebox_override("normal",skin(Color("110f0c"),BRASS,1,13))
	v.add_theme_stylebox_override("focus",skin(Color("191410"),GOLD,1,13))
	return place(v,x,y,w,45)

func jewel(x,y,r=5,c=GOLD):
	var d=box(0,0,r*2,r*2,c)
	d.pivot_offset=Vector2(r,r)
	d.position=Vector2(x-r,y-r)
	d.rotation=PI*.25

func line(x,y,w):
	box(x,y,w,1,BRASS)
	jewel(x,y,2)
	jewel(x+w,y,2)

func frame(x,y,w,h):
	box(x-5,y-5,w+10,h+10,Color("090806ed"),Color("301f1b"),2)
	var backing=ColorRect.new()
	backing.mouse_filter=MOUSE_FILTER_IGNORE
	backing.material=ShaderMaterial.new()
	backing.material.shader=preload("res://ui/stock.gdshader")
	place(backing,x,y,w,h)
	box(x,y,w,h,Color.TRANSPARENT,BRASS,1)
	box(x+5,y+5,w-10,h-10,Color.TRANSPARENT,Color("493b2b"),1)
	for u in [x+5,x+w-5]:
		for v in [y+5,y+h-5]:
			jewel(u,v,6,BRASS)
			jewel(u,v,4,INK)
			jewel(u,v,2,GOLD)
			var dx=1 if u<x+w*.5 else -1
			var dy=1 if v<y+h*.5 else -1
			for i in [1,2,3]:
				jewel(u+dx*i*5,v+dy*i*5,3 if i==2 else 1.7,GOLD)
			box(u-1 if u<x+w*.5 else u-24,v,25,1,GOLD)
			box(u,v-1 if v<y+h*.5 else v-24,1,25,GOLD)

func heading(s,sub=""):
	text(s,190,58,900,64,49,IVORY,HEAD,1)
	if sub!="": text(sub,180,119,920,32,21,PALE,BODY,1)

func nav(s,x,y,w,h,target,selected=false,fs=21):
	return btn(s,x,y,w,h,app.show_page.bind(target),selected,fs)

func bottom(label="Back"):
	btn(label,184,589,184,49,app.back,false,20,"",SERIF)

func model_view(v,x,y,w,h,item=false,miniature=false,parent=self):
	var pane=SubViewportContainer.new()
	pane.stretch=true
	pane.mouse_filter=MOUSE_FILTER_IGNORE
	place(pane,x,y,w,h,parent)
	var vp=SubViewport.new()
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.size=Vector2i(w,h)
	pane.add_child(vp)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.69 if miniature else (1.84 if item else 2.46)
	vp.add_child(cam)
	cam.position=Vector3(0,0 if item else 1.08,3)
	cam.current=true
	var light=DirectionalLight3D.new()
	vp.add_child(light)
	light.rotation_degrees=Vector3(-38,36,0)
	light.light_energy=1.5
	var fill=DirectionalLight3D.new()
	vp.add_child(fill)
	fill.rotation_degrees=Vector3(-28,-142,0)
	fill.light_color=Color("adc1c6")
	vp.add_child(v)
	if miniature:
		v.rotation=Vector3(-.16,-.41,.66 if v.get_meta("kind","") in ["sword","dagger","saber","wand","knife","kukri","axe","greatsword","staff","bow","scepter","mace","torch"] else .08)
		light.light_energy=2.4
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		return
	preview=v
	preview_item=item

func _process(dt):
	clock+=dt
	if is_instance_valid(preview):
		if preview_item:
			preview.rotation=Vector3(-.12,clock*.7,.14)
		else:
			preview.rotation.y=-.21+sin(clock*.65)*.23
			app.models.animate(preview,clock,0,0,0)
	if visible: queue_redraw()

func _draw():
	if not app: return
	# The controls sit in the centred 16:9 safe area. Artwork and dimming
	# extend to the viewport edges on taller and ultrawide screens.
	var screen_rect=Rect2(-position,get_viewport_rect().size)
	if not app.run:
		var cover=maxf(screen_rect.size.x/1280.,screen_rect.size.y/720.)
		var extent=Vector2(1280,720)*cover
		draw_texture_rect(ART,Rect2(screen_rect.get_center()-extent*.5,extent),false)
	if app.screen!="title": draw_rect(screen_rect,Color("0b08067a") if not app.run else Color("0e0b086c"))
	if app.screen!="title": return
	for i in 37:
		var k=fmod(i*.331+clock*.025,.99)
		var pt=Vector2(fmod(i*317.0+sin(clock*.38+i)*17+1400,1280),705-k*550)
		var opacity=sin(k*PI)*(.18+.14*sin(i*73+clock*1.6))
		draw_rect(Rect2(pt,Vector2(2,2)),Color(.93,.78,.57,opacity))
	var y=title_y()+maxi(0,highlighted)*57
	for i in 356:
		var ink=Color("793224")
		ink.a=(1.-absf(i-113)/250.)*.68
		draw_rect(Rect2(100+i,y+3+sin(i*27)*1.7,1,43+cos(i*39)*2.8),ink)
		ink.a*=.69
		draw_rect(Rect2(100+i,y,1,1),ink)
		draw_rect(Rect2(100+i,y+49,1,1),ink)
	var point=Vector2(136+sin(clock*2)*3,y+25)
	var arrow=PackedVector2Array([point+Vector2(-11,-9),point+Vector2(5,0),point+Vector2(-11,9),point+Vector2(-6,0)])
	draw_colored_polygon(arrow,GOLD)
	draw_line(point-Vector2(36,0),point+Vector2(12,0),GOLD,1.2,true)

func thumbnail(item,x,y,size,parent):
	var thumb=icon("star",x,y,size,parent)
	thumb.texture=G.loot(item)
	thumb.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func title_y():
	return 270 if app.can_continue() else 287
