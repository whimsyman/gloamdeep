extends Node

const R=preload("res://game/rules.gd")
const Run=preload("res://game/run.gd")
const Checkpoint=preload("res://net/checkpoint.gd")
var slot=1
var loading_slot=false
var save_path: String:
	get: return Checkpoint.path(pref.folder,"expedition",slot)
var pref=preload("res://game/settings.gd").new()
var room=preload("res://net/room.gd").new()
var progress=preload("res://net/party_save.gd").new()
var _hello={}
var _save_error=false
var models=preload("res://models/models.gd").new()
var loot=preload("res://models/loot.gd").new()
var audio=preload("res://game/audio.gd").new()
var menu=preload("res://ui/menu.gd").new()
var hud=preload("res://ui/hud.gd").new()
var effect=ColorRect.new()
var run
var party={}
var screen="title"
var mode="solo"
var seed_text=""
var seed_value=0
var loops=0
var best=0
var error_message=""
var saved=false
var pause_on_blur=true
var handshake=0.0
var background_online=false
var _buttons_down={}
var _suppressed={}
var _wheel_at=0
var _wheel_slot=-1
var _capture_frame=-1

func _ready():
	add_child(pref)
	progress.folder=pref.folder
	add_child(room)
	audio.pref=pref
	add_child(audio)
	var layer=CanvasLayer.new()
	add_child(layer)
	effect.size=Vector2(1280,720)
	effect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	effect.material=ShaderMaterial.new()
	effect.material.shader=preload("res://ui/horror.gdshader")
	layer.add_child(effect)
	var touch=preload("res://ui/touch.gd").new()
	touch.app=self
	pref.touch=touch
	pref.pad=preload("res://ui/pad.gd").new()
	pref.pad.app=self
	pref.pad.p=pref
	add_child(pref.pad)
	for target in [menu,hud,touch]:
		target.app=self
		target.p=pref
		target.size=Vector2(1280,720)
		target.mouse_filter=Control.MOUSE_FILTER_IGNORE
		layer.add_child(target)
	get_viewport().size_changed.connect(layout)
	layout()
	room.opened.connect(on_opened)
	room.joined.connect(on_joined)
	room.lost_peer.connect(on_lost)
	room.received.connect(on_packet)
	room.failed.connect(on_error)
	if not pref.testing:
		var history=ConfigFile.new()
		history.load(pref.folder+"history.cfg")
		best=history.get_value("story","best",0)
		loops=history.get_value("story","loops",0)
		saved=has_solo_save()
	get_tree().auto_accept_quit=false
	audio.score(false)
	show_page("title")

func layout():
	var extent=get_viewport().get_visible_rect().size
	effect.size=extent
	effect.material.set_shader_parameter("resolution",(extent*.5).round())
	for surface in [menu,hud,pref.touch]:
		surface.position=((extent-Vector2(1280,720))*.5).round()
		surface.queue_redraw()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN] and pref.pad:
		pref.pad.focus(what==NOTIFICATION_APPLICATION_FOCUS_IN)
		if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
			pref.touch._release_all()
			if run: run.cancel_gesture()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree(): quit()
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and background_online:
		restore_display()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_buttons_down.clear()
		_suppressed.clear()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and run:
		if run.online:
			if not background_online: save_party()
			run.sprint_on=false
			# Avoid waiting on a hidden window's swap chain while relaying
			# actions. Physics and the room operate at their normal cadence.
			background_online=true
			Engine.max_fps=60
			if DisplayServer.get_name()!="headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if screen=="play" and pause_on_blur and not pref.testing: show_page("pause")

func restore_display():
	background_online=false
	pref.apply()

func _process(dt):
	if screen=="lobby" and not room.is_host and not party.has(room.host_id):
		handshake-=dt
		if handshake<=0:
			handshake=1.6
			room.send(_hello)
	effect.visible=run!=null and pref.o.ps2
	if effect.visible:
		effect.material.set_shader_parameter("distortion",pref.o.distortion)
		effect.material.set_shader_parameter("grain",pref.o.grain)

