extends Node
## Host and up to three guests. Each connection is outbound, including
## the host's. Guests only exchange game packets with the host.

signal opened(code: String)
signal joined()
signal connected_peer(id: String)
signal lost_peer(id: String)
signal received(id: String, data: Dictionary)
signal failed(reason: String)

const Relay = preload("res://net/mqtt.gd")
const BROKERS := ["wss://broker.emqx.io:8084/mqtt", "wss://broker.connectmq.com:8084/mqtt"]
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MAX_GUESTS := 3
const MAX_RAW := 262144
const MAX_COMPRESSED := 16384
const TIMEOUT := 25000
const JOIN_TIMEOUT := 12000
const EVERYONE := "0000000000000000"
enum Kind { HELLO, WELCOME, FULL, HEARTBEAT, BYE, GAME }

var is_host := false
var code := ""
var my_id := ""
var host_id := ""
var peers: Dictionary = {}

var _relay: Relay
var test_relay: Callable
var _crypto := Crypto.new()
var _cipher_key := PackedByteArray()
var _mac_key := PackedByteArray()
var _sequence := 0
var _last_seen: Dictionary = {}
var _ready_for_peers := false
var _next_ping := 0
var _join_deadline := 0
var _can_failover := false
var _polled_at := -100


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	process_physics_priority = -100


func host() -> void:
	leave()
	_start_host(0)


func _start_host(broker: int) -> void:
	is_host = true
	var random := _crypto.generate_random_bytes(12)
	# One bit records the selected relay so guests automatically follow it.
	random[0] = (random[0] & 15) | (broker << 4)
	var raw := ""
	for byte in random:
		raw += ALPHABET[byte & 31]
	_start(raw)


func join_code(value: String) -> void:
	leave()
	var raw := value.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if raw.length() != 12:
		failed.emit("Enter the 12 letters and numbers from the host.")
		return
	for letter in raw:
		if not ALPHABET.contains(letter):
			failed.emit("Check the room code. Codes never contain I, O, 1 or 0.")
			return
	_start(raw)


func _start(raw: String) -> void:
	code = "%s-%s-%s" % [raw.left(4), raw.substr(4, 4), raw.right(4)]
	my_id = _crypto.generate_random_bytes(8).hex_encode()
	host_id = my_id if is_host else ""
	var index := ALPHABET.find(raw[0]) >> 4
	var url := OS.get_environment("GLOAMDEEP_BROKER_URL").strip_edges()
	_can_failover = url.is_empty() and is_host and index == 0
	if url.is_empty():
		url = BROKERS[index]
	# The invitation itself never appears in a topic or packet. Domain
	# separation keeps the routing, AES and HMAC keys independent.
	var root := "gloamdeep/1/" + ("route/" + raw).sha256_text().left(32)
	_cipher_key = ("gd1/encrypt/" + raw).sha256_buffer()
	_mac_key = ("gd1/auth/" + raw).sha256_buffer()
	var incoming := root + ("/host" if is_host else "/party")
	var outgoing := root + ("/party" if is_host else "/host")
	var will := _seal(Kind.BYE, EVERYONE, 0xffffffff, PackedByteArray())
	_relay = test_relay.call() if OS.has_feature("editor") and test_relay.is_valid() else Relay.new()
	_relay.start(url, "gd" + my_id, incoming, outgoing, will, url not in BROKERS)


func send(data: Dictionary, to_id: String = "") -> void:
	if not _ready_for_peers or peers.is_empty():
		return
	if not to_id.is_empty() and not peers.has(to_id):
		return
	var raw := var_to_bytes(data)
	if raw.size() > MAX_RAW:
		push_warning("Gloamdeep packet exceeds 256 KiB before compression.")
		return
	var bytes := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	if bytes.size() > MAX_COMPRESSED:
		push_warning("Gloamdeep packet exceeds 16 KiB after compression.")
		return
	_publish(Kind.GAME, EVERYONE if to_id.is_empty() else to_id, bytes)


func leave() -> void:
	if _relay:
		if _ready_for_peers and not peers.is_empty():
			_publish(Kind.BYE)
		_relay.close()
		_relay = null
	peers.clear()
	_last_seen.clear()
	_sequence = 0
	_ready_for_peers = false
	_next_ping = 0
	is_host = false
	code = ""
	my_id = ""
	host_id = ""
	_cipher_key.clear()
	_mac_key.clear()


func _exit_tree() -> void:
	leave()


func _fail(reason: String) -> void:
	leave()
	failed.emit(reason)


func _physics_process(_delta:float) -> void:
	# Apply movement and guard changes before the host simulates the tick,
	# including when no new frame is drawn in a minimized window.
	_poll()

