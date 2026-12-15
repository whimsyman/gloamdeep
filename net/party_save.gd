extends RefCounted
## Hosted and guest checkpoints are independent of solo saves. The host
## owns every hero. A returning guest proves identity, never submits stats.

const R = preload("res://game/rules.gd")
const Checkpoint = preload("res://net/checkpoint.gd")
const FORMAT = 1
var folder := ""
var slot := 1
var guest_slot := 1
var campaign := ""
var profiles := {} # room peer id -> public key fingerprint
var parked := {}   # fingerprint -> last state for offline party members
var pending := {}
var identity := ""
var _key: CryptoKey
var _crypto := Crypto.new()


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


func _kind(host:bool) -> String:
	return "party_host" if host else "party_guest"

func _path(host: bool) -> String:
	return Checkpoint.path(folder,_kind(host),slot if host else guest_slot)


func _load(host: bool) -> Dictionary:
	return Checkpoint.read(_path(host),_kind(host))


func summary(host: bool) -> String:
	var latest := {}
	for n in range(1,Checkpoint.COUNT+1):
		var row := Checkpoint.describe(Checkpoint.path(folder,_kind(host),n),_kind(host))
		if row.ok and (latest.is_empty() or row.time>latest.time): latest=row
	if latest.is_empty(): return ""
	return "%s%s  •  Lv %d  •  %s" % ["" if host else "Last guest   /   ",latest.name,latest.level,latest.where]


func write(run) -> bool:
	if campaign.is_empty() or not run.actors.has(run.me):
		return false
	var state: Dictionary = run.pack()
	state.seen = run.seen
	var save := {
		"format": FORMAT, "host": run.host, "me": run.me, "state": state,
		"profiles": profiles if run.host else {}, "parked": parked if run.host else {}
	}
	return Checkpoint.write(_path(run.host),_kind(run.host),save)


func finish(host: bool) -> void:
	var save := _load(host)
	if not save.is_empty() and save.state.campaign == campaign:
		Checkpoint.clear(_path(host))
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
	campaign = state.campaign
	# Guests do not need a slot prompt. Rejoin the matching campaign, then
	# prefer an empty local entry before recycling the oldest map.
	var oldest := INF
	for n in range(1,Checkpoint.COUNT+1):
		var kind:=_kind(false)
		var row:=Checkpoint.describe(Checkpoint.path(folder,kind,n),kind)
		if row.get("campaign","")==campaign:
			guest_slot=n
			break
		if row.time<oldest:
			oldest=row.time
			guest_slot=n
	var save := _load(false)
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
		actor.draw = 0.0
		actor.hose_t = 0.0
		actor.shop = -1
		actor.chest = -1
		if record.depth == state.depth and record.town == state.town:
			# Damage-over-time credit and boss targets used the last session's IDs.
			for m in state.mobs + state.objects:
				for field in ["source","target","cut_by","burn_owner"]:
					if m.get(field) == record.id:
						m[field] = id
			for zone in state.get("sigils",[]) + state.get("hazards",[]) + state.get("burning_feats",{}).values():
				for field in ["id","source","owner","target"]:
					if zone.get(field) == record.id:
						zone[field] = id
			return actor
		actor.hp = minf(R.hp(actor), maxf(actor.hp,R.hp(actor)*0.3)+12)
		actor.mp = R.mp(actor)
		actor.quest = 0
		actor.slick = false
		actor.slip_t = 0.0
		actor.stagger = 0.0
		actor.swimming = false
		actor.wet = false
		actor.breath = 18.0
		actor.cd = 0.0
		actor.cd_l = 0.0
	else:
		actor = R.create(cfg)
		for floor_idx in state.depth - 1:
			R.award(actor, 50 + floor_idx * 4)
	actor.pos = state.spawn
	actor.yaw = state.spawn_yaw
	actor.pitch = 0.0
	actor.mapped = state.town
	return actor
