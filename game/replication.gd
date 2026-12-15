extends "res://game/simulation.gd"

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
const MENU_PAGES = ["pack","hero","skills","shop","relics","outfit","vault","chest","healer","scholar","smith"]


func pack():
	return {"type":"state","depth":depth,"seed":run_seed,"actors":actors,"mobs":mobs,"ward":ward,
		"objects":objects,"diff":difficulty,"version":3,"town":town,"sigils":sigils,"rng":rng.state,
		"feature_states":feature_states,"hazards":hazards,"friendly":friendly,"trap_clock":trap_clock,
		"campaign":app.progress.campaign if online else "","acks":_acks,
		"spawn":world.spawn,"spawn_yaw":world.yaw}

func unpack(data):
	depth=data.depth
	run_seed=data.seed
	actors=data.actors
	mobs=data.mobs
	objects=data.objects
	ward=data.ward
	town=data.get("town",false)
	sigils=data.get("sigils",[])
	rng.state=data.get("rng",rng.state)
	difficulty=data.diff
	feature_states=data.get("feature_states",[])
	hazards=data.get("hazards",[])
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
	return point if host else _position(index,point,125)

func peer_position(id:String, point:Vector3)->Vector3:
	return _position(id,point,65 if host else 125)

func forget_peer(id):
	last_input.erase(id)
	_acks.erase(id)
	_tracks.erase(id)

func sync_tick(dt):
	var floor_key=str(depth)+str(town)
	if _last_floor!=floor_key:
		_tracks.clear()
		last_input.clear()
		_last_floor=floor_key
	if net_t<=0:
		net_t=.117 if host else .06
		if host:
			if not app.room.peers.is_empty(): app.room.send(pack())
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
		var a=actors[id]
		if a.hp<=0: return
		var dest = data.get("pos")
		if not dest is Vector3 or not dest.is_finite() or not data.get("yaw") is float or not data.get("pitch") is float: return
		if not is_finite(data.yaw) or not is_finite(data.pitch): return
		var delta = clampf(t-last_input.get(id,t-.5),0,1.5)
		last_input[id]=t
		if dest.distance_to(a.pos)<delta*12.0+1.4 and absf(dest.y-world.floor_y(dest))<1.75 and world.clear(a.pos,dest):
			move_stats(id,a.pos,dest)
			a.pos=dest
			_sample(id,dest)
		else:
			app.room.send({"type":"correct","pos":a.pos,"depth":depth,"town":town},id)
		a.guard=data.get("guard",false)==true and a.st>2
		a.sneak=data.get("sneak",false)==true
		a.sprint=data.get("sprint",false)==true
		a.yaw=float(data.get("yaw",0))
		a.pitch=clampf(float(data.get("pitch",0)),-1.45,1.45)
		var batch=data.get("actions",[])
		if not batch is Array or batch.size()>12: return
		for command in batch:
			if not command is Array or command.size()!=3: continue
			if not command[0] is int or not command[1] is String or not command[2] is int: continue
			if command[0]<=_acks.get(id,0): continue
			_acks[id]=command[0]
			act(id,command[1],command[2])
			net_t=0.0
	elif id==app.room.host_id:
		match data.get("type"):
			"correct":
				if data.get("depth")==depth and data.get("town")==town: body.position=data.pos
			"state":
				if not data.actors.has(me): return
				var loading=depth!=data.depth or town!=data.town
				var fittings_changed=loading or feature_states!=data.get("feature_states",[])
				var watching=app.screen in MENU_PAGES
				var old_state=ui_signature() if watching else 0
				unpack(data)
				h=actors[me]
				while not _outbox.is_empty() and _outbox[0][0]<=data.get("acks",{}).get(me,0):
					_outbox.pop_front()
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
					h.pos=body.position
					h.yaw=body.rotation.y
					h.pitch=look_y
					while view_objects.size()<objects.size(): add_prop(objects[view_objects.size()])
					if watching and old_state!=ui_signature(): app.menu.refresh_later()
				if fittings_changed: world.update_features(feature_states,0.0)
			"event": local_event(data.text,data.sound,data.extra)

func ui_signature():
	return hash([h.gold,h.xp,h.gear,h.spells,h.wpn,h.spell,h.bag,h.items,h.stash,h.worn,h.light,h.points,h.talents,h.rank,h.use,h.stats,h.trade,h.pages,objects if app.screen=="chest" else null])

func send_input(cmd="",i=0):
	if h.hp<=0: return
	var packet={"type":"input","depth":depth,"town":town,"pos":body.position,"yaw":body.rotation.y,"pitch":look_y,"guard":h.guard,"sneak":h.sneak,"sprint":h.get("sprint",false)}
	if cmd!="" and _outbox.size()<12:
		_sequence+=1
		_outbox.append([_sequence,cmd,i])
	var now=Time.get_ticks_msec()
	var pose=hash(packet)
	if cmd=="" and pose==_last_pose and now-_last_sent<(850 if _outbox.is_empty() else 150): return
	_last_sent=now
	_last_pose=pose
	packet.actions=_outbox
	app.room.send(packet,app.room.host_id)


func build_floor(_fresh):
	pass
func move_stats(_id,_a,_b):
	pass