func _process(_delta: float) -> void:
	_poll()

func _poll() -> void:
	if not _relay:
		return
	var stamp:=Time.get_ticks_msec()
	if stamp-_polled_at<4: return
	_polled_at=stamp
	var link := _relay
	link.poll()
	if link.error:
		if _can_failover and not _ready_for_peers:
			leave()
			_start_host(1)
		else:
			_fail(link.error)
		return
	if not link.ready:
		return
	var now := Time.get_ticks_msec()
	if not _ready_for_peers:
		_ready_for_peers = true
		_join_deadline = now + JOIN_TIMEOUT
		if is_host:
			opened.emit(code)
	for packet in link.inbox:
		if link != _relay:
			return
		_receive(packet, now)
	if link != _relay:
		return
	if host_id.is_empty():
		if now >= _join_deadline:
			_fail("No host answered. Check the code and try again.")
		elif now >= _next_ping:
			_publish(Kind.HELLO)
		return
	for id in peers.keys():
		if now - peers[id] >= TIMEOUT:
			_remove(id)
			if link != _relay:
				return
	if not peers.is_empty() and now >= _next_ping:
		_publish(Kind.HEARTBEAT)


func _remove(id: String) -> void:
	if is_host:
		peers.erase(id)
		lost_peer.emit(id)
	else:
		_fail("The host left the expedition.")


func _publish(kind: Kind, to: String = EVERYONE, bytes: PackedByteArray = PackedByteArray()) -> void:
	_sequence += 1
	_relay.publish(_seal(kind, to, _sequence, bytes))
	if to == EVERYONE or not is_host:
		_next_ping = Time.get_ticks_msec() + (1100 if kind == Kind.HELLO else 2500)


func _seal(kind: Kind, to: String, seq: int, bytes: PackedByteArray) -> PackedByteArray:
	# Frame: 8 bytes sender, 8 recipient, 4 counter, 1 type, 2 length,
	# DEFLATE payload and zero padding to the next AES block.
	var frame := my_id.hex_decode() + to.hex_decode()
	frame.resize(23)
	frame.encode_u32(16, seq)
	frame[20] = kind
	frame.encode_u16(21, bytes.size())
	frame.append_array(bytes)
	frame.resize((frame.size() + 15) & ~15)
	var iv := _crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _cipher_key, iv)
	var encrypted := iv + aes.update(frame)
	aes.finish()
	return encrypted + _crypto.hmac_digest(HashingContext.HASH_SHA256, _mac_key, encrypted)


func _receive(packet: PackedByteArray, now: int) -> void:
	if packet.size() < 80 or packet.size() > MAX_COMPRESSED + 80 or packet.size() % 16:
		return
	# The broker is public. Authenticate before decrypting, inflating,
	# deserializing or changing any connection state.
	var mac := _crypto.hmac_digest(HashingContext.HASH_SHA256, _mac_key, packet.slice(0, -32))
	if not _crypto.constant_time_compare(mac, packet.slice(-32)):
		return
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _cipher_key, packet.slice(0, 16))
	var frame := aes.update(packet.slice(16, -32))
	aes.finish()
	var id := frame.slice(0, 8).hex_encode()
	var recipient := frame.slice(8, 16).hex_encode()
	var counter := frame.decode_u32(16)
	var kind := frame[20]
	var size := frame.decode_u16(21)
	if id == my_id or id == EVERYONE or recipient not in [my_id, EVERYONE]:
		return
	if counter <= _last_seen.get(id, 0) or size > frame.size() - 23:
		return
	if is_host and kind == Kind.HELLO:
		_last_seen[id] = counter
		if not peers.has(id) and peers.size() >= MAX_GUESTS:
			_publish(Kind.FULL, id)
			return
		var fresh := not peers.has(id)
		peers[id] = now
		_publish(Kind.WELCOME, id)
		if fresh:
			connected_peer.emit(id)
		return
	if not is_host and host_id.is_empty():
		if recipient != my_id:
			return
		if kind == Kind.FULL:
			_fail("This party already has four players.")
		elif kind == Kind.WELCOME:
			_last_seen[id] = counter
			host_id = id
			peers[id] = now
			joined.emit()
		return
	if not peers.has(id):
		return
	_last_seen[id] = counter
	peers[id] = now
	if kind == Kind.BYE:
		_remove(id)
	elif kind == Kind.GAME and size > 0:
		var raw := frame.slice(23, 23 + size).decompress_dynamic(MAX_RAW, FileAccess.COMPRESSION_DEFLATE)
		if not raw.is_empty():
			var data: Variant = bytes_to_var(raw)
			if data is Dictionary:
				received.emit(id, data)
