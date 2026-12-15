# 轻量性能探针：只在 --perf-test 时启用，各系统每帧耗时累加，测试脚本逐帧读取后清零
class_name PerfProbe

static var enabled := false
static var frame := {}


static func add(key: String, start_usec: int) -> void:
	if enabled:
		frame[key] = int(frame.get(key, 0)) + (Time.get_ticks_usec() - start_usec)
