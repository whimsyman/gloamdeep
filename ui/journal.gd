extends "res://ui/options.gd"

const Catalog=preload("res://game/catalog.gd")
const PAGES=["pack","outfit","relics","hero","skills","journal","map","shop"]
const TITLES=["Pack","Gear","Loadout","Hero","Skills","Journal","Map","Trade"]
var note=0
var book_page=0
const LEAF=8
var selection=0
var pack_preselect=false

func journal_page(page):
	var r=app.run
	var a=r.h
	frame(77,42,1126,636)
	text(a.tag,122,58,456,59,42,IVORY,HEAD)
	icon("coin",772,74,28)
	text(a.gold,805,68,98,40,23,GOLD)
	text("LEVEL   %02d"%a.level,935,68,221,40,20,GOLD,SERIF,2)
	for j in PAGES.size():
		var b=nav(TITLES[j],120+j*131,125,124,43,PAGES[j],PAGES[j]==page,21)
		tag(b,PAGES[j],"tab",j)
		if PAGES[j]=="shop": b.disabled=r.nearby(a,true)<0
	match page:
		"pack": inventory(r,a)
		"outfit": outfit(r,a)
		"relics": loadout(r,a)
		"hero": character(r,a)
		"skills": skills(r,a)
		"shop": shop(r,a)
		"journal": notes(r,a)
		"map":
			var m=Control.new()
			place(m,120,187,1040,395)
			m.draw.connect(func(): app.hud.map_draw(m,Rect2(0,0,1040,395),true))
			text("Gold   Exit     •     Teal   Party     •     Ivory   Treasure     •     Red   Foes     •     Orange   Traps",225,575,830,28,19,GOLD,BODY,1)
	line(121,608,1038)
	if page=="pack":
		alt_label(text("Click or drag to move     /     Right-click to use     /     Drag outside to drop",121,614,826,42,20,PALE),"Select an item to inspect it. Move it onto another item to swap them.")
	else: text("Seed   %d    /    Floor %02d    /    %s"%[r.run_seed,r.depth,r.world.region],125,614,770,42,19,PALE)
	tag(nav("Resume",965,616,194,41,"play",true,20),"resume","resume")

const EMBLEMS=[0,6,26,49,15]

func select_item(i):
	var a=app.run.h
	if i<0 or i>=a.items.size() or not is_instance_valid(pop_item): return
	selection=i
	var item=Catalog.item(a.items[i])
	var equipped=item.id in a.worn.values() and a.items.find(item.id)==i
	var tile=R.grid(a).find(i)
	chosen_box.position=GRID_START+Vector2(tile%6,tile/6)*CELL-Vector2(2,2)
	pop_item.texture=G.loot(item)
	var label="Shortsword" if item.shape=="sword" else item.shape.capitalize()
	if item.kind=="weapon": label+="   /   "+("Two hands" if R.hands_needed(item)==2 else "One hand")
	pop_type.text=label+"    •    Tier "+str(item.tier)
	pop_name.text=item.name
	pop_info.text=item.info
	pop_info.add_theme_font_size_override("font_size",17 if BODY.get_string_size(item.info,0,-1,19).x>528 else 19)
	use_button.text=("Unequip" if equipped else "Equip") if R.slot_for(item)!="" else "Use"
	spend_button.visible=R.slot_for(item)=="light"
	sell_button.text="Sell  •  %d"%maxi(1,item.price/2)
	sell_button.disabled=equipped or app.run.nearby(a,true)<0

