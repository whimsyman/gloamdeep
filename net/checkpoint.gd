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

static func _actor(a) -> bool:
	if not a is Dictionary or not a.get("tag") is String or not a.get("pos") is Vector3 or not a.pos.is_finite():
		return false
	for k in ["level","job","race","wpn","spell"]:
		if not a.get(k) is int or a[k]<0: return false
	if a.job>=R.JOBS.size() or a.race>=R.RACES.size() or a.wpn>=R.WEAPONS.size() or a.spell>=R.SPELLS.size(): return false
	for k in ["items","spells","stats","gear","rank","bag","stash","use","notes"]:
		if not a.get(k) is Array: return false
	if a.stats.size()!=5 or a.gear.size()!=6 or a.rank.size()!=12 or a.use.size()!=12 or a.bag.size()<4: return false
	if not a.get("worn") is Dictionary or not a.get("cells",[]) is Array or not a.get("memories",[]) is Array: return false
	if a.items.size()>24 or a.stash.size()>24 or a.get("cells",[]).size()>24: return false
	for cell in a.get("cells",[]):
		if not cell is int or cell<0 or cell>=24: return false
	if "quick" in a:
		if not a.quick is Array or a.quick.size()!=6: return false
		for item in a.quick:
			if not item is int or item< -1 or item>=Catalog.COUNT: return false
	for item in a.items + a.stash + a.worn.values():
		if not item is int or item<0 or item>=Catalog.COUNT: return false
	for i in a.spells:
		if not i is int or i<0 or i>=R.SPELLS.size(): return false
	for value in a.stats+a.gear+a.rank+a.bag+a.use:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value): return false
	for k in ["hp","mp","st","gold","xp","yaw","loop","armor","ward"]:
		if typeof(a.get(k)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(a[k]): return false
	return true

static func _checksum(bytes:PackedByteArray) -> PackedByteArray:
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish()

static func valid(data, kind:String) -> bool:
	if not data is Dictionary: return false
	var state=data
	if kind!="expedition":
		if data.get("format")!=1 or data.get("host")!=(kind=="party_host"): return false
		if not data.get("profiles") is Dictionary or not data.get("parked") is Dictionary: return false
		state=data.get("state")
		if not state is Dictionary or not state.get("campaign") is String: return false
		if not data.get("me") is String: return false
		for entry in data.parked.values():
			if not entry is Dictionary or not _actor(entry.get("actor")): return false
	if state.get("version")!=3 or not state.get("seed") is int or not state.get("ward") is bool: return false
	if not state.get("depth") is int or state.depth<1 or state.depth>20 or state.get("diff") not in [0,1,2]: return false
	if not state.get("actors") is Dictionary or state.actors.size()>4: return false
	if not state.actors.has("solo" if kind=="expedition" else data.me): return false
	for actor in state.actors.values():
		if not _actor(actor): return false
	for key in ["mobs","objects"]:
		if not state.get(key) is Array: return false
		for entity in state[key]:
			if not entity is Dictionary or not entity.get("pos") is Vector3 or not entity.get("kind") is String: return false
	if not state.get("seen",{}) is Dictionary: return false
	for key in ["feature_states","hazards","sigils"]:
		if not state.get(key,[]) is Array: return false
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
