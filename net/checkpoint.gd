extends RefCounted
## The first slot keeps its original filename. A successful write only replaces
## the previous file after the new checkpoint and one good backup are on disk.

const COUNT := 5
const MAX_BYTES := 8 * 1024 * 1024
const R = preload("res://game/rules.gd")
const Catalog = preload("res://game/catalog.gd")

static func path(folder:String, kind:String, slot:int) -> String:
	assert(slot >= 1 and slot <= COUNT)
	var suffix := "" if slot == 1 else "_%d" % slot
	return folder + kind + suffix + ".gd3"

static func exists(file:String) -> bool:
	return FileAccess.file_exists(file) or FileAccess.file_exists(file+".bak")

static func clear(file:String) -> void:
	for suffix in ["",".bak",".tmp",".bak.tmp"]:
		if FileAccess.file_exists(file+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))

static func _number(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value)

static func _position(value) -> bool:
	return value is Vector3 and value.is_finite() and value.length_squared()<8192*8192

static func _item(value) -> bool:
	return value is int and value>=0 and value<Catalog.COUNT

static func _actor(a) -> bool:
	if not a is Dictionary or not a.get("tag") is String or not _position(a.get("pos")):
		return false
	for k in ["level","job","race","wpn","spell"]:
		if not a.get(k) is int or a[k]<0: return false
	if a.job>=R.JOBS.size() or a.race>=R.RACES.size() or a.wpn>=R.WEAPONS.size() or a.spell>=R.SPELLS.size(): return false
	for k in ["items","spells","stats","gear","rank","bag","stash","use","notes"]:
		if not a.get(k) is Array: return false
	if a.stats.size()!=5 or a.gear.size()!=6 or a.rank.size()!=12 or a.use.size()!=12 or a.bag.size()!=4 or a.spells.is_empty(): return false
	if not a.get("notches",0) is int or a.get("notches",0) not in [0,1,2]: return false
	if a.has("rites") and (not a.has("glass_time") or not a.has("wind") or not a.has("glass") or not a.has("sight")): return false
	if a.level<1 or a.spells.size()>R.SPELLS.size(): return false
	var left=a.get("spell_l",-1)
	if not left is int or (left!=-1 and left not in a.spells): return false
	if a.get("coat","") not in ["","venom","fire","frost"] or not a.get("coat_n",0) is int: return false
	if a.has("hose_pt") and not _position(a.hose_pt): return false
	if a.get("last_hand","") not in ["","L","R"]: return false
	for field in ["swimming","light","brace","wet","sprint","slick"]:
		if not a.get(field,false) is bool: return false
	for field in ["shop","chest"]:
		if not a.get(field,-1) is int: return false
	for field in ["glass","glass_time","wind","sight","dodge","dodge_cd","cd_l","draw","pitch","mana_wait","breath","parry","guard_recovery","riposte","noise","slip_t","stagger","hose_t","coat_t"]:
		if not _number(a.get(field,0)): return false
	for field in ["cd","rest","stealth","haste","hurt","attack","cast","gold","xp","yaw","loop","armor","ward","hp","mp","st","talents","points","quest","pages","kills","opened","trade"]:
		if not _number(a.get(field)): return false
	for field in ["sneak","guard","mapped"]:
		if not a.get(field) is bool: return false
	if not a.get("face",0) is int or not a.get("palette",0) is int: return false
	if a.get("face",0)<0 or a.get("face",0)>=5 or a.get("palette",0)<0 or a.get("palette",0)>=6: return false
	if not a.get("worn") is Dictionary or not a.get("cells",[]) is Array or not a.get("memories",[]) is Array: return false
	if a.items.size()>24 or a.stash.size()>24 or a.get("cells",[]).size()>24: return false
	for cell in a.get("cells",[]):
		if not cell is int or cell<0 or cell>=24: return false
	if "quick" in a:
		if not a.quick is Array or a.quick.size()!=6: return false
		for item in a.quick:
			if not item is int or item< -1 or item>=Catalog.COUNT: return false
	for item in a.items + a.stash + a.worn.values():
		if not _item(item): return false
	for slot in a.worn:
		var item=Catalog.item(a.worn[slot])
		if slot!=R.slot_for(item) and not (slot=="relic" and item.kind=="relic"): return false
	for i in a.notes:
		if not i is int or i<1 or i>20: return false
	for i in a.get("memories",[]):
		if not i is int or i<0 or i>=5: return false
	for i in a.spells:
		if not i is int or i<0 or i>=R.SPELLS.size(): return false
	for value in a.stats+a.gear+a.rank+a.bag+a.use:
		if not _number(value): return false
	return true

static func _checksum(bytes:PackedByteArray) -> PackedByteArray:
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish()

