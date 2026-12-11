class_name MapView
extends RefCounted
## Top-down map of the island from the ground colours, heights and water,
## for the menu map and the minimap.

static var layer_colours: Array = []

static func build(gen: IslandGen) -> ImageTexture:
	if layer_colours.is_empty():
		for f in _ground_files():
			var img: Image = (load("res://assets/ground/" + f) as Texture2D).get_image()
			if img.is_compressed(): img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			layer_colours.append(img.get_pixel(0, 0))
	var s := IslandGen.SIZE
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for j in s:
		for i in s:
			var k := j * s + i
			var c: Color
			match int(gen.water_kind[k]):
				1: c = Color(0.24, 0.55, 0.78).lerp(Color(0.1, 0.25, 0.5), clampf(-gen.heights[k] / 8.0, 0.0, 1.0))
				2, 3: c = Color(0.35, 0.65, 0.85)
				4: c = Color(0.95, 0.45, 0.1)
				_:
					c = layer_colours[mini(gen.ground_id[k], layer_colours.size() - 1)]
					c = c.darkened(0.25 - clampf(gen.heights[k] / 14.0, 0.0, 0.35))
					if i > 0 and absf(gen.heights[k] - gen.heights[k - 1]) > 0.8: c = c.darkened(0.3)
			img.set_pixel(i, j, c)
	for c in gen.caves:
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			img.set_pixelv(c + d, Color(0.1, 0.08, 0.08))
	return ImageTexture.create_from_image(img)

static func _ground_files() -> Array:
	var names := {}
	for f in DirAccess.get_files_at("res://assets/ground"):
		if f.ends_with(".png") or f.ends_with(".png.import"): names[f.trim_suffix(".import")] = true
	var list := names.keys()
	list.sort()
	return list
