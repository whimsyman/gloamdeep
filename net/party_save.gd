extends RefCounted
## Host and guest checkpoints are independent of the solo slot. The host
## owns every hero. A returning guest proves identity, never submits stats.

const R = preload("res://game/rules.gd")
const FORMAT = 1
var folder := ""
var campaign := ""
var profiles := {} # room peer id -> public key fingerprint
var parked := {}   # fingerprint -> last state for offline party members
var pending := {}
var identity := ""
var _key: CryptoKey
var _crypto := Crypto.new()
var _summary := {}


func leader_id() -> String:
	# Host and guest saves may share a desktop profile when two game
	# instances run locally. Only the host can occupy the leader slot.
	return "leader/" + identity


func clear_session() -> void:
	campaign = ""
	profiles.clear()
	parked.clear()
	pending.clear()


func identify() -> bool:
	if _key:
		return true
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		return false
	var path := folder + "traveller.key"
	var key := CryptoKey.new()
	if FileAccess.file_exists(path):
		if key.load(path) != OK:
			return false
	else:
		key = _crypto.generate_rsa(2048)
		if not key or key.save(path) != OK:
			return false
	_key = key
	identity = key.save_to_string(true).sha256_text()
	return true


func invitation(hero: Dictionary, host: String, guest: String) -> Dictionary:
	# Room identities are regenerated on every connection. No raw key
	# or persistent local identifier goes into the host's player snapshot.
	var proof := _crypto.sign(HashingContext.HASH_SHA256, _challenge(host, guest), _key)
	return {"type":"ready","hero":hero,"public":_key.save_to_string(true),"proof":proof}


func verify(packet: Dictionary, host: String, guest: String) -> String:
	var public = packet.get("public")
	var proof = packet.get("proof")
	if not public is String or not proof is PackedByteArray:
		return ""
	if public.length() > 640 or proof.size() != 256 or not public.begins_with("-----BEGIN PUBLIC KEY-----"):
		return ""
	var key := CryptoKey.new()
	if key.load_from_string(public, true) != OK:
		return ""
	if not _crypto.verify(HashingContext.HASH_SHA256, _challenge(host, guest), proof, key):
		return ""
	return key.save_to_string(true).sha256_text()


func _challenge(host: String, guest: String) -> PackedByteArray:
	return ("Gloamdeep party 1/" + host + "/" + guest).sha256_buffer()


func new_campaign() -> void:
	clear_session()
	campaign = _crypto.generate_random_bytes(16).hex_encode()


func _path(host: bool) -> String:
	return folder + ("party_host.gd3" if host else "party_guest.gd3")


func _load(host: bool) -> Dictionary:
	if not FileAccess.file_exists(_path(host)):
		return {}
	var f := FileAccess.open(_path(host), FileAccess.READ)
	if not f or f.get_length() > 8388608:
		return {}
	var save = f.get_var(false)
	if not save is Dictionary or save.get("format") != FORMAT or save.get("host") != host:
		return {}
	var state = save.get("state")
	if not state is Dictionary or state.get("version") != 3 or not state.get("actors") is Dictionary:
		return {}
	if not state.actors.has(save.get("me")) or not state.get("campaign") is String:
		return {}
	if not save.get("profiles") is Dictionary or not save.get("parked") is Dictionary:
		return {}
	for field in ["depth","seed","objects","mobs","ward","town","diff"]:
		if not state.has(field):
			return {}
	return save


func _label(state: Dictionary, id: String) -> String:
	var actor: Dictionary = state.actors[id]
	var location := "Lowtown" if state.town else "Floor %d" % state.depth
	return "%s  •  Lv %d  •  %s" % [actor.tag, actor.level, location]


func summary(host: bool) -> String:
	if not _summary.has(host):
		var save := _load(host)
		_summary[host] = "" if save.is_empty() else _label(save.state, save.me)
	return _summary[host]


func write(run) -> bool:
	if campaign.is_empty() or not run.actors.has(run.me):
		return false
	var state: Dictionary = run.pack()
	state.seen = run.seen
	var save := {
		"format": FORMAT, "host": run.host, "me": run.me, "state": state,
		"profiles": profiles if run.host else {}, "parked": parked if run.host else {}
	}
	var path := _path(run.host)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f:
		return false
	f.store_var(save)
	f.flush()
	var success := f.get_error() == OK
	f.close()
	if not success:
		return false
	var absolute := ProjectSettings.globalize_path(path)
	if DirAccess.rename_absolute(absolute + ".tmp", absolute) != OK:
		return false
	_summary[run.host] = _label(state, run.me)
	return true


func finish(host: bool) -> void:
	var save := _load(host)
	if not save.is_empty() and save.state.campaign == campaign:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(host)))
		_summary.erase(host)
	clear_session()


func restore_host() -> bool:
	clear_session()
	var save := _load(true)
	if save.is_empty() or save.profiles.get(save.me) != leader_id():
		return false
	pending = save.state
	campaign = pending.campaign
	parked = save.parked
	for old in pending.actors:
		if not save.profiles.has(old):
			return false
		_park(save.profiles[old], old, pending.actors[old], pending.depth, pending.town)
	pending.actors = {}
	return true


func guest_map(state: Dictionary) -> Dictionary:
	var save := _load(false)
	campaign = state.campaign
	if not save.is_empty() and save.state.campaign == campaign and save.state.depth == state.depth and save.state.town == state.town:
		return save.state.get("seen", {})
	return {}


func _park(profile: String, id: String, actor: Dictionary, depth: int, town: bool) -> void:
	parked[profile] = {"actor":actor, "depth":depth, "town":town, "id":id}


func park_guest(id: String, run) -> void:
	if run and profiles.has(id) and run.actors.has(id):
		_park(profiles[id], id, run.actors[id], run.depth, run.town)
	profiles.erase(id)


func config(profile: String, provided: Dictionary) -> Dictionary:
	if not parked.has(profile):
		return provided
	var a: Dictionary = parked[profile].actor
	return {"name":provided.get("name",a.tag),"job":a.job,"race":a.race,"face":a.get("face",0),"palette":a.get("palette",0)}


func resume_snapshot(party: Dictionary) -> Dictionary:
	var snapshot := pending
	pending = {}
	for id in party:
		snapshot.actors[id] = revive(id, party[id], snapshot)
	return snapshot


func revive(id: String, cfg: Dictionary, state: Dictionary) -> Dictionary:
	var profile: String = profiles[id]
	var record: Dictionary = parked.get(profile, {})
	parked.erase(profile)
	var actor: Dictionary
	if not record.is_empty():
		actor = record.actor
		R.upgrade(actor)
		actor.tag = cfg.name
		actor.guard = false
		actor.sneak = false
		actor.sprint = false
		if record.depth == state.depth and record.town == state.town:
			# Damage-over-time credit and boss targets used the last session's IDs.
			for m in state.mobs:
				for field in ["source","target"]:
					if m.get(field) == record.id:
						m[field] = id
			for zone in state.get("sigils",[]) + state.get("hazards",[]):
				for field in ["source","owner","target"]:
					if zone.get(field) == record.id:
						zone[field] = id
			return actor
		actor.hp = minf(R.hp(actor), maxf(actor.hp,R.hp(actor)*0.3)+12)
		actor.mp = R.mp(actor)
		actor.quest = 0
	else:
		actor = R.create(cfg)
		for floor_idx in state.depth - 1:
			R.award(actor, 50 + floor_idx * 4)
	actor.pos = state.spawn
	actor.yaw = state.spawn_yaw
	actor.pitch = 0.0
	actor.mapped = state.town
	return actor
