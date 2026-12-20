extends "res://game/simulation.gd"
const Checkpoint=preload("res://net/checkpoint.gd")

var body:CharacterBody3D
var cam:Camera3D
var torch:OmniLight3D
var hands
var wield = ""
var view_mobs = []
var view_objects = []
var view_players = {}
var markers = []
var seen = {}
var t = 0.0
var walked = 0.0
var step = 0.0
var stride = 0.0
var block = 0.0
var swing = 0.0
var pulse = 0.0
var shake = 0.0
var net_t = 0.0
var look_y = 0.0
var sight_t = 0.0
var sprint_lock = false
var sprint_on = false
var save_t = 20.0
var p
var last_input = {}
var next_shot = 0.0
var _tracks := {}
var _outbox := []
var _acks := {}
var _sequence := 0
var _last_pose := 0
var _last_sent := 0
var _last_floor := ""
var _save_in := 6.0
var _waiting_events := {}
var _event_number := 0
var _delivered := 0
var _refresh_page := ""
var _predicted_sound := ""
var _acting_peer := ""
var _sent_guard := false
var _sent_draw := false
var _moves_left := {}
const MENU_PAGES = ["pack","hero","skills","shop","relics","outfit","vault","chest","healer","scholar","smith","journal","echo"]
const ITEM_ACTIONS = ["activate","expend","sell","drop","deposit","move_item"]
const SNAPSHOT_INTERVAL := .092


func pack():
	return {"type":"state","depth":depth,"seed":run_seed,"actors":actors,"mobs":mobs,"ward":ward,
		"objects":objects,"diff":difficulty,"version":3,"town":town,"sigils":sigils,"rng":rng.state,
		"feature_states":feature_states,"hazards":hazards,"friendly":friendly,"trap_clock":trap_clock,
		"burning_feats":burning_feats,"burn_scan":burn_scan,
		"campaign":app.progress.campaign if online else "","acks":_acks,
		"spawn":world.spawn,"spawn_yaw":world.yaw}

func unpack(data):
	depth=data.depth
	run_seed=data.seed
	actors=data.actors
	mobs=data.mobs
	for actor in actors.values():
		if not actor.has("cd_l") or not actor.has("spell_l") or not actor.has("dodge") or not actor.has("rites"): R.upgrade(actor)
	for m in mobs:
		if not m.has("home"): m.home=m.pos
		if not m.has("rage"): m.rage=false
	objects=data.objects
	ward=data.ward
	town=data.get("town",false)
	sigils=data.get("sigils",[])
	rng.state=data.get("rng",rng.state)
	difficulty=data.diff
	feature_states=data.get("feature_states",[])
	hazards=data.get("hazards",[])
	burning_feats=data.get("burning_feats",{})
	burn_scan=data.get("burn_scan",0.0)
	friendly=data.get("friendly",false)
	trap_clock=data.get("trap_clock",0.0)

# Sample positions about one network frame in the past. Never predict
# through walls, and snap across a portal or long gap in updates.
func _sample(key, point:Vector3):
	var now=Time.get_ticks_msec()
	var track: Array = _tracks.get(key,[])
	if not track.is_empty() and (now-track[-1][0]>450 or point.distance_squared_to(track[-1][1])>12.0):
		track.clear()
	if not track.is_empty() and track[-1][0]==now:
		track[-1][1]=point
	else:
		track.append([now,point])
		if track.size()>5: track.pop_front()
	_tracks[key]=track

func _position(key, fallback:Vector3, lag:int)->Vector3:
	var track: Array = _tracks.get(key,[])
	if track.size()<2: return fallback
	var at=Time.get_ticks_msec()-lag
	if at>=track[-1][0]: return fallback
	for i in range(1,track.size()):
		if at<=track[i][0]:
			var alpha=clampf(float(at-track[i-1][0])/(track[i][0]-track[i-1][0]),0.0,1.0)
			return track[i-1][1].lerp(track[i][1],alpha)
	return fallback

func mob_position(index:int, point:Vector3)->Vector3:
	return point if host else _position(index,point,98)

func peer_position(id:String, point:Vector3)->Vector3:
	return _position(id,point,50 if host else 98)

