# 经脉图：AI 水墨打坐像 + 程序绘制的穴位与经络流光
# 穴位按境界逐个点亮（炼气每层一窍，筑基起全亮并加金色周天环），
# 主修心法决定经络流光颜色与“重数”环。
class_name MeridianView
extends Control

# 穴位坐标（相对 0..1，按打坐像身体比例，自下而上：会阴 → 丹田 → 膻中 → 双肩/双手 → 喉 → 印堂 → 百会）
const POINTS := [
	Vector2(0.50, 0.70), Vector2(0.50, 0.62), Vector2(0.50, 0.54), Vector2(0.50, 0.46),
	Vector2(0.36, 0.44), Vector2(0.64, 0.44), Vector2(0.27, 0.62), Vector2(0.73, 0.62),
	Vector2(0.50, 0.39), Vector2(0.50, 0.30), Vector2(0.50, 0.22), Vector2(0.50, 0.15),
]
const NAMES := ["会阴", "气海", "神阙", "膻中", "肩井", "肩井", "劳宫", "劳宫", "天突", "人中", "印堂", "百会"]
const LINKS := [[0, 1], [1, 2], [2, 3], [3, 8], [8, 9], [9, 10], [10, 11], [3, 4], [3, 5], [4, 6], [5, 7]]

var lit := 0          # 已点亮穴位数
var flow_color := Color(0.55, 0.98, 0.92)
var tier := 0         # 主修心法重数 0..3
var grand := false    # 筑基：周天圆满
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _p(i: int) -> Vector2:
	return POINTS[i] * size


func _draw() -> void:
	var tex := AssetDB.tex("ui/meridian.png")
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.95))
	var c := size * 0.5
	var R := minf(size.x, size.y) * 0.47
	# 心法重数：外圈三段弧
	for k in range(3):
		var a0 := -PI * 0.5 + k * TAU / 3.0 + 0.08
		var col := flow_color if k < tier else Color(0.6, 0.6, 0.6, 0.25)
		col.a = 0.85 if k < tier else 0.25
		draw_arc(c, R, a0, a0 + TAU / 3.0 - 0.16, 32, col, 2.5, true)
	if grand:
		var gc := Color(1.0, 0.86, 0.45, 0.55 + 0.25 * sin(_t * 2.0))
		draw_arc(c, R + 6.0, 0, TAU, 64, gc, 1.5, true)
	# 经络连线：已通的经络有流光
	for l in LINKS:
		var a: int = l[0]
		var b: int = l[1]
		var on := a < lit and b < lit
		var pa := _p(a)
		var pb := _p(b)
		if on:
			var gl := flow_color
			gl.a = 0.30
			draw_line(pa, pb, gl, 5.0, true)
			gl.a = 0.95
			draw_line(pa, pb, gl, 1.6, true)
			# 流动光点
			var u := fmod(_t * 0.8 + float(a) * 0.37, 1.0)
			draw_circle(pa.lerp(pb, u), 2.2, Color(1, 1, 1, 0.9))
		else:
			draw_line(pa, pb, Color(0.75, 0.75, 0.75, 0.18), 1.0, true)
	# 穴位
	for i in range(POINTS.size()):
		var p := _p(i)
		if i < lit:
			var pulse := 0.5 + 0.5 * sin(_t * 3.0 + i)
			var g := flow_color
			g.a = 0.20 + 0.15 * pulse
			draw_circle(p, 9.0 + pulse * 2.0, g)
			draw_circle(p, 4.2, flow_color.lightened(0.4))
			draw_circle(p, 2.0, Color.WHITE)
		else:
			draw_circle(p, 3.6, Color(0.05, 0.05, 0.06, 0.7))
			draw_arc(p, 3.6, 0, TAU, 12, Color(0.8, 0.8, 0.8, 0.45), 1.0, true)
