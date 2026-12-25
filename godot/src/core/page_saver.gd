extends RefCounted
## Browser build: saves when the page is hidden or closed (another tab, the
## phone's home screen, the tab's cross). A hidden page gets no more frames, so
## neither the next autosave nor Godot's own copy of user:// into the browser's
## database (made between frames) would come. The save is written as usual, then
## its bytes are handed to that database straight away.

## The database is opened ahead of time: a page being closed has no time to
## wait for it. The records are laid out as Emscripten's IDBFS keeps them (mode
## 33206 is a file, 16895 a folder). The folders go in too: a file whose folder
## is missing there would stop the whole of user:// from loading.
const JS := """
if (!window.bbPage) {          // once a page: the game can start over in it
window.bbPage = {db: null, hidden: false, cb: null};
try {
	var req = indexedDB.open('/userfs');
	req.onsuccess = function() { bbPage.db = req.result; bbPage.db.onversionchange = function() { bbPage.db.close(); bbPage.db = null; }; };
} catch (e) {}
bbPage.put = function(key, b64) {
	if (!bbPage.db) return false;
	try {
		var s = atob(b64), a = new Uint8Array(s.length);
		for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);
		var tx = bbPage.db.transaction('FILE_DATA', 'readwrite');
		var st = tx.objectStore('FILE_DATA'), now = new Date();
		for (var j = key.indexOf('/', 1); (j = key.indexOf('/', j + 1)) > 0;) st.put({timestamp: now, mode: 16895}, key.slice(0, j));
		st.put({timestamp: now, mode: 33206, contents: a}, key);
		if (tx.commit) tx.commit();
		return true;
	} catch (e) { return false; }
};
	var gone = function() { if (!bbPage.hidden) { bbPage.hidden = true; if (bbPage.cb) bbPage.cb(); } };
	document.addEventListener('visibilitychange', function() {
		if (document.visibilityState === 'hidden') gone(); else bbPage.hidden = false;
	});
	window.addEventListener('pagehide', gone);
	window.addEventListener('pageshow', function() { bbPage.hidden = false; });
}
"""

var g
var cb          # kept: JavaScript holds only a reference

func _init(game):
	g = game
	JavaScriptBridge.eval(JS, true)
	cb = JavaScriptBridge.create_callback(_gone)
	JavaScriptBridge.get_interface("bbPage").cb = cb

## Also called by web/shell.html when the browser takes the graphics away:
## bbPage.saved tells it that a game was being played, and is safe.
func _gone(_args):
	JavaScriptBridge.get_interface("bbPage").saved = false
	if g.S.is_empty() or g.title_up() or not g.save_now():
		return
	var path: String = g.saver.here()
	var page := JavaScriptBridge.get_interface("bbPage")
	page.saved = page.put(ProjectSettings.globalize_path(path), Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(path)))
