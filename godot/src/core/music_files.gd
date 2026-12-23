extends Node
## The score's files (assets/music/score) when the game comes without them.
## The web build leaves those 50 MB out of its download (exclude_filter in
## export_presets.cfg) and the workflows put them beside index.html in music/:
## this fetches them once the game runs, one at a time in the background, what
## score.gd wants now first. A piece that isn't here yet starts when it is; one
## that can't be fetched is tried again later. Everywhere else the files are in
## the game and none of this does anything.

const DIR := "res://assets/music/score/"
const RETRY := [3.0, 10.0, 30.0, 60.0]      # s until a failed file is tried again, longer each time

var away := false              # the files are not in the game
var base := ""                 # where they are instead
var queue: Array = []          # names still to fetch, the next first
var now := ""                  # the one on its way
var bytes := {}                # name -> what came, until it is first played
var streams := {}              # name -> AudioStreamOggVorbis
var fails := 0
var wait := 0.0
var http: HTTPRequest

## all: every file, in the order they are worth having.
func start(all: Array):
	away = OS.has_feature("web") and not ResourceLoader.exists(DIR + "%s.ogg" % all[0])
	if not away:
		return
	base = str(JavaScriptBridge.eval("new URL('music/', document.baseURI).href"))
	queue = all.duplicate()
	process_mode = Node.PROCESS_MODE_ALWAYS
	http = HTTPRequest.new()
	http.timeout = 60.0
	http.request_completed.connect(_done)
	add_child(http)

func _process(dt: float):
	if http == null or now != "" or queue.is_empty():
		return
	wait -= dt
	if wait > 0.0:
		return
	now = str(queue.pop_front())
	if http.request(base + now + ".ogg") != OK:
		_failed()

func _done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.slice(0, 4).get_string_from_ascii() != "OggS":
		_failed()
		return
	arrived(now, body)
	now = ""
	fails = 0
	wait = 0.0

func _failed():
	fails += 1
	if fails == 1:
		push_warning("music: %s has not come, trying again later" % now)
	queue.append(now)
	now = ""
	wait = RETRY[mini(fails, RETRY.size()) - 1]

func arrived(n: String, body: PackedByteArray):
	bytes[n] = body
	queue.erase(n)

## Are these all here? If not they go to the front of the queue.
func ready(names: Array) -> bool:
	if not away:
		return true
	var ok := true
	for i in range(names.size() - 1, -1, -1):
		var n := str(names[i])
		if bytes.has(n) or streams.has(n):
			continue
		ok = false
		if n != now and queue.find(n) != 0:
			queue.erase(n)
			queue.push_front(n)
	return ok

## A file's stream (null if it isn't here).
func stream(n: String) -> AudioStream:
	if not away:
		return load(DIR + n + ".ogg")
	if not streams.has(n) and bytes.has(n):
		streams[n] = AudioStreamOggVorbis.load_from_buffer(bytes[n])
		bytes.erase(n)
	return streams.get(n)
