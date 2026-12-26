extends RefCounted
## How each ship maker's stern door, ramp or stairs and inner doors move
## (gangway.gd, which explains a row; models art/voxel/pipeline/gangways.py).

const SLOPE := -8.4              # from the deck, 12 up, to the ground 64 out, less what a plate is thick
const FLAT := -6.6               # the same for plates laid one under the other

## time: seconds to open; hit: the k at which it meets the ground; loud: how
## hard (dB); light: the colour that falls out over it.
const KITS := {
	# the tailgate falls open, bounces, and its second half flips over
	"opt": {"time": 1.7, "hit": 0.92, "loud": -5.0, "light": Color(1.0, 0.7, 0.36), "parts": [
		{"m": "gate_a", "at": Vector3(0, 0, 12), "pv": Vector3(0, -16, 5), "keys": [[0.0, 90], [0.1, 86], [0.46, -13], [0.54, -9], [0.6, SLOPE]]},
		{"m": "gate_b", "on": 0, "at": Vector3(0, 32, 0), "pv": Vector3(0, -16, 5), "keys": [[0.46, 176], [0.92, -2], [0.96, 3], [1.0, 0]]},
		{"m": "post", "aboard": true, "at": Vector3(-49, -2, 0), "tall": 0.6},
		{"m": "post", "aboard": true, "at": Vector3(49, -2, 0), "tall": 0.6},
		{"m": "ram", "aboard": true, "on": 0, "at": Vector3(-46, -2, 24), "ram": Vector3(-46, 20, 0), "pv": Vector3(0, 13, 2), "tall": 0.7},
		{"m": "ram", "aboard": true, "on": 0, "at": Vector3(46, -2, 24), "ram": Vector3(46, 20, 0), "pv": Vector3(0, 13, 2), "tall": 0.7},
	]},
	# blast doors part; three plates shoot out level and drop with a bang
	"war": {"time": 1.15, "hit": 0.9, "loud": -3.0, "light": Color(1.0, 0.45, 0.3), "parts": [
		{"at": Vector3(0, 0, 12), "keys": [[0.74, 0], [0.9, FLAT - 1.0], [0.95, FLAT + 1.5], [1.0, FLAT]]},
		{"m": "plate_2", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, -1.6), "pv": Vector3(0, 0, 3), "keys": [[0.3, 0, 0, 0, 0, -14], [0.72, 0, 0, 0, 0, 52]]},
		{"m": "plate_1", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, -0.8), "pv": Vector3(0, 0, 3), "keys": [[0.3, 0, 0, 0, 0, -14], [0.72, 0, 0, 0, 0, 32]]},
		{"m": "plate_0", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, 0), "pv": Vector3(0, 0, 3), "keys": [[0.3, 0, 0, 0, 0, -14], [0.6, 0, 0, 0, 0, 12.5]]},
		{"m": "half_a", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(24, 3, 0), "keys": [[0.0], [0.08, 0, 0, 0, 2], [0.38, 0, 0, 0, 52]]},
		{"m": "half_b", "door": true, "side": -1, "clip": "pocket", "w": 49.0, "at": Vector3(-24, 3, 0), "keys": [[0.0], [0.08, 0, 0, 0, -2], [0.38, 0, 0, 0, -52]]},
	]},
	# four floating treads slide out in turn, and settle one below the other
	"hlx": {"time": 1.6, "hit": 0.96, "loud": -16.0, "light": Color(0.62, 0.92, 1.0), "parts": [
		{"m": "tread", "run": true, "clip": "sill", "from": 0.25, "at": Vector3(0, 0, 9), "keys": [[0.25, 0, 0, 0, 0, -10], [0.7, 0, 0, 0, 0, 56], [0.96, 0, 0, 0, 0, 56, -8]]},
		{"m": "tread", "run": true, "clip": "sill", "from": 0.34, "at": Vector3(0, 0, 9), "keys": [[0.34, 0, 0, 0, 0, -10], [0.72, 0, 0, 0, 0, 40], [0.92, 0, 0, 0, 0, 40, -5.5]]},
		{"m": "tread", "run": true, "clip": "sill", "from": 0.43, "at": Vector3(0, 0, 9), "keys": [[0.43, 0, 0, 0, 0, -10], [0.74, 0, 0, 0, 0, 24], [0.88, 0, 0, 0, 0, 24, -3]]},
		{"m": "tread", "run": true, "clip": "sill", "from": 0.52, "at": Vector3(0, 0, 9), "keys": [[0.52, 0, 0, 0, 0, -10], [0.78, 0, 0, 0, 0, 8], [0.84, 0, 0, 0, 0, 8, -0.5]]},
		{"m": "half", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, 52]]},
		{"m": "half", "door": true, "side": -1, "clip": "pocket", "w": 49.0, "at": Vector3(-24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, -52]]},
	]},
	# the shutter rolls down into the sill; a plank slides out and tips
	"atl": {"time": 1.8, "hit": 0.92, "loud": -7.0, "light": Color(1.0, 0.78, 0.46), "parts": [
		{"at": Vector3(0, 0, 12), "keys": [[0.72, 0], [0.92, SLOPE - 1.0], [1.0, SLOPE]]},
		{"m": "plank", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, 0), "pv": Vector3(0, 0, 4), "keys": [[0.3, 0, 0, 0, 0, -34], [0.76, 0, 0, 0, 0, 32.5]]},
		{"m": "post", "aboard": true, "at": Vector3(-49, -2, 0), "tall": 0.6},
		{"m": "post", "aboard": true, "at": Vector3(49, -2, 0), "tall": 0.6},
		{"m": "shutter", "door": true, "clip": "sink", "w": 11.0, "at": Vector3(0, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, 0, 0, -25]]},
	]},
	# navy doors swing out; the flight glides from under the deck and its handrails stand up
	"crv": {"time": 1.9, "hit": 0.74, "loud": -14.0, "light": Color(1.0, 0.84, 0.54), "parts": [
		{"m": "stairs", "run": true, "clip": "sill", "from": 0.25, "at": Vector3(0, 0, 0), "keys": [[0.25, 0, 0, 0, 0, -34], [0.74, 0, 0, 0, 0, 32]]},
		{"m": "rail", "run": true, "from": 0.72, "at": Vector3(-41, 34, 7), "keys": [[0.72, SLOPE, 0, 88], [0.98, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "rail", "run": true, "from": 0.72, "at": Vector3(41, 34, 7), "keys": [[0.72, SLOPE, 0, -88], [0.98, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "half", "door": true, "at": Vector3(48, 3, 0), "pv": Vector3(24, 0, 0), "keys": [[0.0], [0.42, 0, -96]]},
		{"m": "half", "door": true, "side": -1, "at": Vector3(-48, 3, 0), "pv": Vector3(24, 0, 0), "keys": [[0.0], [0.42, 0, 96]]},
	]},
	# a slanted seam parts; black plates unfold like an accordion, without a sound
	"umb": {"time": 1.5, "hit": 0.97, "loud": -24.0, "light": Color(0.66, 0.42, 1.0), "parts": [
		{"m": "blade_0", "at": Vector3(0, -1, 11), "pv": Vector3(0, -8, 1), "keys": [[0.26, 82, 0, 0, 0, -13], [0.4, 80], [0.97, SLOPE]]},
		{"m": "blade_1", "on": 0, "at": Vector3(0, 16.3, 0), "pv": Vector3(0, -8, 1), "keys": [[0.3, -164], [0.97, 0]]},
		{"m": "blade_2", "on": 1, "at": Vector3(0, 16.3, 0), "pv": Vector3(0, -8, 1), "keys": [[0.3, 164], [0.97, 0]]},
		{"m": "blade_3", "on": 2, "at": Vector3(0, 16.3, 0), "pv": Vector3(0, -8, 1), "keys": [[0.3, -164], [0.97, 0]]},
		{"m": "half_a", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(24, 3, 0), "keys": [[0.0], [0.4, 0, 0, 0, 56]]},
		{"m": "half_b", "door": true, "side": -1, "clip": "pocket", "w": 49.0, "at": Vector3(-24, 3, 0), "keys": [[0.0], [0.4, 0, 0, 0, -56]]},
	]},
	# one round-cornered door rolls aside; the gangplank runs out and its rope rails come up
	"tid": {"time": 1.9, "hit": 0.82, "loud": -8.0, "light": Color(1.0, 0.74, 0.42), "parts": [
		{"at": Vector3(0, 0, 12), "keys": [[0.68, 0], [0.82, SLOPE - 1.0], [0.88, SLOPE]]},
		{"m": "plank", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, 0), "pv": Vector3(0, 0, 4), "keys": [[0.3, 0, 0, 0, 0, -34], [0.7, 0, 0, 0, 0, 32.5]]},
		{"m": "rail", "on": 0, "run": true, "from": 0.76, "at": Vector3(-36, 33, 0), "keys": [[0.76, 0, 0, 88], [1.0, 0, 0, 0]], "tall": 0.5},
		{"m": "rail", "on": 0, "run": true, "from": 0.76, "at": Vector3(36, 33, 0), "keys": [[0.76, 0, 0, -88], [1.0, 0, 0, 0]], "tall": 0.5},
		{"m": "door", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(0, 3, 0), "keys": [[0.0], [0.44, 0, 0, 0, 101]]},
	]},
	# the deck itself runs out, step by step, and sinks into a grand stair
	"hal": {"time": 2.0, "hit": 0.86, "loud": -14.0, "light": Color(1.0, 0.82, 0.5), "parts": [
		{"m": "step_3", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.64, 0, 0, 0, 0, 56], [0.86, 0, 0, 0, 0, 56, -9.5]]},
		{"m": "step_2", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.6, 0, 0, 0, 0, 40], [0.82, 0, 0, 0, 0, 40, -7]]},
		{"m": "step_1", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.56, 0, 0, 0, 0, 24], [0.78, 0, 0, 0, 0, 24, -4.5]]},
		{"m": "step_0", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.52, 0, 0, 0, 0, 8], [0.74, 0, 0, 0, 0, 8, -2]]},
		{"m": "rail", "run": true, "from": 0.78, "at": Vector3(-38, 34, 6), "keys": [[0.78, SLOPE, 0, 88], [1.0, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "rail", "run": true, "from": 0.78, "at": Vector3(38, 34, 6), "keys": [[0.78, SLOPE, 0, -88], [1.0, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "half", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, 52]]},
		{"m": "half", "door": true, "side": -1, "clip": "pocket", "w": 49.0, "at": Vector3(-24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, -52]]},
	]},
	# the Oruun's is Halcyon's stair in plum, gold inside
	"oru": {"time": 2.0, "hit": 0.86, "loud": -14.0, "light": Color(1.0, 0.86, 0.5), "parts": [
		{"m": "step_3", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.64, 0, 0, 0, 0, 56], [0.86, 0, 0, 0, 0, 56, -9.5]]},
		{"m": "step_2", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.6, 0, 0, 0, 0, 40], [0.82, 0, 0, 0, 0, 40, -7]]},
		{"m": "step_1", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.56, 0, 0, 0, 0, 24], [0.78, 0, 0, 0, 0, 24, -4.5]]},
		{"m": "step_0", "run": true, "clip": "sill", "from": 0.28, "at": Vector3(0, 0, 0), "keys": [[0.28, 0, 0, 0, 0, -10], [0.52, 0, 0, 0, 0, 8], [0.74, 0, 0, 0, 0, 8, -2]]},
		{"m": "rail", "run": true, "from": 0.78, "at": Vector3(-38, 34, 6), "keys": [[0.78, SLOPE, 0, 88], [1.0, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "rail", "run": true, "from": 0.78, "at": Vector3(38, 34, 6), "keys": [[0.78, SLOPE, 0, -88], [1.0, SLOPE, 0, 0]], "tall": 0.5},
		{"m": "half", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, 52]]},
		{"m": "half", "door": true, "side": -1, "clip": "pocket", "w": 49.0, "at": Vector3(-24, 3, 0), "keys": [[0.0], [0.42, 0, 0, 0, -52]]},
	]},
	# the Thessil's is Tidewright's, grown: slower, softer, and pink inside
	"ths": {"time": 2.1, "hit": 0.82, "loud": -14.0, "light": Color(1.0, 0.72, 0.7), "parts": [
		{"at": Vector3(0, 0, 12), "keys": [[0.68, 0], [0.82, SLOPE - 1.0], [0.88, SLOPE]]},
		{"m": "plank", "on": 0, "run": true, "clip": "sill", "from": 0.3, "at": Vector3(0, 0, 0), "pv": Vector3(0, 0, 4), "keys": [[0.3, 0, 0, 0, 0, -34], [0.7, 0, 0, 0, 0, 32.5]]},
		{"m": "rail", "on": 0, "run": true, "from": 0.76, "at": Vector3(-36, 33, 0), "keys": [[0.76, 0, 0, 88], [1.0, 0, 0, 0]], "tall": 0.5},
		{"m": "rail", "on": 0, "run": true, "from": 0.76, "at": Vector3(36, 33, 0), "keys": [[0.76, 0, 0, -88], [1.0, 0, 0, 0]], "tall": 0.5},
		{"m": "door", "door": true, "clip": "pocket", "w": 49.0, "at": Vector3(0, 3, 0), "keys": [[0.0], [0.44, 0, 0, 0, 101]]},
	]},
}

