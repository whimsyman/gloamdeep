extends RefCounted
## Pixel tiles are painted once on the CPU, then repeated across continuous
## world coordinates. Texture array layers give us mipmaps without atlas bleed.

enum {PLAIN, WALL, FLOOR, BLOCK, WOOD, BANNER, CARPET, VEIN, GRATE, WATER, GLYPH}
static var _stone: ShaderMaterial
static var _glow: ShaderMaterial
var _rng := RandomNumberGenerator.new()

static func stone() -> ShaderMaterial:
	if not _stone:
		_stone = ShaderMaterial.new()
		_stone.shader = preload("res://world/tile.gdshader")
		var maker = new()
		_stone.set_shader_parameter("stone_tiles", maker._paint_tiles())
	return _stone

static func glow() -> ShaderMaterial:
	if not _glow:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://world/halo.gdshader")
	return _glow

func _paint_tiles() -> Texture2DArray:
	_rng.seed = 19436
	var images: Array[Image] = []
	for layer in GLYPH + 1:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		match layer:
			WALL, FLOOR, BLOCK, WOOD:
				_stone_tile(img, layer)
			BANNER, CARPET:
				_cloth(img, layer == BANNER)
			VEIN:
				_veins(img)
			GRATE:
				_grate(img)
			WATER:
				_water(img)
			GLYPH:
				_glyph(img)
		img.generate_mipmaps()
		images.append(img)
	var array := Texture2DArray.new()
	array.create_from_images(images)
	return array

func _stone_tile(img: Image, layer: int) -> void:
	var is_wall := layer == WALL
	var is_wood := layer == WOOD
	var is_floor := layer == FLOOR
	var h := 16 if is_wall or is_floor else 8 if is_wood else 64
	var w := 32 if is_wall else 16 if is_floor else 64
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.12
	for row in int(64 / h):
		for col in int(64 / w):
			var shade := _rng.randf_range(0.78, 0.97)
			var tint := Color(1.0, 0.99, _rng.randf_range(0.93, 1.04))
			var cleft := _rng.randi_range(3, w - 3) if _rng.randf() > 0.76 else -64
			for j in h:
				var grain := _rng.randf_range(-0.15, 0.09) if is_wood else 0.0
				if _rng.randf() < 0.3:
					cleft -= 1
				for i in w:
					var x := (w * col + i + (row % 2) * 16) % 64
					var y := row * h + j
					var low := noise.get_noise_2d(x, y)
					var value := shade + low * 0.18 + _rng.randf_range(-0.055, 0.055) + grain
					var edge := mini(i, w - 1 - i)
					var chip := _rng.randf() < 0.1
					if layer != BLOCK:
						if j == 0 or (i == 0 and not is_wood):
							value *= 0.36 if is_wall else 0.53
						elif edge < 2 and (j < 3 or j > h - 4) and (chip or edge == 0):
							value *= 0.54
						elif j == 1 or (i == 1 and not is_wood):
							value += 0.16 if not chip else -0.16
						elif j == h - 1 or (i == w - 1 and not is_wood):
							value -= 0.18
						elif i == cleft:
							value *= 0.64
						elif i == cleft + 1:
							value += 0.05
					if chip and low < -0.18:
						value -= 0.12
					var pixel := tint * snappedf(value, 0.045)
					pixel.a = 1.0
					img.set_pixel(x, y, pixel)

func _cloth(img: Image, banner: bool) -> void:
	# The crowned bell of Caerholt over a broken chain.
	var bell := [
		"...........#...........", "..........###..........", "......#....#....#......",
		"......##..###..##......", "......###########......", ".......#########.......",
		".......................", ".........#####.........", ".......###...###.......",
		"......##.......##......", ".....##..#......##.....", ".....##..#......##.....",
		".....##..#......##.....", ".....##.........##.....", "....##...........##....",
		"....##...........##....", "...#################...", "..##...............##..",
		"..###################..", "..........###..........", "...........#...........",
	]
	for y in 64:
		for x in 64:
			var edge := mini(x, 63 - x)
			var u := x - 20
			var v := y - 16
			var gold := edge == 2 or edge == 6
			if edge == 4 and y % 4 < 2:
				gold = true
			if banner:
				if u >= 0 and u < 23 and v >= 0 and v < bell.size():
					gold = bell[v][u] == "#"
				if abs(x - 31) + abs(y - 26) in [17, 19]:
					gold = true
				if abs(x - 31) + abs(y - 50) < 3 or y in [4, 7]:
					gold = true
			else:
				var d := absi(x % 16 - 8) + absi(y % 16 - 8)
				if edge in [9, 10] or (edge > 12 and d == 6):
					gold = true
			var shade := snappedf(_rng.randf_range(0.84, 1.0) + sin(x * 0.5) * 0.11, 0.05)
			var color := Color("e8ad50") if gold else Color("a52a37")
			if banner:
				if y > 48 + edge * 0.43 + int(sin(x * 3.0) * 2.0):
					color.a = 0.0
				if y < 4 and edge % 8 > 4:
					color.a = 0.0
			elif edge < 3 and _rng.randf() < 0.42:
				color.a = 0.0
			img.set_pixel(x, y, color * Color(shade, shade, shade))

func _veins(img: Image) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.069
	noise.fractal_octaves = 1
	for x in 64:
		for y in 64:
			var f := noise.get_noise_2d(x, y) + 1.0
			var col := Color("ffb14a") if f < 0.04 else Color("dc421c") if f < 0.08 else Color("49282f") if f < 0.14 else Color("352439")
			img.set_pixel(x, y, col * _rng.randf_range(0.8, 1.0))

func _grate(img: Image) -> void:
	for x in 64:
		for y in 64:
			var column := x % 10
			var value := 0.04
			if column < 3 or y % 32 < 3:
				value = 0.32 if column == 0 or y % 32 == 0 else 0.18
			if y < 2 or y > 61 or x < 2 or x > 61:
				value = 0.26
			img.set_pixel(x, y, Color(value, value, value * 1.14))

func _water(img: Image) -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.072
	for x in 64:
		for y in 64:
			var value := snappedf(0.69 + noise.get_noise_2d(x, y * 2) * 0.23, 0.06)
			img.set_pixel(x, y, Color(value, value, value))

func _glyph(img: Image) -> void:
	for x in 64:
		for y in 64:
			var dx := absi(x - 32)
			var dy := absi(y - 32)
			var ring := int(Vector2(dx, dy).length())
			var gold := ring in [4, 5, 14, 15, 19, 28] or dx + dy in [32, 33]
			if dx + dy < 14 and (dx < 2 or dy < 2):
				gold = true
			if ring > 19 and ring < 26 and (dx < 2 or dy < 2 or absi(dx - dy) < 2):
				gold = true
			var col := Color("edbd66") if gold else Color("134354")
			img.set_pixel(x, y, col * _rng.randf_range(0.8, 1.0))