func inventory(r,a):
	text("FIELD PACK    /    %02d OF 24"%a.items.size(),120,171,330,34,16,GOLD,SERIF)
	text("Equipped",500,171,149,34,18,TEAL,BODY,2)
	jewel(572,188,3.6,TEAL)
	selection=clampi(selection,0,maxi(0,a.items.size()-1))
	var slots=R.grid(a)
	for j in 24:
		var at=GRID_START+Vector2(j%6,j/6)*CELL
		var i=slots[j]
		if i<0:
			# Empty cells are only focusable while choosing a destination.
			var empty=box(at.x,at.y,84,66,Color("14120f"),Color("433728"),1)
			tag(empty,"empty:%d"%j,"empty",j)
			continue
		var it=Catalog.item(a.items[i])
		var cell=btn("",at.x,at.y,84,66,r.action.bind("activate",i))
		tag(cell,"item:%d"%i,"item",j,i==selection)
		cell.focus_entered.connect(select_item.bind(i))
		thumbnail(it,10,1,64,cell)
		if it.id in a.worn.values() and a.items.find(it.id)==i: jewel(at.x+10,at.y+10,4,TEAL)
		text(str(it.tier),63,41,18,22,16,GOLD,BODY,1,false,cell)
	line(684,194,249)
	text("ATTRIBUTES",959,171,204,36,16,GOLD,SERIF,2)
	for j in 5:
		var y=210+48*j
		box(682,y,478,43,Color("231e18"))
		thumbnail(Catalog.item(EMBLEMS[j]),695,y+4,35,self)
		text(R.STATS[j],743,y,139,42,21)
		text(a.stats[j],871,y,46,42,22,GOLD,SERIF,1)
		text(R.STATS_INFO[j],931,y,225,42,18,PALE)
	text("Damage   %d      Armor   %d      Critical   %d%%"%[R.atk(a),a.armor+a.ward,R.crit(a)],687,455,476,34,21,TEAL)
	line(120,505,1039)
	if a.items.is_empty():
		text("Your pack is empty.",125,517,706,72,26,PALE)
		return
	chosen_box=box(0,0,88,70,Color("f3bb3920"),GOLD,2)
	pop_item=icon("star",117,514,83)
	pop_item.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pop_type=text("",215,512,513,24,17,GOLD)
	pop_name=text("",214,532,510,38,29,IVORY,HEAD)
	pop_info=text("",215,571,538,24,19,TEAL)
	use_button=btn("Equip",756,535,130,44,pack_action.bind("activate"),true)
	sell_button=btn("Sell",897,535,141,44,pack_action.bind("sell"))
	drop_button=btn("Drop",1048,535,110,44,pack_action.bind("drop"))
	spend_button=btn("Spend light",574,527,171,43,pack_action.bind("expend"),false,19)
	for button in [use_button,sell_button,drop_button,spend_button]: button.set_meta("pad_role","pack_action")
	select_item(selection)

func inspect(key):
	selection=maxi(0,app.run.h.items.find(key))
	pack_preselect=true
	app.show_page("pack")

func outfit(r,a):
	var held=app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null
	var v=app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,held,R.appearance(a))
	model_view(v,472,195,336,320)
	for i in R.WORN.size():
		var x=123+699*(i/5)
		var y=191+i%5*73
		var key=a.worn.get(R.WORN[i],-1)
		var action=r.action.bind("Offhand") if i==9 and key<0 else inspect.bind(key)
		var row=btn("",x,y,332,66,action)
		tag(row,R.WORN[i],"worn",i)
		text(R.SLOT_NAMES[i].to_upper(),73,5,252,24,15,GOLD,SERIF,0,false,row)
		var title="Empty"
		if key>=0:
			var item=Catalog.item(key)
			thumbnail(item,4,2,61,row)
			title=item.name
			row.tooltip_text=item.info
		elif i==9:
			title="Pitch torch"
			icon("torch",13,12,41,row)
			row.disabled=R.two_handed(a)
		elif i==0:
			title="Unarmed"
			icon(R.WEAPONS[a.wpn],13,12,41,row)
			row.disabled=true
		else: row.disabled=true
		text(title,73,27,250,30,19,IVORY if key>=0 else PALE,BODY,0,false,row)
	var toggle="Lower light" if a.light else "Raise light"
	var light=btn("Both hands occupied" if R.two_handed(a) else toggle,501,516,278,43,r.action.bind("Offhand"),true,20)
	light.disabled=R.two_handed(a)
	command_hint(text("",122,565,1037,32,19,PALE,BODY,1),"Select gear to inspect it in the pack. In play, press [%s] for your light. Hold %s to guard.",["Offhand","Block"])

func spell_detail(detail,s):
	detail.text=R.INFO[s]

func left_spell(s):
	app.run.action("spell_l",R.SPELLS.size() if s==app.run.h.spell_l else s)

func spell_row_input(event,s):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT: app.run.action("spell",s)
		elif event.button_index==MOUSE_BUTTON_RIGHT: left_spell(s)

