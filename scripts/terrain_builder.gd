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

## Inland water (lakes, rivers, falls) for one chunk; empty if none. Vertices
## next to the water dip just under the bank so the edge meets the ground.
static func water_arrays(gen: IslandGen, ci: int, cj: int, lava := false) -> Array:
	var s := IslandGen.FS
	var step := 1.0 / IslandGen.FINE
	var n := CHUNK * IslandGen.FINE
	var i0 := ci * n
	var j0 := cj * n
	var i1 := mini(i0 + n, s - 1)
	var j1 := mini(j0 + n, s - 1)
	var fw := gen.fine_water
	var fh := gen.fine_heights
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var cols := PackedColorArray()
	var map := {}
	for j in range(j0, j1):
		for i in range(i0, i1):
			var k := j * s + i
			var corners := [k, k + 1, k + s, k + s + 1]
			if (gen.fine_lava[k] == 1) != lava: continue
			var wet := false
			for c in corners:
				if fw[c] > IslandGen.NO_WATER + 1.0 and fw[c] > fh[c] - 0.05:
					wet = true
			if not wet: continue
			var ids := []
			for c in corners:
				if not map.has(c):
					map[c] = verts.size()
					var y: float = fw[c]
					var foam := 0.0
					var cx: int = c % s
					var cy: int = c / s
					if fw[c] <= IslandGen.NO_WATER + 1.0:
						# Dry edge: tuck just under the nearby surface instead of
						# hanging down to the foot of a cliff as a sheet.
						var top := IslandGen.NO_WATER
						for d in [1, -1, s, -s, s + 1, s - 1, -s + 1, -s - 1]:
							var q: int = c + d
							if q >= 0 and q < fw.size(): top = maxf(top, fw[q])
						y = fh[c] - 0.1
						if top > IslandGen.NO_WATER + 1.0: y = maxf(y, top - 0.3)
					else:
						# Foam where a fall lands: water well above, two steps off.
						for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
							var qx: int = cx + d.x
							var qy: int = cy + d.y
							if qx < 0 or qy < 0 or qx >= s or qy >= s: continue
							foam = maxf(foam, clampf((fw[qy * s + qx] - y - 0.4) / 1.2, 0.0, 1.0))
					verts.append(Vector3(cx * step, y, cy * step))
					cols.append(Color(foam, 0, 0))
				ids.append(map[c])
			# Split along the flatter diagonal, so the crest of a fall runs
			# smoothly instead of in a sawtooth.
			if absf(verts[ids[0]].y - verts[ids[3]].y) <= absf(verts[ids[1]].y - verts[ids[2]].y):
				idx.append_array([ids[0], ids[1], ids[3], ids[0], ids[3], ids[2]])
			else:
				idx.append_array([ids[0], ids[1], ids[2], ids[1], ids[3], ids[2]])
	if idx.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
