extends "res://ui/focus.gd"

var story_index=0
var recalled=-1
var chest_idx=-1
var title_buttons=[]
var code=""


func render():
	dirty=false
	if keyboard and app.screen==_page: return
	before_render()
	cancel_grab()
	first_button=null
	preview=null
	title_buttons.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var page=app.screen
	visible=page!="play"
	if not visible: return
	if page in PAGES:
		journal_page(page)
	match page:
		"title": title()
		"slots","replace_slot": save_slots()
		"chest": chest_view()
		"echo","recall": echo(page=="recall")
		"vault": vault()
		"smith","scholar","healer": trade(page)
		"create": creator()
		"settings": settings()
		"pad_bindings": pad_bindings()
		"handheld": handheld()
		"online","lobby","connecting": party_page(page)
		"pause","abandon","overwrite": pause_menu(page)
		"codex","chapter","note","fallen","victory","error","warden": story(page)
	after_render()
	queue_redraw()

func title():
	highlighted=0
	var shadow=text("Gloamdeep",29,58,560,171,134,Color("471e15"),HEAD,1)
	shadow.add_theme_constant_override("outline_size",4)
	shadow.add_theme_color_override("font_outline_color",Color("100f0b"))
	var l=text("Gloamdeep",29,55,560,171,134,Color.WHITE,HEAD,1)
	l.material=ShaderMaterial.new()
	l.material.shader=preload("res://ui/gold.gdshader")
	line(78,242,86)
	line(454,242,86)
	text("T H E    H O L L O W    K I N G",169,219,280,45,17,GOLD,SERIF,1)
	var actions=[["New Game","play",app.new_game.bind(false)],["Multiplayer","party",app.show_page.bind("online")],["Chronicle","book",app.show_page.bind("codex")],["Settings","gear",app.show_page.bind("settings")],["Quit","door",app.quit]]
	if app.can_continue(): actions.push_front(["Load Game","continue",app.load_game])
	for i in actions.size():
		var row=actions[i]
		var b=btn("",92,title_y()+i*57,332,50,row[2])
		tag(b,row[1],"title",i)
		for k in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(k,StyleBoxEmpty.new())

		var tx=text(row[0],80,0,250,50,25,IVORY,SERIF,0,false,b)
		title_buttons.append(tx)
		on_inspect(b,highlight.bind(i))
	highlight(0)
	text("G L O A M D E E P     /     2 . 3 . 0",26,666,330,35,14,Color("baa68d"),BODY)
	if app.best>0: text("DEEPEST FLOOR    %02d"%app.best,935,663,300,32,16,GOLD,SERIF,2)

func highlight(i):
	highlighted=i
	for j in title_buttons.size():
		title_buttons[j].add_theme_color_override("font_color",Color("ffe0a0") if j==i else IVORY)
	queue_redraw()

