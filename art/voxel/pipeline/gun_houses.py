"""Guns of the ten gun houses (every gun shop has its own range). Drawn like
the ones in guns.py, which places and exports them:

    python3 art/voxel/pipeline/guns.py vx_gun_gravedigger --fast

A house keeps one palette and one kind of menace, so a shelf reads as a set:
  Kessler Arms   worn steel, dark wood, bone and a red band
  Atlas          green plate with cream stencils, ram horns
  Rustbanner     rusty scrap, saw teeth, tusks, a red rag
  Vharr          grown, not built: bone, dark shell, green ichor
  Gilded Barrel  black lacquer, gold and jade, dragons
  Umbra          black shell, violet seams, thin blades
  WarTech        arsenal red and gunmetal, skulls
  Optimus        safety yellow, hazard tape, claws
  Helix          white shell, cyan coils, forks
  Corvane        navy and gold, feathers and beaks
"""


def g_gravedigger(draw):
    """Kessler Gravedigger: a lever rifle with tally notches cut in the stock,
    a skull on the breech and a spade ground sharp under the muzzle."""
    return draw("""
...............h..................h...
..............hh.................hh...
.............KKKKKKKKsssssssssssssssm.
.......wwWWKKIIIIIKKKSSSSSSSSSSSSSSSm.
kwwWWWWWWWWKKIIIIIKKKRRSSSRRSSSSSSSSm.
kWiWiWiWWWWKKIKIKIKKKWWWWWWWWkssssssm.
kWiWiWiWWWWKKIIKIIKKKWWWWWWWWk..ss....
kWWWWWWWW..KKKIIIKKKKwwwwwwwwk.bbbbbb.
kWWWWW.....yygikigyy...........bbbbbbbb
kkk........y..kk..y............bbbbbbb.
...........yy.kk.yy............bbbbb..
............yyyyyy....................
""", "rifle", (12, 3), 8, W=("wood_warm2", 5), w=("wood_warm", 3), K=("gunmetal", 5), I=("ivory", 7), S=("steel", 3), R=("war_red", 7), b=("bare_metal", 1))


def g_goliath(draw):
    """Atlas Goliath: a siege cannon carried by one person. Slab-sided green
    plate, a cream unit stripe and a ram's skull round the muzzle, its horns
    curling out either side."""
    s = draw("""
......................ooo...............
......................o.o...............
..oooooo.oooooooooooooooooo..jjjjj......
.OOOOOOOhOOOOOOOOOOcOOOOOOOhjjJJJjjj....
kOOcccOOhOGGGGGGGGOcOkOkOkOHjJj..jJjiii.
kOOcOcOOhOGccccccGOcOkOkOkOHjJj...iiiiii
kOOcccOOhOGcOOOOcGOcOkOkOkOHjJJj..iKKiiM
kOOOOOOOhOGccccccGOcOOOOOOOHHjJJJjiKKiiM
kOOOOoo.hOGGGGGGGGOcOOOOOOOHHHjjjjiiiiiM
kOOo....oooooooooooooooooooHHHHHHHHiiii.
kk........kk.g..OOOOOO.kk..hhhhhhhh.i.i.
..........kk.gg.OccccO.kk...............
.........kk.....OOOOOO.kk...............
.........kk.....oooooo..................
""", "rifle", (10, 2), 7, O=("atlas_green", 7), o=("atlas_green2", 5), c=("atlas_cream", 7), H=("gunmetal", 7), h=("gunmetal2", 5), G=("atlas_green2", 7),
             j=("ochre2", 9), J=("ochre", 11), i=("ivory", 7), K=("dark", 7), M=("ivory2", 7, "dark", 3), k=("dark", 5))
    return s


def g_flywheel(draw):
    """Rustbanner Flywheel: a chop saw that throws its blades. The next one
    already spins in the open jaws; tusks either side, a red rag behind."""
    s = draw("""
.........................t..t....
........yyy............t.bbbb.t..
.......yk.ky.....j......bbsssbb..
.......y...y....jj....tbbsssssbbt
.wwww.hhhhhhhhhhjhhhhh.bssskssbb.
kWWWWWKKuKKKuKKKKHHHHHHHssknkssb.
kWWWWWKKKKKKKKKKKHHHHHHHssknnkHHt
kWWuWWKKnnnKKnnKKHHHHHHHssknkssb.
kWWWWWKKnnnKKnnKKhhhhh.bssskssbb.
kWWW..gggkkgggggg.RR..tbbsssssbbt
kk.......kk.g..kk.RRr...bbsssbb..
.........kk.gg.kk..rr..t.bbbb.t..
........kk......k..r.....t..t....
........kk.........q.............
""", "rifle", (9, 3), 8, W=("rusty", 5), w=("rust2", 3), K=("rust2", 7), H=("gunmetal2", 7, "dark", 3), h=("rusty", 5), n=("hazard", 7), b=("steel", 1), s=("steel2", 1),
             t=("bare_metal", 1), u=("brass", 9), j=("ivory", 9), y=("copper", 3), k=("dark", 3))
    return s


