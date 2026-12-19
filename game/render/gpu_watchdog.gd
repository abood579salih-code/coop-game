class_name GpuWatchdog
extends Node
## Created by the Gfx autoload (never in headless runs). Once a second it samples the renderer, appends a CSV line to
## user://perf_log.csv (capped to LOG_MAX_BYTES, oldest lines dropped) and prints a summary every 10 s.
## Auto-protection: when FPS stays under LOW_FPS for LOW_FPS_SECONDS in a row, or video memory passes VRAM_LIMIT_BYTES,
## it asks Gfx to step the quality down one notch (never below low, never saved to settings.cfg).

const LOG_PATH: String = "user://perf_log.csv"
const LOG_MAX_BYTES: int = 2 * 1024 * 1024
const LOW_FPS: float = 25.0
const LOW_FPS_SECONDS: int = 8
const VRAM_LIMIT_BYTES: int = 8 * 1024 * 1024 * 1024
const STEP_COOLDOWN_SECONDS: int = 10
## No low-FPS trigger while the game is still starting / loading a level for the first time.
const STARTUP_GRACE_SECONDS: int = 15
const PRINT_EVERY: int = 10
const TRIM_CHECK_EVERY: int = 60
const HEADER: String = "time,fps,video_mem_mb,texture_mem_mb,buffer_mem_mb,draw_calls,objects,nodes,orphan_nodes,preset,scaling,scale,adapter,players"

var _accum: float = 0.0
var _uptime: int = 0
var _low_secs: int = 0
var _cooldown: int = 0
var _since_trim: int = 0


## Pure decision step, called once per second. `st` carries {low_secs, cooldown}; returns the new state plus `lower` (true = step down now).
## `can_lower` is false once Gfx has nothing left to give up.
static func decide(st: Dictionary, fps: float, vram_bytes: int, uptime: int, can_lower: bool) -> Dictionary:
	var low: int = int(st.get("low_secs", 0))
	var cool: int = maxi(int(st.get("cooldown", 0)) - 1, 0)
	if fps < LOW_FPS and uptime >= STARTUP_GRACE_SECONDS:
		low += 1
	else:
		low = 0
	var trigger: bool = low >= LOW_FPS_SECONDS or vram_bytes > VRAM_LIMIT_BYTES
	var lower: bool = trigger and cool <= 0 and can_lower
	if lower:
		cool = STEP_COOLDOWN_SECONDS
		low = 0
	return {"low_secs": low, "cooldown": cool, "lower": lower}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not FileAccess.file_exists(LOG_PATH):
		var f: FileAccess = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if f != null:
			f.store_line(HEADER)
			f.close()
	print("[perf] GpuWatchdog on, log: %s adapter: %s" % [ProjectSettings.globalize_path(LOG_PATH), RenderingServer.get_video_adapter_name()])


func _process(delta: float) -> void:
	_accum += delta
	if _accum < 1.0:
		return
	_accum -= 1.0
	_uptime += 1
	var s: Dictionary = sample()
	_write_line(s)
	if _uptime % PRINT_EVERY == 0:
		print("[perf] fps=%d vram=%dMB tex=%dMB draws=%d nodes=%d orphans=%d preset=%s scale=%.2f players=%d" % [
			int(s["fps"]), int(s["vram"]) >> 20, int(s["tex"]) >> 20, int(s["draws"]), int(s["nodes"]), int(s["orphans"]),
			String(s["preset"]), float(s["scale"]), int(s["players"])])
	var gfx: Node = get_parent()
	var can: bool = gfx != null and gfx.has_method("can_auto_lower") and bool(gfx.call("can_auto_lower"))
	var r: Dictionary = decide({"low_secs": _low_secs, "cooldown": _cooldown}, float(s["fps"]), int(s["vram"]), _uptime, can)
	_low_secs = int(r["low_secs"])
	_cooldown = int(r["cooldown"])
	if bool(r["lower"]):
		var name: String = String(gfx.call("auto_lower"))
		if name != "":
			var why: String = "VRAM %d MB" % (int(s["vram"]) >> 20) if int(s["vram"]) > VRAM_LIMIT_BYTES else "FPS %d" % int(s["fps"])
			print("[perf] Graphics lowered to %s to keep the game smooth (%s)" % [name, why])
			_toast("Graphics lowered to %s to keep the game smooth" % name.capitalize())


func sample() -> Dictionary:
	var gfx: Node = get_parent()
	var net: Node = get_tree().root.get_node_or_null("Net")
	return {
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"vram": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"tex": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"buf": int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"preset": str(gfx.get("preset")) if gfx != null else "",
		"mode": int(get_tree().root.scaling_3d_mode),
		"scale": get_tree().root.scaling_3d_scale,
		"players": (net.get("players") as Dictionary).size() if net != null and net.get("players") is Dictionary else 1,
	}


func _write_line(s: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	var mode_name: String = ["bilinear", "fsr1", "fsr2"][clampi(int(s["mode"]), 0, 2)]
	var adapter: String = RenderingServer.get_video_adapter_name().replace(",", " ")
	f.store_line("%s,%.0f,%d,%d,%d,%d,%d,%d,%d,%s,%s,%.2f,%s,%d" % [
		Time.get_datetime_string_from_system(), float(s["fps"]), int(s["vram"]) >> 20, int(s["tex"]) >> 20, int(s["buf"]) >> 20,
		int(s["draws"]), int(s["objects"]), int(s["nodes"]), int(s["orphans"]), String(s["preset"]), mode_name, float(s["scale"]),
		adapter, int(s["players"])])
	f.close()
	_since_trim += 1
	if _since_trim >= TRIM_CHECK_EVERY:
		_since_trim = 0
		_trim()


## Keeps the newest half of the file (and the header) once it passes LOG_MAX_BYTES.
func _trim() -> void:
	var f: FileAccess = FileAccess.open(LOG_PATH, FileAccess.READ)
	if f == null or f.get_length() <= LOG_MAX_BYTES:
		return
	var total: int = f.get_length()
	f.seek(total - LOG_MAX_BYTES / 2)
	f.get_line()  # drop the partial line
	var tail: String = f.get_buffer(total - f.get_position()).get_string_from_utf8()
	f.close()
	var w: FileAccess = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if w != null:
		w.store_line(HEADER)
		w.store_string(tail)
		w.close()


func _toast(text: String) -> void:
	var scene: Node = get_tree().current_scene
	var layer: Node = scene.get_node_or_null("Controls") if scene != null else null
	if layer is ControlsLayer and (layer as ControlsLayer).prompts != null:
		(layer as ControlsLayer).prompts.toast(text, true)