func show_page(page):
	if screen=="settings": pref.save()
	if page!=screen:
		pref.pad.change_page()
		pref.touch._release_all()
		if run and screen=="play": run.cancel_gesture()
		_wheel_slot=-1
		for code in _buttons_down: _suppressed[code]=true
		if page=="play":
			_capture_frame=Engine.get_process_frames()
			for key in ["Attack","Block"]:
				if pref.down(key): _suppressed[pref.keys[key]]=true
	if page=="title":
		if background_online: restore_display()
		if run and run.online and screen not in ["victory","fallen","error"]: save_party()
		room.leave()
		progress.clear_session()
		_hello.clear()
		party.clear()
		hud.messages.clear()
		hud.hits.clear()
		if run:
			remove_child(run)
			run.queue_free()
			run=null
			audio.score(false)
		saved=has_solo_save()
	if page=="codex": menu.story_index=0
	screen=page
	menu.wait_key=""
	cursor()
	refresh()

func cursor():
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if screen=="play" else (Input.MOUSE_MODE_HIDDEN if pref.pad.active else Input.MOUSE_MODE_VISIBLE)

func refresh():
	menu.render()

func back():
	match screen:
		"play": show_page("pause")
		"title": pass
		"handheld":
			if pref.pad.measuring:
				pref.pad.change_page()
				refresh()
			else: show_page("settings")
		"pad_bindings":
			if pref.pad.learning!="": pref.pad.choose_button("")
			else: show_page("settings")
		"settings": show_page("pause" if run else "title")
		"connecting","lobby":
			room.leave()
			party.clear()
			show_page("online")
		"slots": show_page("title" if mode=="solo" else "online")
		"replace_slot": show_page("create")
		"create": show_page("online" if mode=="join" else "slots")
		"abandon": show_page("pause")
		"codex","online","victory","fallen","error": show_page("title")
		_: show_page("play" if run else "title")

func held(action):
	if screen!="play" or background_online: return false
	var code=pref.keys[action]
	if not pref.down(action):
		_suppressed.erase(code)
		return false
	return not _suppressed.has(code)

func _input(e):
	if not is_inside_tree(): return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		pref.pad.feed(e)
		return
	if pref.touch!=null and pref.touch.active and screen=="play" and (e is InputEventMouseMotion or e is InputEventMouseButton) and e.device==-1: return
	if e is InputEventMouseMotion and e.relative.length_squared()>3.0 and Engine.get_process_frames()>_capture_frame+1:
		pref.pad.desktop(true)
	if screen=="play" and e is InputEventMouseMotion:
		if _capture_frame==Engine.get_process_frames() or background_online: return
		run.look(e.screen_relative if e.screen_relative!=Vector2.ZERO else e.relative)
		return
	if not (e is InputEventKey or e is InputEventMouseButton): return
	var code=pref.event_code(e)
	if not e.is_pressed():
		_buttons_down.erase(code)
		_suppressed.erase(code)
		return
	if e.is_echo(): return
	pref.pad.desktop()
	if e.device!=-1 and pref.touch.active:
		pref.touch._release_all()
		pref.touch.active=false
	if code not in [-4,-5]:
		if _buttons_down.has(code):
			if screen=="play": get_viewport().set_input_as_handled()
			return
		_buttons_down[code]=true
	if menu.wait_key!="":
		get_viewport().set_input_as_handled()
		if code!=KEY_ESCAPE:
			if code in [0,-4,-5,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6] or code< -7:
				hud.tell("Choose a key other than the weapon shortcuts")
				return
			pref.rebind(menu.wait_key,code)
		menu.wait_key=""
		refresh()
		return
	if code==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back()
		return
	if screen=="play":
		get_viewport().set_input_as_handled()
		if background_online or _suppressed.has(code): return
		if code>=KEY_1 and code<=KEY_6:
			_wheel_slot=-1
			run.action("equip",code-KEY_1)
		elif code==-4 or code==-5:
			cycle_weapon(1 if code==-5 else -1,true)
		else:
			var cmd=pref.keys.find_key(code)
			if cmd and cmd not in ["Sneak","Forward","Back","Left","Right","Block"]: run.press(cmd)
	elif screen in ["hero","journal","map","pack","relics","outfit","skills","shop","vault","chest"]:
		var cmd=pref.keys.find_key(code)
		if cmd in ["Hero","Journal","Map","Pack","Skills","Loadout","Outfit"]:
			get_viewport().set_input_as_handled()
			var target="relics" if cmd=="Loadout" else cmd.to_lower()
			show_page("play" if target==screen else target)
	elif screen in ["note","chapter","warden"] and code in [KEY_SPACE,KEY_ENTER]:
		get_viewport().set_input_as_handled()
		back()
	elif screen=="title" and code in [KEY_DOWN,KEY_UP,KEY_ENTER] and not menu.title_buttons.is_empty():
		get_viewport().set_input_as_handled()
		var idx=menu.highlighted
		if code==KEY_ENTER: menu.title_buttons[idx].get_parent().pressed.emit()
		else:
			idx=posmod(idx+(1 if code==KEY_DOWN else -1),menu.title_buttons.size())
			menu.title_buttons[idx].get_parent().grab_focus()