func forget_peer(id):
	last_input.erase(id)
	_acks.erase(id)
	_tracks.erase(id)
	_waiting_events.erase(id)
	_moves_left.erase(id)

func event(id,text="",sound="",extra={}):
	# Realtime effects can travel immediately. Deliver UI changes with the
	# state they refer to, and repeat them until the recipient acknowledges.
	if not online or not host or id==me or extra.has("finish"):
		super.event(id,text,sound,extra)
		return
	if id==_acting_peer and sound!="" and sound==_predicted_sound and text=="" and extra.is_empty():
		_predicted_sound=""
		return
	if not extra.has("page") and not extra.has("hurt") and not extra.has("hit") and not extra.has("ping"):
		super.event(id,text,sound,extra)
		return
	if id=="": local_event(text,sound,extra)
	_event_number+=1
	for peer in actors:
		if peer==me or (id!="" and id!=peer): continue
		if not _waiting_events.has(peer): _waiting_events[peer]=[]
		var pending:Array=_waiting_events[peer]
		if pending.size()>=24:
			var disposable=pending.find_custom(func(row): return not row[3].has("page"))
			pending.remove_at(maxi(0,disposable))
		pending.append([_event_number,text,sound,extra])
	net_t=0.0

func _deliver(data):
	for row in data.get("events",{}).get(me,[]):
		if row[0]<=_delivered: continue
		_delivered=row[0]
		local_event(row[1],row[2],row[3])

func sync_tick(dt):
	var floor_key=str(depth)+str(town)
	if _last_floor!=floor_key:
		_tracks.clear()
		last_input.clear()
		_moves_left.clear()
		if _last_floor!="": _waiting_events.clear()
		_last_floor=floor_key
	if _refresh_page!="":
		var grabbed=app.menu.get("grab_index")
		if _refresh_page!=app.screen:
			_refresh_page=""
		elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and (grabbed==null or grabbed<0):
			_refresh_page=""
			app.menu.refresh_later()
	if not host and (h.guard!=_sent_guard or (h.draw>0)!=_sent_draw): net_t=0.0
	if net_t<=0:
		net_t=SNAPSHOT_INTERVAL if host else .05
		if host:
			if not app.room.peers.is_empty():
				var frame=pack()
				if not _waiting_events.is_empty(): frame.events=_waiting_events
				app.room.send(frame)
		else: send_input()
	# move() also consults this countdown for guest auto-loot on the next tick.
	net_t-=dt
	_save_in-=dt
	if _save_in<=0:
		_save_in=6.0
		app.save_party()

func network(id,data):
	if not online or transition: return
	if host:
		if not actors.has(id) or data.get("depth")!=depth or data.get("town")!=town or data.get("type")!="input": return
		_receive_input(id,data)
	elif id==app.room.host_id:
		match data.get("type"):
			"correct":
				if data.get("depth")==depth and data.get("town")==town and data.get("pos") is Vector3 and data.pos.is_finite() and world.cells.has(world.cell(data.pos)):
					body.position=data.pos
					body.velocity=Vector3.ZERO
					cancel_gesture()
					h.pos=body.position
			"state":
				if Checkpoint.valid_state(data,me) and data.seed==run_seed and data.get("campaign")==app.progress.campaign:
					_receive_state(data)
			"event":
				if data.get("text") is String and data.get("sound") is String and Checkpoint.valid_event(data.get("extra")):
					local_event(data.text,data.sound,data.extra)

