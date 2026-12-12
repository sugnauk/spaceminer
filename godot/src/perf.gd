extends Node
## Frame-time profiler for finding hitches. Developer tool, off in play.
##   -- --profile out.json            record startup phases and every frame
##   -- --profile out.json --perf-run also drive a fixed scenario (fly, mine,
##                                     open every window, orbital zoom, travel)
## The report lists startup phases, frame-time percentiles and every frame
## slower than SPIKE_MS with the events that happened just before it.

const SPIKE_MS := 50.0

var g
var path := ""
var started := false
var t_last := 0             # usec of the previous mark / frame
var phases: Array = []      # [label, ms]
var frames := PackedFloat32Array()
var spikes: Array = []
var pending: Array = []     # events since the previous frame
var section := "boot"       # current scenario step, for grouping
var sections := {}          # section -> PackedFloat32Array of frame ms
var cpu := PackedFloat32Array()   # script process time per frame (ms)
var zones := {}             # label -> total usec, for zone()
var fz := {}                # this frame's zones

## Adds the time since t0 (usec) to a named zone; returns now so calls chain:
##   var t := Time.get_ticks_usec(); work(); t = perf.zone("work", t)
func zone(label: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	zones[label] = zones.get(label, 0) + (now - t0)
	fz[label] = fz.get(label, 0) + (now - t0)
	return now

func _init(game, p: String):
	g = game
	path = p
	name = "Perf"
	process_priority = 1000      # run after everything else in the frame
	t_last = Time.get_ticks_usec()

## Startup phase finished: records the time since the previous mark.
func mark(label: String):
	var now := Time.get_ticks_usec()
	phases.append([label, (now - t_last) / 1000.0])
	t_last = now

## Something happened this frame (a window opened, a sprite loaded...).
func note(tag: String):
	if pending.size() < 24:
		pending.append(tag)

func _ready():
	mark("_ready until profiler attached")
	phases.append(["engine boot before main scene", float(Time.get_ticks_msec()) - _sum_phases()])
	if "--perf-run" in OS.get_cmdline_user_args():
		_run.call_deferred()
	elif "--perf-exchange" in OS.get_cmdline_user_args():
		_run_exchange.call_deferred()

func _sum_phases() -> float:
	var s := 0.0
	for p in phases:
		s += float(p[1])
	return s

func _process(_dt: float):
	var now := Time.get_ticks_usec()
	if not started:
		# first frame: the rest of startup (first draw, shader compile)
		started = true
		phases.append(["first frame", (now - t_last) / 1000.0])
		t_last = now
		pending.clear()
		fz.clear()
		return
	var ms := (now - t_last) / 1000.0
	t_last = now
	frames.append(ms)
	cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if not sections.has(section):
		sections[section] = PackedFloat32Array()
	sections[section].append(ms)
	if ms > SPIKE_MS:
		spikes.append({"ms": snappedf(ms, 0.1), "process_ms": snappedf(cpu[cpu.size() - 1], 0.1), "section": section, "events": pending.duplicate(), "top": _top(fz)})
	pending.clear()
	fz.clear()

static func _top(z: Dictionary) -> Array:
	var ks := z.keys()
	ks.sort_custom(func(a, b): return z[a] > z[b])
	var out: Array = []
	for k in ks.slice(0, 4):
		out.append([k, snappedf(z[k] / 1000.0, 0.1)])
	return out

static func stats(a: PackedFloat32Array) -> Dictionary:
	if a.is_empty():
		return {}
	var s := a.duplicate()
	s.sort()
	var total := 0.0
	var over := [0, 0, 0]
	for v in s:
		total += v
		if v > 33.4: over[0] += 1
		if v > 50.0: over[1] += 1
		if v > 100.0: over[2] += 1
	var pick := func(q: float) -> float: return snappedf(s[mini(s.size() - 1, int(q * s.size()))], 0.1)
	return {"frames": s.size(), "avg": snappedf(total / s.size(), 0.1), "p50": pick.call(0.5), "p95": pick.call(0.95),
		"p99": pick.call(0.99), "max": snappedf(s[s.size() - 1], 0.1), "over33": over[0], "over50": over[1], "over100": over[2]}

func report() -> Dictionary:
	var sec := {}
	for k in sections:
		sec[k] = stats(sections[k])
	var ph: Array = []
	for p in phases:
		ph.append([p[0], snappedf(float(p[1]), 0.1)])
	return {"version": g.version_label() if g else "", "startup": ph, "startup_ms": snappedf(_sum_phases(), 0.1),
		"zones_ms_per_frame": _zones(), "frames": stats(frames), "process": stats(cpu), "sections": sec, "spikes": spikes,
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)}

func _zones() -> Dictionary:
	var out := {}
	var n := maxi(1, frames.size())
	var keys := zones.keys()
	keys.sort_custom(func(a, b): return zones[a] > zones[b])
	for k in keys:
		out[k] = snappedf(zones[k] / 1000.0 / n, 0.01)
	return out

func save():
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report(), "  "))
		print("profile: ", path)
	if OS.has_feature("web"):
		print("PERF_REPORT " + JSON.stringify(report()))

func _wait(secs: float):
	await get_tree().create_timer(secs, true, false, true).timeout

func _step(name_: String):
	section = name_
	note("step:" + name_)

## Dock at the exchange, walk the concourse and both floors, leave.
func _run_exchange():
	_step("settle")
	await _wait(2.5)
	_step("dock")
	note("dock")
	g.exchange.dock()
	var sc = g.get("scenes")
	await _wait(0.2)
	while sc != null and sc.busy():
		await get_tree().process_frame
	_step("walk")
	for a in ["move_right", "move_up", "move_left", "move_down"]:
		Input.action_press(a)
		await _wait(2.0)
		Input.action_release(a)
	_step("stand")
	await _wait(2.0)
	_step("leave")
	if sc != null:
		sc.exit()
		while sc.busy():
			await get_tree().process_frame
	await _wait(1.0)
	_step("done")
	save()
	get_tree().quit()

## Travel the way the player does: through the jump sequence when there is one.
func _go(pi: int):
	note("travel:" + str(pi))
	var sc = g.get("scenes")
	if sc != null and sc.has_method("jump"):
		sc.jump(pi)
		while sc.busy():
			await get_tree().process_frame
	else:
		g.travel(pi)

## Fixed scenario so before/after runs are comparable.
func _run():
	_step("settle")
	await _wait(3.0)
	_step("fly")
	Input.action_press("move_right")
	Input.action_press("boost")
	await _wait(3.0)
	Input.action_release("boost")
	Input.action_release("move_right")
	_step("mine")
	Input.action_press("mine")
	await _wait(4.0)
	Input.action_release("mine")
	for t in g.ui.TABS:
		_step("window:" + str(t[0]))
		g.ui.open(t[0])
		await _wait(0.8)
		g.ui.close()
		await _wait(0.3)
	_step("zoom_out")
	g.zoom_target = 0.08
	await _wait(3.0)
	_step("zoom_in")
	g.zoom_target = 0.85
	await _wait(3.0)
	_step("travel")
	g.S.unlocked = maxi(int(g.S.unlocked), 3)
	for k in g.S.get("permits", {}).keys():
		g.S.permits[k] = true
	if g.S.has("permits"):
		g.S.permits[str(g.db.system_of(1))] = true
	await _go(1)
	await _wait(2.0)
	_step("travel_back")
	await _go(0)
	await _wait(2.0)
	_step("done")
	save()
	get_tree().quit()
