from kit import *
s=Place('ivy',11,13,32); X,Y,out,n=s.X,s.Y,s.out,s.n
mats({'e1':'#4a3528','e2':'#3a2a21','e3':'#5c4433','e4':'#2a1f1a','e5':'#6d5442','r1':'#4b4650','r2':'#3a3642','r3':'#5c5560','r4':'#2a2731','r5':'#746a70','m1':'#3d4a34','m2':'#526040','w1':'#141c2c','w2':'#1d2a40','w3':'#31486a','w4':'#6d86a8',
 'l1':'#d8202c','l2':'#a81426','l3':'#f2503e','l4':'#7a1022','st':'#4e6b3a','st2':'#35502e','an':'#ffb08a','rt1':'#8d7a66','rt2':'#6d5c4e','rt3':'#a8957d','bn':'#cfc4a8','bn2':'#a89c82','wd1':'#5b3c28','wd2':'#432b1e','sl1':'#6b6a72','sl2':'#55545e','pt':'#c43a34'})
# the hollow: trodden earth between banks of flowers, stepped stone pools, rock all round
rock=np.clip((out+n(70,1)*70-30)/46,0,1); step=np.floor((out+n(90,2)*90)/26)
H=30+(n(120,3)-.5)*14+(n(26,4)-.5)*5+(s.dith-.5)*1.2
v=n(30,5)*.5+n(8,6)*.3+s.dith*.2; T=pick(v,('e4','e2','e2','e1','e1','e3','e5'))
T=np.where((n(60,7)>.62)&(s.dith<.7),pick(s.dith,('m1','m2')),T)
cx,cy=s.cx,s.cy
cl=42+np.clip(out+n(60,8)*50-26,0,200)*(1.0 if 1 else 0); north=np.clip((Y-s.cy)/300,0,1)
RH=34+np.clip(step,0,7)*(9+15*north)+n(30,9)*16+n(9,10)*5
I,E,CX,CY=voro(s.nx,s.ny,34,3,20); RH+=rnd(I,1)*12-(E<1.6)*6
isr=rock>.5; H=np.where(isr,RH,H); T=np.where(isr,pick(np.clip(n(24,11)*.5+rnd(I,2)*.35+s.dith*.2,0,.99),('r4','r2','r2','r1','r3','r5')),T)
T=np.where(isr&(n(40,12)>.6)&(s.dith<.8),pick(s.dith,('m1','m2','m1')),T)
# still water in stone rims
pool=n(105,13)*.75+n(30,14)*.25+np.clip(abs(X-s.cx)/900,0,.25)+np.clip(-out/-500,0,.1)-np.exp(-((X-s.cx)**2/200**2+(Y-s.cy)**2/140**2))*.4
LIVE=s.spots((-.30,-.18),(.30,-.18),(-.18,.20),(.18,.20),(-.38,.22),(.38,.22),(0,-.02)); OPEN=[(x,y-53) for x,y in LIVE]+[(cx,cy+s.h/2-84)]      # her stones and the graves before them
G=[(185,612,8,'st'),(385,618,4,'st'),(605,618,-6,'st'),(805,610,7,'st'),(168,470,12,'st'),(822,466,-8,'st'),(168,268,-10,'st'),(300,258,6,'st'),(690,258,-6,'st'),(822,262,8,'st')]
for x,y in LIVE: pool=pool-.5*np.exp(-(((X-x)/58)**2+((Y-y+30)/74)**2)**2)
for x,y,a,k in G: pool=pool-.5*np.exp(-(((X-x-(24 if k=='pit' and x<cx else -24 if k=='pit' else 0))/52)**2+((Y-y)/50)**2)**2)
s.wet=wet=(pool>.66)&(rock<.55); rim=(pool>.625)&(pool<=.66)&(rock<.55)
H=np.where(wet,25,np.where(rim,33+n(12,15)*3,H)); T=np.where(rim,pick(n(9,16)*.7+s.dith*.3,('r1','r3','r5','r3')),T)
T=np.where(wet,pick(np.clip(n(40,17)*.7+n(12,18)*.2+s.dith*.1,0,.99),('w1','w1','w1','w2','w2','w3')),T)
s.land(H,T,np.where(n(14,20)>.5,M['r2'],M['r4']))
flat=(~wet)&(~isr); cx,cy=s.cx,s.cy
# graves in crooked rows, some open
keep=np.ones((s.nx,s.ny),np.float32)
def clear(x,y,a,b): keep[(abs(X-x)<a)&(abs(Y-y)<b)]=0

