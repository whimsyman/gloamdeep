extends Control
const Belfry=preload("res://world/belfry.gd")
const G=preload("res://ui/glyphs.gd")
const R=preload("res://game/rules.gd")
const Catalog=preload("res://game/catalog.gd")
const HEAD=preload("res://assets/pirataone.ttf")
const FONT=preload("res://assets/alegreyasans.ttf")
const ROMAN=preload("res://assets/cinzel.ttf")
const GOLD=Color("dcb97f")
const PALE=Color("f2e4c9")
const DIM=Color("b8aa96")
const TEAL=Color("87ded0")
const RED=Color("ff9273")
const EDGE=Color("816748")
const INK=Color("100d0b")
const OXIDE=Color("4b3929")
const WATER=Color("476f77")
const LAVA=Color("bf572d")
const TRADER=Color("b4ea99")
const DOOR=Color("e8ac72")
const COMPACT_KEYS={"Wheel up":"W+","Wheel down":"W−","Mouse 4":"M4","Mouse 5":"M5","Escape":"Esc","Space":"Spc","Backspace":"Bk","Enter":"Ent","Delete":"Del","PageUp":"Pg↑","PageDown":"Pg↓","Shift":"Sh","Ctrl":"Ctl","Left":"←","Right":"→","Up":"↑","Down":"↓"}
const ROLES={"stash":"Storage","rest":"Inn","portal":"Descent","merchant":"Merchant","pedlar":"Pedlar","herbalist":"Herbalist","smith":"Smith","healer":"Healer","scholar":"Archivist"}
var app
var p
var messages=[]
var hits=[]
var title_time=0.0
var ping_t=0.0
var ping=Vector3.ZERO
var hit_t=0.0
var stock: ImageTexture

