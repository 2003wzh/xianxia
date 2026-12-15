extends RefCounted

# 黑风林地面纹饰。每个像素占 2×2 世界单位，烘焙后只保留静态精灵。
const TILE := 48
const SHALE := Color("566764")
const LIGHT := Color("94a18c")
const INK := Color("293c3c")
const BRONZE := Color("ae8854")
const GOLD := Color("dfbf7b")
const JADE := Color("519583")
const TRIGRAMS := [7, 6, 2, 4, 0, 1, 5, 3] # 先天八卦，自南（图上）顺时针


static func decorate(stage: Node2D) -> void:
	var ground := stage.get("ground_layer") as Node2D
	var grid: Array = stage.get("_grid")
	_place(ground, _disc(true), Vector2(28.5, 21.0) * TILE)
	var pedestal := _disc(false)
	var spots: Array = stage.get("_interactables")
	for spot: Dictionary in spots:
		if spot.get("kind") == "extract_array":
			var pos: Vector2 = spot["pos"]
			var base := _place(ground, pedestal, pos)
			for child in ground.get_children():
				if child == base or child.is_queued_for_deletion():
					continue
				if child is Node2D and child.position == pos:
					ground.move_child(base, child.get_index())
					break

	# 溪流会偏移，每行各取一次实际石格范围，保持与原浅滩的碰撞边沿一致。
	for y in [14, 15, 16, 29, 30, 31]:
		var row: Array = grid[y]
		var start := row.find("stone", 37)
		if start < 0:
			continue
		var end := start + 1
		while end < row.size() and row[end] == "stone":
			end += 1
		var center := Vector2((start + end) * 0.5, y + 0.5) * TILE
		_place(ground, _ford((end - start) * (TILE >> 1), y, start, grid), center)


static func _place(ground: Node2D, texture: Texture2D, pos: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2, 2)
	sprite.position = pos
	ground.add_child(sprite)
	return sprite


static func _disc(altar: bool) -> ImageTexture:
	var center := Vector2i(84, 62) if altar else Vector2i(40, 28)
	var image := Image.create(center.x * 2, center.y * 2, false, Image.FORMAT_RGBA8)
	var radius := 74.0 if altar else 34.0
	var aspect := 0.69 if altar else 0.62
	var depth := 4.0 if altar else 2.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 2931 if altar else 474
	for y in range(-center.y, center.y):
		for x in range(-center.x, center.x):
			var p := Vector2(x + 0.5, (y + 0.5) / aspect)
			var r := p.length()
			var angle := p.angle() + TAU
			var block := angle * (24.0 if altar else 12.0) / TAU + 0.5
			var joint := absf(block - roundf(block))
			var chips := 0.0
			if joint > 0.39 or (angle > 6.7 and angle < 6.9) or (angle > 3.56 and angle < 3.73):
				chips = rng.randf_range(0.3, 2.1)
			var color: Color
			if r > radius - chips:
				var foot := Vector2(p.x, (y + 0.5 - depth) / aspect).length()
				if foot > radius + 3.0:
					continue
				if foot > radius - chips:
					color = Color(0.055, 0.115, 0.10, 0.42 if foot < radius + 1.3 else 0.19)
				else:
					color = INK if foot > radius - 1.4 or joint > 0.47 else Color("435451")
			else:
				var relief := (-p.x * 0.48 - p.y * 0.76) / radius
				if r > radius - (11.0 if altar else 6.0):
					color = SHALE.lerp(LIGHT, 0.38 + 0.18 * sin(roundf(block) * 4.1) + relief * 0.16)
					if joint > 0.463 or r > radius - chips - 0.85:
						color = INK
					elif r > radius - chips - 2.3 or joint > 0.427:
						color = color.lerp(LIGHT, 0.70 + relief * 0.30)
					elif r < radius - (9.5 if altar else 4.5):
						color = color.lerp(INK, 0.45)
				elif altar:
					color = _compass(p, r, angle)
				else:
					# 半径 26 和 18 的暗槽承托原有的两圈动态光纹。
					var petal := absf(sin(angle * 4.0))
					color = Color("405959") if petal * r < (16.0 - r) * 1.3 else SHALE
					if absf(r - 26.0) < 1.5 or absf(r - 18.0) < 1.4:
						color = INK
					elif absf(r - 22.0) + petal * 5.1 < 2.9:
						color = JADE if r > 22.0 else Color("8ec2a1")
					elif r < 3.6 or absf(r - 23.8) < 0.65:
						color = BRONZE
				var grain := rng.randf()
				var vein := sin(p.x * 0.19 + p.y * 0.35 + sin(p.x * 0.48))
				color = color.lerp(LIGHT if vein > 0 else INK, floorf(absf(vein) * 3.0) * 0.041)
				if grain < 0.088:
					color = color.lerp(INK if grain < 0.051 else LIGHT, 0.32)
			image.set_pixelv(center + Vector2i(x, y), color)

	if altar:
		_crack(image, center, [-63, -28, -56, -27, -53, -23, -46, -23, -37, -17, -30, -18, -28, -15])
		_crack(image, center, [-46, -23, -43, -29, -39, -30])
		_crack(image, center, [65, 23, 60, 22, 57, 18, 50, 17, 48, 14, 40, 14, 37, 11])
		_crack(image, center, [50, 17, 47, 21, 42, 22, 40, 26])
		_crack(image, center, [-24, 47, -20, 43, -21, 39, -14, 34, -16, 31, -11, 27])
		_crack(image, center, [21, -49, 20, -44, 16, -41, 17, -39, 10, -37])
		_crack(image, center, [-72, 8, -66, 6, -62, 7, -55, 4])
	else:
		_crack(image, center, [-31, 7, -25, 6, -24, 3, -19, 2])
		_crack(image, center, [14, -18, 12, -15, 14, -12, 10, -10])
	for i in range(23 if altar else 8):
		var a := rng.randf_range(-PI, PI)
		var edge := Vector2(cos(a), sin(a) * aspect) * (radius - rng.randf_range(0.0, 4.0))
		_moss(image, center + Vector2i(edge), rng)
	return ImageTexture.create_from_image(image)


