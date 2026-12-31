extends RefCounted
## Browser build: gets your save into the browser's database and tells you when
## it isn't there. The page's side (window.bbPage in web/shell.html) lets only
## the newest tab write and watches what arrives. Here:
##   _gone()     the page is hidden or closed (another tab, the phone's home
##               screen, the tab's cross). It gets no more frames, so neither
##               the next autosave nor Godot's own copy of user:// would come:
##               save as usual and hand the bytes over straight away
##   keep()      after every save: did the engine's copy of the file arrive? If
##               not hand it over ourselves, and if that fails too, say so
##   copies()    your save as a file, and loading one (save.gd look, put_in)

const WAIT := 4.0            # seconds the engine's copy may take, then our own
const AGAIN := 300.0         # say so again after this long
const LOST := "Your browser isn't storing your game. Free up some space on this device, and save a copy: Settings, Game, Copy of your save"

var g
var page                     # window.bbPage; null in a page that isn't ours
var cbs := []                # kept: JavaScript holds only references
var waits: Array = []        # files on their way: {path, at (ms), left (s), tried, done}
var lost := false            # the last save did not get into the browser
var said := 0.0              # seconds until you may be told again

func _init(game):
	g = game
	page = JavaScriptBridge.get_interface("bbPage")
	if page == null:
		return
	for c in [["cb", _gone], ["leave", _leave], ["got", _got]]:
		var f = JavaScriptBridge.create_callback(c[1])
		cbs.append(f)
		page[c[0]] = f
	g.get_tree().process_frame.connect(tick)
	if not OS.is_userfs_persistent():
		# the engine could not read the saves. It would still write later, and
		# put the new game it sees over the one that is there
		_font()
		page.seal()

## Also called by the page when the browser takes the graphics away, or when
## another tab takes over. page.saved: a game was being played; page.last: did
## the save arrive?
func _gone(_args):
	page.saved = false
	if g.S.is_empty() or g.title_up() or not g.save_now():
		return
	page.saved = true
	_put(g.saver.here())

func _put(path: String):
	page.put(ProjectSettings.globalize_path(path), Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(path)))

## Another tab has the saves now: this one stops, and may not write any more.
func _leave(_args):
	_font()
	g.saver.drop()
	g.resetting = true         # no more saving
	waits.clear()
	AudioServer.set_bus_mute(0, true)
	g.get_tree().paused = true
	g.set_process(false)

## Watch a file just written until it is in the browser. done(ok) is optional.
func keep(path: String, done := Callable()):
	if page == null:
		if done.is_valid():
			done.call(true)
		return
	for w in waits:
		if w.path == path and not done.is_valid() and not w.done.is_valid():
			w.at = _now()      # the save after this one took its place
			return
	waits.append({"path": path, "at": _now(), "left": WAIT, "tried": false, "done": done})

func _now() -> float:
	return floorf(Time.get_unix_time_from_system() * 1000.0)

func tick():
	var dt: float = minf(g.get_process_delta_time(), 0.1)
	said -= dt
	for w in waits.duplicate():
		w.left -= dt
		if page.isKept(ProjectSettings.globalize_path(w.path), w.at):
			_over(w, true)
		elif w.left <= 0.0 and not w.tried:
			w.tried = true
			w.left = WAIT + 4.0
			_put(w.path)
		elif w.left <= 0.0:
			_over(w, false)

func _over(w: Dictionary, good: bool):
	waits.erase(w)
	if w.path == g.saver.here():
		lost = not good
		if good:
			said = 0.0
		elif said <= 0.0 and not w.done.is_valid():
			said = AGAIN
			g.notify(LOST, Color("#ff6b4a"))
	if w.done.is_valid():
		w.done.call(good)

# --------------------------------------------------------- your save as a file

## The game's own lettering for the page's sheets.
func _font():
	var f := load("res://assets/fonts/Rajdhani-SemiBold.ttf") as FontFile
	if f != null and not f.data.is_empty():
		JavaScriptBridge.eval("if(!window.bbFont){window.bbFont=new FontFace('bbGame','url(data:font/ttf;base64,%s)');bbFont.load().then(function(f){document.fonts.add(f)},function(){})}" % Marshalls.raw_to_base64(f.data), true)

func copies():
	if page == null:
		return
	_font()
	if not g.title_up():
		g.save_now()
	var path: String = g.saver.here()
	var bytes := FileAccess.get_file_as_bytes(path)
	var d := Time.get_datetime_dict_from_system()
	var was: String = g.saver.newest_fresh()
	page.copies("interstellar-contractor-%04d%02d%02d-%02d%02d.save" % [d.year, d.month, d.day, d.hour, d.minute],
		g.saver.about(g.saver.read(path)), Marshalls.raw_to_base64(bytes), g.saver.about(g.saver.read(was)) if was != "" else "")

## A file was picked (its bytes), or the game before this one (null).
func _got(args):
	var from: String = g.saver.newest_fresh()
	if args[0] != null:
		from = "user://picked.save"
		var f := FileAccess.open(from, FileAccess.WRITE)
		if f != null:
			f.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(args[0]))
			f.close()
	g.ui.w_menus.confirm_load.call_deferred(from)

## Play the save in `from` instead of the game you have now, which is backed up
## first. The page starts over once both files have arrived; until then nothing
## is lost, and bad() is called if they don't.
func load_copy(from: String, bad: Callable):
	if not g.title_up():
		g.save_now()
	g.saver.drop()
	g.resetting = true         # nothing may write over the new file
	var path: String = g.saver.here()
	var mine: String = g.saver.put_in(from, path)
	if mine == "-":
		g.resetting = false
		bad.call()
		return
	var files: Array = [path] if mine == "" else [path, mine]
	var came: Array = []
	var go := func(ok: bool):
		came.append(ok)
		if came.size() < files.size():
			return
		if not false in came:
			JavaScriptBridge.eval("location.reload()", true)
			return
		if mine != "":
			g.saver.copy_file(mine, path)
		g.resetting = false
		bad.call()
	for f in files:
		keep(f, go)
