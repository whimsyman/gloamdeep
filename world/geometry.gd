extends RefCounted
## Collect static detail into one indexed mesh per chunk. Local positions for
## reliefs, arches, torches and timbers share the active wall coordinate system.

const Tiles = preload("res://world/tiles.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var origin := Vector3.ZERO
var right := X
var front := Z
var _verts := PackedVector3Array()
var _uv := PackedVector2Array()
var _texture := PackedVector2Array()
var _colors := PackedColorArray()
var _normals := PackedVector3Array()
var _index := PackedInt32Array()

func align(p: Vector3, normal := Z) -> void:
	origin = p
	right = Y.cross(normal)
	front = normal

func world(x: float, y: float, z: float) -> Vector3:
	return origin + right * x + Y * y + front * z

func face(p: Vector3, u: Vector3, v: Vector3, tint: Color, tex: int, scale := Vector2.ONE, glow := 0.0, lower := 1.0, upper := 1.0, offset := Vector2.ZERO) -> void:
	var n := u.cross(v).normalized()
	var a := _verts.size()
	u *= 0.5
	v *= 0.5
	_verts.append_array([p - u - v, p - u + v, p + u + v, p + u - v])
	_normals.append_array([n, n, n, n])
	_colors.append_array([tint * lower, tint * upper, tint * upper, tint * lower])
	_uv.append_array([offset + Vector2(0, scale.y), offset, offset + Vector2(scale.x, 0), offset + scale])
	var attr := Vector2(tex, glow)
	_texture.append_array([attr, attr, attr, attr])
	_index.append_array([a, a+1, a+2, a, a+2, a+3])

func block(x: float, y: float, z: float, w: float, h: float, d: float, col: Color, tex := Tiles.BLOCK, glow := 0.0) -> void:
	var p := world(x, y, z)
	var u := right * w
	var v := Y * h
	var f := front * d
	var side := col * 0.88
	var scale := Vector2(w, h)
	face(p + f * 0.5, u, v, col, tex, scale, glow, 0.85)
	if absf(z - d * 0.5) > 0.002:
		face(p - f * 0.5, -u, v, col, tex, scale, glow, 0.85)
	face(p + u * 0.5, -f, v, side, tex, Vector2(d, h), glow, 0.85)
	face(p - u * 0.5, f, v, side, tex, Vector2(d, h), glow, 0.85)
	face(p + v * 0.5, u, -f, col, tex, Vector2(w, d), glow)
	if y > h * 0.5 + 0.001:
		face(p - v * 0.5, u, f, col * 0.63, tex, Vector2(w, d), glow)

func mesh() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _verts
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_COLOR] = _colors
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_TEX_UV2] = _texture
	data[Mesh.ARRAY_INDEX] = _index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	result.surface_set_material(0, Tiles.stone())
	return result