func turn_book(offset):
	var pages=ceili(app.run.h.spells.size()/float(LEAF))
	if pages<=1: return
	book_page=posmod(book_page+offset,pages)
	app.audio.play("page",.42)
	app.refresh()

func loadout(r,a):
	text("WEAPONS",120,185,490,35,18,GOLD,SERIF)
	for i in 6:
		var weapon_id=R.weapon_in_pack(a,i)
		var found=weapon_id>=0
		var label=str(i+1)+"   "+R.WEAPONS[i].capitalize()+("  +"+str(a.gear[i]) if found else "")
		var weapon=btn(label,120+i%2*253,225+i/2*56,245,49,r.action.bind("equip",i),i==a.wpn and "weapon" in a.worn,20,R.WEAPONS[i])
		weapon.disabled=not found
		var art=weapon.get_child(0)
		if found: art.texture=G.loot(Catalog.item(weapon_id))
		else: art.modulate=Color(.8,.76,.7,.36)
	text("PROVISIONS",120,408,478,32,18,GOLD,SERIF)
	for i in 4:
		btn(R.ITEM_NAMES[i]+"  ×"+str(a.bag[i]),120+i%2*253,452+i/2*57,245,49,r.action.bind("item",i),false,19,R.ITEMS[i]).disabled=a.bag[i]==0
	text("SPELLBOOK",645,185,211,35,18,GOLD,SERIF)
	command_hint(text("",120,561,493,34,19,TEAL),"In play    /    Cast left   [%s]        Cast right   [%s]",["Cast left","Cast"])
	var pages=ceili(a.spells.size()/float(LEAF))
	book_page=clampi(book_page,0,pages-1)
	if pages>1:
		tag(btn("‹",1004,181,44,35,turn_book.bind(-1),false,24),"book_prev","leaf")
		tag(btn("›",1111,181,44,35,turn_book.bind(1),false,24),"book_next","leaf")
		text("%d / %d"%[book_page+1,pages],1049,181,61,35,19,IVORY,BODY,1)
	var hint="Twin   ×1.5 MP" if R.twin(a) else "%d known"%a.spells.size()
	text(hint,806,185,178,35,18,TEAL,BODY,2)
	var detail=text(R.INFO[a.spell],646,542,510,60,19,PALE,BODY,0,true)
	for i in mini(LEAF,a.spells.size()-book_page*LEAF):
		var s=a.spells[book_page*LEAF+i]
		var y=222+i*40
		var row=box(645,y,294,35,PANEL)
		row.mouse_filter=MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		row.gui_input.connect(spell_row_input.bind(s))
		row.mouse_entered.connect(func():
			if not pad_on(): spell_detail(detail,s))
		icon(R.SPELLS[s],3,3,29,row)
		text(R.SPELL_NAMES[s],39,0,172,35,20,IVORY,BODY,0,false,row)
		text("18 HP" if s==20 else "%d MP"%R.cost(a,s),207,0,77,35,18,Color("ef8979") if s==20 else (GOLD if R.twin(a,s) else TEAL),BODY,2,false,row)
		for side in 2:
			var chosen=(a.spell_l if side==0 else a.spell)==s
			var action=left_spell.bind(s) if side==0 else r.action.bind("spell",s)
			var button=btn("Left" if side==0 else "Right",945+107*side,y,101,35,action,chosen,19)
			tag(button,("left:" if side==0 else "right:")+str(s),"spell",s)
			if chosen: box(7,8,3,19,GOLD,Color.TRANSPARENT,0,button)
			on_inspect(button,spell_detail.bind(detail,s))