func _receive_input(id,data):
	var ack=data.get("received",0)
	if ack is int and _waiting_events.has(id):
		var queue:Array=_waiting_events[id]
		while not queue.is_empty() and queue[0][0]<=ack: queue.pop_front()
		if queue.is_empty(): _waiting_events.erase(id)
	var a=actors[id]
	if a.hp<=0: return
	var dest=data.get("pos")
	if not dest is Vector3 or not dest.is_finite() or not data.get("yaw") is float or not data.get("pitch") is float: return
	if not is_finite(data.yaw) or not is_finite(data.pitch) or dest.length_squared()>8192*8192: return
	var delta=clampf(t-last_input.get(id,t-.5),0,1.5)
	last_input[id]=t
	var height=dest.y-world.floor_y(dest)
	var water=world.water_depth(dest)
	# A shared allowance absorbs jitter once, even when several packets
	# arrive on the same frame. Additional packets cannot mint movement.
	var budget=minf(18.0,_moves_left.get(id,1.4)+delta*12.0)
	var distance=dest.distance_to(a.pos)
	if distance<=budget and height>=-.45 and height<=maxf(1.75,water+1.1) and world.clear(a.pos,dest) and not walled(a.pos,dest):
		_moves_left[id]=minf(1.4,budget-distance)
		move_stats(id,a.pos,dest)
		a.pos=dest
		_sample(id,dest)
	else:
		_moves_left[id]=minf(1.4,budget)
		app.room.send({"type":"correct","pos":a.pos,"depth":depth,"town":town},id)
	var deep=world.water_depth(a.pos)
	a.swimming=deep>1.25 and deep+world.floor_y(a.pos)-a.pos.y>1.25
	var was_guarding=a.guard
	a.guard=data.get("guard",false)==true and not a.swimming and a.st>=2 and a.stagger<=0 and a.attack<.55 and a.cast<.55 and a.dodge<=0
	if was_guarding!=a.guard: net_t=0.0
	a.sneak=data.get("sneak",false)==true and not a.swimming
	a.sprint=data.get("sprint",false)==true and not a.swimming and not a.guard and not a.sneak and a.st>1
	a.yaw=data.yaw
	a.pitch=clampf(data.pitch,-1.45,1.45)
	var draw=data.get("draw",0.0)
	a.draw=clampf(draw,0.0,1.0) if a.wpn==5 and draw is float and is_finite(draw) and not a.guard else 0.0
	var batch=data.get("actions",[])
	if not batch is Array or batch.size()>12: return
	for command in batch:
		if not command is Array or command.size() not in [3,9]: continue
		if not command[0] is int or not command[1] is String or not command[2] is int: continue
		if command[0]<=_acks.get(id,0): continue
		_acks[id]=command[0]
		net_t=0.0
		var cmd=command[1]
		var n=command[2]
		if n<0 or n>999999: continue
		if command.size()==9:
			if cmd in ITEM_ACTIONS and _item_at(a,cmd,n)!=command[7]: continue
			# An input can be resent after the camera has moved. Replay the
			# aim and bow release from the original command, then restore view.
			if cmd in ["Attack","Cast","Cast left","Use"]:
				if not command[3] is float or not command[4] is float or not command[5] is float: continue
				if not is_finite(command[3]) or not is_finite(command[4]) or not is_finite(command[5]): continue
				a.yaw=command[3]
				a.pitch=clampf(command[4],-1.45,1.45)
				if cmd=="Attack" and a.wpn==5: a.draw=clampf(command[5],0.0,1.0)
				if command[8] is String: _predicted_sound=command[8]
		_acting_peer=id
		act(id,cmd,n)
		_acting_peer=""
		_predicted_sound=""
		a.yaw=data.yaw
		a.pitch=clampf(data.pitch,-1.45,1.45)

func _receive_state(data):
	var loading=depth!=data.depth or town!=data.town
	var fittings_changed=loading or feature_states!=data.get("feature_states",[])
	var watching=app.screen in MENU_PAGES
	var old_state=ui_signature() if watching else 0
	var local_draw=h.draw
	var crouch=h.sneak
	var guard_now=h.guard
	var was_dead=h.hp<=0
	unpack(data)
	h=actors[me]
	while not _outbox.is_empty() and _outbox[0][0]<=data.get("acks",{}).get(me,0): _outbox.pop_front()
	if h.hp<=0: _outbox.clear()
	if loading:
		_outbox.clear()
		_tracks.clear()
		seen.clear()
		build_floor(false)
		app.save_party()
		app.show_page("play")
	else:
		for i in mobs.size(): _sample(i,mobs[i].pos)
		for peer in actors:
			if peer!=me: _sample(peer,actors[peer].pos)
		if h.hp<=0 or was_dead:
			body.position=h.pos
			body.velocity=Vector3.ZERO
			if not was_dead: app.show_page("play")
		else:
			h.pos=body.position
			h.yaw=body.rotation.y
			h.pitch=look_y
			# Preserve locally sampled movement while older poses are in flight.
			h.sneak=crouch and not h.swimming
			h.guard=guard_now and not h.swimming and h.st>=2 and h.stagger<=0
			if h.wpn==5 and h.stagger<=0: h.draw=local_draw
			for command in _outbox:
				h.mp=maxf(0,h.mp-command[6])
				if command[1]=="Dodge": h.st=maxf(0,h.st-R.evade_cost(h))
				if command[1]=="Leap": h.st=maxf(0,h.st-R.jump_cost(h))
		while view_objects.size()<objects.size(): add_prop(objects[view_objects.size()])
		if watching and old_state!=ui_signature(): _refresh_page=app.screen
	if fittings_changed: world.update_features(feature_states,0.0)
	_deliver(data)