def g_brood(draw):
    """Vharr Broodcaster: a thing that was grown. Shell plates, a rib cage
    round a sac of glowing grubs and jaws that open to let one out."""
    s = draw("""
...........j...j...j.............
.....j....jj..jj..jj......jjj....
....jj...jjj.jjj.jjj....jjjiii...
..vvvvvvvJvvvJvvvJvvv.vviij..ii..
.vVVVVVVVJzzzJzzzJVVVvVVVi....ii.
vVVvVVvVVJzxzJxzxJVVVVVVVkkz...i.
vVVVvVVvVJxzzJzxzJVVVVVVkkzzz....
vVVvVVVVVJzzxJzzzJVVVVVVVkkz...i.
.VVV.vVVVJzxzJxzzJVVVvVVVi....ii.
.vV....vvJvvvJvvvJvvv.vviij..ii..
.v......jjjv.jjj.jjj....jjjiii...
........jj.v..jj..jj......jjj....
.......jj......j...j.............
.......j.........................
""", "rifle", (8, 2), 7, V=("umbra_black", 7), v=("olive2", 5), J=("ivory2", 9), j=("ivory", 3), i=("ivory", 5), z=("green_glow_dim", 7), x=("green_glow", 7), k=("red2", 5))
    return s


def g_dragonmouth(draw):
    """The Gilded Barrel's Dragonmouth: a blunderbuss in black lacquer and
    gold. The muzzle is a dragon's head, jaws open, fire in the throat."""
    s = draw("""
...................uu...uu.......
....................uu...uu......
.......u..u..u..u...uUu..uUu.....
.nnn...uu.uu.uu.uu.UUUUUUUUUu....
nNNNNuUNNNNNNNNNNNUUUUeUUUUUUUu..
nNuuNNUNuuNuuNuuNNUUUUUUUUUUUUUu.
nNuNuNUNuNuNuNuNuNJJUUUUUi.i.i.i.
nNuuNNUNNNNNNNNNNNJJUUUffff......
nNNNN.UuuuuuuuuuuuJJUUUffff.i.i..
nNN....gg.u.nn.nn..JUUUUUUUUUUUu.
uu......nn.u.nn.nn..uUUUUUUUUUu..
........nn..........uu..uJJ......
.......nn..............JJJ.......
.......uu..............J.........
""", "rifle", (9, 2), 8, N=("umbra_black", 5), n=("dark", 3), u=("gold", 3), U=("gold", 7), J=("teal2", 9), e=("neon_red", 9), f=("fire_orange", 3), i=("ivory", 5))
    # horns sweep back off both sides of the head
    for x, y, z in ((22, 4, 10), (21, 5, 11), (20, 5, 11)):
        s.box(x, x + 1, z, z + 1, 1, "gold2", y)
        s.box(x, x + 1, z, z + 1, 1, "gold2", -y)
    return s