static func valid(data, kind:String) -> bool:
	if not data is Dictionary: return false
	if not _number(data.get("saved_at",0)) or not data.get("stamp","") is String: return false
	var state=data
	if kind!="expedition":
		if data.get("format")!=1 or data.get("host")!=(kind=="party_host"): return false
		if not data.get("profiles") is Dictionary or not data.get("parked") is Dictionary: return false
		state=data.get("state")
		if not state is Dictionary or not state.get("campaign") is String or not state.get("town") is bool: return false
		if not _position(state.get("spawn")) or not _number(state.get("spawn_yaw")): return false
		if not data.get("me") is String: return false
		if kind=="party_host" and state.get("actors") is Dictionary:
			for id in state.actors:
				if not data.profiles.get(id) is String: return false
		for entry in data.parked.values():
			if not entry is Dictionary or not _actor(entry.get("actor")): return false
			if not entry.get("id") is String or not entry.get("depth") is int or not entry.get("town") is bool: return false
	return valid_state(state,"solo" if kind=="expedition" else data.me)

static func valid_event(extra) -> bool:
	if not extra is Dictionary: return false
	for key in ["at","hit","ping","burst"]:
		if extra.has(key) and not _position(extra[key]): return false
	if extra.has("fx") and (not extra.fx is String or not extra.has("at")): return false
	if extra.has("burst") and not extra.get("kind") is String: return false
	if extra.has("hit") and (not _number(extra.get("amount")) or not extra.get("crit") is bool): return false
	if extra.has("chest") and (not extra.chest is int or extra.chest<0): return false
	if extra.has("page") and extra.page not in ["play","vault","smith","healer","scholar","shop","echo","note","chest","skills"]: return false
	if extra.has("finish") and extra.finish not in ["fallen","victory"]: return false
	if extra.has("ray"):
		var ray=extra.ray
		if not ray is Array or ray.size()!=3 or not ray[2] is String or not _position(ray[0]) or not _position(ray[1]): return false
	return true

static func valid_state(state,me:String) -> bool:
	if not state is Dictionary: return false
	if state.get("version")!=3 or not state.get("seed") is int or not state.get("ward") is bool: return false
	if not state.get("town",false) is bool or not state.get("friendly",false) is bool: return false
	if not state.get("rng",0) is int or not state.get("campaign","") is String: return false
	if me!="solo" and (not state.has("town") or not state.has("campaign") or state.campaign==""): return false
	if state.has("spawn") and (not _position(state.spawn) or not _number(state.get("spawn_yaw"))): return false
	if not _number(state.get("trap_clock",0)) or not _number(state.get("burn_scan",0)): return false
	if not state.get("depth") is int or state.depth<1 or state.depth>20 or state.get("diff") not in [0,1,2]: return false
	if not state.get("actors") is Dictionary or state.actors.size()>4: return false
	if not state.actors.has(me): return false
	for id in state.actors:
		if not id is String or not _actor(state.actors[id]): return false
	if not state.get("seen",{}) is Dictionary or not state.get("acks",{}) is Dictionary: return false
	if not state.get("events",{}) is Dictionary or not state.get("burning_feats",{}) is Dictionary: return false
	for ack in state.get("acks",{}).values():
		if not ack is int or ack<0: return false
	for queue in state.get("events",{}).values():
		if not queue is Array or queue.size()>24: return false
		for row in queue:
			if not row is Array or row.size()!=4 or not row[0] is int: return false
			if not row[1] is String or not row[2] is String or not valid_event(row[3]): return false
	for key in ["feature_states","hazards","sigils"]:
		if not state.get(key,[]) is Array: return false
	var features=state.get("feature_states",[])
	for hp in features:
		if not _number(hp): return false
	for i in state.get("burning_feats",{}):
		if not i is int or i<0 or i>=features.size(): return false
		var fire=state.burning_feats[i]
		if not fire is Dictionary or not _number(fire.get("t")) or not fire.get("id") is String: return false
	for field in state.get("hazards",[]):
		if not field is Dictionary or not _position(field.get("pos")): return false
		if field.get("kind") not in (["fire","ice","shock","icewall"]+R.Book.PERSIST) or not field.get("id") is String: return false
		if not field.get("bloom",false) is bool: return false
		for key in ["life","radius","power","tick"]:
			if not _number(field.get(key)): return false
	for seal in state.get("sigils",[]):
		if not seal is Dictionary or not _position(seal.get("pos")) or not seal.get("chill") is bool: return false
		if not _number(seal.get("radius")) or not _number(seal.get("time")): return false
	for key in ["mobs","objects"]:
		if not state.get(key) is Array: return false
		for entity in state[key]:
			if not entity is Dictionary or not _position(entity.get("pos")) or not entity.get("kind") is String: return false
	for o in state.objects:
		if not o.get("used") is bool: return false
		if not o.get("owner_tag","") is String or not o.get("burn_owner","") is String: return false
		if not o.get("hostile",false) is bool or not o.get("secret",false) is bool: return false
		if o.has("goal") and not _position(o.goal): return false
		for key in ["burn","tripped","rise","hp","max","yaw"]:
			if not _number(o.get(key,0)): return false
		if o.has("tripped") and not o.get("fired") is bool: return false
		if o.kind=="chime" and (not o.get("voice") is int or o.voice not in [0,1,2] or not _number(o.get("rung",0)) or state.get("town",false)): return false
		if o.has("score") and (o.kind!="chest" or not o.score is int or o.score<0 or o.score>5 or state.get("town",false)): return false
		if o.kind=="drop" and not _item(o.get("item")): return false
		if o.has("panel") and (not o.panel is int or o.panel<0 or o.panel>=features.size()): return false
		if o.has("contents"):
			if not o.contents is Array or o.contents.size()>24 or not _number(o.get("coins")): return false
			for item in o.contents:
				if item!=-1 and not _item(item): return false
		if o.has("supplies"):
			if not o.supplies is Array or o.supplies.size()!=4: return false
			for value in o.supplies:
				if not _number(value): return false
		if o.get("hostile",false):
			if not o.get("target") is String or not _position(o.get("home")): return false
			for k in ["wind","hurt","atk","cd","hp"]:
				if not _number(o.get(k)): return false
	for m in state.mobs:
		if not m.get("boss") is bool or not m.get("lost",[]) is Array or not _position(m.get("goal")): return false
		for k in ["hp","max","power","speed","cd","atk","wind","slow","stun","hurt","yaw"]:
			if not _number(m.get(k)): return false
		if m.max<=0 or not m.get("target") is String or not m.get("angry") is bool or not m.get("moving") is bool: return false
		for key in ["push","aim","home","patrol"]:
			if m.has(key) and not _position(m[key]): return false
		if m.get("players",1) not in [1,2,3,4] or not m.get("variant",0) is int: return false
		for key in ["dilation","brand","echo_power","memory","roam","warn","wet","frozen","clock","fall","slipped","swing_time"]:
			if not _number(m.get(key,0)): return false
		if not _number(m.get("bleed",0)) or not _number(m.get("ticks",0)): return false
		if m.get("bleed",0)>0 and not _number(m.get("blood_tick")): return false
		if m.get("ticks",0)>0 and (not _number(m.get("delay")) or not _number(m.get("dot")) or not m.get("source") is String): return false
	return true