func ui_signature():
	# Compare only visible values. Trap animation, movement, healing, mana
	# regeneration and other chests must leave the hovered control intact.
	match app.screen:
		"chest":
			var idx=app.menu.chest_idx
			var o=objects[idx] if idx>=0 and idx<objects.size() else {}
			return hash([o.get("contents"),o.get("coins"),o.get("supplies"),o.get("used"),h.items,h.cells,h.worn])
		"pack": return hash([h.items,h.cells,h.worn,h.gold,h.level,h.stats,h.gear,h.armor,h.ward,h.rank,nearby(h,true)])
		"vault": return hash([h.items,h.stash,h.worn])
		"shop": return hash([h.gold,h.level,h.items,h.worn,nearby(h,true)])
		"hero": return hash([h.gold,h.xp,h.level,h.points,h.stats,h.armor,h.ward,h.worn,h.kills,h.gear,h.wpn])
		"skills": return hash([h.gold,h.level,h.talents,h.rank,h.use.map(func(v):return floori(v*10))])
		"outfit": return hash([h.gold,h.level,h.worn,h.wpn,h.light,h.items])
		"relics": return hash([h.gold,h.level,h.gear,h.wpn,h.spells,h.spell,h.spell_l,h.bag,h.items,h.worn,h.quick])
		"journal","echo": return hash([h.gold,h.level,h.notes,h.memories,h.quest])
		_: return hash([h.gold,h.trade,h.pages])

func _item_at(a,cmd,i):
	var index=i/100 if cmd=="move_item" else i
	return a.items[index] if index>=0 and index<a.items.size() else -1

func send_input(cmd="",i=0):
	if h.hp<=0 and cmd!="": return
	_sent_guard=h.guard
	_sent_draw=h.draw>0
	var packet={"type":"input","depth":depth,"town":town,"pos":body.position,"yaw":body.rotation.y,"pitch":look_y,
		"guard":h.guard,"sneak":h.sneak,"sprint":h.sprint,"draw":float(h.draw),"swimming":h.swimming,"received":_delivered}
	if cmd!="":
		if _outbox.size()>=12: return
		if cmd in ITEM_ACTIONS or cmd in ["pickup","take_slot","chest"]:
			for pending in _outbox:
				if pending[1]==cmd and pending[2]==i: return
		var cost=0
		var predicted=""
		if cmd=="Attack" and not h.guard and h.stagger<=0:
			predicted=R.WEAPONS[h.wpn]
		elif cmd in ["Cast","Cast left"] and not h.guard and h.stagger<=0:
			var spell=h.spell_l if cmd=="Cast left" else h.spell
			if spell in h.spells and h.mp>=R.cost(h,spell) and spell_error(h,spell)=="":
				cost=R.cost(h,spell)
				h.mp-=cost
				predicted=R.sound(spell)
		if predicted!="": app.audio.play(predicted)
		_sequence+=1
		_outbox.append([_sequence,cmd,i,body.rotation.y,float(look_y),float(h.draw),cost,_item_at(h,cmd,i),predicted])
	var now=Time.get_ticks_msec()
	var pose=hash(packet)
	if cmd=="" and pose==_last_pose and now-_last_sent<(720 if _outbox.is_empty() else 110): return
	_last_sent=now
	_last_pose=pose
	packet.actions=_outbox
	app.room.send(packet,app.room.host_id)


func cancel_gesture():
	pass
func build_floor(_fresh):
	pass
func move_stats(_id,_a,_b):
	pass
