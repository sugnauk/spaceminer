extends SceneTree
## Bakes the rock volume caches the voxel layer reads at run time:
##   godot --headless --path godot --script res://tools/bake_volumes.gd
## Run it after re-exporting rock volumes from art/voxel. The smoke suite
## fails if a cache no longer matches its volume texture.

const VW = preload("res://src/art/voxel_world.gd")

func _init():
	for k in range(VW.ROCK_VARIANTS):
		var vd: Dictionary = VW.decode_volume(k)
		var path := "res://assets/voxel/vx_rock_%02d.vol" % k
		var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		f.store_var(vd)
		f.close()
		print("baked ", path)
	quit()
