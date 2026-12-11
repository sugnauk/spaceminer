extends RefCounted
# Individually authored pixel grids, not randomly generated ship shapes.
const PALETTE = {".":Color.TRANSPARENT,"o":Color("#182333"),"d":Color("#34465d"),"s":Color("#61758b"),"h":Color("#a7c0c9"),"w":Color("#e8f8ed"),"c":Color("#63cfc2"),"b":Color("#4790bc"),"g":Color("#e6b76a"),"r":Color("#bc695a"),"p":Color("#a58ed6"),"n":Color("#27374b"),"x":Color("#52535f"),"l":Color("#777987")}
const SPRITES = {
"prospector":[
"......oo........",".....osdo.......","..oooshdo.......",".odssshhdo......","odddddcchhoo....","osshhhccwssdo...","odddddcchhoo....",".odssshhdo......","..oooshdo.......",".....osdo.......","......oo........"],
"mule":[
"..oooooo.........",".osggggsoooo.....","osggddggsdddo....","odddddddddshoo...","odssshhccchhso...","odddddddddshoo...","osggddggsdddo....",".osggggsoooo.....","..oooooo........."],
"cutter":[
"......ooo.........","..oooosso.........",".odhhhdssoo.......","odddssdrrshoo.....","osssshccwssshoo...","odddssdrrshoo.....",".odhhhdssoo.......","..oooosso.........","......ooo........."],
"nomad":[
"..ooooooooo.......",".osgggsgggso......","osgddgsgddgsoo....","oddddsddddshhoo...","osshhhccwhhssdo...","oddddsddddshhoo...","osgddgsgddgsoo....",".osgggsgggso......","..ooooooooo......."],
"dreadminer":[
"..oooooooooooo........",".osssssssssssso.......","osdddddddddddsoo......","osgggggggggddshoo.....","osgddgddgddggshhsoo...","oddddssshhhccwwssdo...","osgddgddgddggshhsoo...","osgggggggggddshoo.....","osdddddddddddsoo......",".osssssssssssso.......","..oooooooooooo........"],
"wraith":[
".......oo.............","....ooopso............","..ooppshdo............",".oppssdhdoooo.........","oppsddddpsshoo........","osspppccwhhsssoo......","oppsddddpsshoo........",".oppssdhdoooo.........","..ooppshdo............","....ooopso............",".......oo............."],
"drone":["..ooo....",".odcdo...","odccshoo.","osccwwdo.","odccshoo.",".odcdo...","..ooo...."],
"collector":["....oo...","..oodho..",".obddboo.","obbcwwdo.",".obddboo.","..oodho..","....oo..."],
"robot":[".....oooo...","..ooosrso...",".odddrrdhoo.","osshhrrddsoo",".odddrrdhoo.","..ooosrso...",".....oooo..."],
"shuttle":[".ooooooooo..","osggsggsddo.","oddddddscho.","osggsggsddo.",".ooooooooo.."],
"barge":["..oooooooo.....",".ospppsshso....","osdddddddssoo..","osppshccwshhdo.","osdddddddssoo..",".ospppsshso....","..oooooooo....."],
"freighter":[".ooooooooooooo..","osgsgsgsgsgsddo.","oddddddddddscho.","osgsgsgsgsgsddo.",".ooooooooooooo.."],
"crusher":["..ooooooooo....",".osrrrsssssoo..","osrddrsdshhsoo.","osrddrsdshhwwdo","osrddrsdshhsoo.",".osrrrsssssoo..","..ooooooooo...."],
"carrier":["..oooooooooooo....",".osggssssssggso...","osddddddddddddsoo.","osgsgsgsgshccwhdo.","osddddddddddddsoo.",".osggssssssggso...","..oooooooooooo...."],
"refinery":["..ooooooooo....",".osggsggsggso..","osgddgddgddgsoo","oddddshccwhhddo","osgddgddgddgsoo",".osggsggsggso..","..ooooooooo...."],
"excavator":["..oooooooooooooo.....",".osppsssssppssssoo...","osppdddddppdddshhsoo.","osppdddddppdddshhwwdo","osppdddddppdddshhsoo.",".osppsssssppssssoo...","..oooooooooooooo....."],
"rock_a":[".....ooooo......","...ooxllxxoo....","..oxllxxxlxxo...",".oxlllxxxlxxxo..","oxlllxdddxxxxxo.","oxxllxxddxxlxxo.","oxxxlxxxllllxxo.","oxxxxxlxxlxxxxo.","oxxxxlxxxxxxxo..",".oxxxdxxxxxxo...","..oxxxxxxxoo....","....oooooo......"],
"rock_b":["......oooo......","...ooooxxxoo....","..oxllxllxxxo...","..oxllxxllxxo...",".oxxxlddxxxxxo..","oxxxxlxdxxlxxxo.","oxxxlxxdxxlxxxo.",".oxxxlxllllxxxo.",".oxxxxxxxxxxxo..","..oxxxlxxoooo...","...oooooo......."],
"rock_c":["....ooooo.......","..ooxllxxooo....",".oxllxxllllxo...","oxllxxxdxxlxxo..","oxlxxdddxxlxxo..","oxxxxddxxxxxxxo.","oxxxlxxxxxllxxo.","oxxllxxxllxxxxo.",".oxxxxxxxlxxxo..","..oxxxxxxxxoo...","....ooooooo....."]
}
static func texture(key: String, mineral: Color = Color.TRANSPARENT) -> ImageTexture:
	var rows: Array = SPRITES[key]
	var w: int = 0
	for row in rows:
		w = maxi(w, row.length())
	var img = Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in range(rows.size()):
		for x in range(rows[y].length()):
			var c: String = rows[y][x]
			var col: Color = PALETTE.get(c, Color.TRANSPARENT)
			if c == "d" and mineral.a > 0.0 and key.begins_with("rock"):
				col = mineral
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