func character(r,a):
	model_view(app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null,R.appearance(a)),142,196,300,307)
	text(R.RACES[a.race].capitalize()+" "+R.JOBS[a.job].capitalize(),110,506,370,43,25,GOLD,SERIF,1)
	text("%d / %d XP"%[a.xp,R.need(a)],116,553,358,32,23,TEAL,BODY,1)
	text("ATTRIBUTES    /    %d POINTS"%a.points,501,188,643,39,19,GOLD,SERIF)
	for i in 5:
		var y=237+i*52
		box(499,y,650,45,PANEL)
		thumbnail(Catalog.item(EMBLEMS[i]),506,y+4,36,self)
		text(R.STATS[i],553,y,143,44,22)
		text(a.stats[i],697,y,50,44,23,GOLD)
		text(R.STATS_INFO[i],757,y,321,44,20,PALE)
		btn("+",1097,y,52,44,r.action.bind("stat",i),true,26).disabled=a.points<1
	text("%d damage    /    %d armor    /    %d%% critical    /    %d slain"%[R.atk(a),a.armor+a.ward,R.crit(a),a.kills],500,504,661,41,21,TEAL)
	text(R.JOB_TEXT[a.job],500,548,670,37,20,PALE)

func skills(r,a):
	text("MASTERY     /     %d POINTS"%a.talents,121,184,470,36,19,GOLD,SERIF)
	text("Train by use or spend points. Each skill unlocks a perk at rank 5.",555,184,604,36,19,PALE,BODY,2)
	for i in R.SKILLS.size():
		var x=120+i/6*531
		var y=234+i%6*60
		box(x,y,508,54,PANEL)
		text(R.SKILLS[i],x+12,y+1,170,38,22)
		text("%02d"%a.rank[i],x+152,y+1,55,38,21,GOLD)
		text(R.TRAITS[i],x+200,y-2,244,23,17,PALE)
		text("5   "+R.MASTERY[i],x+200,y+18,244,22,16,TEAL if a.rank[i]>=5 else Color("ac926e"))
		box(x+13,y+41,428,4,INK)
		box(x+13,y+41,428*(1.0 if a.rank[i]>=20 else a.use[i]/R.skill_need(a,i)),4,TEAL)
		btn("+",x+451,y+4,52,46,r.action.bind("skill",i),true,25).disabled=a.rank[i]>=20 or a.talents<1

func notes(r,a):
	var c=(r.depth-1)/4
	text(R.CHAPTERS[c],123,189,786,59,39,IVORY,HEAD)
	text(R.STORY[c],126,260,551,180,22,PALE,BODY,0,true)
	text("MEMORIES    %d / 5"%a.memories.size(),126,443,232,41,17,GOLD,SERIF)
	for i in 5:
		btn(["I","II","III","IV","V"][i],357+i*55,443,48,41,recall.bind(i),i in a.memories,17,"",SERIF).disabled=i not in a.memories
	text("Defeat "+R.WARDENS[c]+" on floor "+str((c+1)*4)+".",126,487,564,43,22)
	text("Edda’s bounty    /    "+("Claimed" if a.quest<0 else ("Return to Edda" if a.quest>=3 else "Slay %d more foes"%(3-a.quest))),126,534,567,46,22,TEAL)
	box(715,198,436,372,PANEL,BRASS,1)
	text("FIELD NOTES",746,224,371,34,19,GOLD,SERIF,1)
	if a.notes.is_empty():
		text("Look for a page near each entrance.",751,302,366,130,23,PALE,BODY,1,true)
	else:
		note=clampi(note,0,a.notes.size()-1)
		text(R.NOTES[a.notes[note]-1],751,273,366,202,23,IVORY,BODY,1,true)
		text("Floor %02d"%a.notes[note],812,491,242,50,21,GOLD,BODY,1)
		for n in [-1,1]: btn("‹" if n<0 else "›",752 if n<0 else 1052,491,62,51,turn_note.bind(n),false,28)

func recall(i):
	set("recalled",i)
	app.show_page("recall")

func turn_note(n):
	note+=n
	refresh_later()

func shop(r,a):
	var idx=r.nearby(a,true)
	var who=r.objects[idx].kind if idx>=0 else ""
	var seller={
		"merchant":["Edda, keeper of lost things","“Bring me word of three dead beasts and I’ll pay you. I’m trying to clear a road home.”"],
		"herbalist":["Ysra of the Reeds","“My sister’s garden grows beneath a lake. Take these at a discount. Leave the bottles for her.”"],
		"pedlar":["Berrin, the bell child’s tutor","“I taught her to count the chimes. I never taught her to stop. I can spare you a cheap lesson.”"]
	}.get(who,["No trader nearby","Find a traveller or return to Edda at the entrance."])
	text(seller[0],120,190,1010,60,42,IVORY,HEAD)
	text(seller[1],121,247,1028,44,22,PALE)
	for i in 8:
		var x=120+i/4*526
		var y=308+i%4*56
		var b=btn(R.OFFERS[i],x,y,510,48,r.action.bind("buy",i),false,21,["potion","mana","bread","map","sword","shield","book","star"][i])
		text(str(r.trade_price(a,i))+" gold",372,1,114,44,20,GOLD,BODY,2,false,b)
		b.disabled=idx<0 or a.gold<r.trade_price(a,i)
	text("Select items in your pack to sell them while you’re near a trader.",120,547,985,46,21,TEAL)

