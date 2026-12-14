class_name AtmoluxMeshes
extends RefCounted
## Every piece of geometry ATMOLUX draws, built in code and cached. No OBJ, no glTF, no
## texture: a firefly is a static index mesh that the vertex shader puts in place. This is
## the Lite cut, with one shape in it: the camera-facing quad. The full pack adds crossed
## quads, the fins a light shaft stands on, ribbons, discs and the 2D versions of them.
##
## Attribute layout, the same for every mesh here:
##   VERTEX  the element's own shape, in its local space, unit sized
##   UV      the surface coordinate: (corner.x, corner.y) for a quad
##   UV2     (element index, sub index). The sub index is 0 here; the full pack uses it
##           for the blade of a fin set and the arm of a crossed quad.
##   NORMAL  the element's flat face normal, in the element's local space
##
## Nothing here reads or writes a shared resource at draw time: one mesh per (kind, size)
## is shared by every instance in the project.

## Cache of built meshes, keyed by kind and size.
static var _cache: Dictionary = {}


# ---------------------------------------------------------------- flat elements

## `count` unit quads in the XY plane, facing +Z: one per firefly. The vertex shader
## turns them towards the camera.
static func quads(count: int) -> ArrayMesh:
	var key: String = "quad_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		_quad(b, Vector3.RIGHT, Vector3.UP, Vector3.BACK, float(i), 0.0)
	return _store(key, b)


## Drops every cached mesh. Only needed in tests.
static func clear_cache() -> void:
	_cache.clear()


## How many meshes are cached. The tests use it to prove nothing is rebuilt per frame.
static func cache_size() -> int:
	return _cache.size()


# ---------------------------------------------------------------- internals

## The mesh cached under `key`, or null. Written without `as` on purpose: casting a
## Variant is flagged by the strict typed-warning check.
static func _cached(key: String) -> ArrayMesh:
	if not _cache.has(key):
		return null
	return _cache[key]


static func _store(key: String, b: _Builder) -> ArrayMesh:
	var mesh: ArrayMesh = b.build()
	_cache[key] = mesh
	return mesh


static func _quad(b: _Builder, right: Vector3, up: Vector3, nrm: Vector3, index: float, sub: float) -> void:
	var uv2: Vector2 = Vector2(index, sub)
	var v0: int = b.add(-right * 0.5 - up * 0.5, Vector2(0.0, 0.0), uv2, nrm)
	var v1: int = b.add(right * 0.5 - up * 0.5, Vector2(1.0, 0.0), uv2, nrm)
	var v2: int = b.add(right * 0.5 + up * 0.5, Vector2(1.0, 1.0), uv2, nrm)
	var v3: int = b.add(-right * 0.5 + up * 0.5, Vector2(0.0, 1.0), uv2, nrm)
	b.tri(v0, v1, v2)
	b.tri(v0, v2, v3)


## Collects vertices and indices for one surface.
class _Builder extends RefCounted:
	var v3: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()

	func add(p: Vector3, p_uv: Vector2, p_uv2: Vector2, p_n: Vector3) -> int:
		v3.append(p)
		uv.append(p_uv)
		uv2.append(p_uv2)
		nrm.append(p_n)
		return v3.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(c)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v3
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