def g_harrow(draw):
    """Umbra Harrow: a silent crossbow folded out of black blades, a lit
    violet string and a bolt like a spine."""
    s = draw("""
..........................vv......
...........................NN.....
............................NN....
..........kkkkkk...........xNNv...
.........ekkkkkkl.........x..NN...
.vvvv......g..g..........x...NN...
vNNNNNNvvvvvvvvvvvvNNN..x.i..NN...
vNNxxNNNNxxxNNxxxNNNNNNjjjjjjjjiii
vNNNNvvvNNNNNNNNNNvNNN..x.i..NN...
vNN....vvvvvvvvvvv.vv....x...NN...
vN.......kk.g.NN..........x..NN...
vv.......kk.gg.NN..........xNNv...
........kk......v...........NN....
........kk.................NN.....
..........................vv......
""", "rifle", (9, 2), 7, N=("gunmetal2", 5), v=("umbra_violet", 3), x=("umbra_seam", 1), j=("ivory", 1), i=("ivory", 3), k=("dark", 3))
    # the limbs also reach out sideways: from above it reads as a crossbow
    for i in range(1, 6):
        for sg in (1, -1):
            s.box(30 - i, 32 - i, 7, 9, 1, "gunmetal2", sg * i)
            s.box(24 + i // 2, 25 + i // 2, 7, 8, 1, "umbra_seam", sg * i)
    return s


def g_cerberus(draw):
    """WarTech Cerberus: three rocket tubes, a skull with its jaw open on the
    end of each, and a chain of teeth along the top."""
    s = draw("""
..................kkkkkk..IIIII..
...i.i.i.i.i.....RRRRRRRRIIIIIII.
.qqqqqqqqqqqqqqqqRQQRQQRRIKKIKKI.
kFFFRRRRRRRRRRRRRRRRRRRRRIIIKIII.
kFFFRQQRQQRRIIIRRHHHHHHHHiIIIIkkM
kFFFRQQRQQRIIIIIRRRRRRRRIIIIIII.M
kFFFRRRRRRRIKIKIRRQQRQQRIKKIKKI..
kFFF.RRRRRRIIIIIRRRRRRRRIIIKIII..
kFF..hhhhhh.IKI.hHHHHHHHiIIIIkkM.
kF.......kk.g...RRRRRRRRIIIIIII.M
kk.......kk.gg..RQQRQQRRIKKIKKI..
........kk......RRRRRRRRIIIKIII..
........kk.........kk...iIIIIkkM.
...................kk....i.i.i...
""", "rifle", (9, 2), 8, F=("war_gun2", 5), R=("war_red", 7), Q=("war_red2", 7), q=("war_red2", 3), H=("gunmetal", 7), h=("gunmetal2", 5), I=("ivory", 9), i=("ivory2", 5),
             K=("dark", 9), k=("dark", 5), M=("fire_orange", 3))
    return s


def g_sapper(draw):
    """Optimus Sapper: a demolition gun. Two claw arms hold the next sticky
    charge, its fuse already lit; hazard tape round everything that bites."""
    return draw("""
.........................nYYn.....
.........kkkkkk.........nY..Yn....
..........h..h.........nY....Yn...
.nnnn.nnnnnnnnnnnhhhhhhhY.....Yn..
kFFFFFYYYYYYYYYYYHHkYkYHh.rrr..k..
kFkkFFYYkkkkkkYYYHHYkYkHhrRRRr.k..
kFYYFFYYkYkYkkYYYHHkYkYHHRKRKRr...
kFkkFFYYkkYkYkYYYHHYkYkHHRRaRRra..
kFYYFFYYkkkkkkYYYHHkYkYHHRKRKRr...
kFFFF.nnnnnnnnnnnHHYkYkHhrRRRr.k..
kFF......kk.g..YYhhhhhhHh.rrr..k..
kk.......kk.gg.YkY......Y.....Yn..
........kk.....kYk.....nY....Yn...
........kk.....YYY......nY..Yn....
.........................nYYn.....
""", "rifle", (9, 2), 8, Y=("opt_yellow", 5), n=("opt_yellow2", 5), F=("opt_iron", 5), H=("opt_iron", 7), h=("opt_iron2", 5), k=("dark", 5), r=("gunmetal2", 7), R=("war_red", 9),
                K=("dark", 9), a=("lamp_amber", 9))


def g_coilstorm(draw):
    """Helix Coilstorm: a lightning gun. White shell swept into fins, three
    lit coils and a long two-pronged fork with an arc jumping across it."""
    return draw("""
.w....................................
.ww..........h..h..h......wwww........
.wWw.........C..C..C....wwWWWwwwwwcc..
..wWWw......hCwwCwwCh..wWWWWwwwwwwwwcc
...wWWWwwwwwWCWWCWWCWwwWWw........x...
wwWWWWWWWWWWWCnnCnnCWWWWWh.xx....xx...
WWWnnnnnnWWWWCnnCnnCWWWWWhxx.xx.xx.xx.
WWWWWWWWWWWWWCnnCnnCWWWWWh....xxx.....
wWWWWWWWWWWWWCWWCWWCWwwWWw.....x......
.wWWw..wwwwwhCwwCwwCh..wWWWWwwwwwwwwcc
..ww.....hh..C..C..C....wwWWWwwwwwcc..
.........hh.gh..h..h......wwww........
........hh..gg........................
........hh............................
""", "rifle", (9, 2), 7, w=("helix_white2", 3), W=("helix_white", 5), C=("helix_cyan", 7), c=("helix_cyan", 3), x=("cyan", 1), n=("corv_navy2", 5), h=("steel2", 3))


def g_nightjar(draw):
    """Corvane Nightjar: a silenced carbine under a folded gold-edged wing.
    The breech is a raven's head; the silencer is what it is about to say."""
    return draw("""
uu..................................
nuuu...............nnnnn............
.nnuuu............nNNNNNn...........
kNnnnuuuu........nNNNeNNNuu.........
kNNNnnnnuuuuuuuuuNNNNNNNNUUuuu......
kNuNNNNnnnnnnnnnnNNNNNNNNUUUUUuhkhkh
kNNuNNNNuNNNuNNNuNNNNNNNNkkkkkkkHkHm
kNNNuNNNNuNNNuNNNuNNNNNNUUUUuuhhkhkh
kNNNn.NNNNnNNNnNNnnNNNn...uu........
kNNn...nn.gg.nNn...nn...............
kuu....nn.g..nNn....................
uu....nn.....nNn....................
......uu.....uuu....................
""", "rifle", (8, 2), 6, n=("corv_navy2", 3), N=("corv_navy", 5), u=("corv_gold", 5), U=("corv_gold", 7), e=("neon_red", 7), k=("gunmetal2", 5), h=("gunmetal", 5),
                H=("gunmetal2", 5))


HOUSES = {
    "gravedigger": g_gravedigger, "goliath": g_goliath, "flywheel": g_flywheel, "brood": g_brood, "dragonmouth": g_dragonmouth,
    "harrow": g_harrow, "cerberus": g_cerberus, "sapper": g_sapper, "coilstorm": g_coilstorm, "nightjar": g_nightjar,
}