func creator():
	var o=p.o
	var hero=R.create(o)
	frame(82,27,1116,666)
	text("Choose your adventurer",127,44,640,68,48,IVORY,HEAD)
	text("I    /    THE CALL OF CAERHOLT",739,60,410,37,17,GOLD,SERIF,2)
	line(129,116,1020)
	box(129,142,336,321,INK,BRASS,1)
	var backdrop=Control.new()
	backdrop.mouse_filter=MOUSE_FILTER_IGNORE
	place(backdrop,129,142,336,321)
	backdrop.draw.connect(func():
		for j in 29:
			backdrop.draw_circle(Vector2(168,145),142-j*3,Color(.43,.24,.13,.028))
		for r in [118,124,145]:
			backdrop.draw_arc(Vector2(168,157),r,0,TAU,90,Color("8163414e"),1,true)
		for j in 60:
			var v=Vector2.from_angle(j*PI/30.)
			backdrop.draw_line(Vector2(168,157)+v*124,Vector2(168,157)+v*(141 if j%5==0 else 130),Color("80664182")))
	model_view(app.models.hero(R.RACES[o.race],R.JOBS[o.job],R.WEAPONS[hero.wpn],0,app.loot.model(Catalog.item(hero.worn.weapon)),R.appearance(hero)),132,143,329,311)
	btn("‹",142,472,43,36,change.bind("face",posmod(o.face-1,5)),false,26)
	text("Visage   %02d"%(o.face+1),188,471,214,38,19,GOLD,SERIF,1)
	btn("›",408,472,43,36,change.bind("face",(o.face+1)%5),false,26)
	for i in 6:
		var b=btn("",138+54*i,520,46,36,change.bind("palette",i),o.palette==i)
		box(5,5,36,26,Color(R.DYES[i]),GOLD if o.palette==i else Color.TRANSPARENT,1,b)
	text("NAMETAG",499,128,310,31,17,GOLD,SERIF)
	var field_name=field(o.name,500,164,317,16,"Adventurer")
	tag(field_name,"name","field",-1,true)
	field_name.text_changed.connect(func(n): p.o.name=n)
	btn("Roll name",830,164,145,44,roll_name)
	btn(R.DIFFICULTIES[o.difficulty]+"   ›",987,164,162,44,change.bind("difficulty",(o.difficulty+1)%3),false,19).disabled=app.mode=="join"
	for row in 2:
		var y=218+161*row
		var names=R.RACES if row==0 else R.JOBS
		var key="race" if row==0 else "job"
		text("ANCESTRY" if row==0 else "CALLING",500,y,342,29,17,GOLD,SERIF)
		for i in 10:
			var choice=btn(names[i].capitalize(),500+i%5*131,y+33+i/5*40,124,36,change.bind(key,i),i==o[key],19)
			tag(choice,"%s:%d"%[key,i],key,i)
		text(R.RACE_TEXT[o.race] if row==0 else R.JOB_TEXT[o.job],500,y+111,657,38,20,PALE)
	for i in 5:
		text(R.STATS[i].left(3).to_upper(),130+67*i,564,65,23,15,GOLD,SERIF,1)
		text(hero.stats[i],130+67*i,586,65,26,21,IVORY,BODY,1)
	if app.mode!="join":
		text("World seed",500,546,120,44,20,PALE)
		var seed_field=field(app.seed_text,630,546,519,22,"Random each run")
		tag(seed_field,"seed","field")
		seed_field.text_changed.connect(func(n): app.seed_text=n)
	if app.mode!="join":
		text("SAVE SLOT  %02d"%app.slot,497,592,652,23,15,GOLD,SERIF,2)
	line(127,619,1022)
	btn("Back",129,631,168,44,app.back,false,19,"",SERIF)
	text(Catalog.item(hero.worn.weapon).name+"    /    "+str(R.hp(hero))+" HP    /    "+str(R.mp(hero))+" MP",315,633,487,40,20,PALE,BODY,1)
	tag(btn({"solo":"Begin descent","join":"Join party","host":"Create party"}[app.mode],813,631,336,44,app.confirm_hero,true,19,"",SERIF),"begin")

func roll_name():
	p.o.name=["Wren","Petra","Hadrian","Brom","Kesh","Osric","Halda","Rook","Zephyr","Ysolde","Mira","Dorn"].pick_random()
	refresh_later()

func party_page(page):
	frame(259,96,762,521)
	text("Multiplayer",275,122,730,70,52,IVORY,HEAD,1)
	line(324,204,632)
	if page=="online":
		text(app.host_summary() if app.can_host_save() else "Bring up to three companions into the deep.",299,209,682,47,22,PALE,BODY,1)
		if app.can_host_save():
			btn("Resume party",330,266,303,54,app.load_game.bind(true),true,22)
			btn("New party",649,266,302,54,app.new_game.bind(true))
		else: btn("Host a party",330,266,620,54,app.new_game.bind(true),true,22)
		text("JOIN WITH A CODE",330,336,555,36,17,GOLD,SERIF)
		var code_field=field(code,330,377,411,29,"XXXX-XXXX-XXXX")
		tag(code_field,"code","field")
		code_field.text_changed.connect(func(s): code=s)
		tag(btn("Join party",753,377,197,45,app.join_game),"join")
		text(app.guest_summary(),290,427,700,35,18,TEAL,BODY,1)
		text("Experimental public relay   /   Share your code only with friends.",285,467,710,40,19,PALE,BODY,1)
	elif page=="lobby":
		text("PARTY CODE",340,220,600,30,18,GOLD,SERIF,1)
		text(app.room.code,315,247,650,56,34,IVORY,SERIF,1)
		btn("Copy",876,258,95,38,copy_code)
		var i=0
		for a in app.party.values():
			var y=324+i*41
			icon(R.WEAPONS[R.START[a.job]/3],366,y,32)
			text(a.name,411,y,265,36,23)
			text(R.RACES[a.race].capitalize()+" "+R.JOBS[a.job].capitalize(),662,y,254,36,20,PALE,BODY,2)
			i+=1
		if app.room.is_host: tag(btn("Start expedition",620,531,328,49,app.launch,true,22),"launch","",-1,true)
		else: text("Waiting for host…",586,531,360,49,21,TEAL,BODY,2)
	else: text("Connecting to the relay…",320,290,640,90,28,GOLD,BODY,1)
	btn("Back" if page=="online" else "Leave",327,531,177,49,app.back)

func copy_code():
	DisplayServer.clipboard_set(app.room.code)
	app.hud.tell("Party code copied")