## The doors between rooms: the opening is 16 wide between pockets of 9.
const IN := {
	"opt": [{"m": "in", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 0, 0, -22]]}],
	"war": [{"m": "in_a", "door": true, "clip": "pocket", "w": 9.0, "at": Vector3(4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 9]]},
		{"m": "in_b", "door": true, "side": -1, "clip": "pocket", "w": 9.0, "at": Vector3(-4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, -9]]}],
	"hlx": [{"m": "in", "door": true, "clip": "pocket", "w": 9.0, "at": Vector3(4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 9]]},
		{"m": "in", "door": true, "side": -1, "clip": "pocket", "w": 9.0, "at": Vector3(-4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, -9]]}],
	"atl": [{"m": "in", "door": true, "at": Vector3(0, 9, 12), "keys": [[0.0], [1.0, 0, 0, 0, 18]]}],
	"crv": [{"m": "in", "door": true, "clip": "pocket", "w": 9.0, "at": Vector3(4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 9]]},
		{"m": "in", "door": true, "side": -1, "clip": "pocket", "w": 9.0, "at": Vector3(-4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, -9]]}],
	"umb": [{"m": "in_a", "door": true, "clip": "pocket", "w": 9.0, "at": Vector3(4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 12]]},
		{"m": "in_b", "door": true, "side": -1, "clip": "pocket", "w": 9.0, "at": Vector3(-4, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, -12]]}],
	"tid": [{"m": "in", "door": true, "at": Vector3(-8, 0, 12), "pv": Vector3(-8, 0, 0), "keys": [[0.0], [1.0, 0, 82]]}],
	"hal": [{"m": "in", "door": true, "at": Vector3(-8, 0, 12), "pv": Vector3(-4, 0, 0), "keys": [[0.0], [1.0, 0, 82]]},
		{"m": "in", "door": true, "side": -1, "at": Vector3(8, 0, 12), "pv": Vector3(-4, 0, 0), "keys": [[0.0], [1.0, 0, -82]]}],
	"oru": [{"m": "in", "door": true, "at": Vector3(-8, 0, 12), "pv": Vector3(-4, 0, 0), "keys": [[0.0], [1.0, 0, 82]]},
		{"m": "in", "door": true, "side": -1, "at": Vector3(8, 0, 12), "pv": Vector3(-4, 0, 0), "keys": [[0.0], [1.0, 0, -82]]}],
	"ths": [{"m": "in", "door": true, "at": Vector3(-8, 0, 12), "pv": Vector3(-8, 0, 0), "keys": [[0.0], [1.0, 0, 82]]}],
}