static func _compass(p: Vector2, r: float, angle: float) -> Color:
	var sector := roundi(angle * 8.0 / TAU)
	var offset := angle - sector * TAU / 8.0
	var side := absf(sin(offset)) * r
	var along := cos(offset) * r
	var metal := BRONZE if p.x + p.y > 0 else Color("c4a363")
	# 两段缺失的铜箍和剩下的铜绿
	if r >= 59.0:
		if (angle > 3.53 and angle < 3.76) or (angle > 6.63 and angle < 6.79):
			return SHALE
		if r < 60.1 or r > 62.1:
			return INK
		return JADE if sin(angle * 12.0) > 0.79 else metal
	if r > 44.0:
		if side > 18.5 and absf(r - 51.5) + (r * 0.383 - side) * 1.7 < 3.6:
			return JADE if r < 52.0 else Color("96bca1")
		if side < 9.6 and along >= 46.0 and along < 58.0:
			var band := floori((along - 46.0) / 4.0)
			var lines: int = TRIGRAMS[(sector + 2) % 8]
			if (lines & (1 << band)) != 0 or side > 1.75:
				var step := fmod(along - 46.0, 4.0)
				if step < 2.1:
					return metal
				if step < 3.1:
					return INK
		return Color("455856")
	if r > 41.0 or absf(r - 21.5) < 1.65:
		return metal if r > 42.5 or (r > 21.5 and r < 23.0) else INK
	if r >= 23.0:
		var tip := 40.0 if sector % 2 == 0 else 35.0
		var edge := side * 2.5 + along - tip
		if edge < -1.5:
			return JADE if offset > 0 else Color("85b79d")
		if edge < 0.5:
			return BRONZE
		if edge < 2.3 or absf(r - 27.0) < 1.2:
			return INK
		return Color("4c6964")
	# 太极鱼眼嵌金，鱼身由两块玉拼合。
	var eye := Vector2(p.x, absf(p.y) - 10.0).length()
	if eye < 2.8:
		return GOLD
	var yang := p.y < 0 if eye < 10.0 else p.x > 0
	return Color("94ad91") if yang else Color("304d4b")


static func _crack(image: Image, origin: Vector2i, points: Array[int]) -> void:
	for i in range(2, points.size(), 2):
		var a := Vector2(points[i - 2], points[i - 1])
		var b := Vector2(points[i], points[i + 1])
		var steps := ceili(a.distance_to(b))
		for j in range(steps):
			var v := origin + Vector2i(a.lerp(b, float(j) / steps).round())
			image.set_pixelv(v + Vector2i.DOWN, LIGHT.lerp(SHALE, 0.36))
			image.set_pixelv(v, INK)


static func _moss(image: Image, pos: Vector2i, rng: RandomNumberGenerator) -> void:
	for i in range(12):
		var p := pos + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-1, 1))
		image.fill_rect(Rect2i(p, Vector2i(2, 2)), Color("405644"))
		image.set_pixelv(p, Color("849252") if i % 4 == 0 else Color("617749"))


static func _ford(width: int, y: int, start: int, grid: Array) -> ImageTexture:
	var image := Image.create(width, TILE >> 1, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1049 + y
	image.fill(INK)
	for lane in range(2):
		var x := 0
		while x < width:
			var w := rng.randi_range(18, 28)
			if x == 0 and (lane + y) % 2 == 1:
				w = 12
			if width - x - w < 12:
				w = width - x
			var stone := SHALE.lerp(LIGHT, rng.randf_range(0.22, 0.75))
			var bank: Array = grid[y - 1 if lane == 0 else y + 1]
			var column := start + floori((x + w * 0.5) * 2.0 / TILE)
			var wet: bool = bank[column] == "water"
			var top := 12 * lane
			for u in range(w):
				var bevel := maxi(0, 3 - mini(u, w - 1 - u))
				var chip := 1 if rng.randf() < 0.09 else 0
				var low := 9 - bevel
				for v in range(bevel + chip, 12 - bevel):
					var color := stone
					if v >= low:
						color = Color("3a5655") if v < low + 2 else INK
					elif v == bevel + chip or u == 0:
						color = stone.lerp(Color("c1c4a0"), 0.58)
					elif u == w - 1:
						color = INK
					elif rng.randf() < 0.09:
						color = stone.lerp(INK if v > 4 else LIGHT, 0.29)
					if wet and (v < 3 if lane == 0 else v > 6):
						color = color.lerp(Color("367078"), 0.4)
					image.set_pixel(x + u, top + v, color)
			var mid := Vector2i(x + (w >> 1), top)
			if rng.randf() < 0.52:
				_crack(image, mid, [-3, 0, -1, 2, -2, 4, 2, 5, 3, 7])
			if wet:
				image.fill_rect(Rect2i(mid.x - 4, top + (1 if lane == 0 else 10), 6, 1), Color("87b6ab"))
			elif rng.randf() < 0.54:
				_moss(image, mid + Vector2i(-1, 7), rng)
			x += w
	return ImageTexture.create_from_image(image)
