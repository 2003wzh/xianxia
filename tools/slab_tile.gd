# 程序生成「错缝石板」地砖，四边绝对无缝、石板对齐 48 格：
#   godot -s tools/slab_tile.gd -- out.png 尺寸 行高 板宽 石色hex 缝色hex [色差=0.06] [种子=1] [苔藓=0.25]
# 例：外门青石板  slab_tile.gd -- assets/tiles/sect_outer.png 384 48 96 7d8a92 3b4148
# 每块石板：随机明暗 + 可平铺噪声纹理 + 左上 1px 高光 / 右下 1px 暗边 + 少量裂纹；缝里点缀苔藓。
extends SceneTree


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out_p := String(a[0])
	var n := int(a[1])
	var rh := int(a[2])
	var sw := int(a[3])
	var base := Color.html(String(a[4]))
	var joint := Color.html(String(a[5]))
	var vari := float(a[6]) if a.size() > 6 else 0.06
	var seed_v := int(a[7]) if a.size() > 7 else 1
	var moss := float(a[8]) if a.size() > 8 else 0.25
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var tex := noise.get_seamless_image(n, n)
	tex.convert(Image.FORMAT_RGBA8)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(joint)
	var rows := n / rh
	var moss_c := Color(0.36, 0.45, 0.30)
	for r in range(rows):
		var off := (sw / 2) if r % 2 == 1 else 0
		var cols := n / sw
		for c in range(cols):
			var x0 := c * sw + off
			var y0 := r * rh
			var tone := rng.randf_range(-vari, vari)
			var hue_shift := rng.randf_range(-0.01, 0.01)
			for yy in range(1, rh - 1):
				for xx in range(1, sw - 1):
					var px := (x0 + xx) % n
					var py := y0 + yy
					var nz := tex.get_pixel(px, py).r - 0.5
					var col := base
					var v := tone + nz * 0.14
					col = base.lightened(v) if v > 0.0 else base.darkened(-v)
					col.h = fposmod(col.h + hue_shift, 1.0)
					if xx == 1 or yy == 1:
						col = col.lightened(0.10)
					elif xx == sw - 2 or yy == rh - 2:
						col = col.darkened(0.12)
					img.set_pixel(px, py, col)
			# 裂纹：一条短折线
			if rng.randf() < 0.35:
				var cx := rng.randi_range(8, sw - 10)
				var cy := rng.randi_range(6, rh - 8)
				for k in range(rng.randi_range(5, 11)):
					img.set_pixel((x0 + cx) % n, y0 + cy, base.darkened(0.28))
					cx = clampi(cx + 1, 2, sw - 3)
					cy = clampi(cy + rng.randi_range(-1, 1), 2, rh - 3)
	# 缝里点苔藓
	for y in range(n):
		for x in range(n):
			if img.get_pixel(x, y).is_equal_approx(joint) and rng.randf() < moss * 0.12:
				img.set_pixel(x, y, moss_c.darkened(rng.randf_range(0.0, 0.25)))
	# 色阶吸附
	for y in range(n):
		for x in range(n):
			var cc := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(snappedf(cc.r, 1.0 / 32.0), snappedf(cc.g, 1.0 / 32.0), snappedf(cc.b, 1.0 / 32.0), 1.0))
	img.save_png(out_p if out_p.is_absolute_path() else ProjectSettings.globalize_path("res://" + out_p))
	print("slab tile ", out_p, " ", img.get_size())
	quit()