## The wide doors between rooms (models art/voxel/pipeline/ship_ways.py): a row
## per maker and size, "s" 48 wide in a frame of 96, "b" 72 in a frame of 160.
## time: seconds to open; clear: the k from which you can walk through; snd:
## [sound, dB] as it starts; swing on a part: it turns away from whoever comes.
static var WAYS := {
	# cogs on the posts lower two slabs, one into the other, into the sill
	"opt_s": {"snd": ["kell_servo", -24.0], "time": 0.6, "clear": 0.5, "parts": _both([
		{"m": "s_cog", "door": true, "at": Vector3(36, 6, 24), "pv": Vector3(0, 0, 11), "keys": [[0.0], [1.0, 0, 0, 300]]}]) + [
		{"m": "s_low", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 0, 12), "keys": [[0.0], [0.6, 0, 0, 0, 0, 0, -12]]},
		{"m": "s_high", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 0, 23), "keys": [[0.0], [1.0, 0, 0, 0, 0, 0, -24]]}]},
	# the racks run out over the posts under two big cogs
	"opt_b": {"snd": ["kell_servo", -24.0], "time": 0.9, "clear": 0.5, "parts": _both([
		{"m": "b_leaf", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 37]]},
		{"m": "b_rack", "door": true, "at": Vector3(29, 5, 14), "keys": [[0.0], [1.0, 0, 0, 0, 36]]},
		{"m": "b_cog", "door": true, "at": Vector3(53, 7, 26), "pv": Vector3(0, 0, 14), "keys": [[0.0], [1.0, 0, 0, 190]]}])},
	# the bolt turns upright, then the teeth part
	"war_s": {"snd": ["holt_lock", -20.0], "time": 0.5, "clear": 0.6, "parts": [
		{"m": "s_a", "door": true, "clip": "pocket", "w": 24.0, "at": Vector3(12, 0, 12), "keys": [[0.0], [0.3], [0.38, 0, 0, 0, -0.5], [1.0, 0, 0, 0, 27]]},
		{"m": "s_b", "door": true, "side": -1, "clip": "pocket", "w": 24.0, "at": Vector3(-12, 0, 12), "keys": [[0.0], [0.3], [0.38, 0, 0, 0, 0.5], [1.0, 0, 0, 0, -27]]},
		{"m": "s_bolt", "door": true, "clip": "pocket", "w": 24.0, "at": Vector3(0, 5, 23), "pv": Vector3(0, 0, 7), "keys": [[0.0], [0.32, 0, 0, 90], [0.38, 0, 0, 90], [1.0, 0, 0, 90, 30]]}]},
	# the lock turns, the wedge drops out from under the shoulders, they slam aside
	"war_b": {"snd": ["holt_lock", -20.0], "time": 0.85, "clear": 0.7, "parts": _both([
		{"m": "b_side", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18, 0, 12), "keys": [[0.0], [0.4], [0.94, 0, 0, 0, 38], [1.0, 0, 0, 0, 37]]}]) + [
		{"m": "b_wedge", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 0.5, 12), "keys": [[0.0], [0.22], [0.6, 0, 0, 0, 0, 0, -20]]},
		{"m": "b_bolt", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 5, 26), "pv": Vector3(0, 0, 9), "keys": [[0.0], [0.22, 0, 0, 90], [0.6, 0, 0, 90, 0, 0, -22]]}]},
	# four vanes turn edge on and sink, the middle ones first
	"hlx_s": {"snd": ["panel", -20.0], "time": 0.65, "clear": 0.6, "parts": _both([
		{"m": "s_vane", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(6, 0, 12), "keys": [[0.0], [0.45, 0, 84], [0.85, 0, 90, 0, 0, 0, -24]]},
		{"m": "s_vane", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(18, 0, 12), "keys": [[0.1], [0.55, 0, 84], [1.0, 0, 90, 0, 0, 0, -24]]}])},
	# three shells a side: each takes the next along
	"hlx_b": {"snd": ["panel", -20.0], "time": 0.8, "clear": 0.55, "parts": _both([
		{"m": "b_shell", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(30, -2.4, 12), "keys": [[0.55], [1.0, 0, 0, 0, 14]]},
		{"m": "b_shell", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18, 0, 12), "keys": [[0.28], [1.0, 0, 0, 0, 26]]},
		{"m": "b_edge", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(6, 2.4, 12), "keys": [[0.0], [1.0, 0, 0, 0, 38]]}])},
	# a pair of swing doors
	"hal_s": {"snd": ["marsh_chime", -26.0], "time": 0.5, "clear": 0.35, "parts": [
		{"m": "s_swing", "door": true, "swing": true, "at": Vector3(-24, 0, 12), "pv": Vector3(-12, 0, 0), "keys": [[0.0], [0.8, 0, 92], [1.0, 0, 86]]},
		{"m": "s_swing", "door": true, "swing": true, "side": -1, "at": Vector3(24, 0, 12), "pv": Vector3(-12, 0, 0), "keys": [[0.0], [0.8, 0, -92], [1.0, 0, -86]]}]},
	# the lift gate folds up against its posts, then the doors behind it part
	"hal_b": {"snd": ["marsh_chime", -26.0], "time": 0.95, "clear": 0.6, "parts": _both([
		{"m": "b_leaf", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18, -1, 12), "keys": [[0.25], [1.0, 0, 0, 0, 37]]}] + _gate())},
	# plank doors roll aside in front of the wall
	"atl_s": {"snd": ["keep_creak", -24.0], "time": 0.6, "clear": 0.55, "parts": _both([
		{"m": "s_barn", "door": true, "at": Vector3(12, 9, 12), "keys": [[0.0], [0.94, 0, 0, 0, 25], [1.0, 0, 0, 0, 24]]},
		{"m": "s_wheel", "door": true, "at": Vector3(5, 10, 36), "pv": Vector3(0, 0, 4.5), "keys": [[0.0], [0.94, 0, 0, 470, 25], [1.0, 0, 0, 455, 24]]},
		{"m": "s_wheel", "door": true, "at": Vector3(19, 10, 36), "pv": Vector3(0, 0, 4.5), "keys": [[0.0], [0.94, 0, 0, 470, 25], [1.0, 0, 0, 455, 24]]}])},
	# slats wind up on the drums
	"atl_b": {"snd": ["keep_creak", -24.0], "time": 0.9, "clear": 0.55, "parts": _both([
		{"m": "b_slats", "door": true, "clip": "pocket", "w": 37.0, "at": Vector3(18, 0, 12), "keys": [[0.0], [1.0, 0, 0, 0, 37]]},
		{"m": "b_drum", "door": true, "at": Vector3(51, 4, 12), "keys": [[0.0], [1.0, 0, 260]]}])},
	# the star turns a quarter and goes with one of the leaves
	"crv_s": {"snd": ["ivy_latch", -20.0], "time": 0.65, "clear": 0.55, "parts": _both([
		{"m": "s_leaf", "door": true, "clip": "pocket", "w": 24.0, "at": Vector3(12, 0, 12), "keys": [[0.18], [1.0, 0, 0, 0, 25]]}]) + [
		{"m": "s_star", "door": true, "clip": "pocket", "w": 24.0, "at": Vector3(0, 4, 23), "pv": Vector3(0, 0, 9), "keys": [[0.0], [0.25, 0, 0, 45], [1.0, 0, 0, 135, 34]]}]},
	# eight panels fold up like a screen
	"crv_b": {"snd": ["ivy_latch", -20.0], "time": 0.9, "clear": 0.6, "parts": _both(_fold("b_fold", 4, 9.0, 36.0))},
	# cut corner to corner: the low half sinks, the high one slides
	"umb_s": {"snd": ["hangar_seal", -22.0], "time": 0.55, "clear": 0.6, "parts": [
		{"m": "s_low", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(0, 0, 12), "keys": [[0.0], [0.7, 0, 0, 0, 0, 0, -24]]},
		{"m": "s_high", "door": true, "clip": "pocket", "w": 24.0, "at": Vector3(0, 0.4, 12), "keys": [[0.2], [1.0, 0, 0, 0, -49]]}]},
	# four bands a side let go one after another, from the top
	"umb_b": {"snd": ["hangar_seal", -22.0], "time": 0.85, "clear": 0.75, "parts": range(8).map(func(n):
		var i: int = n % 4
		var q := {"m": ("b_e%d" if n < 4 else "b_w%d") % i, "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18 if n < 4 else -18, 0.1 * i, 12 + i * 5.5),
			"keys": [[(3 - i) * 0.16], [(3 - i) * 0.16 + 0.52, 0, 0, 0, 44 if n < 4 else -44]]}
		if n >= 4:
			q.side = -1
		return q)},
	# the hand wheels spin, then the leaves swing
	"tid_s": {"snd": ["kell_steam", -26.0], "time": 0.7, "clear": 0.6, "parts": [
		{"m": "s_leaf", "door": true, "swing": true, "at": Vector3(-24, 0, 12), "pv": Vector3(-12, 0, 0), "keys": [[0.3], [0.9, 0, 90], [1.0, 0, 86]]},
		{"m": "s_leaf", "door": true, "swing": true, "side": -1, "at": Vector3(24, 0, 12), "pv": Vector3(-12, 0, 0), "keys": [[0.3], [0.9, 0, -90], [1.0, 0, -86]]},
		{"m": "s_wheel", "door": true, "on": 0, "at": Vector3(12, 4, 13), "pv": Vector3(0, 0, 7), "keys": [[0.0], [0.4, 0, 0, 240]]},
		{"m": "s_wheel", "door": true, "on": 1, "at": Vector3(-12, 4, 13), "pv": Vector3(0, 0, 7), "keys": [[0.0], [0.4, 0, 0, -240]]}]},
	# the clips turn off the leaves, the wheels spin, the thick doors part
	"tid_b": {"snd": ["kell_steam", -26.0], "time": 0.95, "clear": 0.65, "parts": _both([
		{"m": "b_leaf", "door": true, "clip": "pocket", "w": 36.0, "at": Vector3(18, 0, 12), "keys": [[0.3], [1.0, 0, 0, 0, 37]]},
		{"m": "b_wheel", "door": true, "clip": "pocket", "w": 38.0, "at": Vector3(11, 5, 25), "pv": Vector3(0, 0, 9), "keys": [[0.0], [0.3, 0, 0, 200], [1.0, 0, 0, 330, 37]]},
		{"m": "b_dog", "door": true, "at": Vector3(38, 9, 29), "pv": Vector3(0, 0, 3), "keys": [[0.0], [0.22, 0, 0, 90]]},
		{"m": "b_dog", "door": true, "at": Vector3(38, 9, 20), "pv": Vector3(0, 0, 3), "keys": [[0.06], [0.28, 0, 0, 90]]}])},
	# pipes sink in a wave from the middle out
	"oru_s": {"snd": ["or_bell", -24.0], "time": 0.65, "clear": 0.6, "parts": _both(_pipes("s_p%d", 3, 8.0))},
	"oru_b": {"snd": ["or_bell", -24.0], "time": 0.9, "clear": 0.7, "parts": _both(_pipes("b_p%d", 4, 9.0))},
	# two great leaves
	"ths_s": {"snd": ["ivy_swish", -22.0], "time": 0.6, "clear": 0.35, "parts": [
		{"m": "s_swing", "door": true, "swing": true, "at": Vector3(-25, 0, 12), "pv": Vector3(-13, 0, 0), "keys": [[0.0], [0.75, -4, 96], [1.0, 0, 86]]},
		{"m": "s_swing", "door": true, "swing": true, "side": -1, "at": Vector3(25, 0, 12), "pv": Vector3(-13, 0, 0), "keys": [[0.0], [0.75, -4, -96], [1.0, 0, -86]]}]},
	# petals lie down to the sides, the middle ones first
	"ths_b": {"snd": ["ivy_swish", -22.0], "time": 0.95, "clear": 0.6, "parts": _both([
		{"m": "b_p2", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(30, -1.6, 12), "keys": [[0.36], [1.0, 0, 0, 78, 6, 0, -22]]},
		{"m": "b_p1", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(18.5, 0, 12), "keys": [[0.18], [0.9, 0, 0, 78, 12, 0, -20]]},
		{"m": "b_p0", "door": true, "clip": "sink", "w": 12.0, "at": Vector3(7, 1.6, 12), "keys": [[0.0], [0.8, 0, 0, 78, 18, 0, -20]]}])},
}