func pause_menu(page):
	frame(376,89,528,543)
	if page!="pause":
		text("Leave this run?" if page=="abandon" else "Start over?",395,139,490,83,51,IVORY,HEAD,1)
		var desc="Starting a new solo game replaces your saved run."
		if page=="abandon": desc="Progress is saved. Leaving will disconnect your party." if app.room.is_host else "You can return when the host resumes this run."
		text(desc,434,237,412,102,24,PALE,BODY,1,true)
		btn("Replace save" if page=="overwrite" else "Leave party",457,385,366,59,app.really_leave,true,21,"",SERIF)
		tag(btn("Cancel",457,460,366,54,app.back),"cancel","",-1,true)
		return
	var online=app.run.online
	text("Expedition" if online else "Paused",396,114,488,78,54,IVORY,HEAD,1)
	line(430,208,420)
	if online: btn(app.room.code+"    •    Copy",453,223,374,46,copy_code)
	else: text("Slot %02d     /     World seed    "%app.slot+str(app.run.run_seed),421,224,438,45,21,PALE,BODY,1)
	tag(nav("Resume",453,287,374,53,"play",true,23),"resume","",-1,true)
	nav("Adventurer’s journal",453,351,374,53,"journal")
	nav("Settings",453,415,374,53,"settings")
	btn("Leave party" if online else "Save & return to title",453,479,374,53,app.exit_run)
	text("Online play continues while this menu is open." if online else "Your run is saved automatically.",406,550,468,45,20,PALE,BODY,1)

func story(page):
	var title=""
	var desc=""
	var action="Return"
	var cap="CAERHOLT"
	var r=app.run
	var d=r.depth if r else 1
	match page:
		"codex":
			title="The Hollow King" if story_index==0 else R.CHAPTERS[story_index-1]
			desc=R.OPENING if story_index==0 else R.STORY[story_index-1]
			cap="CHRONICLE    /    %02d"%story_index
		"chapter":
			title=R.CHAPTERS[(d-1)/4]
			cap="CHAPTER   "+["I","II","III","IV","V"][(d-1)/4]
			desc=R.OPENING if d==1 else R.STORY[(d-1)/4]
			action="Enter the crypts" if d==1 else "Continue"
		"warden":
			cap="WARDEN    /    %02d"%(d/4)
			title=R.WARDENS[d/4-1]
			desc=R.WARDEN_TALE[d/4-1]
			action="Face the warden"
		"note":
			title="A page from the field"
			cap="CAERHOLT    /    PAGE %02d"%d
			desc=R.NOTES[d-1]
		"fallen","victory":
			var won=page=="victory"
			title="Dawn over Caerholt" if won else "The bell tolls again"
			cap="%s    /    LEVEL %d    /    FLOOR %02d"%[r.h.tag.to_upper(),r.h.level,d]
			desc=(R.MEMORY_END if r.h.memories.size()==5 else R.ENDING) if won else "You wake on the castle steps with the taste of ash in your mouth. Beneath you, the corridors rearrange themselves. The bell remembers your name."
			if won and r.h.memories.size()==5: title="The thirteenth hour"
			if not won and not r.online: desc+="\n\nDeathloop %d    •    +%d starting health"%[app.loops,mini(5,app.loops)*4]
			action="Return to title"
		"error":
			title="Expedition interrupted"
			desc=app.error_message
	frame(210,102,860,516)
	text(cap,246,141,788,42,20,GOLD,SERIF,1)
	text(title,246,184,788,83,55,IVORY,HEAD,1)
	line(300,281,680)
	text(desc,302,300,676,191,25,IVORY,BODY,1,true)
	if page=="codex":
		btn("‹",315,519,70,51,story_change.bind(-1),false,32).disabled=story_index==0
		btn("›",895,519,70,51,story_change.bind(1),false,32).disabled=story_index==5
	tag(btn(action,456,519,368,51,app.back,true,20,"",SERIF),"return","",-1,true)

func story_change(n):
	story_index=clampi(story_index+n,0,5)
	refresh_later()



func trade(page):
	frame(250,126,780,468)
	var info=R.TOWN[page]
	text("LOWTOWN",280,162,720,32,20,GOLD,SERIF,1)
	text(info[0],280,204,720,68,46,IVORY,HEAD,1)
	line(334,286,612)
	text("“"+info[1]+"”",338,315,604,111,25,PALE,BODY,1,true)
	text(str(app.run.h.gold)+" gold",287,442,706,43,20,GOLD,BODY,1)
	btn("Back",302,505,150,48,app.back)
	btn(info[2],467,505,511,48,service,true)

func service():
	app.run.action("service")
	app.back()

