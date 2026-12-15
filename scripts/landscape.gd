extends Node2D

# Collect static shadows on one retained canvas. The art and collision grids are independent.
const WATER = preload("res://scripts/land_water.gdshader")
const TREES := ["world/o-pine.png", "world/o-tree2.png", "world/o-bamboo.png"]
var _props: Array[Dictionary] = []
var _location := ""
var _oval: GradientTexture2D
var _bamboo: Array[Vector2] = []


func plate(stage: Node2D, id: String) -> void:
	var ground := stage.get("ground_layer") as Node2D
	var tiles := stage.get("tile_layer") as TileMapLayer
	var camera := stage.get("cam") as Camera2D
	var image := AssetDB.tex("world/land/%s.png" % id)
	var bounds := Vector2i(int(stage.get("map_w")), int(stage.get("map_h"))) * 48
	if image == null or Vector2i(image.get_size()) * 2 != bounds:
		push_warning("地表资源尺寸不符，回退原地砖 " + id)
		return
	var sprite := Sprite2D.new()
	sprite.name = "PaintedGround"
	sprite.texture = image
	sprite.centered = false
	sprite.scale = Vector2(2, 2)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	sprite.material = mat
	ground.add_child(sprite)
	ground.move_child(sprite, 0)
	tiles.visible = false
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = bounds.x
	camera.limit_bottom = bounds.y


func register_prop(sprite: Sprite2D, path: String, pos: Vector2) -> void:
	var forest_tree := path in TREES
	var leafy := forest_tree or path.ends_with("/tree.png") or path.ends_with("/pine.png") or path.ends_with("/peach.png") or path.ends_with("/willow.png")
	if forest_tree:
		var k := sin(pos.x * 0.227 + pos.y * 0.063)
		sprite.flip_h = k < 0
		sprite.scale *= 1.0 + k * 0.125
		if path == "world/o-bamboo.png":
			var lean := sin(pos.x * 0.067 + pos.y * 0.111)
			sprite.skew = lean * 0.087
			sprite.position.x += sin(sprite.skew) * sprite.texture.get_height() * sprite.scale.y * 0.5
			sprite.scale.y *= 1.0 + lean * 0.13
			_bamboo.append(pos)
		sprite.position.y = 4.0 - sprite.texture.get_height() * sprite.scale.y * 0.5
		var tint := Color("85b9ad").lerp(Color("ffedb1"), k * 0.5 + 0.5)
		if GameState.current_location == "raid":
			tint = tint.lerp(Color("93bfd0"), 0.46)
			# Keep the approach from the south readable without moving any obstacles.
			if pos.y > 38.5 * 48 and absf(pos.x - 28.0 * 48) < 3.0 * 48:
				sprite.scale *= 0.60
				sprite.position.y = 4.0 - sprite.texture.get_height() * sprite.scale.y * 0.5
		sprite.self_modulate = tint
	if path.ends_with("/bridge.png") or path.ends_with("/pond.png") or path.ends_with("/waterfall.png"):
		return
	_props.append({"sprite": sprite, "pos": pos, "leafy": leafy})


func finish(ground: Node2D, location: String) -> void:
	_location = location
	_oval = GradientTexture2D.new()
	_oval.width = 128
	_oval.height = 64
	_oval.fill = GradientTexture2D.FILL_RADIAL
	_oval.fill_from = Vector2(0.5, 0.5)
	_oval.fill_to = Vector2(1.0, 0.5)
	_oval.gradient = Gradient.new()
	_oval.gradient.offsets = PackedFloat32Array([0, 0.44, 0.72, 1.0])
	_oval.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.82), Color(1,1,1,0.32), Color.TRANSPARENT])
	ground.add_child(self)


func _draw() -> void:
	var wild := _location in ["cave", "raid"]
	if _location == "city":
		_plaza()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12089
	for pos in _bamboo:
		for i in range(11):
			var tip := pos + Vector2(rng.randf_range(-62, 62), rng.randf_range(-7, 32))
			var brush := Vector2(rng.randf_range(4, 12), rng.randf_range(-5, 4))
			var col := Color("a8af58b2") if i % 3 else Color("deb764ae")
			draw_line(tip.round(), (tip + brush).round(), col, 1.5)
			draw_line(tip.round(), (tip + brush * 0.55 + Vector2(0, 2)).round(), col, 1.5)
	for entry in _props:
		var spr := entry.sprite as Sprite2D
		if not is_instance_valid(spr) or spr.texture == null:
			continue
		var foot: Vector2 = entry.pos
		var size := spr.get_rect().size * spr.scale.abs()
		var leafy: bool = entry.leafy
		var width := minf(size.x * (0.89 if leafy else 1.06), 700.0)
		var height := clampf(size.y * 0.26, 9.0, width * 0.57)
		var shade := Color(0.038, 0.088, 0.11, 0.50 if wild else 0.39)
		draw_texture_rect(_oval, Rect2(foot - Vector2(width, height)*0.5, Vector2(width, height)), false, shade)
		if size.y < 36 or spr.hframes > 1 or spr.vframes > 1 or size.x > 640:
			continue
		var reach := 0.54 if leafy else 0.24
		var cast := Transform2D(Vector2(-1 if spr.flip_h else 1, 0), Vector2(-reach*0.89, -reach*0.57), foot)
		draw_set_transform_matrix(cast)
		var opacity := 0.27 if leafy else 0.16
		draw_texture_rect(spr.texture, Rect2(Vector2(-size.x*0.5,-size.y), size), false, Color(0.05,0.075,0.11,opacity))
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _plaza() -> void:
	var center := Vector2(24, 17) * 48
	var dark := Color("262233a8")
	var brass := Color("dab17aaf")
	var rng := RandomNumberGenerator.new()
	rng.seed = 84271
	# Keep the original bronze compass as the plaza's single central motif.
	for side in [-1, 1]:
		for y in range(8, 37):
			var p := Vector2(center.x + side * 206, y * 48)
			if y not in [16, 17, 18, 19]:
				draw_line(p, p + Vector2(0, 46), dark, 7.0)
				draw_line(p, p + Vector2(0, 46), Color("cfac7391"), 2.0)
			for j in range(5):
				var leaf := (p + Vector2(rng.randfn(0, 51), rng.randf_range(0, 48))).round()
				var tip := leaf + Vector2(rng.randi_range(3, 8), rng.randi_range(-3, 3))
				draw_line(leaf + Vector2.DOWN * 2, tip + Vector2.DOWN * 2, dark, 2.0)
				draw_line(leaf, tip, brass if j % 2 else Color("b2673ad6"), 2.5)
