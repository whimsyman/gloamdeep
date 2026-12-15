extends SceneTree
## godot --headless --path . --script res://net/smoke_test.gd
## Uses live outbound connections. No invitation codes or player details are logged.

const Room = preload("res://net/room.gd")
const SAMPLE := {"x": Vector3(0, 1.5, -5), "d": [4, 12, 16], "s": 137994674421}
var server := Room.new()
var guest := Room.new()
var started := 0
var deadline := 0
var expected_disconnect := false
var buffer := PackedByteArray()
var ticks := 0
var done := false


func _initialize() -> void:
	started = Time.get_ticks_msec()
	deadline = started + 34500
	root.add_child(server)
	root.add_child(guest)
	server.failed.connect(_error)
	guest.failed.connect(_on_guest_failure)
	server.opened.connect(_open)
	server.connected_peer.connect(_connected)
	server.received.connect(_echo)
	guest.joined.connect(_joined)
	guest.received.connect(_game)
	server.host()


func _process(_delta: float) -> bool:
	if not done and Time.get_ticks_msec() >= deadline:
		_error("Timed out.")
	return false


func _open(code: String) -> void:
	print("Room open after %d ms" % (Time.get_ticks_msec() - started))
	guest.join_code(code.to_lower().replace("-", " "))


func _connected(id: String) -> void:
	assert(id == guest.my_id)
	assert(server.peers.size() == 1)
	server.send({"hello": SAMPLE}, id)


func _joined() -> void:
	assert(guest.host_id == server.my_id)
	assert(guest.peers.size() == 1)
	print("Joined after %d ms" % (Time.get_ticks_msec() - started))


func _game(id: String, data: Dictionary) -> void:
	assert(id == server.my_id)
	if data.has("hello"):
		assert(data.hello == SAMPLE)
	else:
		assert(data.echo == buffer)
		ticks += 1
		if ticks == 3:
			print("Three full round trips after %d ms" % (Time.get_ticks_msec() - started))
			expected_disconnect = true
			server.leave()
			return
	buffer = Crypto.new().generate_random_bytes(1024)
	guest.send({"tick": ticks, "bytes": buffer})


func _echo(id: String, data: Dictionary) -> void:
	assert(id == guest.my_id)
	assert(data.tick == ticks)
	assert(data.bytes == buffer)
	server.send({"echo": data.bytes})


func _on_guest_failure(reason: String) -> void:
	if expected_disconnect and reason == "The host left the expedition.":
		print("Host closure confirmed after %d ms. PASS" % (Time.get_ticks_msec() - started))
		done = true
		quit(0)
	else:
		_error(reason)


func _error(reason: String) -> void:
	print("FAIL ", reason)
	done = true
	quit(1)
