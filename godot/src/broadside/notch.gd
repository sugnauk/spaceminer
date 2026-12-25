extends RefCounted
## The browser on a phone leaves black bars beside its notch unless a page asks
## for the whole screen. The card table asks while you sit at it, and keeps its
## things clear of the notch and the bar at the bottom; the rest of the game
## does not know about them, so the bars come back when you get up.

const ASK := """(function(on){
	var m = document.querySelector('meta[name=viewport]');
	if (!m) return;
	var c = m.content.replace(/,\\s*viewport-fit=cover/, '');
	m.content = on ? c + ', viewport-fit=cover' : c;
	setTimeout(function(){ window.dispatchEvent(new Event('resize')); }, 60);
})(%s)"""
const READ := """(function(){
	var d = document.createElement('div');
	d.style.cssText = 'position:fixed;visibility:hidden;padding:0 env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)';
	document.body.appendChild(d);
	var s = getComputedStyle(d);
	var o = [parseFloat(s.paddingLeft)||0, parseFloat(s.paddingRight)||0, parseFloat(s.paddingBottom)||0, window.innerWidth||1].join(' ');
	d.remove();
	return o;
})()"""

static func ask(on: bool):
	if OS.has_feature("web"):
		JavaScriptBridge.eval(ASK % ("true" if on else "false"), true)

## What it covers, in the game's own pixels: left, right, bottom.
static func inset(seen: Vector2) -> Vector3:
	if not OS.has_feature("web"):
		return Vector3.ZERO
	return parse(str(JavaScriptBridge.eval(READ, true)), seen)

static func parse(told: String, seen: Vector2) -> Vector3:
	var l := told.split(" ")
	if l.size() < 4 or float(l[3]) <= 0.0:
		return Vector3.ZERO
	var s := seen.x / float(l[3])
	return Vector3(minf(float(l[0]) * s, seen.x * 0.12), minf(float(l[1]) * s, seen.x * 0.12), minf(float(l[2]) * s, seen.y * 0.08))