func cycle_weapon(step,wheel=false):
	var now=Time.get_ticks_msec()
	if wheel and _wheel_slot>=0 and now-_wheel_at<70: return
	var current=_wheel_slot if _wheel_slot>=0 and now-_wheel_at<350 else run.h.wpn
	_wheel_at=now
	for i in range(1,7):
		var j=posmod(current+i*step,6)
		if R.weapon_in_pack(run.h,j)>=0:
			if j!=current:
				_wheel_slot=j
				run.action("equip",j)
			break

func new_game(multiplayer_game):
	mode="host" if multiplayer_game else "solo"
	seed_text=""
	loading_slot=false
	show_page("slots")

func load_game(multiplayer_game=false):
	mode="host" if multiplayer_game else "solo"
	loading_slot=true
	show_page("slots")

func slot_info(number):
	var kind="party_host" if mode=="host" else "expedition"
	return Checkpoint.describe(Checkpoint.path(pref.folder,kind,number),kind)

func choose_slot(number):
	if screen!="slots" or number<1 or number>Checkpoint.COUNT: return
	slot=number
	progress.slot=slot
	if not loading_slot: show_page("create")
	elif mode=="host": resume_party()
	else: resume_save()

func has_solo_save():
	for n in range(1,Checkpoint.COUNT+1):
		if Checkpoint.exists(Checkpoint.path(pref.folder,"expedition",n)): return true
	return false

func join_game():
	mode="join"
	show_page("create")

func host_summary(): return progress.summary(true)
func guest_summary(): return progress.summary(false)
func can_host_save(): return not host_summary().is_empty()

func resume_party():
	if not progress.identify() or not progress.restore_host():
		on_error("The hosted expedition could not be restored on this profile.")
		return
	mode="host"
	party.clear()
	show_page("connecting")
	room.host()

func save_party():
	if not run or not run.online or run.transition or progress.campaign.is_empty():
		return false
	var ok=progress.write(run)
	if not ok and not _save_error:
		hud.tell("Co-op save failed. Check free space and folder permissions.")
	_save_error=not ok
	return ok

func party_ready():
	if not run or not run.online: return true
	var missing=PackedStringArray()
	for a in run.actors.values():
		if a.hp<=0: missing.append(a.tag+" (revive)")
		elif run.flat(a.pos,run.world.exit)>3.5 or not run.world.clear(a.pos,run.world.exit):
			missing.append(a.tag)
	if missing.is_empty(): return true
	run.event("","Gather at the portal   •   "+", ".join(missing),"bell",{"ping":run.world.exit})
	return false

func confirm_hero():
	if mode!="join" and slot_info(slot).exists:
		show_page("replace_slot")
		return
	commit_hero()

func commit_hero():
	pref.o.name=pref.o.name.strip_edges().left(16)
	if pref.o.name.is_empty(): pref.o.name="Wren"
	seed_value=0
	if not seed_text.strip_edges().is_empty():
		seed_value=seed_text.to_int() if seed_text.is_valid_int() else seed_text.hash()
	pref.save()
	if mode=="solo":
		launch()
		return
	if not progress.identify():
		on_error("Unable to open your local co-op profile. Check your save folder.")
		return
	progress.clear_session()
	show_page("connecting")
	party.clear()
	if mode=="host":
		progress.new_campaign()
		room.host()
	else: room.join_code(menu.code)

func my_config():
	return {"name":pref.o.name,"job":pref.o.job,"race":pref.o.race,
		"face":pref.o.get("face",0),"palette":pref.o.get("palette",0)}

func on_opened(_code):
	progress.profiles[room.my_id]=progress.leader_id()
	party[room.my_id]=progress.config(progress.leader_id(),{} if not progress.pending.is_empty() else my_config())
	show_page("lobby")

func on_joined():
	handshake=1.6
	party[room.my_id]=my_config()
	_hello=progress.invitation(my_config(),room.host_id,room.my_id)
	room.send(_hello)
	show_page("lobby")

