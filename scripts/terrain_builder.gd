class_name TerrainBuilder
extends RefCounted
## Mesh arrays for one chunk of the island's render grid (IslandGen.FINE
## samples per metre).

const CHUNK := 32   # metres

static func chunk_arrays(gen: IslandGen, ci: int, cj: int) -> Array:
	var s := IslandGen.FS
	var step := 1.0 / IslandGen.FINE
	var n := CHUNK * IslandGen.FINE
	var i0 := ci * n
	var j0 := cj * n
	var i1 := mini(i0 + n, s - 1)
	var j1 := mini(j0 + n, s - 1)
	var w := i1 - i0 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var h := gen.fine_heights
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * s + i
			verts.append(Vector3(i * step, h[k], j * step))
			var hl := h[k - 1] if i > 0 else h[k]
			var hr := h[k + 1] if i < s - 1 else h[k]
			var hu := h[k - s] if j > 0 else h[k]
			var hd := h[k + s] if j < s - 1 else h[k]
			normals.append(Vector3(hl - hr, 2.0 * step, hu - hd).normalized())
			cols.append(gen.fine_colors[k])
	for j in j1 - j0:
		for i in w - 1:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			# Split each quad along the flatter diagonal so cliff edges stay sharp.
			if absf(verts[a].y - verts[d].y) <= absf(verts[b].y - verts[c].y):
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
