extends "res://ui/options.gd"

const Catalog=preload("res://game/catalog.gd")
const PAGES=["pack","outfit","relics","hero","skills","journal","map","shop"]
const TITLES=["Pack","Gear","Loadout","Hero","Skills","Journal","Map","Trade"]
var note=0
var selection=0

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
	text("Seed   %d    /    Floor %02d    /    %s"%[r.run_seed,r.depth,r.world.region],125,614,770,42,19,PALE)
	nav("Resume",965,616,194,41,"play",true,20)

func select_item(i):
	selection=i
	refresh_later()

func inventory(r,a):
	text("FIELD PACK     /     %02d OF 24"%a.items.size(),127,186,600,34,18,GOLD,SERIF)
	selection=clampi(selection,0,maxi(0,a.items.size()-1))
	for j in 24:
		var x=126+j%6*88
		var y=234+j/6*86
		var b=btn("",x,y,80,78,select_item.bind(j),j==selection)
		if j>=a.items.size():
			b.disabled=true
			continue
		var it=Catalog.item(a.items[j])
		thumbnail(it,6,3,68,b)
		b.tooltip_text=it.name+"   /   "+it.info
		if it.id in a.worn.values(): jewel(x+10,y+10,4,TEAL)
		text(str(it.tier),55,49,20,25,17,GOLD,BODY,1,false,b)
	if a.items.is_empty() or R.slot_for(Catalog.item(a.items[selection]))!="light": text("A diamond marks equipped items.",127,570,562,32,19,PALE)
	if a.items.is_empty(): return
	var item=Catalog.item(a.items[selection])
	box(686,190,471,321,PANEL,BRASS,1)
	text(item.kind.to_upper()+"    /    TIER "+str(item.tier),689,198,465,29,16,GOLD,SERIF,1)
	model_view(app.loot.model(item),810,232,224,182,true)
	text(item.name,694,411,455,50,31,IVORY,HEAD,1)
	text(item.info,693,461,453,41,21,TEAL,BODY,1)
	var label="Use"
	if R.slot_for(item)!="": label="Unequip" if item.id in a.worn.values() else "Equip"
	if R.slot_for(item)=="light":
		btn("Spend light for its effect",126,568,524,32,r.action.bind("expend",selection),false,18)
	btn(label,687,526,179,49,r.action.bind("activate",selection),true)
	btn("Sell  •  %d"%maxi(1,item.price/2),875,526,145,49,r.action.bind("sell",selection)).disabled=r.nearby(a,true)<0
	btn("Drop",1029,526,128,49,r.action.bind("drop",selection))

func inspect(key):
	selection=maxi(0,app.run.h.items.find(key))
	app.show_page("pack")

func outfit(r,a):
	var held=app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null
	var v=app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,held,R.appearance(a))
	model_view(v,472,195,336,320)
	for i in R.WORN.size():
		var x=123+699*(i/5)
		var y=191+i%5*73
		var key=a.worn.get(R.WORN[i],-1)
		var row=btn("",x,y,332,66,inspect.bind(key))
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
		elif i==0:
			title=R.WEAPONS[a.wpn].capitalize()
			icon(R.WEAPONS[a.wpn],13,12,41,row)
		else: row.disabled=true
		text(title,73,27,250,30,19,IVORY if key>=0 else PALE,BODY,0,false,row)
	btn(("Lower light" if a.light else "Raise light")+"   ["+p.key("Offhand")+"]",501,516,278,43,r.action.bind("Offhand"),true,20)
	text("Select a piece to inspect it in the pack. Hold "+p.key("Block")+" to guard.",122,565,1037,32,19,PALE,BODY,1)

func loadout(r,a):
	text("WEAPONS",120,185,490,35,18,GOLD,SERIF)
	for i in 6:
		var found=a.gear[i]>0
		var label=str(i+1)+"   "+R.WEAPONS[i].capitalize()+("  +"+str(a.gear[i]) if found else "")
		btn(label,120+i%2*253,225+i/2*56,245,49,r.action.bind("equip",i),i==a.wpn,20,R.WEAPONS[i]).disabled=not found
	text("PROVISIONS",120,408,478,32,18,GOLD,SERIF)
	for i in 4:
		btn(R.ITEM_NAMES[i]+"  ×"+str(a.bag[i]),120+i%2*253,452+i/2*57,245,49,r.action.bind("item",i),false,19,R.ITEMS[i]).disabled=a.bag[i]==0
	text("SPELLBOOK     /     "+p.key("Cast")+"  TO CAST",675,185,473,35,18,GOLD,SERIF)
	for i in a.spells.size():
		var s=a.spells[i]
		var b=btn(R.SPELL_NAMES[s],675,225+i*45,477,40,r.action.bind("spell",s),s==a.spell,20,R.SPELLS[s])
		text("%d MP"%maxi(2,(R.COST[s]-(2 if a.job==3 else 0))/(2 if a.job==4 and s==4 else 1)),338,1,113,38,19,TEAL,BODY,2,false,b)
	text(R.INFO[a.spell],675,550,480,40,21,PALE)

func character(r,a):
	model_view(app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null,R.appearance(a)),142,196,300,307)
	text(R.RACES[a.race].capitalize()+" "+R.JOBS[a.job].capitalize(),110,506,370,43,25,GOLD,SERIF,1)
	text("%d / %d XP"%[a.xp,R.need(a)],116,553,358,32,23,TEAL,BODY,1)
	text("ATTRIBUTES    /    %d POINTS"%a.points,501,188,643,39,19,GOLD,SERIF)
	for i in 5:
		var y=237+i*52
		box(499,y,650,45,PANEL)
		text(R.STATS[i],513,y,203,44,23)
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