func on_lost(id):
	party.erase(id)
	progress.park_guest(id,run)
	if run:
		if run.actors.has(id): hud.tell(run.actors[id].tag+" left")
		run.actors.erase(id)
		run.forget_peer(id)
		save_party()
	elif screen=="lobby":
		room.send({"type":"roster","party":party})
		refresh()

func on_packet(id,data):
	if room.is_host and data.get("type")=="ready":
		var hero=data.get("hero")
		if not hero is Dictionary: return
		if not hero.get("name","") is String: return
		for field in ["job","race","face","palette"]:
			if not hero.get(field,0) is int: return
		if party.has(id):
			if not run: room.send({"type":"roster","party":party},id)
			return
		var profile=progress.verify(data,room.my_id,id)
		if profile.is_empty() or profile in progress.profiles.values():
			room.send({"type":"denied","reason":"Profile already connected or invalid. Use a separate local profile."},id)
			return
		progress.profiles[id]=profile
		var cfg={"name":str(hero.get("name","Wren")).strip_edges().left(16),
			"job":clampi(int(hero.get("job",0)),0,R.JOBS.size()-1),
			"race":clampi(int(hero.get("race",0)),0,R.RACES.size()-1),
			"face":clampi(int(hero.get("face",0)),0,4),"palette":clampi(int(hero.get("palette",0)),0,5)}
		cfg=progress.config(profile,cfg)
		party[id]=cfg
		if run:
			if not run.actors.has(id):
				run.actors[id]=progress.revive(id,cfg,run.pack())
				hud.tell(cfg.name+" joined")
				room.send(run.pack())
				save_party()
		else:
			room.send({"type":"roster","party":party})
			refresh()
	elif run: run.network(id,data)
	elif screen=="lobby" and id==room.host_id:
		if data.get("type")=="roster":
			party=data.party
			refresh()
		elif data.get("type")=="denied":
			room.leave()
			on_error(data.reason)
		elif data.get("type")=="state" and Checkpoint.valid_state(data,room.my_id):
			data.seen=progress.guest_map(data)
			launch(data)

func on_error(reason):
	if screen in ["fallen","victory"]: return
	if run and run.online: save_party()
	error_message=reason
	show_page("error")

func launch(snapshot={}):
	if room.is_host and not progress.pending.is_empty():
		snapshot=progress.resume_snapshot(party)
	menu.selection=0
	menu.note=0
	run=Run.new()
	run.friendly=pref.o.get("friendly",false)
	add_child(run)
	run.start(self,snapshot)
	if run.online:
		save_party()
		if run.host: room.send(run.pack())

func descend():
	if not run or run.depth>=20: return
	if run.online and not party_ready():
		run.transition=false
		return
	if run.depth%4==0 and not run.town:
		run.town=true
	else:
		run.town=false
		run.depth+=1
	run.build_floor(true)
	if run.online:
		save_party()
		room.send(run.pack())
	else:
		save_run()
		if pref.o.stories and not run.town:
			if run.depth%4==1: show_page("chapter")
			elif run.depth%4==0: show_page("warden")

func finish(result):
	if not run: return
	if not run.online and not pref.testing:
		if result=="fallen": loops+=1
		else: loops=0
		save_history()
		Checkpoint.clear(save_path)
		saved=has_solo_save()
	show_page(result)
	if run.online:
		progress.finish(run.host)
		room.leave()

func exit_run():
	if run.online: show_page("abandon")
	else:
		if save_run() or pref.testing: show_page("title")

func really_leave():
	show_page("title")

func quit():
	if run and not run.online and not run.transition: save_run()
	if run and run.online: save_party()
	pref.save()
	room.leave()
	get_tree().quit()

func can_continue(): return saved

func save_history():
	if pref.testing: return
	var c=ConfigFile.new()
	c.set_value("story","best",best)
	c.set_value("story","loops",loops)
	c.save(pref.folder+"history.cfg")

func save_run():
	if not run or run.online or pref.testing or run.transition or run.h.hp<=0: return false
	var data=run.pack()
	data.seen=run.seen
	if Checkpoint.write(save_path,"expedition",data):
		saved=true
		best=maxi(best,run.depth)
		save_history()
		return true
	hud.tell("Could not write save file")
	return false

func resume_save():
	var data=Checkpoint.read(save_path,"expedition")
	if data.is_empty():
		on_error("This save could not be read. Your other slots are still available.")
		return
	mode="solo"
	launch(data)
	if data.get("recovered",false): hud.tell("Restored the last good backup   •   Slot %02d"%slot)