func vault():
	frame(80,85,1120,550)
	var a=app.run.h
	text("Lowtown storehouse",102,108,1076,63,45,IVORY,HEAD,1)
	var detail=text("Select an item to move it. Equipped items stay in your pack.",128,548,787,53,21,PALE)
	for j in 2:
		var items=a.items if j==0 else a.stash
		var left=121+j*538
		text(("PACK" if j==0 else "STORAGE")+"    /    %d OF 24"%items.size(),left,170,480,37,19,GOLD,SERIF)
		for i in 24:
			var b=btn("",left+i%6*82,222+i/6*77,75,70,app.run.action.bind("deposit" if j==0 else "take",i))
			if i>=items.size():
				b.disabled=true
				continue
			var it=Catalog.item(items[i])
			thumbnail(it,8,6,58,b)
			tag(b,("deposit:" if j==0 else "take:")+str(i),"vault",j)
			on_inspect(b,detail.set_text.bind(it.name+"    /    "+it.info))
			b.tooltip_text=it.name
			if j==0 and it.id in a.worn.values(): b.disabled=true
	btn("Done",951,552,182,45,app.back,true)



func chest_view():
	var r=app.run
	if chest_idx<0 or chest_idx>=r.objects.size():
		app.show_page.call_deferred("play")
		return
	var o=r.objects[chest_idx]
	var items=o.get("contents",[])
	var heading_text="Hidden reliquary" if o.get("secret",false) else "Ironbound chest"
	if o.has("owner_tag"): heading_text=o.owner_tag+"’s pack"
	frame(78,94,1124,532)
	text(heading_text,122,121,504,62,43,IVORY,HEAD)
	text("Your pack",670,121,334,62,41,IVORY,HEAD)
	text("%d / 24"%r.h.items.size(),977,138,183,36,19,GOLD,SERIF,2)
	line(122,192,484)
	line(671,192,487)
	var actual=[]
	for index in items.size():
		if items[index]>=0: actual.append(index)
	var nameplate=text("Select an item to take it",127,478,474,38,24,IVORY,HEAD)
	var info=text("",127,514,483,27,18,TEAL)
	var slots=R.grid(r.h)
	for j in 24:
		var x=125+j%6*81
		var y=211+j/6*65
		if j<actual.size():
			var index=actual[j]
			var it=Catalog.item(items[index])
			var b=btn("",x,y,75,60,r.action.bind("take_slot",chest_idx*100+index))
			thumbnail(it,10,1,58,b)
			tag(b,"take:%d"%j,"loot",j,j==0)
			on_inspect(b,describe.bind(nameplate,info,it))
			if j==0: describe(nameplate,info,it)
		else: box(x,y,75,60,Color("151310"),Color("3b3026"),1)
		var cell=box(x+546,y,75,60,Color("191612"),Color("44382b"),1)
		if slots[j]>=0:
			var it=Catalog.item(r.h.items[slots[j]])
			thumbnail(it,10,1,58,cell)
			cell.mouse_filter=MOUSE_FILTER_STOP
			tag(cell,"packed:%d"%j,"packed",j)
			on_inspect(cell,describe.bind(nameplate,info,it))
	if actual.is_empty(): nameplate.text="No gear left" if o.has("contents") else "Opening…"
	icon("coin",677,487,29)
	text(str(o.get("coins",0))+" gold"+("    +    supplies" if o.has("supplies") else ""),716,479,425,42,22,GOLD)
	text("Coins and provisions come with the first item.",676,515,490,28,18,PALE)
	btn("Close",124,552,168,43,app.back)
	tag(btn("Take all",879,552,276,43,r.action.bind("chest",chest_idx*10+9),true,18,"",SERIF),"take_all").disabled=o.used
	if o.used: app.show_page.call_deferred("play")

func describe(nameplate,info,item):
	nameplate.text=item.name
	info.text=item.info

func echo(replay):
	var r=app.run
	var index=recalled if replay else int((r.depth-1)/4)
	var has_memory=index in r.h.memories
	frame(199,88,882,539)
	text("MEMORY    /    "+["I","II","III","IV","V"][index],248,123,784,39,18,GOLD,SERIF,1)
	text(R.MEMORY_TITLES[index],237,165,806,65,49,IVORY,HEAD,1)
	line(270,250,740)
	text(R.MEMORIES[index],282,268,716,169,24,IVORY,BODY,1,true)
	if has_memory:
		text("You remember this voice.   •   %d of 5"%r.h.memories.size(),254,447,772,38,21,GOLD,BODY,1)
		btn("Return",478,521,324,50,app.show_page.bind("journal" if replay else "play"),true)
	else:
		text("Choose a gift to carry out of the memory.",242,438,796,38,22,GOLD,BODY,1)
		btn("Remember   /   +1 to every attribute",258,491,374,51,r.action.bind("memory",0),true,20)
		btn("Accept a rare relic",649,491,374,51,r.action.bind("memory",1),false,20)
		btn("Decide later",499,556,282,39,app.back,false,18)
