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