func _ready():
	# A small reusable piece of mottled leather beneath the brass trim.
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat=TEXTURE_REPEAT_ENABLED
	var rng=RandomNumberGenerator.new()
	rng.seed=541
	var grain=Image.create(144,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		var ridge=rng.randf_range(-.06,.06)
		for x in 144:
			var t=rng.randf()*.46+ridge+.16*sin(x*.044+y*.065)
			grain.set_pixel(x,y,Color("100e0ce6").lerp(Color("362b20f4"),t))
	for i in 64:
		var x=rng.randi_range(0,133)
		var y=rng.randi_range(0,94)
		for j in rng.randi_range(1,10):
			if rng.randf()<.68: grain.set_pixel(x+j,y+(j>>3),Color("433425ee") if i%3==0 else Color("0c0a09ee"))
	stock=ImageTexture.create_from_image(grain)

func tell(s):
	messages.push_front([s,3.1])
	if messages.size()>3: messages.pop_back()

func damage(pos,n,crit):
	hit_t=.16
	if p.o.numbers: hits.append([pos+Vector3.UP*1.52,n,crit,.86])

func _process(dt):
	for list in [hits,messages]:
		for e in list: e[-1]-=dt
		while list.size()>0 and list[-1][-1]<=0: list.pop_back()
	title_time=maxf(0,title_time-dt)
	ping_t=maxf(0,ping_t-dt)
	hit_t=maxf(0,hit_t-dt)
	queue_redraw()

func label(msg,x,y,w=180,fs=20,c=PALE,align=0,font=FONT):
	var at=Vector2(roundf(x),roundf(y))
	var s=str(msg)
	draw_string_outline(font,at,s,align,w,fs,4,Color(.025,.02,.018,c.a*.94))
	draw_string(font,at,s,align,w,fs,c)

func fitted(msg,x,y,w,fs=20,c=PALE,align=0,font=FONT):
	var width=font.get_string_size(msg,0,-1,fs).x
	if width>w: fs=maxi(12,floori(fs*w/width))
	label(msg,x,y,w,fs,c,align,font)

func sprite(k,x,y,size):
	draw_texture_rect(G.icon(k),Rect2(x,y,size,size),false)

func diamond(c,pt,size,tint):
	var u=Vector2.UP*size
	var v=Vector2.RIGHT*size
	c.draw_colored_polygon(PackedVector2Array([pt+u,pt+v,pt-u,pt-v]),tint)

func frame(x,y,w,h,edge=EDGE):
	var area=Rect2(x,y,w,h)
	draw_rect(area.grow(1),Color("050302ce"),false,3)
	draw_texture_rect(stock,area,true)
	draw_rect(area,edge,false,1)
	draw_rect(area.grow(-4),OXIDE,false,1)
	var detail=w>100 and h>58
	for i in [-1,1]:
		for j in [-1,1]:
			var corner=area.get_center()-Vector2(i*(w*.5-4),j*(h*.5-4))
			draw_line(corner,corner+Vector2(i*(18 if detail else 8),0),edge)
			draw_line(corner,corner+Vector2(0,j*(16 if detail else 8)),edge)
			diamond(self,corner,5 if detail else 3,edge)
			if detail:
				diamond(self,corner,3.5,INK)
				diamond(self,corner,1.8,GOLD)
				diamond(self,corner+Vector2(4*i,4*j),1.6,edge)

func keycap(action,x,y,w=24):
	var k=p.hint(action)
	if w<40: k=COMPACT_KEYS.get(k,k)
	key_glyph(k,x,y,w)

func key_glyph(k,x,y,w):
	if p.pad.active and p.pad.Family.draw_mark(self,Vector2(x+w*.5,y+10.5),k,7.4,true): return
	draw_rect(Rect2(x,y,w,21),Color("241e18ed"))
	draw_rect(Rect2(x,y,w,21),EDGE,false,1)
	draw_line(Vector2(x+2,y+19),Vector2(x+w-2,y+19),OXIDE)
	var arrow=["↑","→","↓","←"].find(k.right(1))
	if arrow<0:
		fitted(k,x+1,y+16,w-2,17,GOLD,1)
		return
	var center=Vector2(x+w*.5,y+10.5)
	if k.length()>1:
		fitted(k.left(-1),x+2,y+16,w-20,17,GOLD,1)
		center.x=x+w-12
	var d=Vector2.UP.rotated(arrow*PI*.5)
	draw_line(center-d*6,center+d*6,GOLD,2,true)
	for side in [-1,1]: draw_line(center+d*6,center+d.orthogonal()*side*5,GOLD,2,true)

func gauge(rect:Rect2,value,cap,c,ticks=false):
	draw_rect(rect.grow(2),INK)
	draw_rect(rect.grow(1),EDGE,false,1)
	var filled=clampf(float(value)/cap,0,1)
	if filled>0:
		var fill=Rect2(rect.position,Vector2(rect.size.x*filled,rect.size.y))
		draw_rect(fill,c.darkened(.32))
		draw_rect(Rect2(fill.position,Vector2(fill.size.x,rect.size.y*.58)),c)
		draw_rect(Rect2(fill.position,Vector2(fill.size.x,1.5)),c.lightened(.35))
		draw_line(Vector2(fill.end.x,fill.position.y),fill.end,c.lightened(.18))
	if ticks:
		for i in 3:
			var t=rect.position+Vector2(rect.size.x*(i+1)*.25,0)
			draw_line(t,t+Vector2(0,4),Color("190e0aa0"))

func bar(y,value,cap,c,s):
	gauge(Rect2(61,y,215,13),value,cap,c,true)
	label("%d / %d"%[floori(maxf(value,0)) if s=="mana" else ceili(maxf(value,0)),cap],63,y+13,207,17,PALE,2)
	sprite(s,30,y-5,23)

func _draw():
	if not app: return
	var r=app.run
	if r and app.screen=="play":
		gameplay(r)
	for i in (messages.size() if app.screen=="play" else mini(1,messages.size())):
		var a=messages[i]
		if app.screen=="play":
			fitted(a[0],27,516-26*i,535,20,Color(PALE,minf(1,a[1]*2.0)),0)
		else:
			fitted(a[0],176,706,928,20,Color(PALE,minf(1,a[1]*2.0)),1)

func gameplay(r):
	var a=r.h
	if r.immersed>0:
		draw_rect(Rect2(-position,size+2*position),Color(.04,.24,.32,r.immersed*.24))
		gauge(Rect2(505,518,270,6),a.breath,18.0,TEAL if a.breath>5 else RED,false)
		label("Breath   %d s"%ceili(a.breath),480,509,320,19,PALE,1)
	if a.hurt>0 and p.o.flash:
		draw_rect(Rect2(-position,size+2*position),Color(.82,.05,.015,a.hurt*.24))
	overhead(r,a)
	if a.hp<=0:
		draw_rect(Rect2(-position,size+2*position),Color("180a148d"))
		label("Fallen   /   Waiting for a companion",320,340,640,28,PALE,1)
	else:
		reticle(r,a)
		states(a)
	draw_set_transform(Vector2(0,-position.y))
	location(r)
	target_name(r,a)
	draw_set_transform(Vector2.ZERO)
	for hit in hits:
		if not r.cam.is_position_behind(hit[0]):
			var at=r.cam.unproject_position(hit[0])-position
			var opacity=minf(1,hit[3]*3)
			label(str(hit[1]),at.x-60,at.y-65*(.86-hit[3]),120,32 if hit[2] else 25,Color(GOLD if hit[2] else PALE,opacity),1)
	draw_set_transform(Vector2(0,-position.y))
	if p.o.minimap:
		frame(1083,19,176,176)
		map_draw(self,Rect2(1091,27,160,160),false)
		if p.o.tips: keycap("Map",1127,184,88)
	draw_set_transform(Vector2(0,position.y))
	vitals(a)
	weapons(a)
	actions(a)
	draw_set_transform(Vector2.ZERO)
	if p.pad.view_down and p.pad.view_age>=.21: shortcuts(a)

func shortcuts(a):
	if p.pad.wheel_open():
		spell_wheel(a)
		return
	frame(374,158,532,307,GOLD)
	label("Field shortcuts",404,204,472,34,PALE,1,HEAD)
	for side in [-1,1]:
		var at=Vector2(640+side*121,192)
		draw_line(at,at+Vector2(97*side,0),EDGE)
		diamond(self,at,4,GOLD)
	var commands=["Next spell","Next left spell","Map","Loadout","Hero","Skills","Journal","Signal"]
	var captions=["Cycle right spell","Cycle left spell","Map","Loadout","Hero","Skills","Journal","Signal party"]
	for i in commands.size():
		var x=401+249*(i/4)
		var y=225+43*(i%4)
		if i%4>0: draw_line(Vector2(x,y-5),Vector2(x+225,y-5),OXIDE)
		var k=p.pad.cap(p.pad.CHORD.find_key(commands[i]))
		key_glyph(k,x+6,y+5,31)
		label(captions[i],x+50,y+22,167,21)
	draw_line(Vector2(640,226),Vector2(640,389),EDGE)
	draw_line(Vector2(395,400),Vector2(885,400),EDGE)
	for i in 2:
		var spell=a.spell if i==0 else a.get("spell_l",-1)
		var x=406+249*i
		if spell>=0: sprite(R.SPELLS[spell],x,414,26)
		fitted(R.SPELL_NAMES[spell] if spell>=0 else "Empty left hand",x+36,434,184,20,GOLD)

func spell_wheel(a):
	var pad=p.pad
	var center=Vector2(485,318)
	var pages=ceili(a.spells.size()/8.0)
	var slot=pad.wheel_spell()
	frame(278,113,724,420,GOLD)
	draw_line(Vector2(686,135),Vector2(686,511),EDGE)
	draw_circle(center,172,Color("0c0a09"),true,-1,true)
	for radius in [167,172,119,115,93,90]:
		draw_arc(center,radius,0,TAU,96,EDGE,1.25,true)
	for j in 64:
		var dir=Vector2.UP.rotated(TAU*j/64)
		draw_line(center+dir*168,center+dir*(157 if j%4==0 else 164),GOLD if j%8==0 else EDGE,1,true)
	for j in 8:
		var i=pad.wheel_page*8+j
		var spell=a.spells[i] if i<a.spells.size() else -1
		var angle=TAU*j/8-PI*.5
		var d=Vector2.RIGHT.rotated(angle)
		var pos=center+d*138
		var active=j==pad.wheel_slot and spell>=0
		var tint=R.Book.colors(R.SPELLS[spell]) if spell>=0 else EDGE
		var cut=d.rotated(PI/8)
		draw_line(center+cut*99,center+cut*165,EDGE,1,true)
		if active:
			draw_arc(center,138,angle-.37,angle+.37,16,Color(tint,.18),51,true)
			draw_arc(center,164,angle-.37,angle+.37,16,tint,3,true)
			diamond(self,center+d*100,6,tint)
		if spell<0:
			diamond(self,pos,4,EDGE)
			continue
		sprite(R.SPELLS[spell],pos.x-19,pos.y-19,38)
		var signum=("LR" if a.spell==a.spell_l else ("L" if a.spell_l==spell else "R"))
		if spell in [a.spell,a.spell_l]:
			var point=pos+Vector2(21,13)
			draw_circle(point,12,INK,true,-1,true)
			label(signum,point.x-14,point.y+6,28,16,TEAL if a.spell_l==spell else GOLD,1)
	if slot>=0:
		sprite(R.SPELLS[slot],center.x-21,center.y-51,42)
		fitted(R.SPELL_NAMES[slot],center.x-84,center.y+18,168,22,PALE,1)
		label("18 HP" if slot==20 else "%d MP"%R.cost(a,slot),center.x-72,center.y+44,144,19,RED if slot==20 else TEAL,1)
	else:
		label("Spells",center.x-70,center.y-4,140,30,PALE,1,HEAD)
		label(("LS" if p.o.swap else "RS")+"   Point",center.x-72,center.y+26,144,20,GOLD,1)
	label("%s     %d / %d     %s"%[pad.cap("prev"),pad.wheel_page+1,pages,pad.cap("next")],331,517,308,19,GOLD,1)
	label("Field shortcuts",696,164,293,31,PALE,1,HEAD)
	var names=["Cycle right","Cycle left","Map","Loadout","Hero","Skills","Journal","Signal"]
	for j in 8:
		var btn=["up","down","left","right","y","back","x","accept"][j]
		var y=186+32*j
		key_glyph(pad.cap(btn),731,y,34)
		label(names[j],784,y+17,183,20)
	draw_line(Vector2(708,447),Vector2(979,447),EDGE)
	for j in 2:
		var x=710+j*144
		key_glyph(pad.cap("lt" if j==0 else "rt"),x,461,37)
		label("Left" if j==0 else "Right",x+45,478,90,20,TEAL if j==0 else GOLD)
		var item=a.spell_l if j==0 else a.spell
		fitted(R.SPELL_NAMES[item] if item>=0 else "Empty",x,509,132,19,PALE)

func _clue(r,world_pt,mark,ink):
	if r.cam.is_position_behind(world_pt): return
	var at=r.cam.unproject_position(world_pt)-position
	if not Rect2(48,97,1184,461).has_point(at): return
	var d=floori(r.flat(r.h.pos,world_pt))
	if d<2 and at.distance_to(Vector2(640,360))<70: return
	diamond(self,at,13,INK)
	diamond(self,at,11,ink)
	diamond(self,at,9,Color("201819"))
	draw_string(FONT,at+Vector2(-11,5),mark,1,22,16,ink)
	label("%d m"%d,at.x-31,at.y+29,62,16,ink,1)

func overhead(r,a):
	if a.sight>0:
		for o in r.objects:
			if o.used or o.kind not in ["trap","chest","cache","drop"] or r.flat(a.pos,o.pos)>16: continue
			_clue(r,o.pos+Vector3.UP*.67,"!" if o.kind=="trap" else "+",Color("ff9674") if o.kind=="trap" else GOLD)
		for j in r.world.features.size():
			var f=r.world.features[j]
			if r.feature_states[j]>0 and f.kind in ["stone","wall","book","chain","sconce","skull"] and r.flat(a.pos,f.pos)<16:
				_clue(r,f.base+Vector3.UP*1.37,"?",TEAL)
	for m in r.mobs:
		if m.hp<=0 or m.get("brand",0)<=0 or r.flat(a.pos,m.pos)>18: continue
		var pos=m.pos+Vector3.UP*1.95
		if not r.cam.is_position_behind(pos) and r.world.clear(a.pos,m.pos):
			var at=r.cam.unproject_position(pos)-position
			sprite("brand",at.x-14,at.y-28,28)
	for o in r.objects:
		if o.kind=="chime":
			var high=o.pos+Vector3.UP*2.38
			if high.distance_squared_to(a.pos)<121 and not r.cam.is_position_behind(high) and r.world.clear(a.pos,high):
				var spot=r.cam.unproject_position(high)-position
				label(Belfry.WORDS[o.voice],spot.x-65,spot.y,130,22,Color(Belfry.HUES[o.voice]),1)
			continue
		if o.used or not o.kind in ROLES or (not r.town and o.kind not in R.VILLAGERS): continue
		var pos=o.pos+Vector3.UP*2.16
		if r.cam.is_position_behind(pos) or pos.distance_to(a.pos)>11 or not r.world.clear(a.pos,pos): continue
		var at=r.cam.unproject_position(pos)-position
		label(ROLES[o.kind],at.x-82,at.y,164,19,GOLD,1)
	for id in r.actors:
		if id==r.me: continue
		var ally=r.actors[id]
		var pos=ally.pos+Vector3.UP*2.16
		if p.o.names and not r.cam.is_position_behind(pos) and r.world.clear(a.pos,pos):
			var at=r.cam.unproject_position(pos)-position
			fitted(ally.tag if ally.hp>0 else "Revive  •  "+ally.tag,at.x-115,at.y,230,21,TEAL if ally.hp>0 else RED,1)
			if ally.hp>0: gauge(Rect2(at.x-32,at.y+6,64,4),ally.hp,R.hp(ally),Color("509687"))

func reticle(r,a):
	var center=Vector2(640,360)
	var col=Color("fff4cc")
	if p.o.cross!=3:
		if p.o.cross==1:
			draw_circle(center,3,INK)
			draw_circle(center,2,col)
		else:
			for i in 4:
				var dir=Vector2.RIGHT.rotated(i*PI/2)
				var end=center+dir*(14 if p.o.cross==2 else 9)
				draw_line(center+dir*4,end,Color.BLACK,4)
				draw_line(center+dir*4,end,col,2)
	if hit_t>0:
		for i in 4:
			var u=Vector2.RIGHT.rotated(i*PI/2+PI/4)
			draw_line(center+u*8,center+u*16,GOLD,2)
	for mark in r.sigils:
		if r.flat(mark.pos,a.pos)<mark.radius:
			var left=clampf(mark.time/1.35,0,1)
			draw_arc(center,35,-PI/2,-PI/2+left*TAU,48,Color("ff6341"),4)
			label("DODGE",539,313,202,17,RED,1,ROMAN)
			break
	var prompt=r.prompt(a)
	if prompt!="":
		var kw=clampf(FONT.get_string_size(p.hint("Use"),0,-1,17).x+10,26,82)
		var w=minf(720,FONT.get_string_size(prompt,0,-1,22).x+kw+48)
		var x=roundf(640-w*.5)
		frame(x,410,w,42)
		keycap("Use",x+15,420,kw)
		fitted(prompt,x+25+kw,438,w-kw-39,22,PALE,1)

func location(r):
	frame(21,19,274,74)
	var at=Vector2(60,56)
	diamond(self,at,29,OXIDE)
	diamond(self,at,27,Color("170e0b"))
	draw_arc(at,22,0,TAU,48,EDGE,1)
	label("%02d"%r.depth,32,68,56,30,GOLD,1,HEAD)
	draw_line(Vector2(96,30),Vector2(96,82),OXIDE)
	diamond(self,Vector2(96,56),3,EDGE)
	var section_name=r.world.region
	if r.world.get("wing") and r.world.wing.has(r.world.cell(r.h.pos)): section_name=r.world.wing_name
	fitted(section_name,110,52,171,25,PALE,0,HEAD)
	label("Rest and resupply" if r.town else ("Defeat the warden" if r.ward else "Find the descent"),110,76,170,18,GOLD)
	if p.o.fps: label(str(Engine.get_frames_per_second())+" fps",24,119,140,18)

func choir_guide(r):
	var b=r.world.belfry
	var chest=Belfry.chest(r)
	if chest.is_empty(): return
	frame(426,18,428,86,EDGE)
	label(b.title,435,53,410,30,PALE,1,HEAD)
	if chest.score>=b.order.size():
		label("Vault unlocked",435,86,410,21,TEAL,1)
		return
	var stride=80
	for j in b.order.size():
		var voice=b.order[j]
		var x=640+(j-(b.order.size()-1)*.5)*stride
		var col=Color(Belfry.HUES[voice])
		if j<chest.score: col=col.darkened(.5)
		if j==chest.score:
			draw_line(Vector2(x-26,92),Vector2(x+26,92),GOLD,1.6)
			diamond(self,Vector2(x,92),3,GOLD)
		elif j<chest.score: diamond(self,Vector2(x,92),3,TEAL)
		label(Belfry.WORDS[voice],x-40,85,80,21,col,1)

func target_name(r,a):
	var target=r.find_target(a,12,.943)
	if target>=0:
		var m=r.mobs[target]
		var c=RED if m.wind>0 else PALE
		fitted(r.mob_name(m),440,53,400,30,c,1,HEAD)
		if m.kind=="harrow":
			label("IMMORTAL    /    HIDE",459,84,362,17,RED,1,ROMAN)
			return
		gauge(Rect2(501,66,278,8),m.hp,m.max,Color("b84632"),m.boss)
		for side in [-1,1]:
			var pt=Vector2(640+side*145,70)
			diamond(self,pt,8,INK)
			diamond(self,pt,6,EDGE)
			diamond(self,pt,3,GOLD if m.wind<=0 else RED)
		if m.wind>0: label("INCOMING",510,99,260,16,RED,1,ROMAN)
		elif m.get("stun",0)>0: label("STUNNED",510,99,260,16,TEAL,1,ROMAN)
	elif not r.town and not r.world.belfry.is_empty() and (r.world.cell(a.pos) in r.world.belfry.tiles or a.pos.distance_squared_to(r.world.belfry.gate)<12):
		choir_guide(r)
	elif title_time>0:
		var alpha=minf(title_time,1.0)
		var tint=Color(GOLD,alpha)
		for side in [-1,1]:
			var pt=Vector2(640+side*72,110)
			draw_line(pt,pt+Vector2(side*64,0),tint)
			diamond(self,pt,3,tint)
		label("SANCTUARY" if r.town else "FLOOR  %02d"%r.depth,390,116,500,18,tint,1,ROMAN)
		label(r.world.region,300,162,680,42,Color(PALE,alpha),1,HEAD)

func states(a):
	var tags=[]
	var c=TEAL
	var row=0
	for boon in [["glass",a.glass_time,"Aegis   %d"%a.glass],["gale",a.wind,"Tailwind"],["thread",a.sight,"Gold thread"]]:
		if boon[1]<=0: continue
		var y=218+31*row
		frame(1072,y,186,29)
		sprite(boon[0],1078,y+2,24)
		fitted(boon[2],1109,y+21,101,18,R.Book.colors(boon[0]))
		label("%ds"%ceili(boon[1]),1211,y+21,37,17,PALE,2)
		row+=1
	if a.dodge>0:
		tags.append("Dodging")
	elif a.stagger>0:
		tags.append("Staggered")
		c=RED
	elif a.riposte>0:
		tags.append(("Release guard   %.1fs" if a.guard else "Riposte   %.1fs")%a.riposte)
		c=GOLD
	elif a.parry>0:
		tags.append("Parry")
		c=GOLD
	elif a.guard:
		tags.append("Guarding")
		if a.dodge_cd<=.015 and a.st>=R.evade_cost(a):
			tags.append("[%s]  Dodge"%p.hint("Jump"))
		elif a.dodge_cd>0: tags.append("Dodge   %.1fs"%a.dodge_cd)
		if a.st<10: c=RED
	if a.stealth>0: tags.append("Veiled   %ds"%ceili(a.stealth))
	elif a.sneak: tags.append("Sneaking")
	if a.swimming: tags.append("Swim    [ "+p.hint("Jump")+" ]   Rise     [ "+p.hint("Sneak")+" ]   Dive")
	elif a.wet: tags.append("Wading")
	if a.draw>0: tags.append("Release to fire")
	if a.haste>0: tags.append("Haste   %ds"%ceili(a.haste))
	if not tags.is_empty():
		fitted("    •    ".join(tags),312,565,656,20,c,1)

func vitals(a):
	frame(19,571,277,129)
	fitted(a.tag,34,603,166,25,PALE,0,HEAD)
	label("LV  %d"%a.level,195,602,82,17,GOLD,2,ROMAN)
	bar(615,a.hp,R.hp(a),Color("b03c31"),"heart")
	bar(639,a.mp,R.mp(a),Color("397ba1"),"mana")
	bar(663,a.st,R.stamina(a),Color("638959"),"boot")
	draw_rect(Rect2(34,686,246,3),Color("49392b"))
	draw_rect(Rect2(34,686,246*float(a.xp)/R.need(a),3),GOLD)
	if a.points+a.talents>0: fitted("Unspent points   [ "+p.hint("Hero" if a.points>0 else "Skills")+" ]",26,554,270,20,GOLD)

func weapons(a):
	var equipped=Catalog.item(a.worn.weapon) if "weapon" in a.worn else {}
	var title="Unarmed" if equipped.is_empty() else equipped.name
	if "weapon" in a.worn and a.gear[a.wpn]>1: title+="  +%d"%(a.gear[a.wpn]-1)
	fitted(title,462,618,356,23,PALE,1,HEAD)
	var offset=minf(188,HEAD.get_string_size(title,0,-1,23).x*.5+12)
	for side in [-1,1]:
		var pt=Vector2(640+side*offset,610)
		draw_line(pt,pt+Vector2(34*side,0),EDGE)
		diamond(self,pt,3,GOLD)
	for j in 6:
		var x=454+j*63
		var chosen=j==a.wpn and "weapon" in a.worn
		var y=631 if chosen else 638
		frame(x,y,57,58,GOLD if chosen else EDGE)
		if chosen:
			draw_rect(Rect2(x+5,y+5,47,48),Color("8b4e253d"))
			diamond(self,Vector2(x+28,y),5,GOLD)
			diamond(self,Vector2(x+28,y),2,OXIDE)
		var key=a.worn.weapon if chosen else R.weapon_in_pack(a,j)
		var art=G.loot(Catalog.item(key)) if key>=0 else G.icon(R.WEAPONS[j])
		draw_texture_rect(art,Rect2(x+5,y+5,47,47),false,Color.WHITE if key>=0 else Color(.85,.77,.67,.21))
		if not p.pad.active: label(j+1,x+6,y+17,23,15,GOLD if chosen else DIM)
		if chosen and a.cd>0:
			var delay=R.cast_gap(a) if a.cast>0 else R.speed(a)
			draw_rect(Rect2(x+5,y+50,47*clampf(a.cd/delay,0,1),3),GOLD)
	if p.o.tips:
		if p.pad.active:
			keycap("Pack",352,636,76)
			label("Tap   Pack",329,677,122,18,PALE,1)
			label("Hold   Shortcuts",326,698,128,18,GOLD,1)
			keycap("Previous",856,637,30)
			keycap("Next",892,637,30)
			label("Weapons",841,684,96,18,PALE,1)
		else:
			keycap("Pack",369,640,42)
			label("Pack",342,684,96,18,PALE,1)
			keycap("Loadout",869,640,42)
			label("Loadout",842,684,96,18,PALE,1)

func actions(a):
	frame(956,539,303,161)
	var burning=R.burning(a)
	var slot="light" if burning and not a.guard else "shield"
	var offhand="Torch lit" if burning else "Light hidden"
	var icon=G.icon("torch")
	var button="Offhand"
	if a.wpn==5:
		var cn=a.get("coat","")
		offhand={"fire":"Fire","venom":"Venom","frost":"Rime"}.get(cn,"Light arrow")
		if cn!="": offhand+="   ×%d"%a.coat_n
		icon=G.icon("fire" if cn=="fire" or cn=="" else ("frost" if cn=="frost" else "bow"))
		button="Coat"
	elif R.two_handed(a):
		offhand="Both hands occupied"
		icon=G.loot(Catalog.item(a.worn.get("weapon",2)))
		button=""
	elif slot in a.worn:
		var equipped=Catalog.item(a.worn[slot])
		offhand=equipped.name
		icon=G.loot(equipped)
	if button!="": keycap(button,971,551,35)
	draw_texture_rect(icon,Rect2(1012,549,26,26),false)
	fitted(offhand,1045,568,198,20,GOLD if burning else PALE)
	for side in 2:
		var y=585+side*33
		var s=a.spell if side==0 else a.get("spell_l",-1)
		var cmd="Cast" if side==0 else "Cast left"
		keycap(cmd,971,y,35)
		if s>=0:
			sprite(R.SPELLS[s],1012,y-3,26)
			var cost=R.cost(a,s)
			fitted(R.SPELL_NAMES[s],1045,y+17,112 if not p.pad.active else 132,19)
			fitted("18 HP" if s==20 else "%d MP"%cost,1161 if not p.pad.active else 1183,y+16,52 if not p.pad.active else 61,18,(Color("ffa797") if a.hp>18 else RED) if s==20 else (TEAL if a.mp>=cost else RED),2)
			var cd=a.cd if side==0 else a.cd_l
			if cd>0: draw_rect(Rect2(1013,y+23,24*clampf(cd/R.cast_gap(a,s),0,1),2),GOLD)
		elif p.pad.active:
			keycap("Next left spell",1012,y,73)
			label("Choose spell",1092,y+17,153,18,DIM)
		else: label("Empty left hand",1045,y+17,160,18,DIM)
		if not p.pad.active: keycap("Next spell" if side==0 else "Next left spell",1220,y)
	draw_line(Vector2(971,651),Vector2(1245,651),OXIDE)
	for j in 2:
		var x=971+j*95
		keycap("Quick heal" if j==0 else "Quick mana",x,662,30)
		sprite("potion" if j==0 else "mana",x+32,660,24)
		label("×%d"%a.bag[j],x+58,680,38,18,PALE if a.bag[j]>0 else DIM)
	sprite("coin",1165,660,24)
	fitted(str(a.gold),1192,680,52,19,GOLD,2)

func map_draw(c,rect:Rect2,full):
	var r=app.run
	if not r: return
	var w=r.world
	var cells=w.cells if r.h.mapped else r.seen
	var scale_px=12.0
	var mid=Vector2(r.h.pos.x,r.h.pos.z)/w.tile
	var crop=rect
	c.draw_rect(rect,Color("130f0bdd"))
	if full:
		# Leave room for a terrain key and compass independently of map aspect.
		crop=rect.grow_individual(-128,-10,-80,-10)
		var limits=Rect2i(w.cell(w.spawn),Vector2i.ONE)
		for key in cells: limits=limits.merge(Rect2i(key,Vector2i.ONE))
		var size=Vector2(limits.size)+Vector2(2,2)
		scale_px=minf(22,minf(crop.size.x/size.x,crop.size.y/size.y))
		mid=Vector2(limits.position)+Vector2(limits.size-Vector2i.ONE)*.5
		map_legend(c,rect)
	var origin=crop.get_center()-mid*scale_px
	# Check only the tiles within the minimap, even with a survey scroll active.
	var visible_tiles=cells
	if not full:
		visible_tiles={}
		var start=w.cell(r.h.pos)-Vector2i(7,7)
		for x in 15:
			for z in 15:
				var key=start+Vector2i(x,z)
				if cells.has(key): visible_tiles[key]=true
	var inside=crop.grow(-scale_px*.5)
	for key in visible_tiles:
		var pt=origin+Vector2(key)*scale_px
		var area=Rect2(pt-Vector2.ONE*scale_px*.5,Vector2.ONE*(scale_px+.16))
		if not area.intersects(crop): continue
		var tint=Color("887960")
		var elevation=w.heights.get(key,0.0)
		tint=tint.lerp(Color("d9bf93") if elevation>0 else Color("453b32"),minf(absf(elevation)*.11,.55))
		if key in w.liquids: tint=LAVA if w.liquids[key] is String else WATER
		if (key.x*71+key.y*31)%3==0: tint=tint.darkened(.07)
		c.draw_rect(area.intersection(crop),tint)
		if not inside.has_point(pt): continue
		if key in w.ramps:
			var slope=w.ramps[key]
			stairs(c,pt,Vector2(slope.x,slope.z).normalized(),scale_px)
		for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]:
			if w.cells.has(key+dir): continue
			var ledge=pt+Vector2(dir)*.44*scale_px
			var offset=Vector2(dir).orthogonal()*.5*scale_px
			c.draw_line(ledge-offset,ledge+offset,Color("cfbc93"),1.35)
	for i in mini(w.features.size(),r.feature_states.size()):
		var f=w.features[i]
		if f.kind!="door" or r.feature_states[i]<=0: continue
		if not visible_tiles.has(f.block) and not visible_tiles.has(f.other): continue
		var pt=origin+Vector2(f.base.x,f.base.z)/w.tile*scale_px
		if not inside.has_point(pt): continue
		var n=Vector2(f.block-f.other).orthogonal()*.5*scale_px
		c.draw_line(pt-n,pt+n,INK,4)
		c.draw_line(pt-n,pt+n,DOOR,2)
	if not full:
		var at=rect.position+Vector2(14,14)
		diamond(c,at,12,INK)
		c.draw_string(ROMAN,at+Vector2(-10,5),"N",HORIZONTAL_ALIGNMENT_CENTER,20,13,GOLD)
		if r.h.mapped or r.h.quest>=3 or r.h.quest<0 or w.cell(w.exit) in cells:
			var to_exit=Vector2(w.exit.x-r.h.pos.x,w.exit.z-r.h.pos.z)/w.tile*scale_px
			if not crop.grow(-6).has_point(crop.get_center()+to_exit):
				var f=to_exit.normalized()
				pointer(c,crop.get_center()+f*66,f,GOLD)
	for o in r.objects:
		var sensed=r.h.sight>0 and o.kind in ["chest","cache","trap","drop"] and r.flat(r.h.pos,o.pos)<16
		if o.used or (not sensed and not visible_tiles.has(w.cell(o.pos))): continue
		if not sensed and o.has("panel") and o.panel<r.feature_states.size() and r.feature_states[o.panel]>0: continue
		var pt=origin+Vector2(o.pos.x,o.pos.z)/w.tile*scale_px
		if not crop.grow(-7).has_point(pt): continue
		if o.kind=="portal":
			diamond(c,pt,7,INK)
			diamond(c,pt,5,Color("ffc762"))
		elif o.kind=="trap": marker(c,pt,2.8,Color("ff942d"))
		elif o.kind in ["chest","drop","potion","coin"]: marker(c,pt,2.5,Color("fff9df"))
		elif o.kind in ROLES:
			marker(c,pt,3.4,TRADER)
			if full and r.town:
				var at=pt+Vector2(-50,-10)
				c.draw_string_outline(FONT,at,ROLES[o.kind],1,100,17,4,INK)
				c.draw_string(FONT,at,ROLES[o.kind],1,100,17,PALE)
		elif o.kind=="chime": diamond(c,pt,4,Color(Belfry.HUES[o.voice]))
		elif o.kind=="echo": diamond(c,pt,4,Color("e3c777"))
		elif o.kind=="shrine": marker(c,pt,3.3,Color("dda8ff"))
		elif o.kind=="lore": marker(c,pt,2.7,GOLD)
	for m in r.mobs:
		if m.hp<=0 or not visible_tiles.has(w.cell(m.pos)): continue
		var pt=origin+Vector2(m.pos.x,m.pos.z)/w.tile*scale_px
		if not crop.grow(-6).has_point(pt): continue
		if not full and not w.clear(r.h.pos,m.pos): continue
		if m.boss:
			diamond(c,pt,6,INK)
			diamond(c,pt,4.5,Color("ff5e46"))
		else: marker(c,pt,2.7,Color("ff5e46"))
	# The local arrow is always on top when the party first arrives together.
	for id in r.actors:
		if id==r.me: continue
		var a=r.actors[id]
		var pt=origin+Vector2(a.pos.x,a.pos.z)/w.tile*scale_px
		if not crop.grow(-9).has_point(pt): continue
		if a.hp>0: pointer(c,pt,Vector2.UP.rotated(-a.yaw),TEAL)
		else:
			for axis in [Vector2.UP,Vector2.RIGHT]:
				c.draw_line(pt-axis*5,pt+axis*5,INK,5)
				c.draw_line(pt-axis*5,pt+axis*5,RED,2)
	if ping_t>0:
		var pt=origin+Vector2(ping.x,ping.z)/w.tile*scale_px
		if crop.grow(-8).has_point(pt): c.draw_circle(pt,7,TEAL,false,2)
	var hero=origin+Vector2(r.h.pos.x,r.h.pos.z)/w.tile*scale_px
	pointer(c,hero,Vector2.UP.rotated(-r.h.yaw),PALE)

