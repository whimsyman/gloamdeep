extends Node

const DEFAULTS = {
	"ps2":true,"distortion":true,"grain":true,"window":0, "size":1, "vsync":true, "limit":1, "scale":2, "aa":0, "fov":72, "light":100,
	"master":80, "music":55, "sounds":80, "ui":65, "muted":false,
	"sensitivity":50, "invert":false, "toggle":false, "auto":true, "bob":65, "shake":55,
	"flash":true, "minimap":true, "numbers":true, "names":true, "fps":false, "cross":0, "tips":true,
	"difficulty":1, "name":"Wren", "job":0, "race":0, "stories":true,"palette":0,"face":0,"friendly":true,"gore":true,"ambience":65,"input":0,"padlook":100,"touch":0
}
const BINDINGS = {
	"Forward":KEY_W, "Back":KEY_S, "Left":KEY_A, "Right":KEY_D, "Sprint":KEY_SHIFT,
	"Sneak":KEY_CTRL, "Jump":KEY_SPACE, "Use":KEY_E, "Attack":-1, "Block":-2,
	"Cast":KEY_Q, "Next spell":KEY_R, "Quick heal":KEY_F, "Quick mana":KEY_G, "Pack":KEY_TAB, "Hero":KEY_C,
	"Skills":KEY_K, "Journal":KEY_J, "Map":KEY_M, "Signal":KEY_T,"Loadout":KEY_I,"Offhand":KEY_X,"Coat":KEY_Y,"Cast left":KEY_Z,"Next left spell":KEY_V
}
const SIZES = [Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]
var folder = "user://"
var o = DEFAULTS.duplicate()
var keys = BINDINGS.duplicate()
var testing = false
var touch = null
var pad = null
var focused = true

func _ready():
	testing = OS.has_feature("editor") and "--verify" in OS.get_cmdline_user_args()
	var cfg = ConfigFile.new()
	if testing and folder=="user://": folder="res://.godot/validation/"
	if cfg.load(folder+"preferences.cfg") != OK and not testing and (OS.has_environment("SteamDeck") or OS.has_environment("SteamOS")):
		# First run on a Steam Deck: lighter defaults
		o.window=2
		o.scale=1
		o.limit=1
		o.aa=0
		o.grain=false
	if cfg.load(folder+"preferences.cfg") != OK and OS.has_feature("web"):
		o.touch=1
	if cfg.load(folder+"preferences.cfg") == OK:
		for k in o:
			var v = cfg.get_value("options",k,o[k])
			if typeof(v) == typeof(o[k]):
				o[k] = v
		for k in keys:
			keys[k] = int(cfg.get_value("keys",k,keys[k]))
	apply(true)

func save():
	if testing: return
	var cfg = ConfigFile.new()
	for k in o: cfg.set_value("options",k,o[k])
	for k in keys: cfg.set_value("keys",k,keys[k])
	cfg.save(folder+"preferences.cfg")

func apply(resize=false):
	if DisplayServer.get_name() != "headless":
		if resize and not testing and not OS.has_feature("web"):
			var win = get_window()
			win.mode = [Window.MODE_WINDOWED,Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN][o.window]
			if o.window == 0:
				var area = DisplayServer.screen_get_usable_rect()
				win.size = SIZES[o.size].min(area.size - Vector2i(24,48))
				win.move_to_center()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if o.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = [30,60,90,120,144,0][o.limit]
	get_viewport().scaling_3d_scale = [0.5,0.75,1.0][o.scale]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X][o.aa]
	mix()

func mix():
	AudioServer.set_bus_mute(0,o.master == 0 or (o.muted and not focused))
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,o.master*.01)))

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		mix()

func key(k):
	var n = keys[k]
	if n<0: return ["","LMB","RMB","MMB","Wheel up","Wheel down","Mouse 4","Mouse 5"][mini(7,-n)]
	return OS.get_keycode_string(n)

func down(k):
	var n = keys[k]
	if pad!=null and pad.is_down(k): return true
	if touch!=null and touch.active:
		if touch.is_down(k): return true
		if n<0: return false
	return Input.is_mouse_button_pressed(-n) if n<0 else Input.is_key_pressed(n)

func event_code(e):
	if e is InputEventKey: return int(e.keycode)
	if e is InputEventMouseButton: return -int(e.button_index)
	return 0

func rebind(k,n):
	var conflict = keys.find_key(n)
	if conflict != null: keys[conflict] = keys[k]
	keys[k] = n
	save()
