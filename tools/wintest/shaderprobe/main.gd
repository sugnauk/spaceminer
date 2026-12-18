extends Node2D
# Compile one shader (?s=name) and report how long the first draw took.
func _ready():
	var q := str(JavaScriptBridge.eval("location.search")) if OS.has_feature("web") else ""
	var name := q.trim_prefix("?s=")
	var sh = load("res://shaders/" + name + ".gdshader")
	var m := ShaderMaterial.new()
	m.shader = sh
	var r := ColorRect.new()
	r.size = Vector2(64, 64)
	r.material = m
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var t0 := Time.get_ticks_msec()
	add_child(r)
	await RenderingServer.frame_post_draw
	print("PROBE_DONE ", name, " ms=", Time.get_ticks_msec() - t0)