static func _read(file:String,kind:String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var f:=FileAccess.open(file,FileAccess.READ)
	if not f or f.get_length()<12 or f.get_length()>MAX_BYTES: return {}
	# The optional trailer detects bit flips before decoding. Original saves
	# have just the Godot store_var record, without a digest.
	var size:=f.get_32()
	var trailing:=f.get_length()-4-size
	if size<8 or trailing not in [0,32]: return {}
	var bytes:=f.get_buffer(size)
	if bytes.size()!=size or bytes.decode_u32(0)!=TYPE_DICTIONARY: return {}
	if trailing==32 and f.get_buffer(32)!=_checksum(bytes): return {}
	var data=bytes_to_var(bytes)
	f.close()
	return data if valid(data,kind) else {}

static func read(file:String,kind:String) -> Dictionary:
	var data:=_read(file,kind)
	if data.is_empty():
		data=_read(file+".bak",kind)
		if not data.is_empty(): data.recovered=true
	return data

static func write(file:String,kind:String,data:Dictionary) -> bool:
	if not valid(data,kind): return false
	data.saved_at=Time.get_unix_time_from_system()
	data.stamp=Time.get_datetime_string_from_system(false,true).left(16)
	var bytes:=var_to_bytes(data)
	if bytes.size()+36>MAX_BYTES: return false
	var f:=FileAccess.open(file+".tmp",FileAccess.WRITE)
	if not f: return false
	f.store_32(bytes.size())
	f.store_buffer(bytes)
	f.store_buffer(_checksum(bytes))
	f.flush()
	var ok:=f.get_error()==OK and f.get_length()<=MAX_BYTES
	f.close()
	if not ok or _read(file+".tmp",kind).is_empty(): return false
	var dest:=ProjectSettings.globalize_path(file)
	if not _read(file,kind).is_empty():
		if DirAccess.copy_absolute(dest,dest+".bak.tmp")!=OK: return false
		if DirAccess.rename_absolute(dest+".bak.tmp",dest+".bak")!=OK: return false
	return DirAccess.rename_absolute(dest+".tmp",dest)==OK

static func describe(file:String,kind:String) -> Dictionary:
	var data:=read(file,kind)
	if data.is_empty():
		return {"exists":exists(file),"ok":false,"time":0.0}
	var state:Dictionary=data if kind=="expedition" else data.state
	var a:Dictionary=state.actors.get("solo" if kind=="expedition" else data.me)
	var location:="Lowtown" if state.get("town",false) else "Floor %02d"%state.depth
	var time:float=data.get("saved_at",FileAccess.get_modified_time(file+".bak" if data.get("recovered",false) else file))
	var stamp:String=data.get("stamp","")
	if stamp.is_empty(): stamp=Time.get_date_string_from_unix_time(int(time))
	return {"exists":true,"ok":true,"name":a.tag,"role":R.RACES[a.race].capitalize()+" "+R.JOBS[a.job].capitalize(),
		"level":a.level,"where":location,"icon":R.WEAPONS[a.wpn],"time":time,"stamp":stamp,
		"seed":state.seed,"recovered":data.get("recovered",false),"campaign":state.get("campaign","")}