func pointer(c,pt,d,tint):
	var n=d.orthogonal()
	for scale_px in [1.32,1]:
		var f=d*scale_px
		var side=n*scale_px
		c.draw_colored_polygon(PackedVector2Array([pt+8*f,pt-5*f+5*side,pt-3*f,pt-5*f-5*side]),tint if scale_px==1 else INK)

func marker(c,pt,radius,tint):
	c.draw_circle(pt,radius+1,INK)
	c.draw_circle(pt,radius,tint)

func stairs(c,pt,d,s):
	for i in [-1,0,1]:
		var at=pt+d*i*s*.26
		var edge=d.orthogonal()*(.36-.08*i)*s
		c.draw_line(at-edge,at+edge,Color("e7d6b5"),1.2)

func map_legend(c,rect):
	for i in 26:
		var pt=rect.position+Vector2(i*40,0)
		c.draw_line(pt,pt+Vector2(0,rect.size.y),Color("cdb28610"))
	for i in 10:
		var pt=rect.position+Vector2(0,i*40)
		c.draw_line(pt,pt+Vector2(rect.size.x,0),Color("cdb28610"))
	var north=rect.position+Vector2(rect.size.x-42,59)
	c.draw_string(ROMAN,north+Vector2(-20,-26),"N",HORIZONTAL_ALIGNMENT_CENTER,40,18,GOLD)
	c.draw_arc(north,19,0,TAU,36,EDGE,1)
	c.draw_line(north-Vector2(25,0),north+Vector2(25,0),OXIDE)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,-20),north+Vector2(9,10),north,north+Vector2(-9,10)]),GOLD)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,20),north+Vector2(7,12),north+Vector2(0,3),north+Vector2(-7,12)]),EDGE)
	var labels=["Door","Stairs","Water","Lava","Vendor","Shrine","Note"]
	var hues=[DOOR,PALE,WATER,LAVA,TRADER,Color("dda8ff"),GOLD]
	for i in labels.size():
		var pt=rect.position+Vector2(27,33+i*25)
		c.draw_string(FONT,pt+Vector2(16,6),labels[i],0,84,18,DIM)
		if i==0: c.draw_line(pt-Vector2(7,0),pt+Vector2(7,0),DOOR,3)
		elif i==1: stairs(c,pt,Vector2.UP,16)
		elif i<4: c.draw_rect(Rect2(pt-Vector2(6,5),Vector2(12,10)),hues[i])
		else: marker(c,pt,3.7,hues[i])