## Half a folding screen: n panels of width w, the last of them hung at `post`.
static func _fold(model: String, n: int, w: float, post: float) -> Array:
	var out: Array = []
	for i in range(n):
		var keys: Array = []
		var first := Vector2.ZERO
		for s in range(7):
			var a := deg_to_rad(82.0 * s / 6.0)
			var at := Vector2(post - (i + 0.5) * w * cos(a), sin(a) * w * 0.5)
			if s == 0:
				first = at
			keys.append([s / 6.0, 0, rad_to_deg(a) * (1.0 if i % 2 else -1.0), 0, at.x - first.x, at.y - first.y])
		out.append({"m": model, "door": true, "at": Vector3(first.x, first.y, 12), "keys": keys})
	return out

## Half a row of pipes: each dips a moment after the one nearer the middle.
static func _pipes(model: String, n: int, w: float) -> Array:
	return range(n).map(func(i):
		var from: float = 0.5 * i / (n - 1)
		return {"m": model % i, "door": true, "clip": "sink", "w": 12.0, "at": Vector3((i + 0.5) * w, 0, 12), "keys": [[from], [from + 0.12, 0, 0, 0, 0, 0, 1.6], [from + 0.5, 0, 0, 0, 0, 0, -26]]})


## The parts of one side, and the same again on the other.
static func _both(parts: Array) -> Array:
	var out := parts.duplicate(true)
	for q in parts:
		var r: Dictionary = q.duplicate(true)
		r.at.x = -r.at.x
		r.side = -1
		for key in r.keys:
			for i in [2, 3, 4]:                     # yaw, roll, across
				if key.size() > i:
					key[i] = -key[i]
		out.append(r)
	return out

## Half a folding gate: three crosses of two bars and the post they push.
static func _gate() -> Array:
	const BAR := 22.0
	const POST := 35.0
	var out: Array = []
	for j in range(4):
		for up in ([1.0, -1.0] if j < 3 else [0.0]):
			var keys: Array = []
			var first := Vector2.ZERO
			for n in range(7):
				var k := n / 6.0
				var w := lerpf(11.4, 1.6, k)
				var a := acos(w / BAR)
				var at := Vector2(POST - (j + 0.5) * w, sin(a) * BAR * 0.5) if j < 3 else Vector2(POST - 3.0 * w, 0)
				if n == 0:
					first = at
				keys.append([k * 0.62, 0, 0, rad_to_deg(a) * up, at.x - first.x, 0, at.y - first.y])
			out.append({"m": "b_bar" if j < 3 else "b_stile", "door": true, "at": Vector3(first.x, 5.0 + 0.6 * up, 12.5 + first.y), "pv": Vector3(0, 0, 1 if j < 3 else 0), "keys": keys})
	return out