for x,y in LIVE: clear(x,y+2,22,14)
for x,y in OPEN: clear(x,y,30,42)
for x,y in LIVE: s.blob((x,y-53,s.at(x,y-53)-2),(30,42,5),('e3','e1','e5','e2'),rough=3,sc=4)
for i,(x,y,a,k) in enumerate(G):
    if k=='pit':
        s.put('vx_ivy_pit',x,y,a,z=s.at(x,y)-2); clear(x,y,32,46)
        s.put('vx_ivy_box',x+(48 if x<cx else -48),y-14,a+22,roll=8); clear(x+(48 if x<cx else -48),y-14,24,38)
        for _ in range(26): q=s.r.normal(0,1,2); s.stone(x+q[0]*34,y-44+q[1]*8,s.r.uniform(2.5,6),('e1','e3','e2'))
    else:
        s.blob((x,y-8,s.at(x,y)-1),(17,31,9),('e3','e1','e5','e2'),f=rot(a),rough=3,sc=4); s.put('vx_ivy_stone_%d'%(i%3),x,y+27,a+s.r.uniform(-8,8)); s.solid(x,y+27,18,9); clear(x,y-6,19,34)
        for _ in range(int(s.r.integers(2,6))): s.candle(x+s.r.uniform(-20,20),y+s.r.uniform(12,18),s.r.uniform(4,10))
        if i%2: s.light((x,y+6,s.at(x,y)+22),'#ff9a50',95,.9)
# spider lilies, thick where the dead are
def lily(x,y,h,big=1.):
    z=s.at(x,y); lx,ly=s.r.normal(0,2.2,2); t=np.array((x+lx,y+ly,z+h)); s.bar((x,y,z-1),t,.7,('st','st2'),mode=1)
    a0=s.r.uniform(0,6.3); c=('l1','l2','l1','l3')[int(s.r.integers(4))]
    for i in range(6):
        a=a0+i*1.047; d=np.array((math.cos(a),math.sin(a),0)); m=t+d*3.6*big+(0,0,1.6*big); e=t+d*6*big+(0,0,-.6*big)
        s.bar(t,m,.95,c,mode=1); s.bar(m,e,.8,('l3' if i%2 else c),r2=.45,mode=1)
    s.bar(t,t+(0,0,1),1.2,'l4',mode=1)
    for i in range(3): a=a0+.5+i*2.1; s.bar(t,t+(math.cos(a)*7*big,math.sin(a)*7*big,4.5*big),.42,'an',mode=1)
@s.loose
def lilies():
  den=np.clip((n(75,31)*.7+n(24,32)*.3-.36)*8,0,1)*keep*flat*(out<40)
  P=s.pts(30000,den,gap=7.6)
  for x,y in P: lily(x,y,s.r.uniform(9,17),s.r.uniform(.85,1.2))
for x,y in s.pts(9000,keep*flat*.5): s.tuft(x,y,s.r.uniform(4,9),('st2','st','m2'),n=3)
for x,y in s.pts(1600,wet*.55): s.bar((x,y,s.at(x,y)),(x+2,y+1,s.at(x,y)+.6),1.1,('l1','l2'),mode=1)     # petals on the water
# roots through the roof of it, down the rock and over the floor
for i in range(34):
    x=s.r.uniform(40,950); y=cy+s.h/2+s.r.uniform(30,110); a=-1.57+s.r.normal(0,.35); Pn=[(x,y)]
    for _ in range(int(s.r.integers(5,13))): a+=s.r.normal(0,.3); a=a*.9-1.57*.1; x+=math.cos(a)*16; y+=math.sin(a)*16; Pn.append((min(max(x,6),980),y))
    s.cable(Pn,s.r.uniform(1.4,4),(('rt1','rt2'),('rt2','e5'),('rt3','rt1'))[i%3])
# candles by the hundred on the ledges
for x,y in s.pts(2600,((out>18)&(out<95)&isr)*.5,gap=11): 
    if s.r.random()<.55: s.candle(x,y,s.r.uniform(4,13),s.r.uniform(1.6,2.8))
for x in range(70,960,95): s.light((x,cy+s.h/2+30,95),'#ff9446',150,1.0)
for x,y in((95,500),(95,330),(900,510),(900,330)): s.light((x,y,70),'#ff9446',150,1.1)
for x,y in s.spots((-.24,-.36),(.26,-.36),(-.44,.38),(.44,.38),(0,.30)): clear(x,y,14,12); s.light((x+8,y-4,s.at(x,y)+46),'#ffb060',190,.7)       # her lanterns, which the game draws
s.light((cx,cy,110),'#ffc890',330,1.0)
for x,y in s.pts(130,flat*keep*1.,gap=30)[:26]:
    s.blob((x,y,s.at(x,y)+2),(4,3.4,3.2),('bn','bn2')); s.bar((x+6,y-3,s.at(x,y)+1),(x+14,y+2,s.at(x,y)+1),1,'bn2')

s.done(sun=(-.35,.3,.85),sunc=(.42,.46,.72),amb=(.20,.19,.27),fill=(.16,.15,.2),bloom=.75)
