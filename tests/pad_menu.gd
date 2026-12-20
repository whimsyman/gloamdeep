extends SceneTree
## Headless navigation regression. Exercise the actual scene, pad.feed,
## fully rebuilt controls, and simulation. No device or user profile needed.
const R=preload("res://game/rules.gd")
const KEYS={"up":JOY_BUTTON_DPAD_UP,"down":JOY_BUTTON_DPAD_DOWN,"left":JOY_BUTTON_DPAD_LEFT,"right":JOY_BUTTON_DPAD_RIGHT,
	"accept":JOY_BUTTON_A,"back":JOY_BUTTON_B,"x":JOY_BUTTON_X,"y":JOY_BUTTON_Y,"start":JOY_BUTTON_START,
	"prev":JOY_BUTTON_LEFT_SHOULDER,"next":JOY_BUTTON_RIGHT_SHOULDER,"select":JOY_BUTTON_BACK}
var app
var pad
var menu
var run
var folder="res://.godot/menu_qa_"+Crypto.new().generate_random_bytes(8).hex_encode()+"/"
var gallery=false
var errors=0
var limit=0

func _initialize():
	gallery=DisplayServer.get_name()!="headless"
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or AudioServer.get_driver_name()!="Dummy" or (gallery and OS.get_environment("GLOAM_NAV_PREVIEW")!="isolated"):
		quit(2)
		return
	limit=Time.get_ticks_msec()+90000
	begin.call_deferred()

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		printerr("Menu test timed out")
		quit(1)
	return false

func _finalize():
	var path=ProjectSettings.globalize_path(folder)
	for file in ["preferences.cfg","history.cfg","expedition.gd3","expedition.gd3.tmp","expedition.gd3.bak"]:
		if FileAccess.file_exists(path+file): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func check(ok,what):
	if ok: print("PASS  ",what)
	else:
		errors+=1
		printerr("FAIL  ",what," on ",app.screen," at ",focus_id())
	return ok

func focus_id():
	return menu.pad_focus.get_meta("pad_id","") if is_instance_valid(menu.pad_focus) else ""

func button(action):
	for down in [true,false]:
		var event
		if action in ["lt","rt"]:
			event=InputEventJoypadMotion.new()
			event.axis=JOY_AXIS_TRIGGER_LEFT if action=="lt" else JOY_AXIS_TRIGGER_RIGHT
			event.axis_value=1.0 if down else 0.0
		else:
			event=InputEventJoypadButton.new()
			event.button_index=KEYS[action]
			event.pressed=down
		event.device=51
		pad.feed(event)

func sequence(actions):
	for action in actions.split(" "): button(action)

func key(code,unicode=0):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.unicode=unicode
		event.pressed=down
		root.push_input(event,true)

