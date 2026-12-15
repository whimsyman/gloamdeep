extends RefCounted
## Reliefs and environmental story details. Positions are given in the active
## wall frame, so one motif can decorate either side of a passage.
const G = preload("res://world/geometry.gd")
const Tiles = preload("res://world/tiles.gd")
const IRON := Color("423848")
const GOLD := Color("dea950")
const BRONZE := Color("a77945")
const BRASS := Color("d39040")
const DARK := Color("2b232b")
const BONE := Color("dbccb1")
const BLACK := Color("171321")
const WOOD := Color("845339")
const Y := Vector3.UP

static func bell(g: G) -> void:
	# A silver thread hangs from the first of the five knots.
	g.block(0, 4.51, 0, 0.18, 1.0, 0.18, IRON)
	g.block(0, 4.07, 0, 1.35, 0.21, 0.27, WOOD, Tiles.WOOD)
	for x in [-0.51, 0.51]:
		g.block(x, 4.07, 0, 0.11, 0.29, 0.32, IRON)
	g.block(0, 3.89, 0, 0.35, 0.19, 0.35, DARK)
	for band in [[3.75, 0.17, 0.64, BRONZE], [3.61, 0.13, 0.78, GOLD], [3.37, 0.36, 0.84, BRONZE], [3.1, 0.18, 0.96, BRONZE], [3.0, 0.09, 1.12, GOLD], [2.91, 0.09, 1.2, DARK], [2.84, 0.08, 1.2, GOLD]]:
		g.block(0, band[0], 0, band[2], band[1], band[2], band[3])
	g.block(0, 2.82, 0, 0.24, 0.49, 0.24, IRON)
	g.block(0, 1.77, 0, 0.055, 1.73, 0.055, WOOD)
	for i in 5:
		g.block(0, 0.97 + 0.25 * i, 0, 0.119, 0.115, 0.119, GOLD)
	g.block(0, 0.46, 0, 0.017, 0.92, 0.017, Color("aeddfa"), Tiles.PLAIN, 0.7)

static func skulls(g: G, tint: Color) -> void:
	g.face(g.world(0, 1.52, 0.02), g.right * 1.21, Y * 1.26, BLACK, Tiles.PLAIN)
	for side in [-1, 1]:
		g.block(side * 0.65, 1.49, 0.08, 0.12, 1.35, 0.16, tint)
		g.block(0, 1.49 + side * 0.68, 0.1, 1.53, 0.14, 0.2, tint)
	g.block(0, 1.49, 0.085, 1.21, 0.09, 0.17, tint * 0.67)
	for i in 5:
		var x := -0.39 + (i % 3) * 0.39 if i < 3 else (i - 3.5) * 0.45
		var y := 1.76 if i < 3 else 1.1
		g.block(x, y, 0.11, 0.27, 0.215, 0.18, BONE)
		g.block(x, y - 0.12, 0.14, 0.17, 0.094, 0.149, BONE * 0.82)
		for s in [-1, 1]:
			g.block(x + s * 0.068, y - 0.021, 0.206, 0.067, 0.075, 0.017, BLACK)

static func pipes(g: G, h: float) -> void:
	for y in [0.57, h-0.51]:
		g.block(0, y, 0.14, 2.0, 0.23, 0.21, BRONZE)
		for x in [-0.8, 0.8]:
			g.block(x, y, 0.138, 0.17, 0.31, 0.26, IRON)
			g.block(x, y, 0.28, 0.064, 0.07, 0.04, GOLD)
	g.block(0, h * 0.5, 0.11, 0.32, h, 0.22, IRON)
	for y in [0.57, h - 0.51]:
		g.block(0, y, 0.15, 0.46, 0.44, 0.29, BRASS)
		g.block(0, y, 0.31, 0.19, 0.19, 0.04, IRON)

static func gear(g: G, x: float) -> void:
	g.block(x, 2.0, 0.13, 1.03, 1.03, 0.2, BRONZE)
	for s in [-1, 1]:
		g.block(x + s * 0.6, 2.0, 0.13, 0.18, 0.25, 0.2, BRONZE)
		g.block(x, 2.0 + s * 0.6, 0.13, 0.25, 0.18, 0.2, BRONZE)
		for t in [-1, 1]:
			g.block(x + s * 0.48, 2.0 + t * 0.48, 0.13, 0.23, 0.23, 0.201, BRONZE)
			g.block(x + s * 0.24, 2.0 + t * 0.24, 0.236, 0.21, 0.21, 0.035, DARK)
	g.block(x, 2.0, 0.25, 0.32, 0.32, 0.18, IRON)
	g.block(x, 2.0, 0.35, 0.19, 0.19, 0.045, GOLD)

static func rails(g: G) -> void:
	for i in 4:
		g.block(0, 0.024, -0.75 + i * 0.5, 1.48, 0.048, 0.17, WOOD)
	for s in [-1, 1]:
		g.block(s * 0.51, 0.068, 0, 0.088, 0.069, 2.0, Color("847c84"))

static func chain(g: G, x: float, z: float, h: float, links: int) -> void:
	for i in links:
		var y := h - (0.09 + i * 0.174)
		if i % 2 == 1:
			g.block(x, y, z, 0.044, 0.226, 0.119, IRON)
		else:
			for side in [-1, 1]:
				g.block(x + side * 0.059, y, z, 0.034, 0.183, 0.07, IRON)
				g.block(x, y + side * 0.101, z, 0.119, 0.034, 0.07, IRON)

static func crest(g: G, x: float) -> void:
	g.block(x, 1.98, 0.04, 1.22, 1.23, 0.08, GOLD)
	g.face(g.world(x, 1.98, 0.082), g.right * 1.15, Y * 1.15, Color.WHITE, Tiles.GLYPH, Vector2.ONE, 0.32)
	for i in [-1, 1]:
		g.block(x, 1.98 + i * 0.73, 0.042, 0.23, 0.23, 0.09, BRASS)

static func crystal(g: G, x: float, tint: Color) -> void:
	for i in 3:
		var a := x + (i - 1) * 0.24
		var h := 1.24 if i == 1 else 0.76 + i * 0.115
		g.block(a, h * 0.5, 0.26, 0.226, h, 0.24, tint, Tiles.BLOCK, 0.33)
		g.block(a, h + 0.12, 0.26, 0.14, 0.24, 0.16, tint, Tiles.BLOCK, 0.54)
		g.block(a, h + 0.3, 0.26, 0.072, 0.12, 0.082, tint, Tiles.BLOCK, 0.81)
		g.block(a - 0.053, h * 0.62, 0.381, 0.031, h * 0.7, 0.014, Color("baf4ff"), Tiles.PLAIN, 0.65)

static func brazier(g: G, x: float, tint: Color) -> void:
	g.block(x, 1.54, 0.1, 0.23, 2.98, 0.2, IRON)
	g.block(x, 1.26, 0.27, 0.61, 0.29, 0.54, DARK)
	g.block(x, 1.43, 0.27, 0.81, 0.11, 0.64, BRONZE)
	for i in 3:
		var h := 0.56 if i != 1 else 0.96
		g.block(x + (i - 1) * 0.185, 1.47 + h * 0.5, 0.3, 0.171, h, 0.29, tint, Tiles.PLAIN, 1.78)
		g.block(x + (i - 1) * 0.185, 1.47 + h * 0.3, 0.35, 0.159, h * 0.6, 0.255, AMBER_CORE, Tiles.PLAIN, 1.6)

const AMBER_CORE := Color("ffb447")
