extends RefCounted
## How the weight of your armour shows in the way you move: one row each for
## light, medium and heavy, read by every move on foot (moves.gd for the poses,
## motion.gd for the blends, whoever plays them for dust and shake). Looks only:
## no row has a speed, a distance or a wait in it, and the way INTO a move is
## never in here, so heavy answers the key as fast as light. Which one you are
## is rolls.gd key_for(), as for the slide itself.
##
##   stride   world units a full cycle of the run covers (two steps)
##   reach    how far the feet go out and back, of the medium run's
##   lift     how high they come up, of the same
##   lean     this much more forward, radians
##   high     your hips this much higher, fine voxels
##   air      how far off the floor between steps
##   pound    how far you sink on every step
##   wide     each foot this much further out
##   knees    and the knees turned out
##   swing    shoulders and arms, of the medium run's
##   roll     from side to side, the same
##   settle   how long a move takes to die away at the end, of motion.gd's
##   over     how far past standing you go before you are still
##   dust     how big a puff every step throws up
##   shake    how far a step dips the view, in pixels

const KINDS := {
	"light": {"stride": 46.0, "reach": 0.9, "lift": 1.2, "lean": 0.22, "high": 1.2, "air": 7.5, "pound": 1.2, "wide": -1.0, "knees": 0.0, "swing": 0.85, "roll": 0.6, "settle": 0.8, "over": 0.0, "dust": 0.14, "shake": 0.0},
	"medium": {"stride": 54.0, "reach": 1.0, "lift": 1.0, "lean": 0.0, "high": 0.0, "air": 4.6, "pound": 1.8, "wide": 0.0, "knees": 0.0, "swing": 1.0, "roll": 1.0, "settle": 1.0, "over": 0.1, "dust": 0.22, "shake": 0.0},
	"heavy": {"stride": 61.0, "reach": 1.1, "lift": 0.8, "lean": -0.34, "high": -1.4, "air": 1.6, "pound": 3.0, "wide": 3.4, "knees": 0.7, "swing": 1.35, "roll": 2.6, "settle": 1.9, "over": 0.3, "dust": 0.4, "shake": 2.0}}
const MEDIUM: Dictionary = KINDS.medium