func click(v):
	var point=v.get_global_transform_with_canvas()*(v.size*.5)
	var move=InputEventMouseMotion.new()
	move.position=point
	move.relative=Vector2(40,0)
	root.push_input(move,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=point
		root.push_input(event,true)

func text_contains(value):
	for v in menu.get_children():
		if (v is Label or v is Button) and value in v.text: return true
	return false

# Walk the actual directional graph. A reachable first button alone can
# disguise a disconnected row, especially on the asymmetrical hero screen.
func reachable(what):
	# Horizontal navigation also steps sliders and cycling controls.
	# Keep this traversal independent of the next interaction test.
	var originals=app.pref.o.duplicate()
	var first=menu.pad_focus
	var seen=[]
	var queue=[first]
	while not queue.is_empty():
		var v=queue.pop_front()
		if v in seen: continue
		seen.append(v)
		for dir in ["left","right","up","down"]:
			menu._focus(v)
			menu._step(dir)
			if menu.pad_focus not in seen: queue.append(menu.pad_focus)
	menu._focus(first)
	for key in originals: app.pref.o[key]=originals[key]
	var missing=[]
	for v in menu._targets:
		if v not in seen and menu._valid(v): missing.append(v.get_meta("pad_id"))
	check(missing.is_empty(),what+"   "+str(seen.size())+" reachable"+("   missing "+str(missing) if missing else ""))

func capture(label):
	if not gallery: return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/proof"))
	root.get_texture().get_image().save_png("res://.godot/proof/nav_"+label+".png")

func begin():
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(2)
		return
	app=load("res://main.tscn").instantiate()
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	assert(app.pref.testing and app.pref.folder==folder)
	menu=app.menu
	pad=app.pref.pad
	pad.focus(true)
	await front_end()
	await settings()
	app.pref.o.stories=false
	app.pref.o.job=0
	app.mode="solo"
	app.seed_value=840911
	app.launch()
	run=app.run
	run.set_physics_process(false)
	await process_frame
	await pack()
	await magic()
	await chest()
	app.queue_free()
	await create_timer(.45).timeout
	print("MENU PASS" if errors==0 else "MENU FAIL")
	quit(1 if errors else 0)

func front_end():
	check(not menu.pad_action("accept") and app.screen=="title","Inactive pad cannot activate a menu")
	button("down")
	check(focus_id()=="party" and menu.highlighted==1 and menu.pad_focus.has_focus(),"First input claims focus and moves once")
	await capture("title")
	sequence("accept down")
	check(focus_id()=="code","D-pad reaches the room code field")
	button("accept")
	if not check(is_instance_valid(menu.keyboard),"Open controller keyboard"): return
	sequence("accept right accept next x accept")
	for i in 10: button("accept")
	await capture("code")
	button("start")
	check(menu.code=="ABBB-BBBB-BBBB" and menu.keyboard==null and focus_id()=="code","Room keyboard filters, groups and commits a twelve-character code")
	sequence("accept lt back")
	check(menu.code=="ABBB-BBBB-BBBB" and app.screen=="online","B cancels a draft without closing multiplayer")
	sequence("right accept")
	check(app.mode=="join" and app.screen=="create","Controller opens join character selection without joining yet")
	sequence("back back")
	check(app.screen=="title" and focus_id()=="party","Returning to title restores the previous choice")
	sequence("up accept down accept")
	if not check(app.screen=="create" and app.slot==2 and focus_id()=="name","Create a hero in the chosen slot"): return
	reachable("Every ancestry, calling, dye and editor control")
	button("accept")
	key(KEY_A,97)
	app.refresh()
	check(menu.keyboard!=null and menu.keyboard.draft=="a","Physical typing and page refresh preserve the modal draft")
	key(KEY_ESCAPE)
	check(menu.keyboard==null and app.screen=="create" and app.pref.o.name=="Wren","Physical Escape cancels just the keyboard")
	button("accept")
	key(KEY_B,98)
	key(KEY_ENTER)
	check(menu.keyboard==null and app.pref.o.name=="b","Physical Enter commits without activating the field again")
	button("accept")
	click(menu.keyboard.cells[0][0])
	click(menu.keyboard.done)
	check(menu.keyboard==null and app.pref.o.name=="1","Switch to a pointer and click through the modal keyboard")
	sequence("accept accept right accept y right accept")
	await capture("name")
	sequence("prev x start")
	check(app.pref.o.name=="Qwe","Name keyboard supports case, insert, caret motion and erase")
	sequence("down right accept")
	await process_frame
	check(app.pref.o.race==1 and menu.pad_focus.text=="Elf","Ancestry survives a full page rebuild")
	sequence("down down down down")
	if not check(focus_id()=="seed","Navigate past both character grids to the seed field"): return
	sequence("accept accept right accept start")
	check(app.seed_text=="12","Set a world seed using the controller")
	await capture("create")
	button("back")
	check(focus_id()=="slot:2","Back restores the selected slot")
	button("back")
	check(focus_id()=="play","Title remembers New Game")

func settings():
	app.show_page("settings")
	button("next")
	await process_frame
	if not check(menu.tab==1 and menu.pad_focus is HSlider,"RB focuses the first sound slider"): return
	var old=app.pref.o.master
	sequence("left lt")
	check(app.pref.o.master==old-6,"Fine and coarse slider control")
	button("down")
	var saved=focus_id()
	app.refresh()
	check(focus_id()==saved and menu.pad_focus.has_focus(),"Refresh keeps slider focus")
	pad.desktop()
	check(menu.pad_focus==null and not menu.guide.visible,"Pointer mode hides focus and controller prompts")
	pad.claim(51)
	check(focus_id()==saved and menu.guide.visible,"Controller return restores the same slider")
	for i in 3:
		button("next")
		await process_frame
	check(menu.tab==7,"Shoulders follow visual order to Controller settings")
	reachable("All controller settings including handhelds")
	app.show_page("handheld")
	reachable("All controls on handheld page")
	button("back")
	button("right")
	await process_frame
	check(app.pref.o.scheme==1 and menu.pad_focus.text=="›","Cycling button updates the preset and preserves focus")
	await capture("options")
	sequence("up up accept")
	if not check(app.screen=="pad_bindings" and focus_id()=="binding:Attack","Header opens the remapping panel"): return
	reachable("Every binding and both footer actions")
	sequence("down accept")
	await process_frame
	check(pad.learning=="Block" and menu.guide.legend==[["START","Cancel assignment"]],"Listening for a new guard binding has a distinct prompt")
	await capture("binding")
	button("start")
	await process_frame
	check(pad.learning=="" and focus_id()=="binding:Block","Menu cancels binding capture in place")
	button("back")
	check(app.screen=="settings" and menu.tab==7 and menu.pad_focus.text=="Customize buttons","Remap screen returns to the original control")
	button("next")
	await process_frame
	button("accept")
	await process_frame
	button("back")
	await process_frame
	check(menu.wait_key=="" and app.screen=="settings","Cancel rebinding without leaving the screen")
	button("back")

func pack():
	var a=run.h
	app.show_page("pack")
	if not check(focus_id()=="item:0" and run.h.worn.has("weapon"),"Pack starts on the first item"): return
	button("accept")
	await process_frame
	check(not a.worn.has("weapon") and focus_id()=="item:0","Unequip and keep the selected item")
	button("accept")
	await process_frame
	check(a.worn.has("weapon"),"Re-equip from the grid")
	sequence("x right accept")
	await process_frame
	check(a.cells[0]==1 and a.cells[1]==0 and focus_id()=="item:0","Swap occupied slots and retain the picked item")
	sequence("x left accept")
	await process_frame
	sequence("right x down down down right right right right")
	app.refresh()
	check(menu.moving==1 and focus_id()=="empty:23" and menu.selection==1,"Move selects an empty destination and keeps source details")
	await capture("move")
	button("accept")
	await process_frame
	check(a.cells[1]==23 and menu.moving<0 and focus_id()=="item:1","Place an item and keep focus at its new location")
	sequence("x up back")
	check(menu.moving<0 and focus_id()=="item:1" and a.cells[1]==23,"Cancel a move without closing the journal")
	var count=a.items.size()
	button("y")
	await process_frame
	check(a.items.size()==count-1 and run.objects[-1].kind=="drop","Drop the selected item")
	for o in run.objects:
		if o.kind=="merchant":
			stage(o.pos+Vector3.BACK*.65)
			break
	app.refresh()
	await capture("pack")
	count=a.items.size()
	var gold=a.gold
	button("rt")
	await process_frame
	check(a.items.size()==count-1 and a.gold>gold,"Sell the selected unequipped item near Edda")
	button("next")
	check(app.screen=="outfit","RB opens gear")
	check(text_contains("Hold LB to guard.") and text_contains("[Y]"),"Gear shows remapped guard and offhand controls")
	await capture("outfit")
	button("accept")
	check(app.screen=="pack" and menu.selection==0,"Gear links to the corresponding pack item")
	sequence("next next")
	check(app.screen=="relics","Shoulders reach loadout")

func magic():
	var a=run.h
	a.spells=range(R.SPELLS.size())
	app.refresh()
	reachable("Every equipped weapon, provision, spell and journal tab")
	check(text_contains("Cast left   [LT]        Cast right   [RT]"),"Bumper attack shows both trigger hints")
	app.pref.o.scheme=2
	app.refresh()
	check(text_contains("Cast left   [RB]        Cast right   [LB]"),"Left-trigger layout swaps cast hints")
	pad.desktop()
	check(text_contains("Cast left   [Z]        Cast right   [Q]"),"Physical keyboard restores binding hints")
	app.pref.o.scheme=0
	pad.claim(51)
	check(text_contains("Cast left   [LB]        Cast right   [RB]"),"Standard controller restores shoulder hints")
	for i in 4:
		if menu._role(menu.pad_focus)=="spell": break
		button("right")
	if not check(menu._role(menu.pad_focus)=="spell","Move from weapon selection to the spellbook"): return
	for i in R.SPELLS.size():
		if menu._index(menu.pad_focus)==7: break
		button("down")
	button("lt")
	await process_frame
	check(a.spell_l==7 and a.spell==0,"LT assigns Tidal hose to only the left hand")
	button("rt")
	await process_frame
	check(a.spell==7 and R.twin(a) and R.cost(a)==3,"RT enables twin casting with the real mana cost")
	await capture("book")
	button("x")
	await process_frame
	check(a.spell_l==-1 and not R.twin(a),"X clears the left hand")
	sequence("up accept")
	await process_frame
	check(a.spell_l==6 and a.spell==7,"A assigns the selected left-hand slot")
	sequence("right accept")
	await process_frame
	check(a.spell_l==6 and a.spell==6 and not R.twin(a),"A assigns the right-hand slot without mislabelling utility magic")
	sequence("next prev")
	check(focus_id()=="right:6","Shoulder return restores a specific spell and hand")
	button("y")
	check(focus_id()=="right:14","Page advance preserves row and hand")
	reachable("All controls on leaf two")
	button("y")
	check(focus_id()=="right:22","Third page preserves hand")
	reachable("All controls on leaf three")
	button("y")
	check(focus_id()=="right:6","The final page wraps back to leaf one")
	sequence("next next next next next")
	check(app.screen=="shop","Journal traverses all tabs when a trader is nearby")
	button("back")

func stage(pos):
	run.body.position=pos
	run.h.pos=pos
	run.h.yaw=0
	run.h.pitch=0

func chest():
	for o in run.objects:
		if o.kind!="chest" or o.used: continue
		stage(o.pos+Vector3.BACK*1.25)
		run.action("Use")
		await process_frame
		await process_frame
		if not check(app.screen=="chest" and focus_id()=="take:0","Opening a chest focuses its first item"): return
		reachable("Chest and packed item previews")
		var count=run.h.items.size()
		var second=o.contents[1]
		sequence("right accept")
		await process_frame
		await process_frame
		check(run.h.items[-1]==second and focus_id()=="take:1","Take one item and keep focus on the next entry")
		await capture("chest")
		button("x")
		await process_frame
		await process_frame
		check(app.screen=="play" and o.used and run.h.items.size()==count+3,"X takes the remaining chest contents once and resumes")
		return
	check(false,"Test floor contains a chest")