var grab_index=-1
var grab_id=-1
var grab_origin=Vector2.ZERO
var grabbed_on_press=false
var drag_ghost
var chosen_box
var pop_item
var pop_type
var pop_info
var pop_name
var use_button
var sell_button
var drop_button
var spend_button
const GRID_START=Vector2(119,210)
const CELL=Vector2(90,72)

func cancel_grab():
	if is_instance_valid(drag_ghost): drag_ghost.queue_free()
	drag_ghost=null
	grab_index=-1
	grab_id=-1
	grabbed_on_press=false

func hold_item(i,at):
	cancel_grab()
	var a=app.run.h
	grab_index=i
	grab_id=a.items[i]
	grab_origin=at
	grabbed_on_press=true
	select_item(i)
	drag_ghost=icon("star",at.x-31,at.y-31,62)
	drag_ghost.texture=G.loot(Catalog.item(grab_id))
	drag_ghost.texture_filter=TEXTURE_FILTER_LINEAR
	drag_ghost.z_index=8
	drag_ghost.modulate.a=.89
	app.audio.play("select",.41)

func pack_action(cmd):
	var idx=selection
	cancel_grab()
	app.run.action(cmd,idx)

func _input(event):
	if visible and app and app.run and app.screen=="relics" and app.run.h.spells.size()>LEAF:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			get_viewport().set_input_as_handled()
			turn_book(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			return
	if not visible or not app or not app.run or app.screen!="pack": return
	var a=app.run.h
	if grab_index>=0 and (grab_index>=a.items.size() or a.items[grab_index]!=grab_id): cancel_grab()
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and grab_index>=0:
		get_viewport().set_input_as_handled()
		cancel_grab()
		return
	if not event is InputEventMouse: return
	if pad_on() and event is InputEventMouseMotion: return
	var at=get_global_transform_with_canvas().affine_inverse()*event.position
	var inside=Rect2(GRID_START,CELL*Vector2(6,4)).has_point(at)
	var tile=(at-GRID_START)/CELL
	var target=int(tile.x)+int(tile.y)*6 if inside else -1
	var slots=R.grid(a)
	var idx=slots[target] if inside else -1
	if event is InputEventMouseMotion:
		if grab_index>=0: drag_ghost.position=at-Vector2(31,31)
		elif idx>=0 and idx!=selection: select_item(idx)
		return
	if not event is InputEventMouseButton: return
	if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		if event.pressed and grab_index<0 and not a.items.is_empty():
			var offset=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			var start=slots.find(selection)
			for k in range(1,25):
				var next=slots[posmod(start+offset*k,24)]
				if next>=0:
					select_item(next)
					break
		get_viewport().set_input_as_handled()
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		if grab_index>=0: cancel_grab()
		elif idx>=0:
			select_item(idx)
			pack_action("activate")
		get_viewport().set_input_as_handled()
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if grab_index<0:
		if event.pressed and idx>=0:
			hold_item(idx,at)
			get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		if not grabbed_on_press: return
		grabbed_on_press=false
		if at.distance_to(grab_origin)<6 or idx==grab_index:
			get_viewport().set_input_as_handled()
			return
	if inside:
		var from=grab_index
		cancel_grab()
		if idx!=from: app.run.action("move_item",100*from+target)
	elif not Rect2(77,42,1126,636).has_point(at):
		pack_action("drop")
	elif event.pressed:
		cancel_grab()
		return
	elif drop_button.get_global_rect().has_point(at):
		pack_action("drop")
	elif use_button.get_global_rect().has_point(at):
		pack_action("activate")
	else: cancel_grab()
	get_viewport().set_input_as_handled()
