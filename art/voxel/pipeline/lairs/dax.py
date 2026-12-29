from kit import *
s=Place('dax',21,13,42); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'d1':'#3f4650','d2':'#363c46','d3':'#4a525d','d4':'#2a2f38','d5':'#59626e','ru':'#6b4636','ru2':'#54382e','k1':'#15181e','k2':'#1e232b','h1':'#c98a2c','h2':'#20242b','c1':'#22262e','c2':'#30353f','c3':'#b4562a','c4':'#8b2f2a','c5':'#c7a23c','c6':'#5a6470','c7':'#2f5f6e',
 'fr1':'#a9bcc8','fr2':'#8298a8','cl1':'#0f4a5c','cl2':'#17677c','bx1':'#7a5a34','bx2':'#8e6b40','bx3':'#4d5a4a','bx4':'#7d3a30','bx5':'#36506a','bx6':'#8a8f96','cn1':'#d9ae48','cn2':'#a87e2c','wh':'#c9ccd0','sp1':'#070a12','sp2':'#0b1020','foam':'#574c3e'})
mat('cy','#5fe6ff',1.2); mat('cy2','#2ba7c8',.7); mat('star','#eaf4ff',1.3); mat('red','#ff4634',1.3); mat('am','#ffb648',1.2); mat('cl3','#39c6df',.5)
# deck plates, trodden and scratched, some torn up
P=64; I,J=(X//P).astype(int),(Y//P).astype(int); fx,fy=X%P,Y%P; e=np.minimum(np.minimum(fx,P-fx),np.minimum(fy,P-fy)); id=I*37+J*91
pit=np.isin(id,[id[int(x),int(y)] for x,y in((230,330),(230,270),(300,270),(650,600),(715,545),(715,600),(560,240),(800,390),(180,520),(430,600))])
H=40+rnd(id,1)*2.4+0*X; v=rnd(id,2)*.45+n(26,3)*.35+s.dith*.2; T=pick(np.clip(v,0,.99),('d4','d2','d1','d1','d3','d5'))
tread=((X+Y)%8<2)&((X-Y)%16<8)&(rnd(id,3)>.45); H=np.where(tread,H+1,H)
for (q,w) in((9,2.1),): H=np.where((abs(fx-q)<w)&(abs(fy-q)<w)|(abs(fx-P+q)<w)&(abs(fy-q)<w)|(abs(fx-q)<w)&(abs(fy-P+q)<w)|(abs(fx-P+q)<w)&(abs(fy-P+q)<w),H+1.4,H)
rs=n(50,5)*.7+n(9,6)*.3; T=np.where(rs>.64,pick(s.dith,('ru2','ru','d2')),T); T=np.where(e<1.4,M['k1'],T); H=np.where(e<1.4,H-3,H)
hz=(abs(out+15)<8)&(rs<.6); T=np.where(hz,np.where(((X+Y)//11%2)>0,M['h1'],M['h2']),T)
H=np.where(pit&(e>3),27,H); T=np.where(pit&(e>3),pick(s.dith,('k1','k2')),T)
# frost, and what leaked out of the cooling
co=(n(80,8)*.75+n(18,9)*.25); wet=(co>.70)&~pit&(out<0); H=np.where(wet,H.min()*0+41,H); T=np.where(wet,pick(np.clip(n(20,10)*.8+s.dith*.2,0,.99),('cl1','cl1','cl2','cl2','cl3')),T)
fr=(n(100,11)*.5+n(6,12)*.35+np.clip(out+90,0,200)/500)>.62; T=np.where(fr&~wet&~pit&(s.dith<.75),pick(s.dith,('fr1','fr2','fr2')),T)
wall=out>10; H=np.where(wall,44+np.clip((Y-cy)/200,0,1)*0+np.where(Y>cy+s.h/2,150,22),H); T=np.where(wall,pick(np.clip(n(20,13)*.6+s.dith*.3,0,.99),('k1','k2','d4','d2')),T)
s.land(H,T,'k1')
ny0=int(cy+s.h/2+10)
# under the floor: pipes and wires
for i,(px,py) in enumerate([(a,b) for a in range(0,16) for b in range(0,15) if pit[min(a*P+32,s.nx-1),min(b*P+32,s.ny-1)]]):
    x0,y0=px*P+4,py*P+4
    for k in range(5): y=y0+7+k*11; s.bar((x0,y,30),(x0+P-8,y,30),(2,3.4,2,2.6,1.8)[k],('c6','ru','cy2','c3','c6')[(k+i)%5])
    for k in range(3): x=x0+12+k*17; s.bar((x,y0,34),(x,y0+P-8,34),1.6,('c1','c5','cy')[(k+i)%3])
    a=s.r.uniform(-20,20); s.blob((x0+P*(1.1 if i%2 else -.3),y0+P*.35,s.at(x0,y0-12)+4),(29,29,1.6),('d1','d3','d2'),f=rot(a,s.r.uniform(-9,9),s.r.uniform(-7,7)),pw=16); s.light((x0+28,y0+28,34),'#46d8ff',85,1.2)
# the hull: ribs, pipes, breakers, and a hole with stars in it
for x in range(20,990,30):
    for z0 in(46,84,122): s.box(x,ny0-3,28,5,34,0,('d2','d1','d4') if (x//30+z0)%3 else ('d3','d1'),z=z0)
s.g[600:775,ny0-10:ny0+17,60:150]=0; HX,HZ=np.mgrid[600:775,60:230]; 
edge=(abs((HX-687)/80.)**2.4+abs((HZ-104)/36.)**2.4)+n(16,20)[600:775,60:230]*.7; 
for yy in range(ny0-10,ny0+16): s.g[600:775,yy,60:150]=np.where(edge[:,:90]>1.15,M['d2'] if yy<ny0 else M['k2'],0)
bk=np.where(s.r.random((175,90))<.012,M['star'],np.where(n(30,21)[600:775,60:150]>.55,M['sp2'],M['sp1'])); s.g[600:775,ny0+16,60:150]=bk
for i in range(26): a=s.r.uniform(0,6.28); p=np.array((687+80*math.cos(a),ny0-4,104+36*math.sin(a))); s.bar(p,p+(-math.cos(a)*s.r.uniform(6,20),-s.r.uniform(4,18),-math.sin(a)*s.r.uniform(6,16)),2.6,('d3','d5'),r2=.8)
for x in(20,140,260,380,500,590,790,900,975): s.bar((x,ny0-8,40),(x,ny0-8,196),7,('d3','d5','d1')); s.bar((x,ny0-14,40),(x,ny0-14,50),10,('d2','ru2'))
for z,c,r in((72,'c6',3),(80,'c3',2.4),(136,'ru',4),(146,'c6',2.4),(90,'cy2',1.6)): s.bar((0,ny0-9,z),(596,ny0-9,z),r,c); s.bar((780,ny0-9,z),(989,ny0-9,z),r,c)
for x,_ in s.spots((-.34,0),(-.13,0),(.08,0),(.43,0)): s.light((x,ny0-40,100),'#54dcff',130,1.1)        # his breakers, which the game draws
for i,x in enumerate((60,150,320,480,935)): s.put('vx_dax_breaker_%d'%(i%2),x,ny0-16,0,z=66); s.light((x,ny0-40,100),'#54dcff',130,1.1); s.box(x,ny0-10,30,5,6,0,'am' if i%3 else 'red',z=128)
# the tally he keeps: one stroke for each ship
for x0 in(38,150,275,395,510):
    for k in range(4): s.bar((x0+k*7,ny0-13,50),(x0+k*7+2,ny0-13,64),1.1,'wh')
    s.bar((x0-4,ny0-13,52),(x0+27,ny0-13,63),1.1,'wh')
# cover, traps
C=s.spots((-.27,-.10),(.27,-.10),(-.12,.22),(.14,.24),(-.38,.24),(.39,.22))
free=np.ones((s.nx,s.ny)); 
for x,y in C: free[(abs(X-x)<44)&(abs(Y-y)<32)]=0
# cables from every ship he has robbed, dragged in over the deck
hub=(cx+10,cy+75)
def run(a,b,r,c,sd):
    rr=np.random.default_rng(sd); a,b=np.array(a,float),np.array(b,float); m=max(3,int(np.hypot(*(b-a))/70)); d=(b-a)[::-1]*(1,-1)/np.hypot(*(b-a)); s.cable([(q[0],min(q[1],642)) for q in (a+(b-a)*t+d*rr.normal(0,24)*(0<t<1) for t in np.linspace(0,1,m+1))],r,c)
k=0
for x in(60,120,200,320,440,550,845,935):
    for j in range(5): run((x+j*5-10,ny0-22),(hub[0]+s.r.normal(0,22),hub[1]+s.r.normal(0,14)),s.r.uniform(1.5,3.3),(('c1','c2'),'c3','c1','cy','c5','c6','c4','c1','cy2','c7')[k%10],k); k+=1
for i in range(46):
    a=(s.r.choice((146,842)),s.r.uniform(250,640)) if i%2 else (s.r.uniform(160,830),s.r.choice((240,640))); b=(s.r.uniform(170,820),s.r.uniform(250,640)); run(a,b,s.r.uniform(1.2,2.6),(('c1','c2'),'c3','cy2','c1','c6','c5','c1','c4','cy','c7')[i%10],100+i)
s.blob((*hub,44),(44,26,6),('c1','c2','c6'),rough=6)
# loot, sorted the way he sorts it
cs=(('bx1','bx2'),('bx3',),('bx4',),('bx5',),('bx6','d5'))
for x0,x1,y0,y1,m in((8,112,240,650,46),(868,982,240,640,46),(120,870,140,224,75)):
    for _ in range(m):
        x,y=s.r.uniform(x0,x1),s.r.uniform(y0,y1); w=s.r.uniform(18,44); s.box(x,y,w,w*s.r.uniform(.6,.9),s.r.uniform(12,26)*(.6 if y<230 else 1),s.r.choice((0,90))+s.r.normal(0,5),cs[int(s.r.integers(5))],'d4')
@s.loose
def loot():
    for x,y in s.pts(900,free*(out<-4)*(~pit)*np.clip((out+130)/130,0.05,1),gap=9)[:260]:
        q=s.r.random()
        if q<.4: s.box(x,y,s.r.uniform(5,12),s.r.uniform(4,8),s.r.uniform(3,7),s.r.uniform(0,90),cs[int(s.r.integers(5))])
        elif q<.75:
            for _ in range(9): s.bar((x+s.r.normal(0,6),y+s.r.normal(0,5),s.at(x,y)),(x+s.r.normal(0,6),y+s.r.normal(0,5),s.at(x,y)+1),1.5,('cn1','cn2'),mode=1)
        else: a=s.r.uniform(0,6.3); s.bar((x,y,s.at(x,y)+2),(x+11*math.cos(a),y+11*math.sin(a),s.at(x,y)+2),2.2,('fr1','c7','bx4')[int(s.r.integers(3))])
s.light((cx,cy+20,95),'#8fe9ff',190,1.1)
for x,y in((130,300),(130,560),(860,300),(860,560)): s.light((x,y,95),'#ffae58',210,1.1)
s.light((690,ny0-70,120),'#a8c8ff',260,1.2)
s.done(sun=(.25,.55,.7),sunc=(.52,.6,.8),amb=(.2,.23,.31),fill=(.17,.19,.24),bloom=.7)
